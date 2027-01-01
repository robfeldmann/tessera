import TesseraHarness

extension Catalogue {
  /// Registers every app of the catalogue: each state as `kinds/<kind>/<state>`, then each
  /// app that holds values its kind edits, as `kinds/<kind>/driven`.
  @MainActor
  public static func register(into registry: inout ApplicationRegistry) {
    for state in states {
      KindStateApp.register(state, into: &registry)
    }
    registry.register("kinds/ansi/driven", viewports: [.mobileScreen]) {
      TextPage.DrivenAnsi()
    }
    registry.register("kinds/calendar/driven", viewports: [.mobile]) {
      InputPage.DrivenCalendar()
    }
    registry.register("kinds/calendar/pair", viewports: [.mobile]) {
      InputPage.DrivenCalendars()
    }
    registry.register("kinds/date/driven", viewports: [.mobile]) {
      InputPage.DrivenDates()
    }
    registry.register("kinds/attachment/driven", viewports: [.mobileScreen]) {
      DataPage.DrivenAttachments()
    }
    registry.register("kinds/carousel/driven", viewports: [.mobile]) {
      DataPage.DrivenCarousel()
    }
    registry.register("kinds/checklist/driven", viewports: [.mobileScreen]) {
      WorkPage.DrivenChecklist()
    }
    registry.register("kinds/questions/driven", viewports: [.mobileScreen]) {
      WorkPage.DrivenQuestions()
    }
    registry.register("kinds/image/driven", viewports: [.mobileScreen]) {
      DataPage.DrivenImage()
    }
    registry.register("kinds/json/driven", viewports: [.mobileScreen]) {
      DataPage.DrivenJSON()
    }
    registry.register("kinds/json/pair", viewports: [.mobile]) {
      DataPage.PairedJSON()
    }
    registry.register("kinds/code/driven", viewports: [.mobileScreen]) {
      TextPage.DrivenCode()
    }
    registry.register("kinds/diff/driven", viewports: [.mobileScreen]) {
      TextPage.DrivenDiff()
    }
    registry.register("kinds/md/driven", viewports: [.mobileScreen]) {
      TextPage.DrivenMarkdown()
    }
    registry.register("kinds/doc/driven", viewports: [.mobileScreen]) {
      TextPage.DrivenDocument()
    }
    registry.register("kinds/split/driven", viewports: [.mobile]) {
      LayoutPage.DrivenSplit()
    }
    registry.register("kinds/message/driven", viewports: [.mobileScreen]) {
      WorkPage.DrivenMessages()
    }
    registry.register("kinds/stacktrace/driven", viewports: [.mobileScreen]) {
      WorkPage.DrivenStacktrace()
    }
    registry.register("kinds/select/driven", viewports: [.mobileScreen]) {
      InputPage.DrivenPickerMenu()
    }
    registry.register("kinds/select/scrolling", viewports: [.mobileScreen]) {
      InputPage.DrivenScrollingPickerMenu()
    }
    registry.register("kinds/select/radio-driven", viewports: [.mobileScreen]) {
      InputPage.DrivenRadioGroup()
    }
    registry.register("kinds/select/segments-driven", viewports: [.mobileScreen]) {
      InputPage.DrivenSegments()
    }
    registry.register("kinds/picker/driven", viewports: [.mobileScreen]) {
      ListsPage.DrivenSearchPanel()
    }
    registry.register("kinds/list/driven", viewports: [.mobile]) {
      ListsPage.DrivenFileList()
    }
    registry.register("kinds/tabs/driven", viewports: [.mobile]) {
      ListsPage.DrivenTabs()
    }
    registry.register("kinds/overlay/driven", viewports: [.mobile]) {
      ChromePage.DrivenOverlay()
    }
    registry.register("kinds/pager/driven", viewports: [.mobile]) {
      ListsPage.DrivenPagination()
    }
    registry.register("kinds/menu/driven", viewports: [.mobile]) {
      ListsPage.DrivenMenu()
    }
    registry.register("kinds/menubar/driven", viewports: [.mobile]) {
      ListsPage.DrivenMenuBar()
    }
    registry.register("kinds/nav/driven", viewports: [.mobile]) {
      ListsPage.DrivenNav()
    }
    registry.register("kinds/tree/driven", viewports: [.mobile]) {
      DataPage.DrivenTree()
    }
    registry.register("kinds/toast/driven", viewports: [.mobile]) {
      ChromePage.DrivenToast()
    }
    registry.register("kinds/switch/driven", viewports: [.mobile]) {
      InputPage.DrivenToggle()
    }
    registry.register("kinds/switch/driven-group", viewports: [.mobile]) {
      InputPage.DrivenCheckboxes()
    }
    registry.register("kinds/switch/driven-own-style", viewports: [.mobile]) {
      InputPage.DrivenLamps()
    }
    registry.register("kinds/slider/driven", viewports: [.mobile]) {
      InputPage.DrivenSlider()
    }
    registry.register("kinds/editor/driven", viewports: [.mobile]) {
      InputPage.DrivenEditor()
    }
    registry.register("kinds/input/driven", viewports: [.mobile]) {
      InputPage.DrivenInput()
    }
    registry.register("kinds/otp/driven", viewports: [.mobile]) {
      InputPage.DrivenOneTimeCodeField()
    }
    registry.register("kinds/field/driven", viewports: [.mobile]) {
      InputPage.DrivenField()
    }
  }
}
