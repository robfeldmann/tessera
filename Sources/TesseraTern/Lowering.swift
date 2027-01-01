import TernWire
import TesseraCore
import TesseraTerminalBuffer

import enum TesseraLayout.Axis
@_spi(Kinds) import enum TesseraLayout.Spacing

/// The wire form of a described view: the kind it is sent as, its props, and the wire name
/// of each named slot.
package struct LoweredView: Equatable {
  package var kind: Kind
  package var props: [String: JSONValue]
  package var slots: [String: String]
}

/// What a node is sent as where a prop its kind cannot do without holds no value, since the
/// wire's kind would draw one for it: a `text` of `text`, and after a space the string of
/// the prop `suffix` where the node has one.
package struct AbsentValue: Equatable, Sendable {
  package var prop: String
  package var text: String
  package var suffix: String

  package init(of prop: String, text: String, suffix: String) {
    self.prop = prop
    self.text = text
    self.suffix = suffix
  }
}

/// How one kind's description becomes a wire node: the kind's wire name, and for each of
/// its props and named slots, under their Swift names, the wire form or why it has none.
package struct KindLowering: Equatable, Sendable {
  /// The kind's wire name.
  package var kind: String

  /// Each prop's wire form, by its Swift name.
  package var props: [String: PropLowering]

  /// Each named slot's wire name, by its Swift name.
  package var slots: [String: String]

  /// The props that are not sent, each with why the wire has no form for it.
  package var dropped: [String: String]

  /// What the node is sent as instead where it has no value to show.
  package var absent: AbsentValue?

  package init(
    kind: String,
    props: [String: PropLowering] = [:],
    slots: [String: String] = [:],
    dropped: [String: String] = [:],
    absent: AbsentValue? = nil
  ) {
    self.kind = kind
    self.props = props
    self.slots = slots
    self.dropped = dropped
    self.absent = absent
  }
}

/// The wire form of one prop.
package enum PropLowering: Equatable, Sendable {
  /// A chart's data: the record's one field names the chart's `kind` and holds its
  /// `series`, or a heatmap's `cells`.
  case chartData
  /// Sent as the wire prop `name`. A name value is spelled as `names` maps it, `true`,
  /// `false`, and `null` becoming JSON's; a record's fields are written as `fields` says
  /// (see ``Shape``). A name such as `min.w` is the field `w` of the wire prop `min`.
  case prop(String, names: [String: String] = [:], fields: [String: String] = [:])
  /// A space in cells sent as the wire prop `name` on TSP's named scale: the smallest
  /// named space that is at least as many cells along the axis it lies on, as
  /// `Spacing.cells(along:)` reads it back, and `lg` past the largest. A named space is
  /// sent as it is.
  case spacing(String)
  /// A record whose fields are each a wire prop of their own, by the field's Swift name.
  case spread([String: String])
  /// Spans sent as the wire prop `text` when they are one plain string, and as `spans`
  /// otherwise.
  case textOrSpans
}

