import CustomDump
import Testing

/// `withKnownIssue` fails when its body records no issue, which is what happens on Linux
/// and Windows when the test bundle does not link IssueReportingTestSupport
/// (`Examples/Package.swift`).
@Test func `a failed expectNoDifference is recorded as an example test issue`() {
  withKnownIssue {
    expectNoDifference(1, 2)
  }
}
