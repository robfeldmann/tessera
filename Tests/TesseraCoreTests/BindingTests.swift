import TesseraTerminalCore
import Testing

@testable import TesseraCore

private struct Settings {
  var tabWidth = 4
  var wraps = false
}

private struct Model {
  var settings = Settings()
  var title = "untitled"
}

private final class Lamp {
  var isOn = false
}

private struct Wiring {
  var lamp = Lamp()
}

private final class Store {
  var model = Model()
  var writes = 0

  var binding: Binding<Model> {
    Binding(
      get: { self.model },
      set: {
        self.model = $0
        self.writes += 1
      }
    )
  }
}

private final class Reads {
  var values: [Bool] = []
}

private struct MemberRow: View {
  @Binding var wraps: Bool
  let reads: Reads

  var body: some View {
    reads.values.append(wraps)
    return TextRows("member")
  }
}

@Test
func `a member two levels down reads and writes the bound value`() {
  let store = Store()
  @Binding(get: { store.model }, set: { store.model = $0 }) var model: Model
  let wraps = $model.settings.wraps

  store.model.settings.wraps = true
  #expect(wraps.wrappedValue)

  wraps.wrappedValue = false
  #expect(!store.model.settings.wraps)
}

@Test
func `a write through a member writes the whole value once and keeps other fields`() {
  let store = Store()
  store.model.title = "notes"
  store.model.settings.tabWidth = 2

  store.binding.settings.wraps.wrappedValue = true

  #expect(store.writes == 1)
  #expect(store.model.settings.wraps)
  #expect(store.model.settings.tabWidth == 2)
  #expect(store.model.title == "notes")
}

@Test
func `members made before either writes keep both writes`() {
  let store = Store()
  let wraps = store.binding.settings.wraps
  let tabWidth = store.binding.settings.tabWidth

  wraps.wrappedValue = true
  tabWidth.wrappedValue = 2

  #expect(store.model.settings.wraps)
  #expect(store.model.settings.tabWidth == 2)
}

@Test
func `a member of a constant binding is constant`() {
  #expect(Binding.constant(Model()).settings.wraps.isConstant)
  #expect(!Store().binding.settings.wraps.isConstant)
}

@Test
func `a member written through a class is not constant under a constant binding`() {
  let lamp = Binding.constant(Wiring()).lamp
  let isOn = lamp.isOn

  #expect(lamp.isConstant)
  #expect(!isOn.isConstant)
  #expect(!Binding.constant(Wiring())[dynamicMember: \.lamp.isOn].isConstant)
  isOn.wrappedValue = true
  #expect(isOn.wrappedValue)
}

@Test
func `a view given a member binding reads the new value after its field changes`() {
  let store = Store()
  let reads = Reads()
  let graph = ViewGraph(
    root: { MemberRow(wraps: store.binding.settings.wraps, reads: reads) },
    size: TerminalSize(columns: 20, rows: 1)
  )

  store.model.settings.wraps = true
  graph.update()

  #expect(reads.values.last == true)
}
