import Tessera
@_spi(Kinds) import TesseraWidgets

extension KindDecoders {
  static func text() -> KindDecoder {
    KindDecoder("text") { r in
      // The wire's spans, where it has both, are the text.
      let text: Spans? = r.take("text")
      let spans: Spans? = r.take("spans")
      var v = Text((spans ?? text ?? "").runs)
      let wrap: TextWrap? = r.take("wrap")
      if let wrap { v = v.wrap(wrap) }
      let lines: Int? = r.take("lines")
      if let lines { v = v.lineLimit(lines) }
      if let mode: TruncationMode = r.take("truncate") {
        v = v.truncationMode(mode)
        // The wire keeps a text with a cut and nothing else on one line.
        if wrap == nil, lines == nil { v = v.wrap(TextWrap.none) }
      }
      if let measure: TextMeasure = r.take("measure") { v = v.measure(measure) }
      if let cite: TextCite = r.take("cite") { v = v.cite(cite) }
      if let sources: Bool = r.take("sources") { v = v.sources(sources) }
      return AnyView(v)
    }
  }

  static func markdownView() -> KindDecoder {
    KindDecoder("md") { r in
      var v = MarkdownView("")
      r.set(&v, "text", \.text)
      r.set(&v, "stream", \.isStreaming)
      r.set(&v, "marks", \.marks)
      return AnyView(v)
    }
  }

  static func code() -> KindDecoder {
    KindDecoder("code") { r in
      var v = Code("")
      r.set(&v, "text", \.text)
      r.set(&v, "lang", \.language)
      r.set(&v, "path", \.path)
      r.set(&v, "numbers", \.showsNumbers)
      r.set(&v, "start", \.start)
      r.set(&v, "nums", \.nums)
      r.set(&v, "marks", \.marks)
      r.set(&v, "wrap", \.wraps)
      r.set(&v, "preview", \.preview)
      r.set(&v, "folds", \.folds)
      r.set(&v, "overview", \.showsOverview)
      r.set(&v, "scrollsSideways", \.scrollsSideways)
      r.set(&v, "copyable", \.isCopyable)
      r.set(&v, "top", \.top)
      return AnyView(v)
    }
  }

  static func diff() -> KindDecoder {
    KindDecoder("diff") { r in
      // The wire's diff without a mode is in one column.
      var v = Diff("")
      v.mode = .unified
      r.set(&v, "text", \.text)
      r.set(&v, "hunks", \.hunks)
      r.set(&v, "path", \.path)
      r.set(&v, "lang", \.language)
      r.set(&v, "mode", \.mode)
      r.set(&v, "wrap", \.wraps)
      r.set(&v, "scrollsSideways", \.scrollsSideways)
      r.set(&v, "copyable", \.isCopyable)
      return AnyView(v)
    }
  }

  static func ansi() -> KindDecoder {
    KindDecoder("ansi") { r in
      var v = ANSIText("")
      r.set(&v, "text", \.text)
      r.set(&v, "cols", \.cols)
      r.set(&v, "preview", \.preview)
      r.set(&v, "follow", \.follows)
      return AnyView(v)
    }
  }

  static func documentView() -> KindDecoder {
    KindDecoder("doc") { r in
      var v = DocumentView()
      r.set(&v, "text", \.text)
      r.set(&v, "format", \.format)
      r.set(&v, "edit", \.isEditable)
      r.set(&v, "comment", \.isCommentable)
      r.set(&v, "comments", \.comments)
      r.set(&v, "jump", \.jump)
      return AnyView(v)
    }
  }

  static func textDecoders() -> [KindDecoder] {
    [text(), markdownView(), code(), diff(), ansi(), documentView()]
  }
}
