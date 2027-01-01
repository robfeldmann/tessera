@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

extension WorkPage {
  /// A short conversation with Noor about `Water`, to read, to react to and to answer, with
  /// a field for the next message.
  ///
  /// The messages are one Tab stop, walked with the arrows. Reply moves to the field, whose
  /// card then says what is answered, and a sent message joins the conversation.
  @MainActor
  package final class DrivenMessages: Application {
    private var messages = ConversationMessage.opening
    /// Where focus is, the newest message at first.
    private var focus: ConversationFocus? =
      .message(ConversationMessage.opening.count - 1)
    {
      didSet {
        // A reply nothing was written for is given up with the field.
        if oldValue == .field, focus != .field, isDraftBlank {
          answered = nil
        }
      }
    }
    /// The message `esc` in the field goes to: the one focus was on last, or a newer one that
    /// was sent since.
    private var lastRead = ConversationMessage.opening.count - 1
    private var draft = ""
    /// The words the next message answers.
    private var answered: String?
    private var isLiked = false
    private var isFollowing = true
    package private(set) var isFinished = false

    private var isDraftBlank: Bool {
      draft.allSatisfy(\.isWhitespace)
    }

    package var body: some View {
      DemoFrame("Noor", goal: "a conversation to answer", quit: finish) {
        FillingCard("Conversation") {
          ScrollView {
            ForEach(messages) { message in
              self.view(of: message)
                .focused(self.focusBinding, equals: .message(message.id))
            }
          }
          .followsEnd(Binding(get: { self.isFollowing }, set: { self.isFollowing = $0 }))
          .noun("message")
          .focusGroup()
          .tabStopName("read")
        }
        Card(answered.map { "Reply to \"\($0)\"" } ?? "Message") {
          field
        }
        .inset()
      }
    }

    private var field: some View {
      var wording = Wording()
      wording.legend.submit = "send"
      let input = Input(text: Binding(get: { self.draft }, set: { self.draft = $0 }))
        .placeholder("Write to Noor")
      // Without a submit action Enter is not the field's, and the last row does not offer
      // to send.
      return (isDraftBlank ? input : input.onSubmit { self.send() })
        .wording(wording)
        .focused(focusBinding, equals: .field)
        .tabStopName("write")
        .keyBinding("esc", label: "conversation", priority: 530, when: .focused) {
          self.focus = .message(self.lastRead)
        }
    }

    private var focusBinding: Binding<ConversationFocus?> {
      Binding(
        get: { self.focus },
        set: { focus in
          self.focus = focus
          if case .message(let id) = focus {
            self.lastRead = id
          }
        })
    }

    /// The reaction under the first message, which the person here can join.
    private var goodIdea: Binding<[MessageReaction]> {
      Binding(
        get: {
          [MessageReaction("Good idea", count: self.isLiked ? 2 : 1, isOn: self.isLiked)]
        },
        set: { self.isLiked = $0.first?.isOn ?? false })
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func view(of message: ConversationMessage) -> some View {
      let isOwn = message.author == nil
      // Your own message says under it what it answers, and when.
      let answer = message.answered.map {
        "reply to \"\(ConversationMessage.quote($0))\"  \(message.time)"
      }
      return Message(
        message.author, time: message.time, side: isOwn ? .trailing : .leading
      ) {
        Text(message.text)
      } avatar: {
        if !isOwn {
          Avatar("NL").controlSize(.sm)
        }
      }
      .status(answer ?? (isOwn ? message.time : ""))
      .reactions(message.id == 0 ? goodIdea : .constant([]))
      .actions {
        Button("Reply", icon: .cornerDownRight) { self.reply(to: message) }
      }
      .copyable()
    }

    private func reply(to message: ConversationMessage) {
      answered = message.text
      focus = .field
    }

    private func send() {
      messages.append(
        ConversationMessage(
          id: messages.count, author: nil,
          time: ConversationMessage.time(minutesLater: messages.count - 2),
          text: draft, answered: answered))
      draft = ""
      answered = nil
      // The view goes to the sent message, and so does `esc` from the field.
      lastRead = messages.count - 1
      isFollowing = true
    }

    private func finish() {
      isFinished = true
    }
  }
}

/// The views of ``WorkPage/DrivenMessages`` that take focus.
private enum ConversationFocus: Hashable {
  case field
  case message(Int)
}

/// One message of ``WorkPage/DrivenMessages``, the program's own where it has no author.
private struct ConversationMessage: Identifiable {
  static let opening = [
    Self(
      id: 0, author: "Noor Lindqvist", time: "15:04",
      text: "It counts a glass too many after undo."),
    Self(id: 1, author: nil, time: "15:21", text: "Which key did you press?"),
    Self(id: 2, author: "Noor Lindqvist", time: "15:23", text: "Minus, twice."),
  ]

  let id: Int
  let author: String?
  let time: String
  let text: String
  /// The words this message answers.
  var answered: String?

  /// The start of `text`, short enough to quote on one line beside a reply's time.
  static func quote(_ text: String) -> String {
    text.count > 16 ? "\(text.prefix(16))..." : text
  }

  /// The clock `minutes` after the last message the conversation opens with.
  static func time(minutesLater minutes: Int) -> String {
    let minute = 23 + minutes
    let past = minute % 60
    return "\(15 + minute / 60):\(past < 10 ? "0" : "")\(past)"
  }
}
