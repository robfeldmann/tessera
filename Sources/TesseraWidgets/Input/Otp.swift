import TesseraCore

/// A one-time code entered cell by cell (`otp`).
///
/// The program owns every key: it sets the text and the active cell.
@_spi(Kinds) public struct Otp: KindView {
  package static var role: String { "otp" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("length", \.length),
      KindProp("group", \.group),
      KindProp("cursor", \.cursor),
      KindProp("variant", \.variant),
      KindProp("mask", \.mask),
      KindProp("state", \.state),
      KindProp("hint", \.hint),
      KindProp("disabled", \.disabledState),
    ]
  }

  /// The characters typed so far, one per cell.
  public var text: String?
  /// The number of cells, from 1 to 12.
  public var length: Int?
  /// The cells to a group, a dash between groups; none, or at least the length, draws one
  /// group.
  public var group: Int?
  /// The active cell.
  public var cursor: OtpCursor?
  /// The code's look.
  public var variant: OtpVariant?
  /// What a cell holding a character draws.
  public var mask: OtpMask?
  /// The verdict the cells are ringed as.
  public var state: OtpState?
  /// A quiet line under the cells.
  public var hint: String?
  /// Whether the code is dimmed and inert, and why.
  public var disabledState: InputDisabled?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A code of `length` cells holding `text`.
  public init(_ text: String? = nil, length: Int? = nil) {
    self.text = text
    self.length = length
  }

  /// This code with `size` cells to a group, a dash between groups.
  public func group(_ size: Int) -> Self {
    setting(\.group, size)
  }

  /// This code with the active cell at `cell`, counted from 0.
  public func cursor(_ cell: Int) -> Self {
    setting(\.cursor, .cell(cell))
  }

  /// This code with no active cell.
  public func withoutCursor() -> Self {
    setting(\.cursor, .absent)
  }

  /// This code's look.
  public func variant(_ variant: OtpVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This code hiding what was typed as `mask` says.
  public func mask(_ mask: OtpMask) -> Self {
    setting(\.mask, mask)
  }

  /// This code ringed as `state`, or with none when `state` is `nil`.
  public func state(_ state: OtpState?) -> Self {
    setting(\.state, state)
  }

  /// This code with `hint` as a quiet line under its cells.
  public func hint(_ hint: String) -> Self {
    setting(\.hint, hint)
  }

  /// This code dimmed and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabledState, disabled ? .inert : nil)
  }

  /// This code dimmed and inert, with `reason` as its reason.
  public func disabled(reason: String) -> Self {
    setting(\.disabledState, .reason(reason))
  }
}
