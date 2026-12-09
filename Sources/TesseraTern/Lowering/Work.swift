extension KindLowering {
  /// The kinds of the reference's `work` page, by role, and `shell`, which the SDK builds
  /// outside the reference's pages.
  package static let workPage: [String: Self] = [
    "agent": Self(
      kind: "agent",
      props: [
        "agent": .prop("agent"),
        "badges": .prop("badges", fields: ["help": "title"]),
        "collapsed": .prop("collapsed"),
        "collapsible": .prop("collapsible"),
        "depth": .prop("depth"),
        "model": .prop("model"),
        "name": .prop("name"),
        "retry": .prop("retry"),
        "stats": .prop("stats"),
        "status": .prop("status"),
        "task": .prop("task"),
        "thinking": .prop("thinking"),
        "tool": .prop("tool"),
      ]
    ),
    "block": Self(
      kind: "block",
      props: [
        "age": .prop("age"),
        "cmd": .prop("cmd"),
        "cwd": .prop("cwd"),
        "exit": .prop("exit"),
        "lens": .prop("lens"),
        "line": .prop("line"),
        "state": .prop("state"),
        "took": .prop("took"),
      ]
    ),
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
        "actions": .prop("actions", fields: ["help": "title"]),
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
    "prefs": Self(
      kind: "prefs",
      props: [
        "cursor": .prop("cursor"),
        "editing": .prop("editing"),
        "focus": .prop("focus"),
        "lead": .prop("lead"),
        "page": .prop("page"),
        "pages": .prop("pages"),
        "query": .prop("query"),
        "sections": .prop("sections"),
        "title": .prop("title"),
      ]
    ),
    "questions": Self(
      kind: "questions",
      props: [
        "answers": .prop(
          "answers", fields: ["answer": "<answer>", "question": "<question id>"]),
        "hint": .prop("hint"),
        "items": .prop("items"),
        "step": .prop("step"),
        "submit": .prop("submit"),
        "variant": .prop("variant"),
      ]
    ),
    "shell": Self(
      kind: "shell",
      props: [
        "cwd": .prop("cwd"),
        "focus": .prop("focus"),
        "inspector": .prop("inspector"),
        "lang": .prop("lang"),
        "liveOrigin": .prop("liveOrigin"),
        "presentation": .prop("presentation"),
        "preview": .prop("preview"),
        "replayEpoch": .prop("replayEpoch"),
        "steps": .prop("steps"),
        "stream": .prop("stream"),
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
    "suggestions": Self(
      kind: "suggestions",
      props: [
        "items": .prop("items"),
        "variant": .prop("variant"),
      ]
    ),
    "tool": Self(
      kind: "tool",
      props: [
        "age": .prop("age"),
        "approved": .prop("approved"),
        "ask": .prop("ask"),
        "badges": .prop("badges", fields: ["help": "title"]),
        "collapsed": .prop("collapsed"),
        "collapsible": .prop("collapsible"),
        "command": .prop("command"),
        "confirm": .prop("confirm"),
        "exit": .prop("exit"),
        "framed": .prop("frame"),
        "href": .prop("href"),
        "intent": .prop("intent"),
        "meta": .prop("meta"),
        "name": .prop("name"),
        "note": .prop("note"),
        "preview": .prop("preview"),
        "status": .prop("status"),
        "target": .prop("target"),
        "targetKind": .prop("targetKind"),
        "title": .prop("title"),
        "took": .prop("took"),
        "tools": .prop("tools"),
      ]
    ),
    "trace": Self(
      kind: "trace",
      props: [
        "age": .prop("age"),
        "icon": .prop(
          "icon", names: KindLowering.iconNames,
          fields: [
            "app": "app-<program>", "material": "mi-<id>", "provider": "provider:<id>",
          ]),
        "lines": .prop("lines"),
        "open": .prop("open"),
        "sources": .prop("sources"),
        "status": .prop("status"),
        "summary": .prop("summary"),
        "title": .prop("title"),
        "took": .prop("took"),
        "variant": .prop("variant"),
      ]
    ),
  ]
}
