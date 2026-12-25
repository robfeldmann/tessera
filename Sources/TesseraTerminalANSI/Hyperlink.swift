/// Semantic OSC 8 hyperlink metadata.
public struct Hyperlink: Equatable, Hashable, Sendable {
  public enum ValidationError: Error, Equatable, Sendable {
    case emptyURI
    case unsafeURI
    case emptyID
    case unsafeID
  }

  public let uri: String
  public let id: String?

  public init(uri: String, id: String? = nil) throws {
    guard uri.isEmpty == false else {
      throw ValidationError.emptyURI
    }
    guard uri.isOSCHyperlinkSafeURI else {
      throw ValidationError.unsafeURI
    }
    if let id {
      guard id.isEmpty == false else {
        throw ValidationError.emptyID
      }
      guard id.isOSCHyperlinkSafeID else {
        throw ValidationError.unsafeID
      }
    }
    self.uri = uri
    self.id = id
  }
}

extension String {
  // ESC is a C0 control, so no address or identifier can hold a string terminator.
  fileprivate var isOSCHyperlinkSafeURI: Bool {
    unicodeScalars.allSatisfy { !$0.isHyperlinkControl }
  }

  fileprivate var isOSCHyperlinkSafeID: Bool {
    unicodeScalars.allSatisfy { !$0.isHyperlinkControl && $0 != ";" }
  }
}

extension Unicode.Scalar {
  /// A C0 control, delete, or a C1 control, which some terminals act on inside an OSC.
  fileprivate var isHyperlinkControl: Bool {
    value < 0x20 || (0x7F...0x9F).contains(value)
  }
}
