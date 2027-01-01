import Foundation
import LiveLog
import SecondDraft
import TesseraHarness
import _KindCatalogue

/// Tessera's own demos, registered into one ``ApplicationRegistry``.
public enum Demos {
  /// The demos written by hand, in the order the registry holds them. The demo browser,
  /// `demos`, lists these; it is not one of them.
  @MainActor static let handMade: [any Demo.Type] = [
    AquariumDemo.self,
    BakeryDemo.self,
    CapsuleDemo.self,
    CheeseDemo.self,
    ClawDemo.self,
    Counter.self,
    CrewDemo.self,
    DashboardDemo.self,
    DinosaursDemo.self,
    DollhouseDemo.self,
    ElementsDemo.self,
    LayoutDemo.self,
    LiveLogApp.self,
    LooksDemo.self,
    QueueDemo.self,
    ScrollDemo.self,
    SecondDraftApp.self,
    SettingsDemo.self,
    SnowmanDemo.self,
    SplitDemo.self,
    StatusPageDemo.self,
    TaleDemo.self,
    TextDemo.self,
    TreehouseDemo.self,
    ViewThatFitsDemo.self, WeatherDemo.self,
    WorldsDemo.self,
    ZStackDemo.self,
  ]

  /// A registry holding every demo and every fixture of every demo.
  ///
  /// Add a demo by adding one line to ``handMade``. The `tessera` executable, the headless snapshot
  /// tests, and the scenario corpus all select demos from this registry, so a demo that is not
  /// registered here cannot be launched or checked.
  @MainActor
  public static func registry() -> ApplicationRegistry {
    var registry = ApplicationRegistry()
    for demo in handMade {
      register(demo, into: &registry)
    }
    register(DemoShelf.self, into: &registry)
    Catalogue.register(into: &registry)
    ReplayApp.registerFromEnvironment(
      ProcessInfo.processInfo.environment, into: &registry)
    return registry
  }

  @MainActor
  private static func register<D: Demo>(
    _ demo: D.Type, into registry: inout ApplicationRegistry
  ) {
    registry.register(D.name, minimum: D.minimum, viewports: D.viewports) { D() }
    for fixture in D.fixtures {
      registry.register(
        fixture.name, minimum: D.minimum, viewports: D.viewports, make: fixture.make)
    }
  }
}
