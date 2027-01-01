import Tessera

/// One setting in the head of a demo: the key that takes its next choice, its name, and its
/// choices with the current one marked.
///
/// It shows the choice and takes no focus, so `Tab` stays with the views the demo shows.
struct DemoSetting<Choice: CaseIterable & Hashable>: View {
  var name: String
  var key: Character
  /// Whether `key` is pressed with Ctrl, as it is where letters are text.
  var control: Bool
  var choice: Choice
  var form: DemoSettingForm
  /// What a choice is called on the screen.
  var title: (Choice) -> String
  /// What a click on a choice does, or `nil` where only the key chooses.
  var action: ((Choice) -> Void)?

  var body: some View {
    switch form {
    case .choices:
      HStack(spacing: 0) {
        Text(label("\(name) "))
        ForEach(Array(Choice.allCases), id: \.self) { choice in
          if let action {
            let side = choice == self.choice ? 0 : 1
            Button(title(choice)) { action(choice) }
              .pressed(choice == self.choice)
              .buttonStyle(.plain)
              // Only a pressed button has ends of its own.
              .padding(EdgeInsets(top: 0, leading: side, bottom: 0, trailing: side))
          } else if choice == self.choice {
            Badge(title(choice))
          } else {
            Text([" ", TextSpan(title(choice), tokens: [.muted]), " "])
          }
        }
      }
    case .current:
      Text(label("\(name) ") + [TextSpan(title(choice))])
    case .short:
      Text(label(title(choice)))
    }
  }

  init(
    _ name: String, key: Character, control: Bool = false, choice: Choice,
    form: DemoSettingForm = .choices, title: @escaping (Choice) -> String,
    action: ((Choice) -> Void)? = nil
  ) {
    self.name = name
    self.key = key
    self.control = control
    self.choice = choice
    self.form = form
    self.title = title
    self.action = action
  }

  init(
    _ name: String, key: Character, control: Bool = false, choice: Choice,
    form: DemoSettingForm = .choices
  ) where Choice: RawRepresentable, Choice.RawValue == String {
    self.init(
      name, key: key, control: control, choice: choice, form: form, title: \.rawValue)
  }

  private func label(_ words: String) -> [TextSpan] {
    [
      control ? TextSpan("⌃", ascii: "^", tokens: [.strong]) : "",
      TextSpan(String(key), style: Style(attributes: .bold)),
      TextSpan(" \(words)", tokens: form == .short ? [] : [.muted]),
    ]
  }
}

/// How much of a ``DemoSetting`` there is room for.
enum DemoSettingForm {
  /// The key, the name, and every choice.
  case choices
  /// The key, the name, and the current choice.
  case current
  /// The key and the current choice.
  case short
}

extension CaseIterable where Self: Equatable {
  /// The case after this one, or the first after the last.
  var next: Self {
    let all = Array(Self.allCases)
    let index = all.firstIndex(of: self).map { ($0 + 1) % all.count } ?? 0
    return all[index]
  }
}
