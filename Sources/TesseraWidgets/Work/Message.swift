import TesseraCore

/// A single entry in a chat (`message`), which says who wrote it and when and can carry
/// reactions, and buttons that appear under the pointer. The children make up what was said,
/// and the author's picture goes in the `avatar` slot.
@_spi(Kinds) public struct Message<Content: View, Avatar: View>: KindView {
  package static var role: String { "message" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("side", \.side),
      KindProp("author", \.author),
      KindProp("time", \.time),
      KindProp("continued", \.isContinued),
      KindProp("reactions", \.reactions),
      KindProp("actions", \.actions),
      KindProp("reveal", \.reveal),
      KindProp("status", \.status),
      KindProp("pending", \.isPending),
    ]
  }

  /// The message's look.
  public var variant: MessageVariant?
  /// Which side the message is on.
  public var side: MessageSide?
  /// The name in the header.
  public var author: String?
  /// The time in the header.
  public var time: String?
  /// Whether the message continues the one before by the same author.
  public var isContinued = false
  /// The reaction chips.
  public var reactions: [MessageReaction] = []
  /// Symbol buttons that hovering the message brings up, unless ``reveal`` keeps them up.
  public var actions: [IconAct] = []
  /// When the actions show.
  public var reveal: MessageReveal?
  /// A short line in quiet mono text below the body.
  public var status: String?
  /// Whether delivery is not finished yet.
  public var isPending = false

  private var onAction: ((Act) -> Void)?
  private var onChange: ((String, Bool) -> Void)?

  private let content: Content
  private let avatar: Avatar

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      LabeledSlot("avatar", avatar)
      Slot(content)
    }
  }

  /// A message in `variant` on `side` by `author` at `time`, whose body is `content` and
  /// whose avatar is `avatar`.
  public init(
    variant: MessageVariant? = nil,
    side: MessageSide? = nil,
    author: String? = nil,
    time: String? = nil,
    @ViewBuilder content: () -> Content,
    @ViewBuilder avatar: () -> Avatar
  ) {
    self.variant = variant
    self.side = side
    self.author = author
    self.time = time
    self.content = content()
    self.avatar = avatar()
  }

  /// This message as a follow-up from whoever wrote the previous one, drawn tight under it
  /// without name or picture.
  public func continued(_ continued: Bool = true) -> Self {
    setting(\.isContinued, continued)
  }

  /// This message with reaction chips.
  public func reactions(_ reactions: [MessageReaction]) -> Self {
    setting(\.reactions, reactions)
  }

  /// This message with icon buttons shown per `reveal`.
  public func actions(_ actions: [IconAct], reveal: MessageReveal? = nil) -> Self {
    var copy = self
    copy.actions = actions
    copy.reveal = reveal
    return copy
  }

  /// This message with a quiet mono line `status` under it.
  public func status(_ status: String) -> Self {
    setting(\.status, status)
  }

  /// This message still on its way: its status shimmers.
  public func pending(_ pending: Bool = true) -> Self {
    setting(\.isPending, pending)
  }

  /// This message calling `action` with the act of the action button a reader uses. The
  /// `copy` act is never reported: it puts the text of the body on the clipboard and sends
  /// nothing.
  public func onAction(_ action: @escaping (_ act: Act) -> Void) -> Self {
    setting(\.onAction, action)
  }

  /// This message calling `action` with a reaction chip's text when a reader flips it, and
  /// whether their reaction is now on.
  public func onChange(_ action: @escaping (_ value: String, _ isOn: Bool) -> Void)
    -> Self
  {
    setting(\.onChange, action)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    // An act named `change` is a button's, not a toggled reaction.
    if event.name == "change", event.action == nil {
      guard let onChange, case .record(let fields)? = event.value,
        case .string(let value)? = fields["value"], case .bool(let isOn)? = fields["on"],
        reactions.contains(where: { $0.text == value })
      else {
        return .ignored
      }
      onChange(value, isOn)
      return .handled
    }
    guard let onAction, let act = event.act(among: actions.map(\.act)), act != .copy
    else {
      return .ignored
    }
    onAction(act)
    return .handled
  }
}

extension Message where Avatar == EmptyView {
  /// A message in `variant` on `side` by `author` at `time`, whose body is `content` and
  /// that has no avatar.
  public init(
    variant: MessageVariant? = nil,
    side: MessageSide? = nil,
    author: String? = nil,
    time: String? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      variant: variant,
      side: side,
      author: author,
      time: time,
      content: content
    ) {}
  }
}

extension Message where Content == EmptyView, Avatar == EmptyView {
  /// A message in `variant` on `side` by `author` at `time`, with no body and no avatar.
  public init(
    variant: MessageVariant? = nil,
    side: MessageSide? = nil,
    author: String? = nil,
    time: String? = nil
  ) {
    self.init(variant: variant, side: side, author: author, time: time) {}
  }
}
