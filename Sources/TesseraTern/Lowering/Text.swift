extension KindLowering {
  /// The kinds of the reference's `text` page, by role, and `doc`, which the SDK builds
  /// outside the reference's pages.
  package static let textPage: [String: Self] = [
    "ansi": Self(
      kind: "ansi",
      props: [
        "cols": .prop("cols"),
        "follow": .prop("follow"),
        "preview": .prop("preview"),
        "text": .prop("text"),
      ]
    ),
    "code": Self(
      kind: "code",
      props: [
        "folds": .prop("folds"),
        "language": .prop("lang"),
        "marks": .prop("marks", fields: ["lowerBound": "[<lowerBound>, <upperBound>]"]),
        "numbers": .prop("numbers"),
        "nums": .prop("nums"),
        "overview": .prop("overview"),
        "path": .prop("path"),
        "preview": .prop("preview"),
        "start": .prop("start"),
        "text": .prop("text"),
        "wrap": .prop("wrap"),
      ],
      dropped: [
        "copyable": "the reference's code has no copy button",
        "scrollsSideways": "the reference's code always scrolls",
        "top": "the reference's code reports no first line in view",
      ]
    ),
    "diff": Self(
      kind: "diff",
      props: [
        "hunks": .prop("hunks"),
        "language": .prop("lang"),
        "mode": .prop("mode"),
        "path": .prop("path"),
        "text": .prop("text"),
      ],
      dropped: [
        "copyable": "the reference's diff has no copy button",
        "scrollsSideways": "the reference's diff takes no scroll prop",
        "wrap": "the reference's diff takes no wrap prop",
      ]
    ),
    "doc": Self(
      kind: "doc",
      props: [
        "comment": .prop("comment"),
        "comments": .prop("comments"),
        "edit": .prop("edit"),
        "jump": .prop("jump"),
        "text": .prop("text"),
      ],
      dropped: ["format": "the SDK's doc reads its text as Markdown"]
    ),
    "md": Self(
      kind: "md",
      props: [
        "marks": .prop("marks"),
        "stream": .prop("stream"),
        "text": .prop("text"),
      ]
    ),
    "text": Self(
      kind: "text",
      props: [
        "cite": .prop("cite"),
        "lineLimit": .prop("lines"),
        "measure": .prop("measure"),
        "sources": .prop("sources"),
        "text": .textOrSpans,
        "truncationMode": .prop("truncate", names: KindLowering.truncationNames),
        "wrap": .prop("wrap", names: ["character": "char"]),
      ]
    ),
  ]
}
