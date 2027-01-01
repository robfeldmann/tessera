import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor
struct RowSweepTests {
  @Test func `message footers keep their parts apart at every width`() {
    var problems: [String: String] = [:]
    let actionSets: [[MessageAct]] = [
      [], [MessageAct(action: .copy, title: "Copy")],
      [
        MessageAct(action: .copy, title: "Copy"),
        MessageAct(action: "reply", title: "Reply"),
      ],
      [
        MessageAct(action: "reply", title: "Reply", icon: .cornerDownRight),
        MessageAct(action: .copy, title: "Copy"),
        MessageAct(action: "x", title: "X"),
      ],
      [
        MessageAct(action: .copy, title: "复制这个"),
        MessageAct(action: "reply", title: "Nachricht beantworten"),
      ],
    ]
    let statuses = [
      "", "15:21", "Edited", "reply to \"Which key did you press?\"  15:24", "a\nb",
    ]
    let reactions: [[MessageReaction]] = [
      [], [MessageReaction("Good idea", count: 1)],
      [
        MessageReaction("Good idea", count: 1), MessageReaction("是的", count: 12),
        MessageReaction("Ok"),
      ],
    ]
    for isOwn in [true, false] {
      for isPending in [true, false] {
        for charset in [Charset.ascii, .unicode] {
          for copied in [true, false] {
            for actions in actionSets {
              for status in statuses {
                for reactions in reactions {
                  for width in 1...70 {
                    let make = { (copied: Bool) in
                      MessageFigures(
                        isOwn: isOwn, isBlock: isOwn, isContinued: false,
                        isPending: isPending,
                        author: "Noor", time: "15:21", status: status,
                        reactions: reactions, arePressable: true,
                        actions: actions, copyDone: "Copied", hasCopied: copied,
                        charset: charset)
                    }
                    let rows = make(copied).footer(in: width)
                    let rest = make(false).footer(in: width)
                    let id =
                      "own=\(isOwn) pend=\(isPending) \(charset) copied=\(copied) w=\(width) a=\(actions.map(\.action.name)) s=\(status) r=\(reactions.count)"
                    if rows.count != rest.count { problems["rowcount"] = id }
                    for row in rows {
                      if isOwn, let last = row.last, width >= 8,
                        last.column + last.width != width
                      {
                        problems["not at edge"] = problems["not at edge"] ?? id
                      }
                      if width >= 12 {
                        for item in row
                        where item.column < 0 || item.column + item.width > width {
                          problems["outside"] = problems["outside"] ?? id + " \(item)"
                        }
                      }
                      for (a, b) in zip(row, row.dropFirst()) {
                        if a.column + a.width > b.column {
                          problems["overlap"] = problems["overlap"] ?? id
                        }
                        // The cursor's chip covers a blank at each side of an action's words.
                        func chip(_ i: MessageItem) -> Range<Int> {
                          let s = i.column + i.leading
                          return (s - 1)..<(s + cellWidth(of: i.text) + 1)
                        }
                        func words(_ i: MessageItem) -> Range<Int> {
                          let s = i.column + i.leading
                          return s..<(s + cellWidth(of: i.text))
                        }
                        if case .action = a.part, chip(a).overlaps(words(b)) {
                          problems["chip a"] = problems["chip a"] ?? id
                        }
                        if case .action = b.part, chip(b).overlaps(words(a)) {
                          problems["chip b"] = problems["chip b"] ?? id
                        }
                        if case .action = a.part, case .status = b.part,
                          chip(a).upperBound == b.column
                        {
                          problems["chip touches status"] =
                            problems["chip touches status"] ?? id
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
    #expect(
      problems.isEmpty, "\(problems.map { "\($0): \($1)" }.joined(separator: "\n"))")
  }

  @Test func `attachments keep their parts apart at every width`() {
    var problems: [String: String] = [:]
    func note(_ k: String, _ v: String) { problems[k] = problems[k] ?? v }
    let x = AttachmentButton(action: "remove", title: "Remove", isRemove: true)
    let open = AttachmentButton(action: "open", title: "Open", icon: .open)
    let long = AttachmentButton(action: "view", title: "In neuem Fenster ansehen")
    let cjk = AttachmentButton(action: "cjk", title: "打开文件")
    let sets: [[AttachmentButton]] = [
      [], [x], [open, x], [open, long, x], [cjk, x], [long], [open, cjk, long, x],
    ]
    // How far along and in what words only an upload says, so only it varies them.
    let steps: [(AttachmentPhase, Double?, String)] = [
      (.uploading, nil, "Uploading"), (.uploading, 0, "Uploading"),
      (.uploading, 0.5, "Uploading"), (.uploading, 0.999, "Uploading"),
      (.uploading, 0.5, "Wird hochgeladen"), (.uploading, 0.5, "正在上传"),
      (.processing, nil, "Uploading"), (.idle, nil, "Uploading"),
      (.done, nil, "Uploading"), (.error, nil, "Uploading"),
    ]
    let names = ["a.py", "港口的图片.png", "a rather long name for a file.swift", ""]
    for variant in [AttachmentVariant.chip, .pill] {
      for (state, progress, activity) in steps {
        for charset in [Charset.ascii, .unicode] {
          for name in names {
            for buttons in sets {
              for width in 1...90 {
                let f = AttachmentFigures(
                  variant: variant, name: name, type: "PY", state: state,
                  meta: "212 kB",
                  activity: activity, progress: progress, error: "Connection lost",
                  buttons: buttons, wording: Wording())
                let plan = f.plan(width: width, charset: charset, isFilled: true)
                let id =
                  "\(variant) \(state) p=\(String(describing: progress)) \(charset) n=\(name) act=\(activity) b=\(buttons.map(\.title)) w=\(width)"
                var used: [Int: [Range<Int>]] = [:]
                for run in plan.runs {
                  let r = run.column..<(run.column + cellWidth(of: run.text))
                  if r.isEmpty { continue }
                  if width >= 20, r.upperBound > width {
                    note("outside \(variant)", id + " '\(run.text)'")
                  }
                  if used[run.row, default: []].contains(where: { $0.overlaps(r) }) {
                    note("overlap", id)
                  }
                  used[run.row, default: []].append(r)
                }
                if plan.targets.count != buttons.count { note("targets", id) }
                let again = f.plan(
                  width: plan.columns, charset: charset, isFilled: true)
                // A pill with a cut wide name measures a cell under its limit, so only the chip
                // is asked to hold its plan at the width it measured.
                if variant == .chip, width >= 14, again != plan {
                  note("remeasure \(variant) \(state)", id + " cols=\(plan.columns)")
                }
                if progress != nil, state == .uploading, variant == .chip {
                  let bars = plan.runs.filter {
                    $0.ink == .accent || $0.ink == .track
                  }
                  let cells = bars.reduce(0) { $0 + cellWidth(of: $1.text) }
                  if !(4...12).contains(cells) { note("bar cells", id + " \(cells)") }
                  if buttons.isEmpty, cells != 12 { note("bar shrank", id) }
                }
              }
            }
          }
        }
      }
    }
    #expect(
      problems.isEmpty, "\(problems.map { "\($0): \($1)" }.joined(separator: "\n"))")
  }
}
