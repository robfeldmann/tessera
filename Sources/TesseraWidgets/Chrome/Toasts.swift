import Synchronization
import TesseraCore
import TesseraLayout

/// The toasts of a window: short messages low on the screen that leave by themselves, each
/// with a button if you give it one.
///
/// The app owns the object, puts it on the screen once with ``TesseraCore/View/toasts(_:)``,
/// and shows a toast from wherever something happens, such as a button's action:
///
/// ```swift
/// final class Library: Application {
///   private let toasts = Toasts()
///   private var books: [Book] = []
///
///   var body: some View {
///     BookList(books) { [self] book in delete(book) }
///       .toasts(toasts)
///   }
///
///   private func delete(_ book: Book) {
///     let before = books
///     books.removeAll { $0 == book }
///     toasts.show("Deleted \(book.title)") { [self] in
///       Button("Undo") { [self] in books = before }.keyboardShortcut("u")
///     }
///   }
/// }
/// ```
///
/// At most three toasts are on the screen, stacked with the newest nearest the bottom edge,
/// and the others wait for a place in the order they were shown. A toast leaves when its time
/// is up, when the user presses it or its button, or when the app closes it. A button's
/// ``Button/keyboardShortcut(_:_:)`` works from anywhere on the page, unless the page itself
/// takes that key, and not while a dialog is open over the page.
///
/// The object belongs to the code that draws the screen, like the rest of the app's state.
/// Other tasks and threads show toasts through its ``sender``.
///
/// It holds a toast's closures until the toast ends, and lets go of them right after. When
/// the object goes away its toasts go with it, and nobody is told.
public final class Toasts {
  /// How many toasts the screen has room for at a time.
  private static let maxShown = 3

  /// The toasts on the screen, oldest first.
  ///
  /// A toast shown on this object is here at once, also while no view shows it: its time
  /// starts when it is first drawn. One that the ``sender`` asked for is here once a view
  /// with the toasts has read it, which it does as the screen is next brought up to date.
  public var current: [Item] {
    shown.map(\.item)
  }

  /// The toasts that wait for a place on the screen, the next one first.
  ///
  /// A toast takes a place as soon as another one leaves. Toasts that never leave by
  /// themselves keep theirs, so three of those leave the others waiting until one is closed.
  public var waiting: [Item] {
    queue.map(\.item)
  }

  /// Shows and closes these toasts from any task or thread.
  public var sender: Sender {
    Sender(mail: mail)
  }

  private(set) var shown: [Showing] = []
  private var queue: [Showing] = []
  private var lastSerial = 0
  /// What the senders asked that is being done.
  private var unread: ArraySlice<ToastMail.Letter> = []
  /// The graph whose clock the times of the toasts are of, by its wake signal; `nil` while
  /// no view draws them.
  private weak var clock: WakeSignal?
  /// The latest instant of that clock the toasts were drawn at.
  private var drawnAt = Duration.zero
  let mail = ToastMail()

  /// No toasts.
  public init() {}

  /// Shows a toast that stays as long as its kind of message needs: 2.2 seconds for a
  /// success, 5.2 seconds for any other tone, and 10 seconds with a button.
  ///
  /// - Parameters:
  ///   - text: The message.
  ///   - detail: More about it, such as an exit code, on one line in a quieter colour.
  ///   - tone: What kind of message it is, which gives its mark and its colour.
  ///   - id: A name of your own. A toast with the same one that has not left is replaced
  ///     where it stands, and the new one has its whole time. Without it the toast gets an
  ///     identity no other has.
  ///   - action: Makes the toast's button, once, as the toast is shown. Pressing it runs
  ///     the button's action and closes the toast.
  ///   - onDismiss: Told once, with the reason, when the toast has ended. For
  ///     ``Reason/action`` it runs after the button's action.
  /// - Returns: What closes the toast in ``close(_:)``.
  @discardableResult
  public func show(
    _ text: String, detail: String? = nil, tone: Tone = .success, id: ID? = nil,
    action: (() -> Button)? = nil, onDismiss: ((Reason) -> Void)? = nil
  ) -> ID {
    readMail()
    let id = id ?? mail.makeID()
    add(
      ToastRequest(text: text, detail: detail, tone: tone, id: id, life: .standard),
      button: action?(), onDismiss: onDismiss)
    return id
  }

