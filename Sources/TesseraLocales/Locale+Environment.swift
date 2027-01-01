import Foundation

extension Locale {
  /// The locale for dates that the variables of a shell name, `nil` where they name none.
  ///
  /// Foundation finds out the person's language on Apple platforms only, where a program takes
  /// `Locale.current`. Elsewhere it takes this, once as it starts:
  ///
  /// ```swift
  /// Locale(environment: ProcessInfo.processInfo.environment) ?? .current
  /// ```
  ///
  /// The first of `LC_ALL`, `LC_TIME` and `LANG` that is set and not empty decides. Of a value
  /// such as `de_DE.UTF-8@euro` the encoding and the modifier are left out, except for a
  /// modifier that names a script, as in `sr_RS@latin`. `C` and `POSIX` name no locale.
  ///
  /// - Parameter environment: The variables by name.
  public init?(environment: [String: String]) {
    let value = ["LC_ALL", "LC_TIME", "LANG"].lazy
      .compactMap { environment[$0] }
      .first { !$0.isEmpty }
    guard let value else {
      return nil
    }
    let name = value.prefix { $0 != "." && $0 != "@" }
    // `C`, `POSIX` and the path of a file are no language, which has two or three letters.
    let language = name.prefix { $0 != "_" && $0 != "-" }
    guard (2...3).contains(language.count),
      language.allSatisfy({ $0.isASCII && $0.isLetter })
    else {
      return nil
    }
    var components = Self.Components(identifier: String(name))
    let scripts = ["cyrillic": "Cyrl", "devanagari": "Deva", "latin": "Latn"]
    if let at = value.firstIndex(of: "@"),
      let script = scripts[value[at...].dropFirst().lowercased()]
    {
      components.languageComponents.script = Self.Script(script)
    }
    self.init(components: components)
  }
}
