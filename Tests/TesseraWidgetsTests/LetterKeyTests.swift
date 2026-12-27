@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// An arrow, Home or End with the letter that stands for it.
struct LetterKey: Sendable, CustomTestStringConvertible {
  static let all = [
    Self(code: .up, letter: "k"), Self(code: .down, letter: "j"),
    Self(code: .left, letter: "h"), Self(code: .right, letter: "l"),
    Self(code: .home, letter: "g"), Self(code: .end, letter: "G"),
  ]

  let code: KeyCode
  let letter: Character

  /// The name a program binds the arrow by.
  var name: String {
    "\(code)".lowercased()
  }

  var testDescription: String { String(letter) }
}

/// A view with letters, and the keys that bring it to a state worth pressing one in.
struct LetterView: Sendable, CustomTestStringConvertible {
  static let all = [
    Self("tree", leading: [[], [.down], [.right], [.end]]) { _ in
      Tree([
        TreeNode("alpha", id: "a", children: [TreeNode("one", id: "a1")]).open(),
        TreeNode("beta", id: "b", children: [TreeNode("two", id: "b1")]),
        TreeNode("gamma", id: "c"),
      ])
    },
    Self("json", leading: [[], [.down], [.right], [.end]]) { _ in
      JSON(text: #"{"a":{"b":1},"c":[1,2],"d":3}"#, open: 1)
    },
    Self("stacktrace", leading: [[], [.down], [.end]]) { heard in
      Stacktrace(
        error: StackError(type: "Boom", message: "bad"),
        frames: [
          StackFrame(fn: "main", file: "a.swift", line: 1).app(true),
          StackFrame(fn: "lib", file: "b.swift", line: 2).app(false),
          StackFrame(fn: "more", file: "c.swift", line: 3).app(false),
          StackFrame(fn: "run", file: "d.swift", line: 4).app(true),
        ]
      )
      .onSelect { heard.append("select \($0)") }
    },
    Self("checklist", leading: [[], [.down], [.left], [.end]]) { _ in
      Checklist(phases: phases)
    },
    Self("ansi", leading: [[], [.down], [.end]]) { _ in
      Ansi((1...20).map { "line \($0)" }.joined(separator: "\n"))
        .frame(maxHeight: .lines(4))
    },
    Self("calendar", leading: [[], [.home], [.end]]) { heard in
      CalendarView(.day("2026-10-21")).onChange { heard.append("\($0)") }
    },
    Self("week presets", leading: [[], [.home], [.end]]) { heard in
      CalendarView(.day("2026-10-21"))
        .week()
        .presets([
          CalendarPreset("today", label: "Today"),
          CalendarPreset("7d", label: "Past week"),
        ])
        .onChange { heard.append("\($0)") }
        .onSelect { heard.append($0) }
    },
    Self("slider", leading: [[]]) { heard in
      Slider("Level", value: 4, in: 0...8, step: 1)
        .onChange { heard.append("\($0)") }
    },
    Self("slider at its start", leading: [[]]) { heard in
      Slider("Level", value: 0, in: 0...8, step: 1)
        .onChange { heard.append("\($0)") }
    },
    Self("carousel", leading: [[], [.right], [.end]]) { heard in
      Carousel {
        Text("first")
        Text("second")
        Text("third")
      }
      .onChange { heard.append("\($0)") }
    },
    Self("scroll", leading: [[], [.down], [.end]]) { _ in
      Scroll {
        ForEach(1...30, id: \.self) { Text("line \($0)") }
      }
    },
    Self("scroll both ways", leading: [[], [.down], [.right], [.end]]) { _ in
      ScrollView([.horizontal, .vertical]) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(1...30, id: \.self) { Text("line \($0) " + wide) }
        }
      }
    },
    Self("tree in a scroll view", leading: [[], [.down], [.end], [.down, .down]]) { _ in
      Scroll {
        Tree([TreeNode("alpha", id: "a"), TreeNode("beta", id: "b")])
        ForEach(1...30, id: \.self) { Text("line \($0)") }
      }
    },
    Self("segmented toggle", leading: [[], [.right]]) { heard in
      Toggle("Telemetry", isOn: false)
        .onChange { heard.append("\($0)") }
        .toggleStyle(.segmented)
    },
    Self("segments", leading: [[]]) { heard in
      Picker(selection: "b", options: choices)
        .onChange { heard.append($0) }
        .pickerStyle(.segmented)
    },
    Self("segments at the first", leading: [[]]) { heard in
      Picker(selection: "a", options: choices)
        .onChange { heard.append($0) }
        .pickerStyle(.segmented)
    },
    Self("radio buttons", leading: [[]]) { heard in
      Picker(selection: "b", options: choices)
        .onChange { heard.append($0) }
        .pickerStyle(.radioGroup)
    },
    Self("divider between columns", leading: [[.tab]]) { heard in
      split(.horizontal, heard)
    },
    Self("divider between rows", leading: [[.tab]]) { heard in
      split(.vertical, heard)
    },
  ]

  private static let choices = [
    PickerOption("Ada", value: "a"), PickerOption("Bel", value: "b"),
    PickerOption("Cy", value: "c"),
  ]

  private static let wide = String(repeating: "wide ", count: 20)

  private static let phases = [
    ChecklistPhase(
      "a", title: "Alpha", items: [ChecklistItem("one", id: "1", status: .done)]),
    ChecklistPhase("b", title: "Beta", items: [ChecklistItem("two", id: "2")]),
  ]

  let name: String
  /// The keys pressed before the pair is compared, each list a run of its own.
  let leading: [[KeyCode]]
  let body: @MainActor @Sendable (KeysHeard) -> any View

  var testDescription: String { name }

  init(
    _ name: String, leading: [[KeyCode]],
    body: @escaping @MainActor @Sendable (KeysHeard) -> some View
  ) {
    self.name = name
    self.leading = leading
    self.body = { body($0) }
  }

  @MainActor
  private static func split(_ axis: Axis, _ heard: KeysHeard) -> some View {
    SplitView(
      axis: .constant(axis),
      panes: Binding(get: { heard.panes }, set: { heard.panes = $0 })
    ) {
      Text("list")
      Text("detail")
    }
  }
}

