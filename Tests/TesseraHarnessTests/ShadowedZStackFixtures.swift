import TesseraCore
import TesseraRuntime
import TesseraTerminalInput

/// A view of the app's own that is named like the library's overlapping container. It is a
/// composite whose body is two views and no container, so layout puts them on one frame;
/// nothing about the name makes it a `ZStack`.
///
/// This file uses no `ZStack` of the library: the name here is the app's.
private struct ZStack: View {
  @ViewBuilder var body: some View {
    TextRows("first")
    TextRows("second")
  }
}

/// The app's own `ZStack`, whose two texts share a frame without any contract to excuse it.
final class ShadowedZStackApp: Application {
  var body: some View {
    ZStack()
  }

  func apply(_ event: InputEvent) {}
}
