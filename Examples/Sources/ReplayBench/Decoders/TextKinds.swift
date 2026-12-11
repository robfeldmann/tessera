import Tessera
@_spi(Kinds) import TesseraWidgets

extension KindDecoders {
  static func text() -> KindDecoder {
    KindDecoder("text") { r in
      var v = TesseraWidgets.Text("")
      r.set(&v, "text", \.text)
      r.set(&v, "spans", \.text)
      r.set(&v, "wrap", \.wrap)
      r.set(&v, "truncate", \.truncation)
      r.set(&v, "lines", \.lineLimit)
      r.set(&v, "measure", \.measure)
      r.set(&v, "cite", \.cite)
      r.set(&v, "sources", \.showsSources)
      return AnyView(v)
    }
  }

  static func md() -> KindDecoder {
    KindDecoder("md") { r in
      var v = Md("")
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
      return AnyView(v)
    }
  }

  static func diff() -> KindDecoder {
    KindDecoder("diff") { r in
      var v = Diff("")
      r.set(&v, "text", \.text)
      r.set(&v, "hunks", \.hunks)
      r.set(&v, "path", \.path)
      r.set(&v, "lang", \.language)
      r.set(&v, "mode", \.mode)
      return AnyView(v)
    }
  }

  static func ansi() -> KindDecoder {
    KindDecoder("ansi") { r in
      var v = Ansi("")
      r.set(&v, "text", \.text)
      r.set(&v, "cols", \.cols)
      r.set(&v, "preview", \.preview)
      r.set(&v, "follow", \.follows)
      return AnyView(v)
    }
  }

  static func rows() -> KindDecoder {
    KindDecoder("rows") { r in
      var v = Rows([])
      r.set(&v, "lines", \.lines)
      r.set(&v, "cols", \.cols)
      return AnyView(v)
    }
  }

  static func math() -> KindDecoder {
    KindDecoder("math") { r in
      var v = Math("")
      r.set(&v, "text", \.tex)
      r.set(&v, "display", \.isDisplay)
      return AnyView(v)
    }
  }

  static func doc() -> KindDecoder {
    KindDecoder("doc") { r in
      var v = Doc()
      r.set(&v, "text", \.text)
      r.set(&v, "edit", \.isEditable)
      r.set(&v, "comment", \.isCommentable)
      r.set(&v, "comments", \.comments)
      r.set(&v, "jump", \.jump)
      return AnyView(v)
    }
  }

  static func textDecoders() -> [KindDecoder] {
    [text(), md(), code(), diff(), ansi(), rows(), math(), doc()]
  }
}