/// The lowering of described views to wire nodes, by role.
///
/// A role the table does not hold is sent as a kind of its own name with its props as
/// they are described, so an app's own described view reaches the terminal unchanged; a
/// prop a kind's table does not hold is sent under its own name the same way.
package struct Lowering: Sendable {
  /// The kind a cells node is sent as: ANSI lines (`lines`) at a width (`cols`).
  package static let cellsKind: Kind = "rows"

  /// Each role's lowering.
  package var kinds: [String: KindLowering]

  /// The props every node takes, by their Swift names.
  package var nodeProps: [String: PropLowering]

  /// Where the rules of the tables that shape a prop are noted as they are used, when
  /// something asks; nothing is noted when it is nil.
  package var usage: ShapeUsage?

  package init(
    kinds: [String: KindLowering] = KindLowering.all,
    nodeProps: [String: PropLowering] = KindLowering.nodeProps,
    usage: ShapeUsage? = nil
  ) {
    self.kinds = kinds
    self.nodeProps = nodeProps
    self.usage = usage
  }

  /// The axis a node of wire kind `kind` lays its children out along: a row's is
  /// horizontal and a column's vertical.
  package static func axis(of kind: Kind) -> Axis? {
    switch kind {
    case "row": .horizontal
    case .col: .vertical
    default: nil
    }
  }

  /// The wire form of `description`, the description of `node`, with the node's common
  /// props. `axis` is the axis of the stack that holds the node, which a space the node
  /// describes lies along unless the node is itself a row or a column.
  package func lower(
    _ description: ViewDescription, of node: DescribedNode, along axis: Axis
  ) -> LoweredView {
    let lowering = kinds[description.role]
    let kind = Kind(rawValue: lowering?.kind ?? description.role)
    let ownAxis = Self.axis(of: kind) ?? axis
    var props = nodeProps(of: node, along: axis)
    if let absent = lowering?.absent, description.props[absent.prop] == nil {
      var text = absent.text
      if case .string(let suffix)? = description.props[absent.suffix], !suffix.isEmpty {
        text += " \(suffix)"
      }
      props["text"] = .string(text)
      return LoweredView(kind: "text", props: props, slots: [:])
    }
    for (name, value) in description.props where lowering?.dropped[name] == nil {
      Self.lower(
        value, as: lowering?.props[name] ?? .prop(name), along: ownAxis, into: &props,
        owner: usage.map { _ in "\(description.role) \(name)" }, usage: usage)
    }
    return LoweredView(kind: kind, props: props, slots: lowering?.slots ?? [:])
  }

  /// The wire props of the common props and the fixed frame `node` carries, in a stack
  /// along `axis`.
  package func nodeProps(of node: DescribedNode, along axis: Axis) -> [String: JSONValue]
  {
    var props: [String: JSONValue] = [:]
    for (name, value) in node.nodeProps {
      Self.lower(
        value, as: nodeProps[name] ?? .prop(name), along: axis, into: &props,
        owner: usage.map { _ in "node \(name)" }, usage: usage)
    }
    if let layout = node.layout {
      Self.lower(layout, into: &props)
    }
    return props
  }
}

extension Lowering {
  /// `value` as JSON, its names spelled as `names` maps them and its records written as
  /// `fields` says: see ``Shape``.
  package static func json(
    _ value: DescriptionValue,
    names: [String: String] = [:],
    fields: [String: String] = [:],
    owner: String? = nil,
    usage: ShapeUsage? = nil
  ) -> JSONValue {
    Shape(names: names, fields: fields, owner: owner, usage: usage).json(value)
  }

  /// The wire form of a fixed frame: its width and height as both the node's minimum and
  /// its maximum. The frame's constraint and priority are not sent: a constraint is along
  /// the axis of the stack holding the node, which TSP's `grow` and `basis` do not state
  /// the same way.
  private static func lower(
    _ layout: DescribedLayout, into props: inout [String: JSONValue]
  ) {
    var extent: [String: JSONValue] = [:]
    if let width = layout.width {
      extent["w"] = .string("\(width)ch")
    }
    if let height = layout.height {
      extent["h"] = .string("\(height)lines")
    }
    guard !extent.isEmpty else {
      return
    }
    props["min", default: .object([:])].merge(extent)
    props["max", default: .object([:])].merge(extent)
  }

  private static func lower(
    _ value: DescriptionValue,
    as lowering: PropLowering,
    along axis: Axis,
    into props: inout [String: JSONValue],
    owner: String?,
    usage: ShapeUsage?
  ) {
    switch lowering {
    case .chartData:
      guard case .record(let record) = value, let (name, data) = record.first else {
        return
      }
      // `lines` and `areas` are a line and an area chart of several series.
      let kind = name.hasSuffix("s") && name != "bars" ? String(name.dropLast()) : name
      props["kind"] = .string(kind)
      let tokens = KindLowering.fieldNames(KindLowering.tokenNames, of: "token")
      props[kind == "heatmap" ? "cells" : "series"] = json(
        data, names: .merged(tokens, ["none": "null"]))
    case .prop(let name, let names, let fields):
      let json = json(value, names: names, fields: fields, owner: owner, usage: usage)
      let path = name.split(separator: ".", maxSplits: 1).map(String.init)
      if path.count == 2 {
        props[path[0], default: .object([:])].merge([path[1]: json])
      } else {
        props[name] = json
      }
    case .spacing(let name):
      guard case .cells(let count) = value else {
        props[name] = json(value)
        return
      }
      props[name] = .string(String(describing: Spacing.covering(count, along: axis)))
    case .spread(let fields):
      guard case .record(let record) = value else {
        return
      }
      for (field, fieldValue) in record {
        props[fields[field] ?? field] = json(fieldValue)
      }
    case .textOrSpans:
      if case .spans(let spans) = value, spans.count > 1 || !isPlain(spans.first) {
        props["spans"] = json(value)
      } else {
        props["text"] = .string(text(of: value))
      }
    }
  }

