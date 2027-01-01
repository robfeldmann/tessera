import Tessera
@_spi(Kinds) import TesseraWidgets

/// A small button above a medium one, which the `looks` app draws under two looks.
public struct ButtonSizesSample: View {
  public var body: some View {
    VStack(alignment: .leading) {
      Button("Deploy").controlSize(.sm)
      Button("Deploy").controlSize(.md)
    }
  }

  public init() {}
}

/// An editor with its mode named, which the `looks` app draws under two looks.
public struct EditorModeSample: View {
  public var body: some View {
    Editor(text: "git status").mode("NORMAL")
  }

  public init() {}
}
