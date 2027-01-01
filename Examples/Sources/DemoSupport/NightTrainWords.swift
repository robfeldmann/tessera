import Foundation
import Tessera
import TesseraLocales

/// A language the booking desk speaks.
enum DeskLanguage: CaseIterable {
  // The order on the screen.
  // swiftlint:disable sorted_enum_cases
  case english, german, french, japanese, portuguese
  // swiftlint:enable sorted_enum_cases

  /// The words of every language, each made once.
  private static let all = Dictionary(
    uniqueKeysWithValues: allCases.map { ($0, $0.makeWording()) })

  /// Its name in the language itself.
  var name: String {
    switch self {
    case .english: "English"
    case .german: "Deutsch"
    case .french: "Français"
    case .japanese: "日本語"
    case .portuguese: "Português"
    }
  }

  private var locale: Locale {
    switch self {
    case .english: Locale(identifier: "en_US")
    case .german: Locale(identifier: "de_DE")
    case .french: Locale(identifier: "fr_FR")
    case .japanese: Locale(identifier: "ja_JP")
    case .portuguese: Locale(identifier: "pt_BR")
    }
  }

  /// The words the library draws: names, patterns and marks from the locale, and the names of
  /// keys and what they do from here.
  var wording: Wording { Self.all[self] ?? Wording() }

  /// `day` with the whole name of its month, as Foundation writes it in the language.
  func written(_ day: CalendarDay) -> String {
    Date(day, in: .gmt).formatted(
      Date.FormatStyle(
        date: .long, time: .omitted, locale: locale,
        calendar: Calendar(identifier: .gregorian), timeZone: .gmt))
  }

  private func makeWording() -> Wording {
    var words = Wording().locale(locale)
    switch self {
    case .english: break
    case .german:
      words.keys.down = "ab"
      words.keys.left = "links"
      words.keys.pageDown = "bildab"
      words.keys.pageUp = "bildauf"
      words.keys.right = "rechts"
      words.keys.space = "Leertaste"
      words.keys.up = "auf"
      words.legend.cancel = "abbrechen"
      words.legend.choose = "wählen"
      words.legend.close = "schließen"
      words.legend.day = "Tag"
      words.legend.month = "Monat"
      words.legend.move = "navigieren"
      words.legend.open = "öffnen"
      words.legend.pickDay = "wählen"
      words.legend.today = "heute"
      words.legend.week = "Woche"
      words.dates.nextMonth = "nächster"
      words.dates.previousMonth = "voriger"
    case .french:
      words.keys.down = "bas"
      words.keys.enter = "entrée"
      words.keys.escape = "échap"
      words.keys.left = "gauche"
      words.keys.pageDown = "pgsuiv"
      words.keys.pageUp = "pgpréc"
      words.keys.right = "droite"
      words.keys.space = "espace"
      words.keys.up = "haut"
      words.legend.cancel = "annuler"
      words.legend.choose = "choisir"
      words.legend.close = "fermer"
      words.legend.day = "jour"
      words.legend.month = "mois"
      words.legend.move = "parcourir"
      words.legend.open = "ouvrir"
      words.legend.pickDay = "choix"
      words.legend.today = "aujourd’hui"
      words.legend.week = "sem."
      words.dates.nextMonth = "suivant"
      words.dates.previousMonth = "précédent"
    case .japanese:
      words.keys.down = "下"
      words.keys.left = "左"
      words.keys.right = "右"
      words.keys.space = "スペース"
      words.keys.up = "上"
      words.legend.cancel = "取消"
      words.legend.choose = "選択"
      words.legend.close = "閉じる"
      words.legend.day = "日"
      words.legend.month = "月"
      words.legend.move = "移動"
      words.legend.open = "開く"
      words.legend.pickDay = "選択"
      words.legend.today = "今日"
      words.legend.week = "週"
      words.dates.nextMonth = "翌月"
      words.dates.previousMonth = "前月"
    case .portuguese:
      words.keys.down = "abaixo"
      words.keys.left = "esq"
      words.keys.right = "dir"
      words.keys.space = "espaço"
      words.keys.up = "acima"
      words.legend.cancel = "cancelar"
      words.legend.choose = "escolher"
      words.legend.close = "fechar"
      words.legend.day = "dia"
      words.legend.month = "mês"
      words.legend.move = "navegar"
      words.legend.open = "abrir"
      words.legend.pickDay = "escolher"
      words.legend.today = "hoje"
      words.legend.week = "semana"
      words.dates.nextMonth = "próximo"
      words.dates.previousMonth = "anterior"
    }
    return words
  }
}

