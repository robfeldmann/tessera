#ifndef C_TESSERA_TERMINAL_PLATFORM_H
#define C_TESSERA_TERMINAL_PLATFORM_H

#include <stddef.h>

#ifndef _WIN32
#include <termios.h>
#endif

#ifdef __cplusplus
extern "C" {
#endif

#ifndef _WIN32
void tessera_cleanup_install(
  int input_fd,
  int output_fd,
  const unsigned char *teardown_bytes,
  size_t teardown_count,
  const struct termios *saved_termios
);
#else
void tessera_cleanup_install_windows(
  void *input_handle,
  void *output_handle,
  const unsigned char *teardown_bytes,
  size_t teardown_count,
  unsigned int saved_input_mode,
  unsigned int saved_output_mode
);
#endif

void tessera_cleanup_clear(void);
void tessera_cleanup_perform(void);
void tessera_cleanup_install_handlers(void);

// Call `begin` before each write(2) or WriteFile to the terminal and `end` with its result
// after it, leaving `errno` as the write left it. Once the process is ending, by a signal,
// `exit`, or a closed console, the restore must be the last thing the terminal gets:
// `begin` then waits two seconds, in which the process ends, and returns -1, and the
// caller drops its bytes and does not call `end`. The wait has an end so that a caller the
// exit waits for cannot keep the process. The restore waits up to about a second for the
// writes already begun.
int tessera_cleanup_write_begin(void);
void tessera_cleanup_write_end(int write);
#ifndef _WIN32
// Restores the terminal and ends this process by `signal_number`.
__attribute__((noreturn)) void tessera_cleanup_perform_and_reraise(int signal_number);

// Makes the device that `attributes` describe hand Ctrl-C, Ctrl-Z, and the keys it extends
// line editing with (Ctrl-V, and on macOS Ctrl-O and Ctrl-Y) to its reader as bytes. The
// device keeps Ctrl-\ (SIGQUIT), so it still ends a program that has stopped reading.
void tessera_termios_read_interrupt_keys(struct termios *attributes);

// Ends this process as Ctrl-\ does, for a terminal that sends the key as bytes, which the
// device terminal `descriptor` raises nothing for: SIGQUIT to the foreground group, after
// the terminal is restored. Does not return.
void tessera_end_quit(int descriptor);

// Whether stopping this process's group would hand the terminal `descriptor` back to a
// shell: the group does not hold its session's leader, which no shell would resume, SIGTSTP
// is not ignored, and the group is the terminal's foreground group.
int tessera_can_suspend(int descriptor);

// Stops this process's group the way Ctrl-Z stops a program that leaves the key to its
// terminal, and returns 0 once the group runs in the foreground again. A group that runs
// again in the background stops again. When nothing stops the group, as when no shell
// watches it, returns after a short wait. Returns the `errno` when the terminal is gone.
//
// Directly before the stop it gives the terminal `attributes`, unless they are NULL, drops
// the input the terminal has not handed over yet, and sets the installed cleanup aside, so
// that a program killed while it is stopped leaves the shell's terminal alone. The cleanup
// is back when this returns; the attributes are the shell's. Turn every other mode off
// first, let no one install or clear a cleanup meanwhile, and call it on a thread that may
// block.
int tessera_suspend(int descriptor, const struct termios *attributes);
#endif

// Ends the process the way Ctrl-C ends a program that leaves the key to its terminal: on
// POSIX by SIGINT, which every process of its group gets, so a command that wraps this one
// ends too; on Windows with STATUS_CONTROL_C_EXIT. Call it once the terminal is restored.
__attribute__((noreturn)) void tessera_end_interrupted(void);
int tessera_cleanup_has_saved_termios_for_testing(void);
int tessera_cleanup_has_saved_windows_modes_for_testing(void);
int tessera_cleanup_has_installed_handlers_for_testing(void);
void tessera_cleanup_reset_handlers_for_testing(void);

#ifdef __cplusplus
}
#endif

#endif