  /// Shows a toast that stays for `duration`.
  ///
  /// - Parameters:
  ///   - text: The message.
  ///   - detail: More about it, such as an exit code, on one line in a quieter colour.
  ///   - tone: What kind of message it is, which gives its mark and its colour.
  ///   - id: A name of your own. A toast with the same one that has not left is replaced
  ///     where it stands, and the new one has its whole time. Without it the toast gets an
  ///     identity no other has.
  ///   - duration: How long the toast stays from when it is first drawn; `nil` until the
  ///     user presses it or the app closes it. One that never leaves by itself holds its
  ///     place, and toasts shown later wait once every place is held.
  ///   - action: Makes the toast's button, once, as the toast is shown. Pressing it runs
  ///     the button's action and closes the toast.
  ///   - onDismiss: Told once, with the reason, when the toast has ended. For
  ///     ``Reason/action`` it runs after the button's action.
  /// - Returns: What closes the toast in ``close(_:)``.
  @discardableResult
  public func show(
    _ text: String, detail: String? = nil, tone: Tone = .success, id: ID? = nil,
    duration: Duration?, action: (() -> Button)? = nil,
    onDismiss: ((Reason) -> Void)? = nil
  ) -> ID {
    readMail()
    let id = id ?? mail.makeID()
    add(
      ToastRequest(
        text: text, detail: detail, tone: tone, id: id, life: Toast.Life(duration)),
      button: action?(), onDismiss: onDismiss)
    return id
  }

  /// Closes the toast `id`, on the screen or waiting. One that has ended is no toast any
  /// more, so this does nothing then.
  public func close(_ id: ID) {
    readMail()
    end(reason: .closed) { $0.item.id == id }
  }

  /// Closes every toast, those that wait included.
  public func closeAll() {
    readMail()
    let ended = shown + queue
    shown = []
    queue = []
    mail.wake()
    for showing in ended {
      showing.onDismiss?(.closed)
    }
  }

  /// Ends the toast `serial` for `reason`, unless it has ended or another took its place.
  func end(serial: Int, reason: Reason) {
    end(reason: reason) { $0.serial == serial }
  }

  /// Does what the ``sender`` was asked since the last time, in order. Each call on the
  /// object itself does this first, so that all calls apply in the order they were made.
  func readMail() {
    unread += mail.take()
    // A closure run for one letter may call the object, which then does the rest.
    while let letter = unread.popFirst() {
      switch letter {
      case .show(let request, let action, let onDismiss):
        add(request, button: action?(), onDismiss: onDismiss)
      case .close(let id):
        end(reason: .closed) { $0.item.id == id }
      }
    }
    // A slice keeps what was taken off it until then.
    unread = []
  }

  /// Notes that the toasts are drawn at `now` by the graph of `clock`. Each graph counts its
  /// time by itself, so when another one comes to draw them, the time each toast has been in
  /// sight is taken over to it. That time is as of the last frame the toasts' view was
  /// brought up to date in: a graph let go without an update loses what passed since, and its
  /// toasts stay that much longer in the next.
  func keepTime(at now: Duration, on clock: WakeSignal?) {
    if clock !== self.clock {
      for showing in shown {
        showing.time.seenAt = showing.time.seenAt.map { now - (drawnAt - $0) }
      }
      self.clock = clock
    }
    drawnAt = now
  }

  /// Notes that the view that drew the toasts stops at `now`. Their time stands still until
  /// a view draws them again.
  func pauseTime(at now: Duration, on clock: WakeSignal?) {
    keepTime(at: now, on: clock)
    self.clock = nil
  }

  private func add(
    _ request: ToastRequest, button: Button?, onDismiss: ((Reason) -> Void)?
  ) {
    lastSerial += 1
    var showing = Showing(
      serial: lastSerial, place: lastSerial, request: request, button: button,
      onDismiss: onDismiss)
    var replaced: Showing?
    if let index = shown.firstIndex(where: { $0.item.id == request.id }) {
      replaced = shown[index]
      showing.place = shown[index].place
      shown[index] = showing
    } else if let index = queue.firstIndex(where: { $0.item.id == request.id }) {
      replaced = queue[index]
      queue[index] = showing
    } else {
      queue.append(showing)
      fillPlaces()
    }
    mail.wake()
    replaced?.onDismiss?(.replaced)
  }

