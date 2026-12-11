/// A copy-on-write collection of values inherited by view descendants.
public struct EnvironmentValues {
  private final class Storage {
    var values: [ObjectIdentifier: ValueBox]

    init(values: [ObjectIdentifier: ValueBox] = [:]) {
      self.values = values
    }

    init(copying storage: Storage) {
      values = storage.values
    }
  }

  /// One stored value; a value carried down unchanged keeps its box, so its identity says
  /// it is the same value whatever its type.
  private final class ValueBox {
    let value: Any

    init<Value>(_ value: Value) {
      self.value = value
    }
  }

  private var storage: Storage

  /// Creates an environment populated only by each key's default value.
  public init() {
    storage = Storage()
  }

  /// Whether `other` holds the same keys with equal values.
  ///
  /// A value carried down unchanged keeps its box and so equals itself whatever its type.
  /// A value set again must be equatable and equal to its counterpart, so one that is not
  /// equatable, such as a closure, is a change each time it is set.
  package func _hasEqualValues(as other: Self) -> Bool {
    if storage === other.storage {
      return true
    }
    guard storage.values.count == other.storage.values.count else {
      return false
    }
    return storage.values.allSatisfy { key, box in
      guard let otherBox = other.storage.values[key] else {
        return false
      }
      return box === otherBox || _isEqual(box.value, otherBox.value)
    }
  }

  private mutating func ensureUniqueStorage() {
    guard !isKnownUniquelyReferenced(&storage) else {
      return
    }

    storage = Storage(copying: storage)
  }

  /// Reads or overrides the value associated with `key`.
  public subscript<Key: EnvironmentKey>(key: Key.Type) -> Key.Value {
    get {
      let identifier = ObjectIdentifier(key)
      guard let value = storage.values[identifier] else {
        return Key.defaultValue
      }

      // The identifier is derived from `Key`, so this cast pairs only with a value set
      // through this same subscript. Boxing preserves an explicitly stored optional nil.
      guard let typedValue = value.value as? Key.Value else {
        preconditionFailure("An environment key was paired with a value of another type.")
      }
      return typedValue
    }
    set {
      ensureUniqueStorage()
      storage.values[ObjectIdentifier(key)] = ValueBox(newValue)
    }
  }
}
