/// One environment override above a node: the key path a modifier set, or the name of an
/// override that has no key path of its own.
///
/// Nodes compare overrides by identity on every update; ``ViewGraph`` turns them into names
/// only when it reports diagnostics, because printing a key path symbolicates its
/// accessors, which costs far more than the update that carries it.
package enum EnvironmentOverride: Hashable {
  case keyPath(AnyKeyPath)
  case named(String)
}
