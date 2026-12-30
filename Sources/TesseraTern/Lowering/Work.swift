extension KindLowering {
  /// The kinds of the reference's `work` page, by role.
  package static let workPage: [String: Self] = [
    "checklist": Self(
      kind: "checklist",
      props: [
        "mode": .prop("mode"),
        "note": .prop("note"),
        "phases": .prop("phases"),
      ]
    ),
    "message": Self(
      kind: "message",
      props: [
        "actions": .prop(
          "actions", names: KindLowering.iconFieldNames,
          fields: .merged(KindLowering.iconFields, ["help": "title"])),
        "author": .prop("author"),
        "continued": .prop("continued"),
        "pending": .prop("pending"),
        "reactions": .prop("reactions"),
        "reveal": .prop("reveal"),
        "side": .prop("side"),
        "status": .prop("status"),
        "time": .prop("time"),
        "variant": .prop("variant"),
      ],
      slots: ["avatar": "avatar"]
    ),
    "questions": Self(
      kind: "questions",
      props: [
        "answers": .prop(
          "answers",
          fields: [
            "answer": "{<question>: <answer>}", "many": "<many>", "one": "<one>",
            "question": "{<question>: <answer>}",
          ]),
        "hint": .prop("hint"),
        "items": .prop("items"),
        "step": .prop("step"),
        "submit": .prop("submit"),
        "variant": .prop("variant"),
      ]
    ),
    "stacktrace": Self(
      kind: "stacktrace",
      props: [
        "error": .prop("error"),
        "frames": .prop("frames"),
        "language": .prop("lang"),
        "selected": .prop("selected"),
        "variant": .prop("variant"),
      ]
    ),
  ]
}
