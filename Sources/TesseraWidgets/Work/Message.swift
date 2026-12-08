import TesseraCore

/// One message of a conversation (`message`): an author, a time, reactions and hover
/// actions. Its children are the body; the `avatar` slot holds the avatar.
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
  /// The icon buttons shown on hover.
  public var actions: [IconAct] = []
  /// When the actions show.
  public var reveal: MessageReveal?
  /// A quiet mono line under the message.
  public var status: String?
  /// Whether the message is still on its way.
  public var isPending = false

  private let content: Content
  private let avatar: Avatar

  package var descriptionLabel: String? { author }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot("avatar", avatar)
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

  /// This message by the same author as the one before: no header or avatar, close to it.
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
