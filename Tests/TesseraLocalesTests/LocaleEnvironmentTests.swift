import Foundation
import TesseraLocales
import Testing

struct LocaleEnvironmentTests {
  @Test(arguments: [
    (["LC_ALL": "de_DE"], "de_DE"),
    (["LC_TIME": "fr_FR"], "fr_FR"),
    (["LANG": "ja_JP"], "ja_JP"),
    (["LC_ALL": "de_DE", "LC_TIME": "fr_FR", "LANG": "ja_JP"], "de_DE"),
    (["LC_TIME": "fr_FR", "LANG": "ja_JP"], "fr_FR"),
    (["LC_ALL": "", "LC_TIME": "", "LANG": "ja_JP"], "ja_JP"),
    (["LANG": "pt_BR.UTF-8"], "pt_BR"),
    (["LANG": "de_DE@euro"], "de_DE"),
    (["LANG": "de_DE.ISO-8859-15@euro"], "de_DE"),
    (["LANG": "sr_RS.UTF-8@latin"], "sr_Latn_RS"),
    (["LANG": "uz_UZ@cyrillic"], "uz_Cyrl_UZ"),
    (["LANG": "zh_Hant_TW"], "zh_Hant_TW"),
    (["LANG": "fil"], "fil"),
  ])
  func `the first variable that is set names the locale`(
    _ environment: [String: String], identifier: String
  ) throws {
    let found = try #require(Locale(environment: environment)).language
    let expected = Locale(identifier: identifier).language
    #expect(found.languageCode == expected.languageCode)
    #expect(found.script == expected.script)
    #expect(found.region == expected.region)
  }

  @Test(arguments: [
    [:], ["LANG": ""], ["LANG": "C"], ["LANG": "POSIX"], ["LANG": "C.UTF-8"],
    ["LC_ALL": "C", "LANG": "de_DE"], ["LC_TIME": "POSIX", "LANG": "de_DE"],
    ["LANG": "/usr/share/locale/de"], ["LC_MESSAGES": "de_DE"],
  ])
  func `C, POSIX and no name are no locale`(_ environment: [String: String]) {
    #expect(Locale(environment: environment) == nil)
  }
}
