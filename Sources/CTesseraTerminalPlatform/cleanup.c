#include "CTesseraTerminalPlatform.h"

#ifdef _WIN32

#define WIN32_LEAN_AND_MEAN
#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>

struct tessera_cleanup_state {
  HANDLE input_handle;
  HANDLE output_handle;
  unsigned char *teardown_bytes;
  size_t teardown_count;
  DWORD saved_input_mode;
  DWORD saved_output_mode;
  int has_saved_windows_modes;
};

static _Atomic(struct tessera_cleanup_state *) current_state = NULL;
static _Atomic(int) handlers_installed = 0;
// Set when the process is ending, before its restore is written.
static _Atomic(int) ending = 0;

// A control handler or the `atexit` path may have loaded a state pointer just before
// `install` or `clear` replaced it, so replaced states are never freed immediately.
// They are parked in a fixed ring and only the oldest is freed once the ring wraps,
// which requires a handler to stay suspended across `TESSERA_RETIRED_CAPACITY` further
// replacements. The ring is touched only by `install` and `clear`, never by handlers.
#define TESSERA_RETIRED_CAPACITY 16

static _Atomic(struct tessera_cleanup_state *) retired_states[TESSERA_RETIRED_CAPACITY];
static _Atomic(size_t) retired_cursor = 0;

static void free_state(struct tessera_cleanup_state *state) {
  if (state != NULL) {
    free(state->teardown_bytes);
    free(state);
  }
}

static void retire_state(struct tessera_cleanup_state *state) {
  if (state == NULL) {
    return;
  }

  size_t slot = atomic_fetch_add(&retired_cursor, 1) % TESSERA_RETIRED_CAPACITY;
  free_state(atomic_exchange(&retired_states[slot], state));
}

static void write_all_best_effort(HANDLE handle, const unsigned char *bytes, size_t count) {
  size_t offset = 0;

  while (offset < count) {
    DWORD chunk_count = count - offset > 0xFFFFFFFFu ? 0xFFFFFFFFu : (DWORD)(count - offset);
    DWORD written = 0;
    if (!WriteFile(handle, bytes + offset, chunk_count, &written, NULL) || written == 0) {
      return;
    }
    offset += (size_t)written;
  }
}

void tessera_cleanup_install_windows(
  void *input_handle,
  void *output_handle,
  const unsigned char *teardown_bytes,
  size_t teardown_count,
  unsigned int saved_input_mode,
  unsigned int saved_output_mode
) {
  struct tessera_cleanup_state *state = malloc(sizeof(struct tessera_cleanup_state));
  if (state == NULL) {
    return;
  }

  state->input_handle = (HANDLE)input_handle;
  state->output_handle = (HANDLE)output_handle;
  state->teardown_count = teardown_count;
  state->saved_input_mode = (DWORD)saved_input_mode;
  state->saved_output_mode = (DWORD)saved_output_mode;
  state->has_saved_windows_modes = 1;

  if (teardown_count > 0) {
    state->teardown_bytes = malloc(teardown_count);
    if (state->teardown_bytes == NULL) {
      free(state);
      return;
    }
    memcpy(state->teardown_bytes, teardown_bytes, teardown_count);
  } else {
    state->teardown_bytes = NULL;
  }

  retire_state(atomic_exchange(&current_state, state));
}

void tessera_cleanup_clear(void) {
  retire_state(atomic_exchange(&current_state, NULL));
}

void tessera_cleanup_perform(void) {
  struct tessera_cleanup_state *state = atomic_load(&current_state);
  if (state == NULL) {
    return;
  }

  if (state->teardown_bytes != NULL && state->teardown_count > 0) {
    write_all_best_effort(state->output_handle, state->teardown_bytes, state->teardown_count);
  }

  if (state->has_saved_windows_modes) {
    SetConsoleMode(state->input_handle, state->saved_input_mode);
    SetConsoleMode(state->output_handle, state->saved_output_mode);
  }
}

int tessera_cleanup_hold_if_ending(void) {
  if (!atomic_load(&ending)) {
    return 0;
  }
  Sleep(2000);
  return 1;
}

static void tessera_cleanup_at_exit(void) {
  atomic_store(&ending, 1);
  tessera_cleanup_perform();
}

static BOOL WINAPI tessera_cleanup_ctrl_handler(DWORD control_type) {
  switch (control_type) {
  case CTRL_CLOSE_EVENT:
    // The console ends the process once its handlers have run, whatever they answer.
    tessera_cleanup_at_exit();
    return FALSE;
  case CTRL_C_EVENT:
  case CTRL_BREAK_EVENT:
    // Another handler may answer these and keep the program, which then writes on.
    tessera_cleanup_perform();
    return FALSE;
  default:
    return FALSE;
  }
}

void tessera_cleanup_install_handlers(void) {
  int expected = 0;
  if (!atomic_compare_exchange_strong(&handlers_installed, &expected, 1)) {
    return;
  }

  SetConsoleCtrlHandler(tessera_cleanup_ctrl_handler, TRUE);
  atexit(tessera_cleanup_at_exit);
}

