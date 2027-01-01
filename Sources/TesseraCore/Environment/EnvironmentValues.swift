/// A copy-on-write collection of values inherited by view descendants.
public struct EnvironmentValues {
  private final class Storage {
    var values: [ObjectIdentifier: ValueBox]
    /// The keys among `values` that a layer does not take over.
    var layerLocal: Set<ObjectIdentifier> = []

    init(values: [ObjectIdentifier: ValueBox] = [:]) {
      self.values = values
    }

    init(copying storage: Storage) {
      values = storage.values
      layerLocal = storage.layerLocal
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

  /// Whether this is `other`, unchanged since the two were copies of one; `false` says
  /// nothing about their values.
  package func isIdentical(to other: Self) -> Bool {
    storage === other.storage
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

  /// Gives every ``_LayerLocalKey`` its default again, as the content of a layer reads it.
  package mutating func _resetLayerLocalKeys() {
    guard !storage.layerLocal.isEmpty else {
      return
    }
    ensureUniqueStorage()
    for key in storage.layerLocal {
      storage.values[key] = nil
    }
    storage.layerLocal = []
  }

  private func value<Key: EnvironmentKey>(of key: Key.Type) -> Key.Value {
    let identifier = ObjectIdentifier(key)
    guard let value = storage.values[identifier] else {
      return Key.defaultValue
    }

    // The identifier is derived from `Key`, so this cast pairs only with a value set
    // through this same type. Boxing preserves an explicitly stored optional nil.
    guard let typedValue = value.value as? Key.Value else {
      preconditionFailure("An environment key was paired with a value of another type.")
    }
    return typedValue
  }

  private mutating func setValue<Key: EnvironmentKey>(
    _ value: Key.Value, of key: Key.Type
  ) {
    ensureUniqueStorage()
    storage.values[ObjectIdentifier(key)] = ValueBox(value)
  }

  /// Reads or overrides the value associated with `key`.
  public subscript<Key: EnvironmentKey>(key: Key.Type) -> Key.Value {
    get { value(of: key) }
    set { setValue(newValue, of: key) }
  }

  /// Reads or overrides the value associated with `key`, which layers do not take over.
  package subscript<Key: _LayerLocalKey>(key: Key.Type) -> Key.Value {
    get { value(of: key) }
    set {
      setValue(newValue, of: key)
      storage.layerLocal.insert(ObjectIdentifier(key))
    }
  }
}
