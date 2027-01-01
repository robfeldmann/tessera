import Tessera
@_spi(Kinds) import TesseraWidgets

extension KindDecoders {
  static func stacktrace() -> KindDecoder {
    KindDecoder("stacktrace") { r in
      let variant: StacktraceVariant? = r.take("variant")
      let style: StacktraceStyle =
        switch variant {
        case .mono: .mono
        case .split: .split
        case .frames, nil: .automatic
        }
      var v = Stacktrace()
      r.set(&v, "error", \.error)
      r.set(&v, "frames", \.frames)
      r.set(&v, "selected", \.selected)
      r.set(&v, "lang", \.language)
      return AnyView(v.stacktraceStyle(style))
    }
  }

  static func checklist() -> KindDecoder {
    KindDecoder("checklist") { r in
      var v = ChecklistControl()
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
      // Set on each message, so that one inside another keeps the look the wire gives it.
      let look: MessageVariant? = r.take("variant")
      let style = look?.style ?? .automatic
      switch avatar {
      case let avatar?:
        var v = Message(content: { content }, avatar: { avatar })
        fill(&v)
        return AnyView(v.messageStyle(style))
      case nil:
        var v = Message { content }
        fill(&v)
        return AnyView(v.messageStyle(style))
      }
    }
  }

  static func questions() -> KindDecoder {
    KindDecoder("questions") { r in
      let content = r.content
      var v = QuestionsControl { content }
      r.set(&v, "items", \.items)
      r.set(&v, "step", \.step)
      typealias Answers = [String: QuestionsControlAnswer]
      r.set(&v, "answers", as: Answers.self, \.answers) { answers in
        answers.sorted { $0.key < $1.key }
          .map { QuestionsControlResponse(question: $0.key, answer: $0.value) }
      }
      r.set(&v, "hint", \.hint)
      r.set(&v, "submit", \.submit)
      // A recording does not say what hears a questionnaire, so it draws what a heard one does.
      v = v.onSubmit { _ in }.onAction { _, _ in }
      // Set on each questionnaire, so that one inside another view keeps the wire's look.
      let look: QuestionsVariant? = r.take("variant")
      return AnyView(v.questionsStyle(look?.style ?? .automatic))
    }
  }

  static func workDecoders() -> [KindDecoder] {
    [
      stacktrace(), checklist(), message(), questions(),
    ]
  }
}
