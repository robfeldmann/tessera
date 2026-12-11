import TesseraCore

extension Tone {
  /// The role a kind draws this tone in: `muted` recedes as `secondary`, `neutral` is
  /// ordinary content, and every other tone has a role of its own name.
  package var role: StyleRole {
    switch self {
    case .accent: .accent
    case .error: .error
    case .info: .info
    case .muted: .secondary
    case .neutral: .primary
    case .pending: .pending
    case .success: .success
    case .user: .user
    case .warning: .warning
    }
  }
}
