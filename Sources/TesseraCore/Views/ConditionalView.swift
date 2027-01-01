/// The two possible values of an `if` / `else` expression.
public struct ConditionalView<TrueContent: View, FalseContent: View>: View,
  _StructuralView,
  _ViewList
{
  public typealias Body = Never

  package enum Storage {
    case trueContent(TrueContent)
    case falseContent(FalseContent)
  }

  package let storage: Storage

  package init(storage: Storage) {
    self.storage = storage
  }

  /// One view when each branch is one.
  package static func _heldCount(passing passed: Set<ObjectIdentifier>) -> _HeldCount {
    var passed = passed
    guard passed.insert(ObjectIdentifier(Self.self)).inserted,
      TesseraCore._heldCount(of: TrueContent.self, passing: passed) != .unknown,
      TesseraCore._heldCount(of: FalseContent.self, passing: passed) != .unknown
    else {
      return .unknown
    }
    return .oneOfSeveral
  }

  package static func _holdsKeyedViews(
    passing passed: inout Set<ObjectIdentifier>
  ) -> Bool {
    TesseraCore._holdsKeyedViews(TrueContent.self, passing: &passed)
      || TesseraCore._holdsKeyedViews(FalseContent.self, passing: &passed)
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    switch storage {
    case .trueContent(let content):
      visit(
        _ViewChild(
          slot: .branch(true),
          view: content,
          environment: environment,
          environmentOverrides: environmentOverrides
        )
      )
    case .falseContent(let content):
      visit(
        _ViewChild(
          slot: .branch(false),
          view: content,
          environment: environment,
          environmentOverrides: environmentOverrides
        )
      )
    }
  }
}