void tessera_end_interrupted(void) { exit((int)STATUS_CONTROL_C_EXIT); }

int tessera_cleanup_has_saved_termios_for_testing(void) { return 0; }

int tessera_cleanup_has_saved_windows_modes_for_testing(void) {
  struct tessera_cleanup_state *state = atomic_load(&current_state);
  if (state == NULL) {
    return 0;
  }
  return state->has_saved_windows_modes;
}

int tessera_cleanup_has_installed_handlers_for_testing(void) {
  return atomic_load(&handlers_installed);
}

void tessera_cleanup_reset_handlers_for_testing(void) {
  atomic_store(&handlers_installed, 0);
}

#else

#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

struct tessera_cleanup_state {
  int input_fd;
  int output_fd;
  unsigned char *teardown_bytes;
  size_t teardown_count;
  struct termios saved_termios;
  int has_saved_termios;
};

static _Atomic(struct tessera_cleanup_state *) current_state = NULL;
static _Atomic(int) handlers_installed = 0;
// Set when the process is ending, before its restore is written.
static _Atomic(int) ending = 0;

// A signal handler or the `atexit` path may have loaded a state pointer just before
// `install` or `clear` replaced it, so replaced states are never freed immediately.
// They are parked in a fixed ring and only the oldest is freed once the ring wraps,
// which requires a handler to stay suspended across `TESSERA_RETIRED_CAPACITY` further
// replacements. The ring is touched only by `install` and `clear`, never by handlers.
#define TESSERA_RETIRED_CAPACITY 16

static _Atomic(struct tessera_cleanup_state *) retired_states[TESSERA_RETIRED_CAPACITY];
static _Atomic(size_t) retired_cursor = 0;

static void free_state(struct tessera_cleanup_state *state) {
  if (state != NULL) {
    free(state->teardown_bytes);
    free(state);
  }
}

static void retire_state(struct tessera_cleanup_state *state) {
  if (state == NULL) {
    return;
  }

  size_t slot = atomic_fetch_add(&retired_cursor, 1) % TESSERA_RETIRED_CAPACITY;
  free_state(atomic_exchange(&retired_states[slot], state));
}

// The input reader makes the terminal non-blocking, so a write also fails while its buffer is
// full and, on Linux, while another thread writes to it. Such a write is tried again, for
// about a second without progress, so the write ends when the terminal has stopped reading.
static void write_all_best_effort(int fd, const unsigned char *bytes, size_t count) {
  size_t offset = 0;
  int retries = 1000;

  while (offset < count) {
    ssize_t written = write(fd, bytes + offset, count - offset);
    if (written > 0) {
      offset += (size_t)written;
      retries = 1000;
    } else if (written < 0 && (errno == EAGAIN || errno == EINTR) && retries > 0) {
      retries -= 1;
      poll(NULL, 0, 1);
    } else {
      return;
    }
  }
}

void tessera_cleanup_install(
  int input_fd,
  int output_fd,
  const unsigned char *teardown_bytes,
  size_t teardown_count,
  const struct termios *saved_termios
) {
  struct tessera_cleanup_state *state = malloc(sizeof(struct tessera_cleanup_state));
  if (state == NULL) {
    return;
  }

  state->input_fd = input_fd;
  state->output_fd = output_fd;
  state->teardown_count = teardown_count;
  state->has_saved_termios = saved_termios != NULL;

  if (saved_termios != NULL) {
    state->saved_termios = *saved_termios;
  }

  if (teardown_count > 0) {
    state->teardown_bytes = malloc(teardown_count);
    if (state->teardown_bytes == NULL) {
      free(state);
      return;
    }
    memcpy(state->teardown_bytes, teardown_bytes, teardown_count);
  } else {
    state->teardown_bytes = NULL;
  }

  retire_state(atomic_exchange(&current_state, state));
}

void tessera_cleanup_clear(void) {
  retire_state(atomic_exchange(&current_state, NULL));
}

void tessera_cleanup_perform(void) {
  struct tessera_cleanup_state *state = atomic_load(&current_state);
  if (state == NULL) {
    return;
  }

  if (state->teardown_bytes != NULL && state->teardown_count > 0) {
    write_all_best_effort(state->output_fd, state->teardown_bytes, state->teardown_count);
  }

  if (state->has_saved_termios) {
    tcsetattr(state->input_fd, TCSADRAIN, &state->saved_termios);
  }
}

int tessera_cleanup_hold_if_ending(void) {
  if (!atomic_load(&ending)) {
    return 0;
  }
  poll(NULL, 0, 2000);
  return 1;
}

static void tessera_cleanup_at_exit(void) {
  atomic_store(&ending, 1);
  tessera_cleanup_perform();
}