/// The desk's own words, which no locale has.
struct DeskWords {
  let train: String
  let from: String
  let to: String
  let out: String
  let back: String
  let payBy: String
  /// What a marked night means, under the calendar.
  let nearlyFull: String
  let night: String
  let nights: String
  /// Where the sign of the euro stands beside an amount.
  let euro: @Sendable (String) -> String

  // What the keys of the desk do, and where Tab goes.
  let language: String
  let journey: String
  let payment: String
  let reset: String
  let quit: String

  func nights(_ count: Int) -> String { count == 1 ? night : "\(count)\(nights)" }
}

extension DeskLanguage {
  var words: DeskWords {
    switch self {
    case .english:
      DeskWords(
        train: "Night train", from: "Vienna", to: "Paris", out: "Out", back: "Back",
        payBy: "Pay by", nearlyFull: "Marked nights are nearly full",
        night: "1 night", nights: " nights", euro: { "€" + $0 },
        language: "language", journey: "journey", payment: "payment", reset: "reset",
        quit: "quit")
    case .german:
      DeskWords(
        train: "Nachtzug", from: "Wien", to: "Paris", out: "Hinfahrt", back: "Rückfahrt",
        payBy: "Zahlbar bis", nearlyFull: "Markierte Nächte: fast ausgebucht",
        night: "1 Nacht", nights: " Nächte", euro: { $0 + "\u{A0}€" },
        language: "Sprache", journey: "Reise", payment: "Zahlung", reset: "zurücksetzen",
        quit: "beenden")
    case .french:
      DeskWords(
        train: "Train de nuit", from: "Vienne", to: "Paris", out: "Aller", back: "Retour",
        payBy: "Échéance", nearlyFull: "Nuits marquées\u{A0}: presque complètes",
        night: "1 nuit", nights: " nuits", euro: { $0 + "\u{A0}€" },
        language: "langue", journey: "voyage", payment: "paiement",
        reset: "réinitialiser",
        quit: "quitter")
    case .japanese:
      DeskWords(
        train: "夜行列車", from: "ウィーン", to: "パリ", out: "行き", back: "帰り",
        payBy: "支払期限", nearlyFull: "印の付いた夜は残りわずか",
        night: "1泊", nights: "泊", euro: { "€" + $0 },
        language: "言語", journey: "旅程", payment: "支払い", reset: "リセット",
        quit: "終了")
    case .portuguese:
      DeskWords(
        train: "Trem noturno", from: "Viena", to: "Paris", out: "Ida", back: "Volta",
        payBy: "Pagar até", nearlyFull: "Noites com aviso: quase lotadas",
        night: "1 noite", nights: " noites", euro: { "€\u{A0}" + $0 },
        language: "idioma", journey: "viagem", payment: "pagamento", reset: "redefinir",
        quit: "sair")
    }
  }
}

extension Wording {
  /// An amount of `cents` with the marks of the language: `1,234.50`.
  func amount(_ cents: Int) -> String {
    let whole = String(cents / 100)
    var text = ""
    for (index, digit) in whole.enumerated() {
      if index > 0, (whole.count - index).isMultiple(of: 3) { text += groupingSeparator }
      text.append(digit)
    }
    let rest = cents % 100
    return text + decimalSeparator + (rest < 10 ? "0" : "") + String(rest)
  }
}
