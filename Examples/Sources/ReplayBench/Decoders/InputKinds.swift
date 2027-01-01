import Tessera
@_spi(Kinds) import TesseraWidgets

extension KindDecoders {
  static func editor() -> KindDecoder {
    KindDecoder("editor") { r in
      var v = Editor()
      r.set(&v, "text", \.text)
      r.set(&v, "cursor", \.cursor)
      r.set(&v, "anchor", \.anchor)
      r.set(&v, "decor", \.decorations)
      r.set(&v, "ghost", \.ghost)
      r.set(&v, "placeholder", \.placeholder)
      r.set(&v, "prompt", \.prompt)
      r.set(&v, "mode", \.mode)
      r.set(&v, "lang", \.language)
      r.set(&v, "highlight", \.isHighlighted)
      r.set(&v, "readonly", \.isReadonly)
      r.set(&v, "sendable", \.isSendable)
      r.set(&v, "typeahead", \.hasTypeahead)
      r.set(&v, "maxLines", \.maxLines)
      r.set(&v, "nowrap", \.isNowrap)
      r.set(&v, "topline", \.topline)
      r.set(&v, "followCursor", \.followsCursor)
      r.set(&v, "gutter", \.gutter)
      r.set(&v, "virt", \.virtualText)
      r.set(&v, "buttons", \.buttons)
      guard let variant: EditorVariant = r.take("variant") else {
        return AnyView(v)
      }
      return AnyView(v.editorStyle(variant.style))
    }
  }

  static func input() -> KindDecoder {
    KindDecoder("input") { r in
      var v = Input()
      r.set(&v, "text", \.text)
      r.set(&v, "cursor", \.cursor)
      r.set(&v, "anchor", \.anchor)
      r.set(&v, "decor", \.decorations)
      r.set(&v, "ghost", \.ghost)
      r.set(&v, "placeholder", \.placeholder)
      r.set(&v, "prompt", \.prompt)
      r.set(&v, "mode", \.mode)
      r.set(&v, "lang", \.language)
      r.set(&v, "readonly", \.isReadonly)
      r.set(&v, "sendable", \.isSendable)
      r.set(&v, "icon", \.icon)
      r.set(&v, "keys", as: ShortcutKeys.self, \.keys, \.keys)
      r.set(&v, "mono", \.isMono)
      r.set(&v, "clear", \.isClearable)
      r.set(&v, "prefix", \.prefix)
      r.set(&v, "suffix", \.suffix)
      r.set(&v, "unit", \.unit)
      r.set(&v, "stepper", \.hasStepper)
      r.set(&v, "secret", \.isSecret)
      r.set(&v, "reveal", \.isRevealed)
      r.set(&v, "buttons", \.buttons)
      guard let variant: InputVariant = r.take("variant") else {
        return AnyView(v)
      }
      return AnyView(v.inputStyle(variant.style))
    }
  }

  static func oneTimeCodeField() -> KindDecoder {
    KindDecoder("otp") { r in
      var v = OneTimeCodeField()
      r.set(&v, "text", \.text)
      r.set(&v, "length", \.length)
      r.set(&v, "group", \.group)
      r.set(&v, "cursor", \.cursor)
      r.set(&v, "mask", \.mask)
      r.set(&v, "state", \.state)
      r.set(&v, "hint", \.hint)
      r.set(&v, "disabled", \.disabled)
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
      var v = Picker(
        r.take("label"), selection: selection, options: options.map(\.option))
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
      var v = CalendarView().week(variant == .week)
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
      var v = DateView()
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
      var v = Field { content }
      r.set(&v, "label", \.label)
      r.set(&v, "hint", \.hint)
      r.set(&v, "error", \.errorNote)
      r.set(&v, "warning", \.warningNote)
      r.set(&v, "required", \.isRequired)
      r.set(&v, "labelWidth", \.labelWidth)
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
