import Testing

@testable import TesseraLayout

@Suite
struct `Key and value columns` {
  private func columns(
    keys: [Int] = [7, 9, 4], values: [Int] = [4, 9, 9], available: Int?
  ) -> KeyValueColumns {
    KeyValueColumns.resolve(
      keys: keys, values: values, gap: 2, minimumValue: 8, available: available)
  }

  @Test
  func `the key column is as wide as the widest key and values start one gap after it`() {
    let expected = KeyValueColumns(key: 9, value: 9, stacked: false, width: 20)
    #expect(columns(available: nil) == expected)
    #expect(columns(available: 80) == expected)
    #expect(columns(available: 20) == expected)
  }

  @Test
  func `a value takes the room the key column leaves down to 8 cells`() {
    #expect(
      columns(available: 19)
        == KeyValueColumns(key: 9, value: 8, stacked: false, width: 19))
  }

  @Test
  func `rows stack under 8 cells of value room and take the whole width`() {
    #expect(
      columns(available: 18)
        == KeyValueColumns(key: 9, value: 18, stacked: true, width: 9))
    #expect(
      columns(available: 8) == KeyValueColumns(key: 9, value: 8, stacked: true, width: 8))
  }

  @Test
  func `values that need less than 8 cells do not stack while they fit`() {
    #expect(
      columns(keys: [3], values: [5], available: 10)
        == KeyValueColumns(key: 3, value: 5, stacked: false, width: 10))
    #expect(columns(keys: [3], values: [5], available: 9).stacked)
  }

  @Test
  func `an empty list takes no room`() {
    #expect(
      columns(keys: [], values: [], available: 10)
        == KeyValueColumns(key: 0, value: 0, stacked: false, width: 0))
  }
}
