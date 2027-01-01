// The views pictured on the Avatar and Avatars pages: the keepers at the small menagerie, the
// robots that help them, and who is looking after the otters.

import Tessera
import TesseraHarness

// snippet.names
struct Keepers: View {
  var body: some View {
    HStack(spacing: .sm) {
      Avatar("Ada Lovelace")
      Avatar("Grace Hopper")
      Avatar("otter")
      Avatar()
    }
  }
}
// snippet.end

// snippet.squares
struct Helpers: View {
  var body: some View {
    HStack(spacing: .sm) {
      Avatar("feeder").square()
      Avatar("mop bot").square()
      Avatar("main", icon: .branch).square()
    }
  }
}
// snippet.end

// snippet.sizes
struct EverySize: View {
  var body: some View {
    HStack(alignment: .center, spacing: .sm) {
      Avatar("Ada Lovelace").controlSize(.xs)
      Avatar("Ada Lovelace").controlSize(.sm)
      Avatar("Ada Lovelace")
      Avatar("Ada Lovelace").controlSize(.lg)
    }
  }
}
// snippet.end

// snippet.status
struct OnShift: View {
  var body: some View {
    HStack(spacing: .sm) {
      Avatar("Ada Lovelace").status(.success)
      Avatar("Grace Hopper").status(.warning)
      Avatar("Ben Ode").status(.error)
      Avatar("Noor Aziz").status(.pending)
      Avatar("Ivy Moe").status(.muted)
    }
  }
}
// snippet.end

// snippet.stack
struct OtterRota: View {
  var body: some View {
    VStack(alignment: .leading, spacing: .md) {
      Avatars(
        [Avatar("Ada Lovelace"), Avatar("Grace Hopper"), Avatar("Ben Ode")],
        label: "on the otters")
      Avatars(
        [
          Avatar("Ada Lovelace"), Avatar("Grace Hopper"), Avatar("Ben Ode"),
          Avatar("Noor Aziz"), Avatar("Ivy Moe"), Avatar("Sam Roe"),
        ],
        max: 3, label: "keepers")
    }
  }
}
// snippet.end

// The five on shift in two rows, since one row is wider than a card.
struct ShiftCard: View {
  var body: some View {
    VStack(alignment: .center, spacing: .md) {
      HStack(spacing: .sm) {
        Avatar("Ada Lovelace").status(.success)
        Avatar("Grace Hopper").status(.warning)
        Avatar("Ben Ode").status(.error)
      }
      HStack(spacing: .sm) {
        Avatar("Noor Aziz").status(.pending)
        Avatar("Ivy Moe").status(.muted)
      }
    }
  }
}

final class Page<Content: View>: Application {
  let body: Content
  init(_ body: Content) { self.body = body }
  func apply(_ event: InputEvent) {}
}

var pages = ApplicationRegistry()

@MainActor
func picture<Content: View>(
  _ name: String, _ columns: Int, _ rows: Int, _ view: @escaping @MainActor () -> Content
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, viewports: [.custom(size)]) { Page(view()) }
}

// The picture of a view in the gallery, centered in 40 by 11 cells, the shape of a card.
// Only a view that fills the room it gets needs a size.
@MainActor
func card<Content: View>(
  _ name: String, _ columns: Int? = nil, _ rows: Int? = nil,
  _ view: @escaping @MainActor () -> Content
) {
  picture(name, 40, 11) {
    view().frame(width: columns, height: rows)
      .frame(width: 40, height: 11, alignment: .center)
  }
}

picture("avatar-names", 30, 1) { Keepers() }
picture("avatar-squares", 30, 1) { Helpers() }
picture("avatar-sizes", 30, 3) { EverySize() }
picture("avatar-status", 44, 1) { OnShift() }
picture("avatars-stack", 36, 3) { OtterRota() }
card("avatar-card") { ShiftCard() }
card("avatars-card") { OtterRota() }

await HarnessCLI.main(registry: pages)
