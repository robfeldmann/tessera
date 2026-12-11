/// How many layout subviews a node gives, counting no further than two, and whether it
/// gives them through a view list.
struct _SubviewSpread {
  let count: Int
  let isListed: Bool
}

/// A wrapper in the chain a layout looks through to one of its subviews, and whether a
/// view list lies directly below it, so that the wrapper holds the list's elements.
struct _SubviewChainLink {
  let node: RuntimeNode
  var isListedBelow = false

  /// The views `links`, outermost first, act as for the subview `subview` at the end of
  /// their chain.
  ///
  /// Each ``_SubviewFittedModifier`` is fitted to the element of the list it holds that
  /// leads to `subview`: the view the outermost link below that list acts as, or `subview`
  /// when no link lies below it. Any other link acts as its own view.
  static func fittedViews(of links: [Self], over subview: any View) -> [any View] {
    var views: [any View] = []
    views.reserveCapacity(links.count)
    var element = subview
    for link in links.reversed() {
      if link.isListedBelow, let below = views.last {
        element = below
      }
      views.append(
        (link.node.view as? any _SubviewFittedModifier)?._fitted(to: element)
          ?? link.node.view
      )
    }
    views.reverse()
    return views
  }
}

extension RuntimeNode {
  /// Whether this node is a wrapper: one with one child that neither draws nor arranges,
  /// because it is not a layout or it is a layout that modifies the one view it holds, as a
  /// frame or padding does.
  var isSubviewWrapper: Bool {
    guard leafStorage == nil, children.count == 1, !(view is any _ViewList) else {
      return false
    }
    guard let layout = view as? any _LayoutView else {
      return true
    }
    return layout._modifiesEachSubview
  }

  /// Whether a layout around this wrapper looks through it when its content gives
  /// `spread`: when the content gives several subviews, each of which that layout then lays
  /// out on its own through the wrapper, or none and the wrapper is not a layout, so it
  /// gives none. A ``_SubviewFittedModifier`` whose content gives one subview through a
  /// view list is looked through as well, so it acts on a list of one as on a list of
  /// several. A frame or padding around nothing stays one subview, with the size it gives
  /// nothing.
  func appliesToEachSubview(given spread: _SubviewSpread) -> Bool {
    switch spread.count {
    case 0:
      !(view is any _LayoutView)
    case 1:
      spread.isListed && view is any _SubviewFittedModifier
    default:
      true
    }
  }

  /// How many layout subviews this node gives, from how many each node it holds gives.
  func subviewSpread(of child: (RuntimeNode) -> _SubviewSpread) -> _SubviewSpread {
    if view is any _ViewList {
      var count = 0
      for node in children where count < 2 {
        count += child(node).count
      }
      return _SubviewSpread(count: min(count, 2), isListed: true)
    }
    guard isSubviewWrapper else {
      return _SubviewSpread(count: 1, isListed: false)
    }
    let inner = child(children[0])
    if appliesToEachSubview(given: inner) {
      return inner
    }
    // A wrapper a layout does not look through, such as a frame around nothing, is one
    // subview of its own.
    return _SubviewSpread(count: 1, isListed: false)
  }
}
