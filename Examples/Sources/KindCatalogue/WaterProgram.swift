@_spi(Kinds) import TesseraWidgets

/// A whole Tessera program, short enough to read in one sitting, as the demos of source
/// code show it.
enum WaterProgram {
  /// A part of the program worth pointing out.
  enum Part: String {
    case keys
    case screen
    case state

    /// The parts as they come in the source.
    static let all = [Self.state, .screen, .keys]

    /// What the part is for.
    var summary: String {
      switch self {
      case .keys: "what each key does"
      case .screen: "what is drawn"
      case .state: "what it remembers"
      }
    }

    var title: String { rawValue.capitalized }

    /// The numbers of the part's lines.
    var lines: ClosedRange<Int> {
      switch self {
      case .keys: 27...29
      case .screen: 20...25
      case .state: 9...10
      }
    }
  }

  static let path = "Sources/Water/Water.swift"

  static let source = #"""
    import Tessera
    import TesseraHarness

    /// Counts the glasses of water drunk today.
    @MainActor
    final class Water: @MainActor Application {
      static let goal = 8

      private(set) var glasses = 0
      private(set) var isFinished = false

      /// A square for each glass, filled once it is drunk.
      private var squares: String {
        String(repeating: "■ ", count: glasses)
          + String(repeating: "□ ", count: Self.goal - glasses)
      }

      var body: some View {
        // The legend lists the keys that work now.
        VStack(alignment: .leading, spacing: 1) {
          Text("Water today")
          Text(squares)
          Text("\(glasses) of \(Self.goal) glasses")
          KeyLegend()
        }
        .padding(1)
        .keyBinding("+", label: "drink", isEnabled: glasses < Self.goal) { self.drink() }
        .keyBinding("-", label: "undo", isEnabled: glasses > 0) { self.undo() }
        .keyBinding("q", label: "quit") { self.isFinished = true }
      }

      func apply(_ event: InputEvent) {}

      func drink() {
        glasses += 1
      }

      func undo() {
        glasses -= 1
      }
    }

    // Run it with `swift run Water launch water`.
    @main
    enum Program {
      @MainActor static func main() async {
        var registry = ApplicationRegistry()
        registry.register("water", viewports: [.mobile]) { Water() }
        await HarnessCLI.main(registry: registry)
      }
    }
    """#
}
