private enum DrawsPicturesKey: EnvironmentKey {
  static var defaultValue: Bool { false }
}

extension EnvironmentValues {
  /// Whether the terminal draws pictures itself, so a view places one as an image of the
  /// terminal in place of drawing it in cells. The default is `false`.
  package var drawsPictures: Bool {
    get { self[DrawsPicturesKey.self] }
    set { self[DrawsPicturesKey.self] = newValue }
  }
}
