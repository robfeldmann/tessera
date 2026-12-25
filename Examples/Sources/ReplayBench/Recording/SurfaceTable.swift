import TernWire

/// A frame for a surface the table does not hold.
public struct UnknownSurface: Error, Hashable, Sendable {}

/// The surfaces a program has open, and those it closed and left behind, as its messages
/// change them.
public struct SurfaceTable: Sendable {
  /// Every surface opened and not discarded, in the order they opened.
  public private(set) var surfaces: [Surface] = []

  /// A table with no surfaces.
  public init() {}

  /// Opens the surface `open` names.
  ///
  /// An `o` that adopts reopens a surface closed and kept, which goes on from the document
  /// it left; one the table does not hold starts empty, as any other.
  public mutating func open(_ open: Open) {
    var document = Document(root: open.id)
    if open.adopt == true,
      let kept = surfaces.first(where: { $0.id == open.id && !$0.isOpen })
    {
      document = kept.document
    }
    surfaces.removeAll { $0.id == open.id }
    surfaces.append(
      Surface(
        id: open.id, title: open.title, role: open.role, mode: open.mode, isOpen: true,
        document: document))
  }

  /// Closes the surface `id`, which stays without its dock and layers when `keeping`, and
  /// goes otherwise. The answer is whether the table held it.
  public mutating func close(_ id: String, keeping: Bool) -> Bool {
    guard let at = surfaces.firstIndex(where: { $0.id == id }) else {
      return false
    }
    if keeping {
      surfaces[at].isOpen = false
      surfaces[at].document.dropLiveRegions()
    } else {
      surfaces.remove(at: at)
    }
    return true
  }

  /// Applies the operations of `frame` to its surface, giving the index of each one that
  /// changed nothing and why.
  public mutating func apply(
    _ frame: Frame
  ) throws(UnknownSurface) -> [(index: Int, fault: OperationFault)] {
    guard let at = surfaces.firstIndex(where: { $0.id == frame.surface }) else {
      throw UnknownSurface()
    }
    var faults: [(index: Int, fault: OperationFault)] = []
    for (index, operation) in frame.operations.enumerated() {
      do {
        try surfaces[at].document.apply(operation)
      } catch {
        faults.append((index, error))
      }
    }
    return faults
  }
}
