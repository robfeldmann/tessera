/// A controlled mutable value supplied and owned by the application.
@dynamicMemberLookup
@propertyWrapper
public struct Binding<Value> {
  private let getValue: () -> Value
  private let setValue: (Value) -> Void
  /// Whether nothing written through the binding is kept, as for one made by
  /// ``constant(_:)``: a control shows its value and offers no way to change it.
  package private(set) var isConstant = false

  /// The application-owned value read and written through this binding.
  public var wrappedValue: Value {
    get {
      getValue()
    }
    nonmutating set {
      setValue(newValue)
    }
  }

  /// Returns this binding for property-wrapper projection.
  public var projectedValue: Self {
    self
  }

  /// Creates a binding from application-owned getter and setter closures.
  public init(
    get: @escaping () -> Value,
    set: @escaping (Value) -> Void
  ) {
    getValue = get
    setValue = set
  }

  /// Creates a read-only binding whose setter intentionally has no effect.
  public static func constant(_ value: Value) -> Self {
    var binding = Self(get: { value }, set: { _ in })
    binding.isConstant = true
    return binding
  }

  /// A binding to one member of the value, as `$settings.wraps` is.
  ///
  /// It reads the member from this binding each time it is read. Each write reads the
  /// whole value, changes the member, and writes the whole value back once. It is constant
  /// when this binding is, unless the member is written through a reference, as a property
  /// of a class is: that write changes the object, so it is kept.
  public subscript<Member>(
    dynamicMember path: WritableKeyPath<Value, Member>
  ) -> Binding<Member> {
    var member = Binding<Member>(
      get: { wrappedValue[keyPath: path] },
      set: { wrappedValue[keyPath: path] = $0 }
    )
    member.isConstant = isConstant && !(path is ReferenceWritableKeyPath<Value, Member>)
    return member
  }
}