/// What a view's actions told the program.
@MainActor
final class KeysHeard {
  private(set) var told: [String] = []
  var panes = [
    SplitViewPane(id: "list", sizing: .init(ideal: 8)),
    SplitViewPane(id: "detail", sizing: .init(ideal: 8)),
  ]

  func append(_ words: String) {
    told.append(words)
  }
}

/// What a run of keys leaves: the screen, what the program was told, and whether the view
/// took the last key.
private struct Outcome: Equatable {
  var screen: Buffer
  var told: [String]
  var last: EventDisposition
}

@MainActor
private func outcome(of view: LetterView, after keys: [KeyCode]) -> Outcome {
  let heard = KeysHeard()
  let size = TerminalSize(columns: 40, rows: 16)
  let graph = ViewGraph(root: { AnyView(view.body(heard)) }, size: size)
  graph.layoutIfNeeded()
  var last = EventDisposition.ignored
  for code in keys {
    last = graph.dispatch(.key(Key(code: code)), at: nil)
    graph.update()
    graph.layoutIfNeeded()
  }
  var buffer = Buffer(size: size)
  var cursor: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { buffer in
    withUnsafeMutablePointer(to: &cursor) { cursor in
      graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
    }
  }
  return Outcome(screen: buffer, told: heard.told, last: last)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Letter keys` {
  @Test(arguments: LetterView.all, LetterKey.all)
  func `a letter does what its arrow does`(view: LetterView, key: LetterKey) {
    for leading in view.leading {
      let arrow = outcome(of: view, after: leading + [key.code])
      let letter = outcome(of: view, after: leading + [.character(key.letter)])

      #expect(letter == arrow, "after \(leading)")
    }
  }

  @Test(arguments: [ChecklistMode.reminder, .hud])
  func `a capsule and a reminder have arrows alone`(mode: ChecklistMode) {
    let view = LetterView("checklist", leading: []) { _ in
      Checklist(
        mode: mode,
        phases: [
          ChecklistPhase("a", title: "Alpha", items: [ChecklistItem("one", id: "1")])
        ])
    }
    let opened: [KeyCode] = mode == .hud ? [.enter] : []

    #expect(outcome(of: view, after: opened + [.right]).last == .handled)
    #expect(outcome(of: view, after: opened + [.character("l")]).last == .ignored)
  }

  @Test(arguments: LetterKey.all)
  func `a program's binding of a letter or an arrow wins over a scroll view`(
    key: LetterKey
  ) {
    for (bound, code) in [
      (String(key.letter), KeyCode.character(key.letter)), (key.name, key.code),
    ] {
      let view = LetterView("bound", leading: []) { heard in
        Scroll {
          ForEach(1...30, id: \.self) { Text("line \($0)") }
        }
        .keyBinding(bound, label: "mine") { heard.append("mine") }
      }
      let heard = outcome(of: view, after: [.end, code]).told

      #expect(heard.last == "mine", "\(bound)")
    }
  }

  @Test
  func `a field in a scroll view types every letter and nothing scrolls`() {
    let view = LetterView("field", leading: []) { heard in
      Scroll {
        Input("").onChange { heard.append($0) }
        ForEach(1...30, id: \.self) { Text("line \($0)") }
      }
    }
    let letters = LetterKey.all.map(\.letter)
    let typed = outcome(of: view, after: letters.map { .character($0) })
    let before = outcome(of: view, after: [])

    // The program keeps the field empty, so each edit is the one letter typed.
    #expect(typed.told == letters.map { String($0) })
    for column in 0..<40 {
      #expect(typed.screen[1, column] == before.screen[1, column])
    }
  }

  @Test(arguments: LetterKey.all)
  func `a letter that picks a row in an open menu does not scroll`(key: LetterKey) {
    let view = LetterView("menu", leading: []) { heard in
      Scroll {
        Picker(
          selection: "x",
          options: ["x", "g row", "G row", "h row", "j row", "k row", "l row"]
        )
        .onChange { heard.append($0) }
        ForEach(1...30, id: \.self) { Text("line \($0)") }
      }
    }
    let alone = LetterView("menu alone", leading: []) { heard in
      Picker(
        selection: "x",
        options: ["x", "g row", "G row", "h row", "j row", "k row", "l row"]
      )
      .onChange { heard.append($0) }
    }
    let keys: [KeyCode] = [.enter, .character(key.letter), .enter]

    #expect(outcome(of: view, after: keys).told == outcome(of: alone, after: keys).told)
  }
}
