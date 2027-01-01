import Tessera
import TesseraWidgets

extension KindDecoders {
  static func editor() -> KindDecoder {
    KindDecoder("editor") { r in
      var v = Editor(text: r.take("text"))
      r.apply(&v, "cursor") { $0.cursor($1) }
      r.apply(&v, "anchor") { $0.anchor($1) }
      r.apply(&v, "decor") { $0.decor($1) }
      r.apply(&v, "ghost") { $0.suggestedText($1) }
      r.apply(&v, "placeholder") { $0.placeholder($1 as Spans) }
      r.apply(&v, "prompt") { $0.prompt($1 as Spans) }
      r.apply(&v, "mode") { $0.mode($1) }
      r.apply(&v, "lang") { $0.language($1) }
      r.apply(&v, "highlight") { $0.highlight($1) }
      r.apply(&v, "readonly") { $0.readOnly($1) }
      r.apply(&v, "sendable") { $0.sendable($1) }
      r.apply(&v, "typeahead") { $0.typeahead($1) }
      r.apply(&v, "maxLines") { $0.lineLimit($1 as Int) }
      r.apply(&v, "nowrap") { $0.wrap(!$1) }
      r.apply(&v, "topline") { $0.topline($1) }
      r.apply(&v, "followCursor") { $0.followCursor($1) }
      r.apply(&v, "gutter") { $0.gutter($1) }
      r.apply(&v, "virt") { $0.virtualText($1) }
      r.apply(&v, "buttons") { $0.buttons($1 as [EditorButton]) }
      guard let variant: EditorVariant = r.take("variant") else {
        return AnyView(v)
      }
      return AnyView(v.editorStyle(variant.style))
    }
  }

  static func input() -> KindDecoder {
    KindDecoder("input") { r in
      var v = Input(text: r.take("text"))
      r.apply(&v, "cursor") { $0.cursor($1) }
      r.apply(&v, "anchor") { $0.anchor($1) }
      r.apply(&v, "decor") { $0.decor($1) }
      r.apply(&v, "ghost") { $0.suggestedText($1) }
      r.apply(&v, "placeholder") { $0.placeholder($1 as Spans) }
      r.apply(&v, "prompt") { $0.prompt($1 as Spans) }
      r.apply(&v, "mode") { $0.mode($1) }
      r.apply(&v, "lang") { $0.language($1) }
      r.apply(&v, "readonly") { $0.readOnly($1) }
      r.apply(&v, "sendable") { $0.sendable($1) }
      r.apply(&v, "icon") { $0.icon($1) }
      r.apply(&v, "keys") { $0.keyCaps(($1 as ShortcutKeys).keys) }
      r.apply(&v, "mono") { $0.mono($1) }
      r.apply(&v, "clear") { $0.clearable($1) }
      r.apply(&v, "prefix") { $0.prefix($1) }
      r.apply(&v, "suffix") { $0.suffix($1) }
      r.apply(&v, "unit") { $0.unit($1) }
      r.apply(&v, "stepper") { $0.stepper($1) }
      r.apply(&v, "secret") { $0.secret($1) }
      r.apply(&v, "reveal") { $0.revealed($1) }
      r.apply(&v, "buttons") { $0.buttons($1 as [EditorButton]) }
      guard let variant: InputVariant = r.take("variant") else {
        return AnyView(v)
      }
      return AnyView(v.inputStyle(variant.style))
    }
  }

  static func oneTimeCodeField() -> KindDecoder {
    KindDecoder("otp") { r in
      var v = OneTimeCodeField(text: r.take("text"), length: r.take("length"))
      r.apply(&v, "group") { $0.group($1) }
      r.apply(&v, "cursor") { v, cursor in
        switch cursor as OneTimeCodeFieldCursor {
        case .absent: v.withoutCursor()
        case .cell(let index): v.cursor(index)
        }
      }
      r.apply(&v, "mask") { $0.mask($1) }
      r.apply(&v, "state") { $0.state($1 as OneTimeCodeFieldState) }
      r.apply(&v, "hint") { $0.hint($1) }
      r.apply(&v, "disabled") { v, disabled in
        switch disabled as Disabling {
        case .reason(let reason): v.disabled(reason: reason)
        case .yes: v.disabled()
        }
      }
      guard let variant: OneTimeCodeFieldVariant = r.take("variant") else {
        return AnyView(v)
      }
      return AnyView(v.oneTimeCodeFieldStyle(variant.style))
    }
  }

  static func select() -> KindDecoder {
    KindDecoder("select") { r in
      let selection: String? = r.take("value")
      let options: [SelectOption] = r.take("options") ?? []
      var v = Picker(r.take("label"), selection: selection) {
        for option in options {
          if let group = option.group {
            Section(group) { option.choice }
          } else {
            option.choice
          }
        }
      }
      if let placeholder: String = r.take("placeholder") {
        v = v.placeholder(placeholder)
      }
      if let size: ControlSize = r.take("size") {
        v = v.controlSize(size)
      }
      if let disabled: Disabling = r.take("disabled") {
        switch disabled {
        case .reason(let reason): v = v.disabled(reason: reason)
        case .yes: v = v.disabled()
        }
      }
      v = v.open(r.take("open") ?? false).active(r.take("active"))
        .searchable(r.take("search") ?? false)
      if let query: String = r.take("query") {
        v = v.query(query)
      }
      if let cursor: Int = r.take("cursor") {
        v = v.cursor(cursor)
      }
      if let total: Int = r.take("total") {
        v = v.total(total)
      }
      if let text: String = r.take("empty") {
        v = v.emptyText(text)
      }
      guard let variant: SelectVariant = r.take("variant") else {
        return AnyView(v)
      }
      return AnyView(v.pickerStyle(variant.style))
    }
  }

