import CustomDump
import InlineSnapshotTesting
import Testing

@testable import LiveLog

struct LogStreamTests {
  private static func stream(_ seconds: Int) -> LogStream {
    LogStream(openedFor: .seconds(seconds))
  }

  private static func row(_ line: LogStream.Line) -> String {
    "\(line.clock) \(line.level) \(line.message) trace \(line.trace)"
  }

  @Test
  func `the counts of the page hold at the instants it draws and the one after`() {
    let table = [252, 254, 260, 290].map { seconds in
      let stream = Self.stream(seconds)
      let rates = LogStream.Service.allCases
        .map { "\($0.name) \(stream.rate(of: $0))" }
        .joined(separator: ", ")
      return """
        \(seconds)s newest \(stream.lines(of: .apiGateway).last?.clock ?? "-"), \
        lines \(stream.lineCount), errors \(stream.errorCount), rate \(stream.rate): \(rates)
        """
    }
    assertInlineSnapshot(of: table.joined(separator: "\n"), as: .lines) {
      """
      252s newest 12:05:09, lines 506, errors 32, rate 142: booking-api 60, worker 64, billing 0, search 18, cron 0
      254s newest 12:05:11, lines 511, errors 32, rate 142: booking-api 60, worker 64, billing 0, search 18, cron 0
      260s newest 12:05:17, lines 524, errors 33, rate 143: booking-api 60, worker 65, billing 0, search 18, cron 0
      290s newest 12:05:47, lines 595, errors 37, rate 142: booking-api 60, worker 64, billing 0, search 18, cron 0
      """
    }
  }

  @Test
  func `the chart counts the lines of the last 24 full ten seconds`() {
    let drawn = [
      12, 14, 13, 16, 18, 17, 15, 19, 21, 20, 18, 22, 23, 21, 20, 22, 24, 23, 21, 22, 24,
      23, 25, 24, 24, 23, 24, 23, 24,
    ]
    expectNoDifference(Array(Self.stream(9).counts), [])
    expectNoDifference(Array(Self.stream(100).counts), Array(drawn.prefix(10)))
    expectNoDifference(Array(Self.stream(290).counts), Array(drawn.suffix(24)))
  }

  @Test
  func `the gateway's log ends as the page draws it`() {
    let rows = Self.stream(252).lines(of: .apiGateway).suffix(9).map(Self.row)
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      12:05:01 info GET /v1/orders 200 12ms trace 8f21ea
      12:05:02 info GET /v1/orders 200 14ms trace 8f21c0
      12:05:03 info GET /v1/stock/118 200 3ms trace 8f21c4
      12:05:04 info POST /v1/orders 201 41ms trace 8f21d1
      12:05:05 warn retry 1 of 3: inventory timed out after 2s trace 8f21d1
      12:05:06 info GET /v1/orders/9931 200 9ms trace 8f21e0
      12:05:07 error inventory: connection refused 10.0.4.12:8443 trace 8f21d1
      12:05:08 info GET /healthz 200 1ms trace 8f21e7
      12:05:09 info GET /v1/orders 200 12ms trace 8f21ea
      """
    }
  }

  @Test
  func `the logs of the services hold the lines the counts count`() {
    // Well past the counts that are listed, so that the repeating ones are read too.
    let stream = Self.stream(600)
    var counted = [Int](repeating: 0, count: 60)
    var errors = 0
    var total = 0
    for service in LogStream.Service.allCases {
      let lines = stream.lines(of: service)
      var last = 0
      for (position, line) in lines.enumerated() {
        #expect(line.id == position)
        #expect(line.second >= last && line.second <= stream.second)
        last = line.second
        counted[(line.second - 1) / 10] += 1
        errors += line.level == .error ? 1 : 0
      }
      total += lines.count
    }
    expectNoDifference(Array(counted.suffix(24)), Array(stream.counts))
    #expect(total == stream.lineCount)
    #expect(errors == stream.errorCount)
  }

  @Test
  func `a log only grows, second by second`() {
    for service in LogStream.Service.allCases {
      var before: [LogStream.Line] = []
      for second in 0...320 {
        let lines = Array(Self.stream(second).lines(of: service))
        expectNoDifference(Array(lines.prefix(before.count)), before)
        #expect(lines.allSatisfy { $0.second <= second })
        #expect(lines.dropFirst(before.count).allSatisfy { $0.second == second })
        before = lines
      }
    }
  }

  @Test
  func `an instant reads the same within its second`() {
    let whole = LogStream(openedFor: .seconds(290))
    let late = LogStream(openedFor: .seconds(290) + .milliseconds(999))
    #expect(late == whole)
  }

  // Far too long a log to walk: this ends only if reading costs what is read.
  @Test
  func `the end of a log an age later is read by itself`() {
    let age = 1_000_000_000_000
    let stream = Self.stream(age)
    for service in [LogStream.Service.apiGateway, .search, .worker] {
      let window = stream.lines(of: service).suffix(200)
      var last = age - 1_000
      for line in window {
        #expect(line.second >= last && line.second <= age)
        last = line.second
      }
    }
    // The last 60 full seconds hold a minute's lines, as the rate says.
    let end = age / 10 * 10
    for service in LogStream.Service.allCases {
      let minute = stream.lines(of: service).suffix(200).count {
        $0.second > end - 60 && $0.second <= end
      }
      #expect(minute == stream.rate(of: service))
    }
    #expect(stream.rate == 142)
  }
}