void tessera_cleanup_perform_and_reraise(int signal_number) {
  atomic_store(&ending, 1);
  tessera_cleanup_perform();
  // The input reader's non-blocking mode outlives this process in the shell's descriptor.
  fcntl(STDIN_FILENO, F_SETFL, fcntl(STDIN_FILENO, F_GETFL) & ~O_NONBLOCK);
  signal(signal_number, SIG_DFL);
  // A blocked signal would only be pending when `raise` returns. Its own handler blocks it,
  // and so do the threads that run Swift's main actor on Linux.
  sigset_t signals;
  sigemptyset(&signals);
  sigaddset(&signals, signal_number);
  pthread_sigmask(SIG_UNBLOCK, &signals, NULL);
  raise(signal_number);
  // `raise` returns on a macOS dispatch worker thread, where it is not supported, and for
  // the first process of a container, which the signal does not end.
  _exit(128 + signal_number);
}

void tessera_termios_read_interrupt_keys(struct termios *attributes) {
  attributes->c_lflag &= ~(tcflag_t)IEXTEN;
  attributes->c_cc[VINTR] = _POSIX_VDISABLE;
  attributes->c_cc[VSUSP] = _POSIX_VDISABLE;
}

int tessera_can_suspend(int descriptor) {
  struct sigaction action;
  return getsid(0) != getpgrp() && sigaction(SIGTSTP, NULL, &action) == 0 &&
         action.sa_handler != SIG_IGN && tcgetpgrp(descriptor) == getpgrp();
}

int tessera_suspend(int descriptor, const struct termios *attributes) {
  // A stop falls within the wait that follows its signal, so no SIGCONT is awaited, which
  // never comes when the kernel drops the stop, as it does for an orphaned group.
  const int stop_wait_milliseconds = 100;
  int result = 0;
  if (attributes != NULL && tcsetattr(descriptor, TCSANOW, attributes) != 0) {
    return errno;
  }
  struct tessera_cleanup_state *cleanup = atomic_exchange(&current_state, NULL);

  sigset_t stops;
  sigset_t previous;
  sigemptyset(&stops);
  sigaddset(&stops, SIGTSTP);
  sigaddset(&stops, SIGTTIN);
  pthread_sigmask(SIG_UNBLOCK, &stops, &previous);

  tcflush(descriptor, TCIFLUSH);
  kill(0, SIGTSTP);
  poll(NULL, 0, stop_wait_milliseconds);
  // The threads that touch the terminal block SIGTTIN and SIGTTOU, so nothing but this
  // keeps a group that `bg` woke off a terminal that is the shell's.
  pid_t foreground;
  while ((foreground = tcgetpgrp(descriptor)) != getpgrp()) {
    if (foreground == -1) {
      result = errno;
      break;
    }
    kill(0, SIGTTIN);
    poll(NULL, 0, stop_wait_milliseconds);
  }

  atomic_store(&current_state, cleanup);
  pthread_sigmask(SIG_SETMASK, &previous, NULL);
  return result;
}

void tessera_end_quit(int descriptor) {
  // The device signals its foreground group, and no one when it controls no session.
  if (tcgetpgrp(descriptor) == getpgrp()) {
    // This thread restores the terminal itself, so the signal it sends its group passes it
    // by: the handler on another thread would write the restore a second time.
    signal(SIGQUIT, SIG_IGN);
    kill(0, SIGQUIT);
  }
  tessera_cleanup_perform_and_reraise(SIGQUIT);
}

void tessera_end_interrupted(void) {
  // The device signals its foreground group, and no one when it controls no session.
  if (tcgetpgrp(STDIN_FILENO) == getpgrp()) {
    kill(0, SIGINT);
  }
  // The signal may reach this process on another thread, and later than `kill` returns.
  tessera_cleanup_perform_and_reraise(SIGINT);
}

int tessera_cleanup_has_saved_termios_for_testing(void) {
  struct tessera_cleanup_state *state = atomic_load(&current_state);
  if (state == NULL) {
    return 0;
  }
  return state->has_saved_termios;
}

int tessera_cleanup_has_saved_windows_modes_for_testing(void) { return 0; }

int tessera_cleanup_has_installed_handlers_for_testing(void) {
  return atomic_load(&handlers_installed);
}

void tessera_cleanup_reset_handlers_for_testing(void) {
  atomic_store(&handlers_installed, 0);
}

static void tessera_cleanup_signal_handler(int signal_number) {
  tessera_cleanup_perform_and_reraise(signal_number);
}

void tessera_cleanup_install_handlers(void) {
  int expected = 0;
  if (!atomic_compare_exchange_strong(&handlers_installed, &expected, 1)) {
    return;
  }

  signal(SIGINT, tessera_cleanup_signal_handler);
  signal(SIGTERM, tessera_cleanup_signal_handler);
  signal(SIGHUP, tessera_cleanup_signal_handler);
  signal(SIGQUIT, tessera_cleanup_signal_handler);
  atexit(tessera_cleanup_at_exit);
}

#endif
