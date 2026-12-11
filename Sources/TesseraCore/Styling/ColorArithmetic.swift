import Foundation
import TesseraTerminalInput

extension TerminalRGBColor {
  /// The WCAG 2 relative luminance.
  package var luminance: Double {
    func linear(_ value: UInt8) -> Double {
      let s = Double(value) / 255
      return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
  }

  /// `other` drawn at `percent` percent opacity over this colour: each channel is
  /// `floor((a * (100 - p) + b * p + 50) / 100)`, so the result is exact in any language.
  package func mixed(with other: Self, percent: Int) -> Self {
    func channel(_ a: UInt8, _ b: UInt8) -> UInt8 {
      UInt8((Int(a) * (100 - percent) + Int(b) * percent + 50) / 100)
    }
    return Self(
      red: channel(red, other.red),
      green: channel(green, other.green),
      blue: channel(blue, other.blue))
  }

  /// The WCAG 2 contrast ratio between this colour and `other`, unrounded.
  package func contrast(with other: Self) -> Double {
    let a = luminance
    let b = other.luminance
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)
  }
}
