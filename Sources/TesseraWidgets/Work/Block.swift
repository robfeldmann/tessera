import TesseraCore

/// A command's output (`block`): the lens view or the raw output, a toggle between them
/// and a copy button. Its children are the lens view and the raw output.
@_spi(Kinds) public struct Block<Content: View>: KindView {
  package static var role: String { "block" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("cmd", \.cmd),
      KindProp("line", \.line),
      KindProp("cwd", \.cwd),
      KindProp("lens", \.lens),
      KindProp("state", \.state),
      KindProp("exit", \.exit),
      KindProp("took", \.took),
      KindProp("age", \.age),
    ]
  }

  /// The command line as typed.
  public var cmd: String
  /// The recognized line the lens label derives from.
  public var line: String?
  /// The working directory.
  public var cwd: String?
  /// The lens id.
  public var lens: String?
  /// Whether the command still runs.
  public var state: BlockState?
  /// The exit status.
  public var exit: Int?
  /// The milliseconds the command took.
  public var took: Int?
  /// The milliseconds elapsed.
  public var age: Int?

  private let content: Content

  package var descriptionLabel: String? { cmd }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot(content)
    }
  }

  /// A block of the command line `cmd`, holding `content`. `line` is the recognized line
  /// the label derives from, `cwd` the working directory, `lens` the lens id, `state`
  /// whether the command still runs, `exit` its exit status, and `took` and `age` its
  /// duration in milliseconds.
  public init(
    _ cmd: String,
    line: String? = nil,
    cwd: String? = nil,
    lens: String? = nil,
    state: BlockState? = nil,
    exit: Int? = nil,
    took: Int? = nil,
    age: Int? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.cmd = cmd
    self.line = line
    self.cwd = cwd
    self.lens = lens
    self.state = state
    self.exit = exit
    self.took = took
    self.age = age
    self.content = content()
  }
}
