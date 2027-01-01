package func _saturatingAdd(_ lhs: Int, _ rhs: Int) -> Int {
  let (result, overflow) = lhs.addingReportingOverflow(rhs)
  return overflow ? Int.max : Swift.max(result, 0)
}

package func _saturatingOffset(_ origin: Int, _ delta: Int) -> Int {
  let (result, overflow) = origin.addingReportingOverflow(delta)
  return overflow ? Int.max : result
}

package func _saturatingMultiply(_ lhs: Int, _ rhs: Int) -> Int {
  guard lhs > 0, rhs > 0 else {
    return 0
  }
  let (result, overflow) = lhs.multipliedReportingOverflow(by: rhs)
  return overflow ? Int.max : result
}

package func _saturatingMultiplyDivide(
  _ lhs: Int,
  _ rhs: Int,
  _ denominator: Int
) -> Int {
  precondition(lhs >= 0 && rhs >= 0 && denominator > 0)
  guard lhs > 0, rhs > 0 else {
    return 0
  }
  let product = UInt(lhs).multipliedFullWidth(by: UInt(rhs))
  let divisor = UInt(denominator)
  guard product.high < divisor else {
    return Int.max
  }
  let quotient = divisor.dividingFullWidth(product).quotient
  return quotient > UInt(Int.max) ? Int.max : Int(quotient)
}

package func _saturatingSum<S: Sequence>(_ values: S) -> Int where S.Element == Int {
  values.reduce(0, _saturatingAdd)
}
