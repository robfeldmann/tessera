import TesseraCore

/// The kinds of the reference's Motion page.
package enum MotionKinds: KindPageIndex {
  package static var kinds: [any KindView.Type] {
    [
      Spinner.self,
      Shimmer.self,
      Skeleton.self,
      Elapsed.self,
      Rate.self,
      ProgressView.self,
      Meter.self,
      Chart.self,
      Effort.self,
    ]
  }
}
