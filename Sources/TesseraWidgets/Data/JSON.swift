import Synchronization
import TesseraCore

/// A JSON value to explore (`json`): objects and arrays are branches a reader can open and
/// close, as in a web inspector.
@_spi(Kinds) public struct JSON: KindView, StatefulView {
  /// What the tree was made from, and what was made of it. Each is made when it is first
  /// read and then kept, and every copy of the view reads what was kept. A node keeps the
  /// one of a text while the program gives a text of the same bytes, so a body that runs
  /// again parses nothing.
  package final class Source: Equatable, Sendable {
    fileprivate enum Origin: Sendable {
      case text(String)
      case value(JSONValue)
    }

    private struct Made {
      var tree: Result<JSONTree, JSONTree.Failure>?
      var value: JSONValue?
    }

    fileprivate let origin: Origin

    private let made = Mutex<Made>(Made())

    fileprivate var tree: Result<JSONTree, JSONTree.Failure> {
      made.withLock { made in
        if let tree = made.tree {
          return tree
        }
        let tree: Result<JSONTree, JSONTree.Failure>
        switch origin {
        case .text(let text):
          JSON.onParse?()
          tree = Result { () throws(JSONTree.Failure) in try JSONTree(text: text) }
        case .value(let value):
          tree = .success(JSONTree(value))
        }
        made.tree = tree
        return tree
      }
    }

    fileprivate var value: JSONValue {
      let text: String
      switch origin {
      case .value(let value):
        return value
      case .text(let written):
        text = written
      }
      // Read before the lock is taken: the tree takes it too.
      let tree = tree
      return made.withLock { made in
        if let value = made.value {
          return value
        }
        let value: JSONValue =
          if case .success(let tree) = tree {
            JSONValue(tree, at: 0)
          } else {
            .string(text)
          }
        made.value = value
        return value
      }
    }

    fileprivate init(_ origin: Origin) {
      self.origin = origin
    }

    package static func == (lhs: Source, rhs: Source) -> Bool {
      lhs === rhs
    }
  }

  /// Told of each parse of a text, for a test that counts them.
  @TaskLocal package static var onParse: (@Sendable () -> Void)?

  package static var role: String { "json" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("open", \.open),
    ]
  }

  private var source: Source

  /// The node's source of a text, `nil` for a tree of a value.
  package var viewState: Source?

  /// What is read: the node's source, else the view's own.
  private var read: Source { viewState ?? source }

  /// The value the tree shows. A tree of a text reads it: a key an object has twice keeps
  /// its last value, a number is a whole one where it fits, and a text that is not JSON is
  /// the value of a string.
  public var value: JSONValue {
    get { read.value }
    set {
      source = Source(.value(newValue))
      viewState = nil
    }
  }

  /// The tree as it is drawn: a text keeps the order of its keys, a key an object has
  /// twice, and the spelling of its numbers.
  package var content: Result<JSONTree, JSONTree.Failure> {
    read.tree
  }

  /// The depth down to which objects and arrays are already open when the tree appears.
  public var open: Int?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A tree of `value` with the first `open` levels of containers expanded.
  public init(_ value: JSONValue, open: Int? = nil) {
    source = Source(.value(value))
    self.open = open
  }

  /// A tree of the JSON `text`, such as a server's reply or a file, with the first `open`
  /// levels of containers expanded. Its keys stand in the order they are written and its
  /// numbers as they are spelled. A byte order mark at its start is skipped.
  public init(text: String, open: Int? = nil) {
    source = Source(.text(text))
    self.open = open
  }

  package func reconcile(_ state: inout Source?, isFocused: Bool) {
    guard case .text(let text) = source.origin else {
      state = nil
      return
    }
    // Bytes, not `String`'s equality: the tree keeps the text's own spelling.
    if case .text(let kept)? = state?.origin, kept.utf8.elementsEqual(text.utf8) {
      return
    }
    state = source
  }
}

extension JSONValue {
  /// What `tree` holds at `index`.
  fileprivate init(_ tree: JSONTree, at index: Int) {
    switch tree.nodes[index].value {
    case .array:
      self = .array(tree.children(of: index).map { Self(tree, at: $0) })
    case .bool(let bool):
      self = .bool(bool)
    case .null:
      self = .null
    case .number(let spelling):
      if let integer = Int(spelling) {
        self = .integer(integer)
      } else if let number = Double(spelling), number.isFinite {
        self = .number(number)
      } else {
        self = .null
      }
    case .object:
      var fields: [String: Self] = [:]
      for child in tree.children(of: index) {
        guard case .name(let name)? = tree.nodes[child].key else {
          continue
        }
        fields[name] = Self(tree, at: child)
      }
      self = .object(fields)
    case .string(let string):
      self = .string(string)
    }
  }
}