  /// Ends the toast that `matches`, which is gone, with its place taken, before any closure
  /// of it runs, so that one may show and close toasts.
  private func end(reason: Reason, where matches: (Showing) -> Bool) {
    let ended: Showing
    if let index = shown.firstIndex(where: matches) {
      ended = shown.remove(at: index)
      fillPlaces()
    } else if let index = queue.firstIndex(where: matches) {
      ended = queue.remove(at: index)
    } else {
      return
    }
    mail.wake()
    if reason == .action {
      ended.button?.action?()
    }
    ended.onDismiss?(reason)
  }

  private func fillPlaces() {
    let count = min(Self.maxShown - shown.count, queue.count)
    shown += queue.prefix(count)
    queue.removeFirst(count)
  }

  deinit {
    mail.close()
  }
}

extension Toasts {
  /// What names a toast: a name of the app's own, or one no other toast of the app has.
  ///
  /// ```swift
  /// toasts.show("Uploading…", tone: .info, id: "upload", duration: nil)
  /// toasts.show("Uploaded", id: "upload")
  /// ```
  public struct ID: Hashable, Sendable, ExpressibleByStringLiteral {
    private enum Storage: Hashable {
      case made(Int)
      case name(String)
    }

    private let storage: Storage

    /// The toast the app calls `name`.
    public init(_ name: String) {
      storage = .name(name)
    }

    /// The toast the app calls `value`.
    public init(stringLiteral value: String) {
      self.init(value)
    }

    init(number: Int) {
      storage = .made(number)
    }
  }

  /// A toast that has not ended.
  public struct Item: Identifiable, Equatable, Sendable {
    /// What closes the toast.
    public let id: ID
    /// The message.
    public let text: String
    /// More about it.
    public let detail: String?
    /// What kind of message it is.
    public let tone: Tone
    /// How long the toast stays from when it is first drawn; `nil` until the user presses it
    /// or the app closes it, and it holds its place on the screen until then.
    ///
    /// Where the terminal draws the toast itself it may leave sooner: Tern keeps no toast
    /// longer than 2.2 seconds for a success, 5.2 seconds for any other tone, or 6 seconds
    /// with a button.
    public let duration: Duration?
    /// The label of the toast's button; `nil` when it has none, or one that is only an icon.
    public let actionLabel: String?
  }

  /// Why a toast ended.
  public enum Reason: Hashable, Sendable {
    /// The user pressed the toast's button, or its key.
    case action
    /// The toast's time was up.
    case expired
    /// The user pressed the toast beside its button, or the app closed it.
    case closed
    /// The app showed another toast with the same identity.
    case replaced
  }

  /// Shows and closes the toasts of a ``Toasts`` from any task or thread.
  ///
  /// What it is asked happens in order, the next time the screen is brought up to date, for
  /// which it asks at once: no key press is needed. The closures run where the app's others
  /// do. A sender does nothing once its ``Toasts`` is gone, and does not keep it.
  ///
  /// ```swift
  /// let sender = toasts.sender
  /// Task.detached {
  ///   let count = await index.rebuild()
  ///   sender.show("Indexed \(count) files")
  /// }
  /// ```
  public struct Sender: Sendable {
    let mail: ToastMail

    /// Shows a toast as ``Toasts/show(_:detail:tone:id:action:onDismiss:)`` does.
    @discardableResult
    public func show(
      _ text: String, detail: String? = nil, tone: Tone = .success, id: ID? = nil,
      action: (@Sendable () -> Button)? = nil,
      onDismiss: (@Sendable (Reason) -> Void)? = nil
    ) -> ID {
      send(
        ToastRequest(
          text: text, detail: detail, tone: tone, id: id ?? mail.makeID(), life: .standard
        ),
        action: action, onDismiss: onDismiss)
    }

