import Foundation

#if os(Windows)
  import ucrt
#endif

/// Sets a variable of this process's environment, or removes it when `value` is `nil`.
func setEnvironmentVariable(_ name: String, to value: String?) {
  #if os(Windows)
    // The C runtime has no `setenv`; `_putenv_s` removes the variable for an empty value.
    _ = _putenv_s(name, value ?? "")
  #else
    if let value {
      setenv(name, value, 1)
    } else {
      unsetenv(name)
    }
  #endif
}
