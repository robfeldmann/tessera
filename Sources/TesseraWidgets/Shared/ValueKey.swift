/// A value of the program's, as a view that shows it remembers it in its state.
///
/// The value is only hashed and compared, and only by the graph's passes, which run one at a
/// time.
struct ValueKey: Hashable, @unchecked Sendable {
  let value: AnyHashable
}