    /// Shows a toast that stays for `duration`, as
    /// ``Toasts/show(_:detail:tone:id:duration:action:onDismiss:)`` does.
    @discardableResult
    public func show(
      _ text: String, detail: String? = nil, tone: Tone = .success, id: ID? = nil,
      duration: Duration?, action: (@Sendable () -> Button)? = nil,
      onDismiss: (@Sendable (Reason) -> Void)? = nil
    ) -> ID {
      send(
        ToastRequest(
          text: text, detail: detail, tone: tone, id: id ?? mail.makeID(),
          life: Toast.Life(duration)),
        action: action, onDismiss: onDismiss)
    }

    /// Closes the toast `id`, on the screen or waiting, if it has not ended.
    public func close(_ id: ID) {
      mail.send(.close(id))
    }

    private func send(
      _ request: ToastRequest, action: (@Sendable () -> Button)?,
      onDismiss: (@Sendable (Reason) -> Void)?
    ) -> ID {
      mail.send(.show(request, action: action, onDismiss: onDismiss))
      return request.id
    }
  }

  /// A toast with what the app gave it to run.
  struct Showing {
    /// The one number of this toast, which another with the same identity does not have.
    let serial: Int
    /// The place in the stack, which a toast takes over from the one it replaces.
    var place: Int
    let item: Item
    let life: Toast.Life
    let button: Button?
    let onDismiss: ((Reason) -> Void)?
    let time = ToastTime()

    init(
      serial: Int, place: Int, request: ToastRequest, button: Button?,
      onDismiss: ((Reason) -> Void)?
    ) {
      self.serial = serial
      self.place = place
      item = Item(
        id: request.id, text: request.text, detail: request.detail, tone: request.tone,
        duration: request.life.duration(tone: request.tone, hasButton: button != nil),
        actionLabel: button?.title)
      life = request.life
      self.button = button
      self.onDismiss = onDismiss
    }
  }
}

extension Toast.Life {
  /// A life of `duration`, or without an end when that is `nil`.
  init(_ duration: Duration?) {
    self = duration.map { .lasting($0) } ?? .endless
  }
}

/// What a toast is shown with, apart from its closures.
struct ToastRequest: Sendable {
  var text: String
  var detail: String?
  var tone: Tone
  var id: Toasts.ID
  var life: Toast.Life
}

/// What the senders of a ``Toasts`` asked and it has yet to do, and which view draws them.
///
/// Its state is behind a lock and not in an actor because every caller is synchronous: a
/// sender has the identity of its toast at once and in the order it asked, on any thread, a
/// frame reads the letters while it is made, and a claim is freed in a `deinit`.
final class ToastMail: Sendable {
  enum Letter: Sendable {
    case show(
      ToastRequest, action: (@Sendable () -> Button)?,
      onDismiss: (@Sendable (Toasts.Reason) -> Void)?)
    case close(Toasts.ID)
  }

  private struct State {
    var letters: [Letter] = []
    var lastNumber = 0
    var isClosed = false
    /// The claim of the view that draws the toasts.
    var holder: ObjectIdentifier?
    /// How the graph that draws the toasts is told to look.
    var wakeSignal: WakeSignal?
    /// How each graph with a view that asked while another drew the toasts is told that they
    /// are free.
    var successors: [WakeSignal] = []
  }

  private let state = Mutex(State())

  var isEmpty: Bool {
    state.withLock { $0.letters.isEmpty }
  }

  /// An identity no other toast has.
  func makeID() -> Toasts.ID {
    state.withLock { state in
      state.lastNumber += 1
      return Toasts.ID(number: state.lastNumber)
    }
  }

  func send(_ letter: Letter) {
    let wakeSignal = state.withLock { state in
      guard !state.isClosed else {
        return nil as WakeSignal?
      }
      state.letters.append(letter)
      return state.wakeSignal
    }
    wakeSignal?.wake()
  }

  /// The letters that came, oldest first, which are then gone.
  func take() -> [Letter] {
    state.withLock { state in
      defer { state.letters = [] }
      return state.letters
    }
  }