  private static func text(of value: DescriptionValue) -> String {
    switch value {
    case .spans(let spans): spans.map(\.content).joined()
    case .string(let text): text
    default: ""
    }
  }

  package static func isPlain(_ span: TextSpan?) -> Bool {
    span.map { tokens(of: $0).isEmpty } ?? true
  }

  /// A styled span as TSP's run: its text (`t`) and its style tokens (`s`). The tokens are
  /// read back from what the span draws: the bold, italic, dim and struck-through
  /// attributes, the role it draws in (`muted` and `dim` both as `dim`, a tone as its own
  /// name), its fill (`mark`, `code`), and its form (`key`, `path`, `icon`). Colours and
  /// underlines have no token.
  package static func json(_ span: TextSpan) -> JSONValue {
    let tokens = tokens(of: span)
    guard !tokens.isEmpty else {
      return .string(span.content)
    }
    return .object([
      "s": .string(tokens.joined(separator: " ")), "t": .string(span.content),
    ])
  }

  /// The style tokens `span` lowers to, in the order the wire lists them, each once.
  private static func tokens(of span: TextSpan) -> [String] {
    let attributes = span.style.attributes
    var tokens: Set<String> = []
    for (attribute, token) in [
      (TextAttributes.bold, "strong"), (.italic, "em"), (.dim, "dim"),
      (.strikethrough, "del"),
    ] where attributes.contains(attribute) {
      tokens.insert(token)
    }
    if let role = span.look?.role {
      switch role {
      case .secondary, .disabled: tokens.insert("dim")
      case .accent: tokens.insert(span.style.underlineStyle == .none ? "accent" : "link")
      case .success: tokens.insert("success")
      case .warning: tokens.insert(span.look?.fill == .surface ? "code" : "warning")
      case .info: tokens.insert("info")
      case .pending: tokens.insert("pending")
      case .syntaxConstant: tokens.insert("num")
      case .error: tokens.insert(attributes.contains(.strikethrough) ? "del" : "error")
      default: break
      }
    }
    if case .faint(.accent)? = span.look?.fill {
      tokens.insert("mark")
    }
    switch span.form {
    case .keycap: tokens.insert("key")
    case .path: tokens.insert("path")
    case .icon: tokens.insert("icon")
    case .mark, nil: break
    }
    return [
      "strong", "em", "dim", "del", "accent", "link", "success", "warning", "error",
      "info", "pending", "num", "code", "mark", "key", "path", "icon",
    ]
    .filter(tokens.contains)
  }
}

extension JSONValue {
  /// Adds `fields` to this object, or makes it an object of them when it is not one.
  fileprivate mutating func merge(_ fields: [String: JSONValue]) {
    guard case .object(var object) = self else {
      self = .object(fields)
      return
    }
    object.merge(fields) { _, new in new }
    self = .object(object)
  }
}

extension Spacing {
  /// The smallest named space at least `count` cells along `axis`, the inverse of
  /// ``cells(along:)``: of two spaces that are as many cells along `axis`, the narrower one
  /// along a row, and `lg` when no space is that wide.
  fileprivate static func covering(_ count: Int, along axis: Axis) -> Self {
    let widths = { (space: Self) in
      (space.cells(along: axis), space.cells(along: .horizontal))
    }
    return allCases.filter { $0.cells(along: axis) >= count }
      .min { widths($0) < widths($1) } ?? .lg
  }
}
