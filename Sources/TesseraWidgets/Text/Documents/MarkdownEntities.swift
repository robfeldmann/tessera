/// The character references Markdown reads: `&amp;`, `&#8212;`, `&#x2014;`.
enum MarkdownEntities {
  /// The names of U+00A0 through U+00FF, in order.
  private static let latinNames =
    "nbsp iexcl cent pound curren "  // codespell:ignore curren
      + """
      yen brvbar sect uml copy ordf laquo not shy reg macr
      deg plusmn sup2 sup3 acute micro para middot cedil sup1 ordm raquo frac14 frac12
      frac34 iquest Agrave Aacute Acirc Atilde Auml Aring AElig Ccedil Egrave Eacute
      Ecirc Euml Igrave Iacute Icirc Iuml ETH Ntilde Ograve Oacute Ocirc Otilde Ouml
      times Oslash Ugrave Uacute Ucirc Uuml Yacute THORN szlig agrave aacute acirc
      atilde auml aring aelig ccedil egrave eacute ecirc euml igrave iacute icirc iuml
      eth ntilde ograve oacute ocirc otilde ouml divide oslash ugrave uacute ucirc uuml
      yacute thorn yuml
      """

  /// The other names, each before the hexadecimal number of its character.
  private static let otherNames =
    "notin 2209 "  // codespell:ignore notin
      + """
      quot 22 amp 26 apos 27 lt 3C gt 3E OElig 152 oelig 153 Scaron 160 scaron 161 Yuml
      178 fnof 192 circ 2C6 tilde 2DC Alpha 391 Beta 392 Gamma 393 Delta 394 Epsilon 395
      Zeta 396 Eta 397 Theta 398 Iota 399 Kappa 39A Lambda 39B Mu 39C Nu 39D Xi 39E
      Omicron 39F Pi 3A0 Rho 3A1 Sigma 3A3 Tau 3A4 Upsilon 3A5 Phi 3A6 Chi 3A7 Psi 3A8
      Omega 3A9 alpha 3B1 beta 3B2 gamma 3B3 delta 3B4 epsilon 3B5 zeta 3B6 eta 3B7
      theta 3B8 iota 3B9 kappa 3BA lambda 3BB mu 3BC nu 3BD xi 3BE omicron 3BF pi 3C0
      rho 3C1 sigmaf 3C2 sigma 3C3 tau 3C4 upsilon 3C5 phi 3C6 chi 3C7 psi 3C8 omega 3C9
      thetasym 3D1 upsih 3D2 piv 3D6 ensp 2002 emsp 2003 thinsp 2009 zwnj 200C zwj 200D
      lrm 200E rlm 200F ndash 2013 mdash 2014 lsquo 2018 rsquo 2019 sbquo 201A ldquo
      201C rdquo 201D bdquo 201E dagger 2020 Dagger 2021 bull 2022 hellip 2026 permil
      2030 prime 2032 Prime 2033 lsaquo 2039 rsaquo 203A oline 203E frasl 2044 euro 20AC
      image 2111 weierp 2118 real 211C trade 2122 alefsym 2135 larr 2190 uarr 2191 rarr
      2192 darr 2193 harr 2194 crarr 21B5 lArr 21D0 uArr 21D1 rArr 21D2 dArr 21D3 hArr
      21D4 forall 2200 part 2202 exist 2203 empty 2205 nabla 2207 isin 2208
      ni 220B prod 220F sum 2211 minus 2212 lowast 2217 radic 221A prop 221D infin 221E
      ang 2220 and 2227 or 2228 cap 2229 cup 222A int 222B there4 2234 sim 223C cong
      2245 asymp 2248 ne 2260 equiv 2261 le 2264 ge 2265 sub 2282 sup 2283 nsub 2284
      sube 2286 supe 2287 oplus 2295 otimes 2297 perp 22A5 sdot 22C5 lceil 2308 rceil
      2309 lfloor 230A rfloor 230B lang 2329 rang 232A loz 25CA spades 2660 clubs 2663
      hearts 2665 diams 2666
      """

  /// The characters of HTML 4's named references, and of `&apos;`.
  private static let named: [Substring: Unicode.Scalar] = {
    var named: [Substring: Unicode.Scalar] = [:]
    for (offset, name) in latinNames.split(whereSeparator: \.isWhitespace).enumerated() {
      named[name] = Unicode.Scalar(0xA0 + UInt32(offset))
    }
    var name: Substring?
    for word in otherNames.split(whereSeparator: \.isWhitespace) {
      if let known = name {
        named[known] = UInt32(word, radix: 16).flatMap(Unicode.Scalar.init)
        name = nil
      } else {
        name = word
      }
    }
    return named
  }()

  /// The character of the reference that starts at `start`, an ampersand, and the index
  /// after it; `nil` when there is none, or none by that name.
  static func reference(
    in bytes: [UInt8],
    at start: Int
  ) -> (scalar: Unicode.Scalar, end: Int)? {
    var index = start + 1
    guard index < bytes.count else {
      return nil
    }
    guard bytes[index] == MarkdownByte.hash else {
      let limit = min(bytes.count, index + 32)
      while index < limit, MarkdownByte.isAlphanumeric(bytes[index]) {
        index += 1
      }
      guard index < bytes.count, bytes[index] == MarkdownByte.semicolon,
        let scalar = named[Substring(markdown: bytes[start + 1..<index])]
      else {
        return nil
      }
      return (scalar, index + 1)
    }
    index += 1
    let isHex = index < bytes.count && bytes[index] | 0x20 == UInt8(ascii: "x")
    if isHex {
      index += 1
    }
    let digits = index
    let limit = min(bytes.count, digits + (isHex ? 6 : 7))
    let isDigit = isHex ? MarkdownByte.isHexDigit : MarkdownByte.isDigit
    while index < limit, isDigit(bytes[index]) {
      index += 1
    }
    guard index > digits, index < bytes.count, bytes[index] == MarkdownByte.semicolon,
      let value = UInt32(
        String(markdown: bytes[digits..<index]), radix: isHex ? 16 : 10)
    else {
      return nil
    }
    let scalar = value == 0 ? nil : Unicode.Scalar(value)
    return (scalar ?? "\u{FFFD}", index + 1)
  }

  /// The text of `range` with its backslash escapes and character references read.
  static func unescaped(_ bytes: [UInt8], _ range: Range<Int>) -> String {
    var text: [UInt8] = []
    text.reserveCapacity(range.count)
    var index = range.lowerBound
    while index < range.upperBound {
      let byte = bytes[index]
      if byte == MarkdownByte.backslash, index + 1 < range.upperBound,
        MarkdownByte.isPunctuation(bytes[index + 1])
      {
        text.append(bytes[index + 1])
        index += 2
      } else if byte == MarkdownByte.ampersand,
        let reference = reference(in: bytes, at: index), reference.end <= range.upperBound
      {
        text.append(contentsOf: UTF8.encode(reference.scalar) ?? .init())
        index = reference.end
      } else {
        text.append(byte)
        index += 1
      }
    }
    return MarkdownText.string(text[...], .prose)
  }
}
