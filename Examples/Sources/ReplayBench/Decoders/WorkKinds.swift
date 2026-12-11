import Tessera
@_spi(Kinds) import TesseraWidgets

extension KindDecoders {
  static func tool() -> KindDecoder {
    KindDecoder("tool") { r in
      let content = r.content
      var v = Tool("") { content }
      r.set(&v, "name", \.name)
      r.set(&v, "title", \.title)
      r.set(&v, "target", \.target)
      r.set(&v, "targetKind", \.targetKind)
      r.set(&v, "href", \.href)
      r.set(&v, "meta", \.meta)
      r.set(&v, "badges", \.badges)
      r.set(&v, "note", \.note)
      r.set(&v, "exit", \.exit)
      r.set(&v, "status", \.status)
      r.set(&v, "age", \.age)
      r.set(&v, "took", \.took)
      r.set(&v, "intent", \.intent)
      r.set(&v, "frame", \.frame)
      r.set(&v, "collapsible", \.isCollapsible)
      r.set(&v, "collapsed", \.isCollapsed)
      r.set(&v, "preview", \.preview)
      r.set(&v, "command", \.command)
      r.set(&v, "tools", \.tools)
      r.set(&v, "confirm", \.confirm)
      r.set(&v, "ask", \.ask)
      r.set(&v, "approved", \.approved)
      return AnyView(v)
    }
  }

  static func agent() -> KindDecoder {
    KindDecoder("agent") { r in
      let content = r.content
      var v = Agent("") { content }
      r.set(&v, "name", \.name)
      r.set(&v, "agent", \.agent)
      r.set(&v, "badges", \.badges)
      r.set(&v, "task", \.task)
      r.set(&v, "status", \.status)
      r.set(&v, "model", \.model)
      r.set(&v, "thinking", \.thinking)
      r.set(&v, "stats", \.stats)
      r.set(&v, "tool", \.tool)
      r.set(&v, "retry", \.retry)
      r.set(&v, "depth", \.depth)
      r.set(&v, "collapsible", \.isCollapsible)
      r.set(&v, "collapsed", \.isCollapsed)
      return AnyView(v)
    }
  }

  static func trace() -> KindDecoder {
    KindDecoder("trace") { r in
      let content = r.content
      var v = Trace { content }
      r.set(&v, "variant", \.variant)
      r.set(&v, "lines", \.lines)
      r.set(&v, "status", \.status)
      r.set(&v, "title", \.title)
      r.set(&v, "summary", \.summary)
      r.set(&v, "icon", \.icon)
      r.set(&v, "age", \.age)
      r.set(&v, "took", \.took)
      r.set(&v, "open", \.isOpen)
      r.set(&v, "sources", \.sources)
      return AnyView(v)
    }
  }

  static func stacktrace() -> KindDecoder {
    KindDecoder("stacktrace") { r in
      var v = Stacktrace()
      r.set(&v, "error", \.error)
      r.set(&v, "frames", \.frames)
      r.set(&v, "selected", \.selected)
      r.set(&v, "lang", \.language)
      r.set(&v, "variant", \.variant)
      return AnyView(v)
    }
  }

  static func checklist() -> KindDecoder {
    KindDecoder("checklist") { r in
      var v = Checklist()
      r.set(&v, "phases", \.phases)
      r.set(&v, "mode", \.mode)
      r.set(&v, "note", \.note)
      return AnyView(v)
    }
  }

  static func message() -> KindDecoder {
    KindDecoder("message", slots: ["avatar"]) { r in
      let content = r.content
      let avatar = r.slot("avatar")
      @MainActor func fill<C: View, A: View>(_ v: inout Message<C, A>) {
        r.set(&v, "variant", \.variant)
        r.set(&v, "side", \.side)
        r.set(&v, "author", \.author)
        r.set(&v, "time", \.time)
        r.set(&v, "continued", \.isContinued)
        r.set(&v, "reactions", \.reactions)
        r.set(&v, "actions", \.actions)
        r.set(&v, "reveal", \.reveal)
        r.set(&v, "status", \.status)
        r.set(&v, "pending", \.isPending)
      }
      switch avatar {
      case let avatar?:
        var v = Message(content: { content }, avatar: { avatar })
        fill(&v)
        return AnyView(v)
      case nil:
        var v = Message { content }
        fill(&v)
        return AnyView(v)
      }
    }
  }

  static func suggestions() -> KindDecoder {
    KindDecoder("suggestions") { r in
      var v = Suggestions([])
      r.set(&v, "variant", \.variant)
      r.set(&v, "items", \.items)
      return AnyView(v)
    }
  }

  static func questions() -> KindDecoder {
    KindDecoder("questions") { r in
      let content = r.content
      var v = Questions { content }
      r.set(&v, "items", \.items)
      r.set(&v, "step", \.step)
      r.set(&v, "answers", as: [String: QuestionAnswer].self, \.answers) { answers in
        answers.sorted { $0.key < $1.key }
          .map { QuestionResponse(question: $0.key, answer: $0.value) }
      }
      r.set(&v, "variant", \.variant)
      r.set(&v, "hint", \.hint)
      r.set(&v, "submit", \.submit)
      return AnyView(v)
    }
  }

  static func block() -> KindDecoder {
    KindDecoder("block") { r in
      let content = r.content
      var v = Block("") { content }
      r.set(&v, "cmd", \.cmd)
      r.set(&v, "line", \.line)
      r.set(&v, "cwd", \.cwd)
      r.set(&v, "lens", \.lens)
      r.set(&v, "state", \.state)
      r.set(&v, "exit", \.exit)
      r.set(&v, "took", \.took)
      r.set(&v, "age", \.age)
      return AnyView(v)
    }
  }

  static func prefs() -> KindDecoder {
    KindDecoder("prefs") { r in
      let content = r.content
      var v = Prefs { content }
      r.set(&v, "title", \.title)
      r.set(&v, "pages", \.pages)
      r.set(&v, "page", \.page)
      r.set(&v, "lead", \.lead)
      r.set(&v, "sections", \.sections)
      r.set(&v, "query", \.query)
      r.set(&v, "cursor", \.cursor)
      r.set(&v, "focus", \.focus)
      r.set(&v, "editing", \.editing)
      return AnyView(v)
    }
  }

  static func shell() -> KindDecoder {
    KindDecoder("shell") { r in
      var v = Shell(.null)
      r.set(&v, "presentation", \.presentation)
      r.set(&v, "inspector", \.isInspector)
      r.set(&v, "replayEpoch", \.replayEpoch)
      r.set(&v, "liveOrigin", \.isLiveOrigin)
      r.set(&v, "stream", \.isStreaming)
      r.set(&v, "cwd", \.cwd)
      r.set(&v, "lang", \.language)
      r.set(&v, "preview", \.preview)
      r.set(&v, "steps", \.steps)
      r.set(&v, "focus", \.focus)
      return AnyView(v)
    }
  }

  static func workDecoders() -> [KindDecoder] {
    [
      tool(), agent(), trace(), stacktrace(), checklist(), message(), suggestions(),
      questions(), block(), prefs(), shell(),
    ]
  }
}
