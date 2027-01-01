import Foundation
import Tessera

/// What the sky is doing over Puffin Rock. The island and its readings are made up.
enum Sky: String, CaseIterable {
  case fair = "Fair"
  case gusty = "Gusty"
  case storm = "Storm"
}

/// The readings of the last day, an hour apart from six in the evening to five in the
/// afternoon, and of the week that ends with it. The weather turns at noon, so a sky other
/// than fair changes only the last hours.
struct StationDay {
  private static let turn = 18
  private static let rainDays = ["Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Today"]
  private static let weekDays = ["Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed"]

  static let hours: [String] = (0..<24).map { index in
    let hour = (index + 18) % 24
    return (hour < 10 ? "0\(hour)h" : "\(hour)h")
  }

  let sky: Sky

  var temperature: [Double] {
    turned(
      [
        12.1, 11.4, 10.6, 9.9, 9.2, 8.7, 8.2, 7.8, 7.4, 7.1, 6.9, 6.8, 7.2, 8.1, 9.4,
        10.6, 11.7, 12.6, 13.4, 14.1, 14.7, 14.8, 14.4, 13.8,
      ], gusty: -1.8, storm: -5.5)
  }

  /// Knots.
  var wind: [Double] {
    turned(
      [
        11, 10, 9, 9, 8, 7, 7, 8, 8, 9, 10, 9, 8, 9, 10, 11, 12, 13, 14, 15, 14, 13,
        13, 12,
      ], gusty: 15, storm: 32)
  }

  var gusts: [Double] { wind.map { ($0 * 1.3 + 2).rounded() } }

  /// Metres at the jetty. A storm piles the sea up on the evening's high water.
  var tide: [Double] {
    turned(
      (0..<24).map { 2.6 + 1.7 * cos(Double($0 - 23) / 12.4 * 2 * .pi) }, gusty: 0.25,
      storm: 0.9)
  }

  /// Watts from the panel on the hut's roof.
  var sunPower: [Double] {
    turned(
      [
        35, 12, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 14, 42, 82, 118, 150, 172, 188, 196, 184,
        160, 126, 92,
      ], gusty: -70, storm: -176)
  }

  /// Watts from the mill, which is furled in a gale.
  var windPower: [Double] {
    wind.map { $0 > 33 ? 8 : ($0 * 6).rounded() }
  }

  var pressure: [Double] {
    turned(
      (0..<24).map { 1_018 - Double($0) * 0.15 }, gusty: -7, storm: -27)
  }

  var humidity: [Double] {
    turned(
      [
        78, 80, 82, 84, 85, 86, 88, 89, 90, 91, 92, 92, 90, 86, 81, 76, 72, 69, 66, 64,
        63, 64, 66, 69,
      ], gusty: 12, storm: 28)
  }

  /// Millimetres a day.
  var rain: [ChartBar] {
    let today: Double =
      switch sky {
      case .fair: 1
      case .gusty: 9
      case .storm: 38
      }
    return zip(Self.rainDays, [4, 0, 2, 12, 17, 6, today]).map { day, millimetres in
      let tone: Tone? = millimetres >= 30 ? .error : millimetres >= 10 ? .warning : nil
      return ChartBar(millimetres, label: day, tone: tone)
        .help("\(day): \(Int(millimetres)) mm of rain")
    }
  }

  /// Hours of each kind of sky in the day.
  var skyHours: [ChartSegment] {
    let hours: [Double] =
      switch sky {
      case .fair: [13, 8, 2, 1]
      case .gusty: [8, 11, 4, 1]
      case .storm: [6, 7, 10, 1]
      }
    return [
      ChartSegment(hours[0], label: "Clear", token: .warning),
      ChartSegment(hours[1], label: "Cloud", token: .info),
      ChartSegment(hours[2], label: "Rain", token: .success),
      ChartSegment(hours[3], label: "Fog", token: .pending),
    ]
  }

  /// The wind of seven days, a row a day with today last.
  var week: [(day: String, knots: [Double])] {
    Self.weekDays.enumerated().map { index, day in
      if index == Self.weekDays.count - 1 {
        return ("Today", wind)
      }
      let strength = [0.8, 0.5, 0.7, 1.9, 2.4, 1.3][index]
      let knots = (0..<24).map { hour in
        (strength * (8 + 4 * sin(Double(hour + index * 5) / 4))).rounded()
      }
      return (day, knots)
    }
  }

  // MARK: Now

  var windNow: Double { wind[23] }
  /// Litres in the rain barrel.
  var barrel: Double {
    switch sky {
    case .fair: 96
    case .gusty: 148
    case .storm: 194
    }
  }
  /// Per cent of the battery filled by the sun and by the mill.
  var charge: (sun: Double, mill: Double) {
    switch sky {
    case .fair: (52, 26)
    case .gusty: (34, 50)
    case .storm: (11, 7)
    }
  }
  /// The sea's temperature from the buoy, which a storm cuts off.
  var sea: Double? { sky == .storm ? nil : sky == .gusty ? 10.6 : 11.2 }

  private func turned(_ day: [Double], gusty: Double, storm: Double) -> [Double] {
    let change =
      switch sky {
      case .fair: 0.0
      case .gusty: gusty
      case .storm: storm
      }
    return day.enumerated().map { hour, value in
      let ramp = min(max(Double(hour - Self.turn + 1) / 4, 0), 1)
      return (max(value + change * ramp, 0) * 10).rounded() / 10
    }
  }
}