  /// Whether the view that holds `claim` is the one to draw the toasts: the first that asks,
  /// for as long as it keeps its claim. Another one is woken through `wakeSignal` when the
  /// toasts are free.
  func isDrawn(by claim: ToastClaim, wakeSignal: WakeSignal?) -> Bool {
    let claim = ObjectIdentifier(claim)
    return state.withLock { state in
      if let holder = state.holder, holder != claim {
        if let wakeSignal, !state.successors.contains(wakeSignal) {
          state.successors.append(wakeSignal)
        }
        return false
      }
      state.holder = claim
      state.wakeSignal = wakeSignal
      return true
    }
  }

  /// Frees the toasts for another view, if `claim` is the one that draws them. The graph of
  /// `settling` is not woken: it goes on to ask its own views.
  fileprivate func free(_ claim: ObjectIdentifier, settling: WakeSignal? = nil) {
    let successors = state.withLock { state in
      guard state.holder == claim else {
        return [] as [WakeSignal]
      }
      state.holder = nil
      defer { state.successors = [] }
      return state.successors
    }
    for successor in successors where successor !== settling {
      successor.wake()
    }
  }

  func wake() {
    state.withLock { $0.wakeSignal }?.wake()
  }

  /// Throws away what has not been read and all that comes.
  func close() {
    let unread = state.withLock { state in
      defer { state = State(lastNumber: state.lastNumber, isClosed: true) }
      return state.letters
    }
    // What the closures held goes here, outside the lock.
    _ = unread
  }
}

/// The right to draw the toasts of a ``Toasts``, which a view has until it frees it or lets go
/// of this.
final class ToastClaim: Equatable, Sendable {
  private let mail: ToastMail

  init(on toasts: Toasts) {
    mail = toasts.mail
  }

  static func == (lhs: ToastClaim, rhs: ToastClaim) -> Bool {
    lhs === rhs
  }

  func isOn(_ toasts: Toasts) -> Bool {
    mail === toasts.mail
  }

  /// Gives the right up, while the graph of `settling` settles which of its views has it.
  func free(settling: WakeSignal?) {
    mail.free(ObjectIdentifier(self), settling: settling)
  }

  deinit {
    mail.free(ObjectIdentifier(self))
  }
}

/// A view with the toasts of a ``Toasts`` over it. It is a described view for its state and
/// is no node of the described tree: what it holds stands in its place there.
///
/// A new view takes the toasts at once when they are free, so that the first frame has them.
/// One the layout hides has them no more.
struct ToastsView<Content: View>: _DescriptionWalkable, SightClaimingView {
  struct ViewState: Equatable, Sendable {
    fileprivate var claim: ToastClaim?
    fileprivate var isDrawing = false
    /// Whether the last layout hid the view.
    fileprivate var isHidden = false
    fileprivate var hasMail = false
  }

  /// One toast to draw.
  private struct Row {
    let id: Int
    let showing: Toasts.Showing
    let offersKeys: Bool
  }

  private static var readMail: DescribedEvent { DescribedEvent(name: "readMail") }

  let content: Content
  let toasts: Toasts
  var viewState = ViewState()

  var _descriptionWalkTreatment: _DescriptionWalkTreatment {
    .passThrough
  }

  var viewDescription: ViewDescription {
    ViewDescription(role: "toasts")
  }

  var owedEvent: DescribedEvent? {
    viewState.hasMail ? Self.readMail : nil
  }

  var owesWithoutInput: Bool { true }

  var body: some View {
    EnvironmentReader { environment in
      let rows = rows(on: environment.surfaceKind)
      // A toast takes no cells, so the stack is the size of the content. The content comes
      // first, where its place among the children of a described surface stays the same
      // whatever is shown.
      let page = VStack(alignment: .leading, spacing: 0) {
        content
        ForEach(rows, id: \.id) { row in
          Toast(
            row.showing.item.text, sub: row.showing.item.detail, life: row.showing.life,
            button: row.showing.button, serial: row.showing.serial,
            time: row.showing.time
          ) { [toasts] reason in
            toasts.end(serial: row.showing.serial, reason: reason)
          }
          .tone(row.showing.item.tone)
        }
      }
      // Around the page, whose own keys then come first, and one for each place, so that the
      // page's views keep theirs whatever is shown.
      let wording = environment.wording
      keyed(
        keyed(keyed(page, 0, of: rows, wording), 1, of: rows, wording), 2, of: rows,
        wording)
    }
  }

