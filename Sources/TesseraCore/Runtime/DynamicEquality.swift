/// Whether two type-erased values are of one equatable type and equal.
///
/// A value whose type is not equatable equals nothing, not even itself, so a caller that
/// asks whether something changed treats it as changed.
package func _isEqual(_ lhs: Any, _ rhs: Any) -> Bool {
  guard let lhs = lhs as? any Equatable else {
    return false
  }
  return _isEqual(lhs, to: rhs)
}

private func _isEqual<Value: Equatable>(_ value: Value, to other: Any) -> Bool {
  guard let other = other as? Value else {
    return false
  }
  return value == other
}
