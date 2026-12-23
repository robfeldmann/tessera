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
#ifndef _WIN32
void tessera_cleanup_perform_and_reraise(int signal_number);

// Makes the device that `attributes` describe hand Ctrl-C, Ctrl-Z, and the keys it extends
// line editing with (Ctrl-V, and on macOS Ctrl-O and Ctrl-Y) to its reader as bytes. The
// device keeps Ctrl-\ (SIGQUIT), so it still ends a program that has stopped reading.
void tessera_termios_read_interrupt_keys(struct termios *attributes);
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
