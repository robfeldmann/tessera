/// Short, stable names for the reflected type names a node reports.
///
/// `NodeDiagnostics.viewType` is `String(reflecting:)` of the view type, which is right for a
/// debugger and wrong for a golden: `TesseraLayout.(unknown context at $104f0c1a8)._FrameLayout`
/// names a private type by a build-specific address, and a generic view carries all its
/// arguments. The projection reports the short `type` (`Text`, `VStack`, `_LayoutContainer`)
/// and, for a `_LayoutContainer`, the short `layout` of its algorithm (`_FrameLayout`,
/// `_PaddingLayout`, or the name of an app's own `Layout`), and never the reflected name.
enum TypeName {
  /// Every name a node reports for one reflected type, from one pass over its generic
  /// arguments, which in a reflected view type nest every view below it.
  struct Names {
    /// `VStack` for `TesseraLayout.VStack<TesseraCore.TupleView<…>>`.
    var short: String
    /// The module that declares the type.
    var module: String
    /// The short name of the algorithm of a `_LayoutContainer<Algorithm, Content>`, or `nil`
    /// for any other type.
    var layout: String?
    /// Whether the type is one of the library's view lists, which layout looks through.
    ///
    /// The module-qualified name decides, before it is shortened: a view of an app's own
    /// that happens to be called `ForEach` or `TupleView` is a composite with one child, not
    /// a list.
    var isViewList: Bool

    init(_ reflected: String) {
      let free = TypeName.genericFree(reflected)
      // The rows a `Text` lays out, and the words a view draws itself, are text to a reader.
      short = free == "TesseraCore.TextRows" ? "Text" : TypeName.lastComponent(of: free)
      module = TypeName.module(reflected, genericFree: free)
      layout = short == "_LayoutContainer" ? TypeName.algorithm(of: reflected) : nil
      isViewList = TypeName.viewLists.contains(free)
    }
  }

  /// The generic-free, module-qualified names of the view lists: the structural views that
  /// `_ViewList` marks in `TesseraCore`, and the `Optional` an `if` without an `else` builds.
  private static let viewLists: Set<String> = [
    "TesseraCore.ConditionalView", "TesseraCore.EmptyView", "TesseraCore.ForEach",
    "TesseraCore.Slot", "TesseraCore.TupleView", "Swift.Optional",
  ]

  /// `TesseraLayout.VStack<TesseraCore.TupleView<…>>` becomes `VStack`.
  static func short(_ reflected: String) -> String {
    lastComponent(of: genericFree(reflected))
  }

  /// The module that declares the type: `TesseraLayout` for `TesseraLayout.VStack<…>`, and
  /// `App` for a type `App` nests in an extension of another module's type, which reflects
  /// as `(extension in App):Lib.Outer.ZStack`. `free` is the reflected name without its
  /// generic arguments.
  private static func module(_ reflected: String, genericFree free: String) -> String {
    let extensionPrefix = "(extension in "
    if reflected.hasPrefix(extensionPrefix) {
      return String(reflected.dropFirst(extensionPrefix.count).prefix { $0 != ")" })
    }
    return String(free.prefix { $0 != "." })
  }

  /// Whether the reflected type is the `TextRows` that lays text out inside a library view.
  /// It describes itself by no role, so its role is `text` and its label the text it shows.
  static func isText(_ reflected: String) -> Bool {
    reflected == "TesseraCore.TextRows"
  }

  /// The short name of a generic type's first argument. The brackets, parentheses, and
  /// commas it looks for are ASCII, so it reads UTF-8 bytes and never splits a character.
  private static func algorithm(of reflected: String) -> String? {
    let bytes = reflected.utf8
    guard let open = bytes.firstIndex(of: UInt8(ascii: "<")) else {
      return nil
    }
    var depth = 0
    var end = bytes.endIndex
    scan: for index in bytes.indices[bytes.index(after: open)...] {
      switch bytes[index] {
      case UInt8(ascii: "<"), UInt8(ascii: "("):
        depth += 1
      case UInt8(ascii: ">"), UInt8(ascii: ")"):
        if depth == 0 {
          end = index
          break scan
        }
        depth -= 1
      case UInt8(ascii: ",") where depth == 0:
        end = index
        break scan
      default:
        break
      }
    }
    return finish(String(reflected[bytes.index(after: open)..<end]))
  }

  private static func finish(_ argument: String) -> String? {
    let name = short(argument.trimmingSpaces())
    return name.isEmpty ? nil : name
  }

  /// The name without its generic argument lists, so `A.B<C>.D<E>` is `A.B.D`. Angle brackets
  /// inside a parenthesised context stay with it.
  ///
  /// It reads Unicode scalars rather than characters, which keeps it cheap on a reflected
  /// view type, whose arguments nest every view below it.
  private static func genericFree(_ name: String) -> String {
    var result = String.UnicodeScalarView()
    var parentheses = 0
    var angles = 0
    for scalar in name.unicodeScalars {
      switch scalar {
      case "(":
        parentheses += 1
      case ")":
        parentheses -= 1
      case "<" where parentheses == 0:
        angles += 1
        continue
      case ">" where parentheses == 0 && angles > 0:
        angles -= 1
        continue
      default:
        break
      }
      if angles == 0 {
        result.append(scalar)
      }
    }
    return String(result)
  }

  /// The last `.`-separated component, where a parenthesised context such as
  /// `(unknown context at $…)` is one component whatever it contains.
  private static func lastComponent(of name: String) -> String {
    var components: [String] = []
    var current = ""
    var parentheses = 0
    for character in name {
      if character == "(" {
        parentheses += 1
      } else if character == ")" {
        parentheses -= 1
      }
      if character == ".", parentheses == 0 {
        components.append(current)
        current = ""
      } else {
        current.append(character)
      }
    }
    components.append(current)
    return components.last { !$0.isEmpty } ?? name
  }
}

extension String {
  /// The string without leading or trailing spaces.
  fileprivate func trimmingSpaces() -> String {
    var scalars = Substring(self)
    while scalars.first == " " {
      scalars.removeFirst()
    }
    while scalars.last == " " {
      scalars.removeLast()
    }
    return String(scalars)
  }
}