  init(content: Content, toasts: Toasts) {
    self.content = content
    self.toasts = toasts
  }

  /// `page` with the chord of the toast at `index` of `rows` on it.
  private func keyed<Page: View>(
    _ page: Page, _ index: Int, of rows: [Row], _ wording: Wording
  ) -> KeyBindingView<Page> {
    let row = index < rows.count ? rows[index] : nil
    return (row?.showing.button ?? Button("")).declaringKeys(
      on: page, isOffered: row?.offersKeys ?? false, wording: wording
    ) { [toasts] in
      if let row {
        toasts.end(serial: row.showing.serial, reason: .action)
      }
    }
  }

  /// The toasts to draw on `surface`, oldest first. Of several whose button acts on one key
  /// only the newest offers it.
  private func rows(on surface: SurfaceKind) -> [Row] {
    guard viewState.isDrawing else {
      return []
    }
    var taken: [KeyPattern] = []
    return toasts.shown.reversed().map { showing in
      let key = showing.button?.actingKey
      let offersKeys = key.map { !taken.contains($0) } ?? false
      if let key {
        taken.append(key)
      }
      return Row(
        // A terminal that draws the toasts counts the time of each by itself, so there one
        // that takes the place of another is a node of its own.
        id: surface == .described ? showing.serial : showing.place,
        showing: showing, offersKeys: offersKeys)
    }
    .reversed()
  }

  func reconcile(
    _ state: inout ViewState, isFocused: Bool, in environment: EnvironmentValues
  ) {
    let isNew = state.claim == nil
    let claim =
      state.claim.flatMap { $0.isOn(toasts) ? $0 : nil } ?? ToastClaim(on: toasts)
    state.claim = claim
    state.isDrawing =
      !state.isHidden
      && toasts.mail.isDrawn(by: claim, wakeSignal: environment.wakeSignal)
    if state.isDrawing {
      toasts.keepTime(at: environment.now, on: environment.wakeSignal)
    }
    state.hasMail = state.isDrawing && !toasts.mail.isEmpty
    if isNew, state.hasMail {
      // A view that was just made is not asked what it owes: the next update asks it.
      environment.wakeSignal?.wake()
    }
  }

  func claim(
    _ state: inout ViewState, isInSight: Bool, at now: Duration,
    in environment: EnvironmentValues
  ) -> Bool {
    let wasDrawing = state.isDrawing
    state.isHidden = !isInSight
    if !isInSight, wasDrawing {
      toasts.pauseTime(at: now, on: environment.wakeSignal)
      state.claim?.free(settling: environment.wakeSignal)
      state.isDrawing = false
    } else if isInSight, !wasDrawing, let claim = state.claim {
      state.isDrawing = toasts.mail.isDrawn(
        by: claim, wakeSignal: environment.wakeSignal)
    }
    return state.isDrawing != wasDrawing
  }

  func receive(_ event: DescribedEvent, state: inout ViewState) -> EventDisposition {
    guard event == Self.readMail else {
      return .ignored
    }
    state.hasMail = false
    toasts.readMail()
    return .handled
  }
}

extension View {
  /// This view with `toasts` over the screen it is on.
  ///
  /// Put it around the whole of the app's screen, or around each screen of a
  /// ``NavigationStack``, never around a part of one. The toasts take no room from the
  /// view and no focus. They stay above a `Status` or a `Confirm` at the bottom, and while
  /// the focused view is where they would be, they are at the top.
  ///
  /// Toasts shown before the view is on the screen appear with it, with their whole time.
  /// When several views have the same `toasts`, one that is in sight draws them. Another one
  /// takes over when that one is covered, left out or gone, and each toast stays for the rest
  /// of its time. While none of them is in sight, the time of the toasts stands still.
  public func toasts(_ toasts: Toasts) -> some View {
    ToastsView(content: self, toasts: toasts)
  }
}