  static func calendar() -> KindDecoder {
    KindDecoder("calendar") { r in
      let variant: CalendarVariant? = r.take("variant")
      var v = CalendarControl().week(variant == .week)
      r.set(&v, "value", \.selection)
      r.set(&v, "range", \.isRange)
      r.set(&v, "month", \.month)
      r.set(&v, "today", \.today)
      r.set(&v, "min", \.earliest)
      r.set(&v, "max", \.latest)
      r.set(&v, "weekStart", \.weekStart)
      r.set(&v, "marks", \.marks)
      r.set(&v, "cursor", \.cursor)
      r.set(&v, "presets", \.presets)
      r.set(&v, "preset", \.preset)
      r.set(&v, "note", \.note)
      return AnyView(v)
    }
  }

  static func date() -> KindDecoder {
    KindDecoder("date") { r in
      var v = DateControl()
      r.set(&v, "value", \.selection)
      r.set(&v, "range", \.isRange)
      r.set(&v, "open", \.isOpen)
      r.set(&v, "placeholder", \.placeholder)
      r.set(&v, "month", \.month)
      r.set(&v, "today", \.today)
      r.set(&v, "min", \.earliest)
      r.set(&v, "max", \.latest)
      r.set(&v, "weekStart", \.weekStart)
      r.set(&v, "marks", \.marks)
      r.set(&v, "cursor", \.cursor)
      r.set(&v, "note", \.note)
      return AnyView(v)
    }
  }

  static func slider() -> KindDecoder {
    KindDecoder("slider") { r in
      var v = Slider(value: 0)
      r.set(&v, "value", \.value)
      let lower: Double? = r.take("min")
      let upper: Double? = r.take("max")
      if let lower, let upper {
        v.bounds = SliderBounds(lower...upper)
      } else if lower != nil || upper != nil {
        r.report(
          prop: lower == nil ? "min" : "max", .badValue("a slider's bounds need both"))
      }
      r.set(&v, "step", \.step)
      r.set(&v, "label", \.label)
      r.set(&v, "unit", \.unit)
      r.set(&v, "format", \.format)
      r.set(&v, "ticks", \.ticks)
      r.set(&v, "disabled", \.disabled)
      guard let variant: SliderVariant = r.take("variant") else {
        return AnyView(v)
      }
      return AnyView(v.sliderStyle(variant.style))
    }
  }

  static func switchKind() -> KindDecoder {
    KindDecoder("switch") { r in
      var v = Toggle(r.take("label"), isOn: r.take("on") ?? false)
      if let hint: String = r.take("hint") {
        v = v.hint(hint)
      }
      if let labels: SideNames = r.take("labels") {
        v = v.labels(off: labels.off, on: labels.on)
      }
      if let disabled: Disabling = r.take("disabled") {
        switch disabled {
        case .reason(let reason): v = v.disabled(reason: reason)
        case .yes: v = v.disabled()
        }
      }
      guard let variant: SwitchVariant = r.take("variant") else {
        return AnyView(v)
      }
      return AnyView(v.toggleStyle(variant.style))
    }
  }

  static func button() -> KindDecoder {
    KindDecoder("button") { r in
      let variant: ButtonVariant? = r.take("variant")
      let text: String = r.take("text") ?? ""
      var v = Button(text, icon: r.take("icon"), role: variant?.role)
      if let keys: [String] = r.take("keys") {
        v = v.keyboardShortcut(keys)
      }
      if let size: ControlSize = r.take("size") {
        v = v.controlSize(size)
      }
      if let disabled: Disabling = r.take("disabled") {
        switch disabled {
        case .reason(let reason): v = v.disabled(reason: reason)
        case .yes: v = v.disabled()
        }
      }
      v = v.pressed(r.take("on") ?? false).busy(r.take("busy") ?? false)
      return AnyView(v.buttonStyle(variant?.style ?? .automatic))
    }
  }

  static func buttons() -> KindDecoder {
    KindDecoder("buttons") { r in
      let content = r.content
      let variant: ButtonsVariant? = r.take("variant")
      var v = Buttons(label: r.take("label")) { content }.split(variant == .split)
      if let size: ControlSize = r.take("size") {
        v = v.controlSize(size)
      }
      return AnyView(v.buttonsStyle(variant?.style ?? .automatic))
    }
  }

  static func field() -> KindDecoder {
    KindDecoder("field") { r in
      let content = r.content
      let label: Spans? = r.take("label")
      var v = Field(label) { content }
      r.apply(&v, "hint") { $0.hint($1 as Spans) }
      r.apply(&v, "error") { field, note in
        switch note as FieldNoteValue {
        case .flag: field.error()
        case .message(let message): field.error(message)
        }
      }
      r.apply(&v, "warning") { field, note in
        switch note as FieldNoteValue {
        case .flag: field.warning()
        case .message(let message): field.warning(message)
        }
      }
      r.apply(&v, "required") { $0.required($1) }
      r.apply(&v, "labelWidth") { $0.labelWidth($1) }
      // A field may stand among the controls of another, whose style would reach it.
      let variant: FieldVariant? = r.take("variant")
      return AnyView(v.fieldStyle(variant?.style ?? .automatic))
    }
  }

  static func inputDecoders() -> [KindDecoder] {
    [
      editor(), input(), oneTimeCodeField(), select(), calendar(), date(), slider(),
      switchKind(),
      button(), buttons(), field(),
    ]
  }
}
