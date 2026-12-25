import TesseraCore

/// A JSON value to explore (`json`): objects and arrays are branches a reader can open and
/// close, as in a web inspector.
@_spi(Kinds) public struct JSON: KindView {
  /// What the tree was made from, and what was made of it. Each is made when it is first
  /// read and then kept, and every copy of the view reads what was kept.
  private final class Source {
    enum Origin {
      case text(String)
      case value(JSONValue)
    }

    private let origin: Origin

    private(set) lazy var tree: Result<JSONTree, JSONTree.Failure> =
      switch origin {
      case .text(let text):
        Result { () throws(JSONTree.Failure) in try JSONTree(text: text) }
      case .value(let value):
        .success(JSONTree(value))
      }

    private(set) lazy var value: JSONValue =
      switch origin {
      case .text(let text):
        if case .success(let tree) = tree {
          JSONValue(tree, at: 0)
        } else {
          .string(text)
        }
      case .value(let value):
        value
      }

    init(_ origin: Origin) {
      self.origin = origin
    }
  }

  package static var role: String { "json" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("value", \.value),
      KindProp("open", \.open),
    ]
  }

  private var source: Source

  /// The value the tree shows. A tree of a text reads it: a key an object has twice keeps
  /// its last value, a number is a whole one where it fits, and a text that is not JSON is
  /// the value of a string.
  public var value: JSONValue {
    get { source.value }
    set { source = Source(.value(newValue)) }
  }

  /// The tree as it is drawn: a text keeps the order of its keys, a key an object has
  /// twice, and the spelling of its numbers.
  package var content: Result<JSONTree, JSONTree.Failure> {
    source.tree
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
