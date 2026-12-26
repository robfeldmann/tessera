import CustomDump
import Testing

@testable import SecondDraft

/// The time `milliseconds` after the first frame, at 15:19:00.
private func ms(_ milliseconds: Int) -> Duration {
  .milliseconds(milliseconds)
}

private func states(_ desk: Desk, at time: Int) -> [FileState] {
  desk.outgoing(for: .noor, at: ms(time)).map(\.state)
}

/// Noor asked at 130 s, her second try run at 185 s, and Mark and return answered at 210 s.
private func answeredDesk() -> Desk {
  var desk = Desk()
  desk.open(.run, at: ms(120_000))
  desk.fillDraft(at: ms(125_000))
  desk.sendDraft(at: ms(130_000))
  desk.runSecondTry(at: ms(185_000))
  desk.openMark(at: ms(200_000))
  answer(&desk, at: ms(210_000))
  return desk
}

private func answer(_ desk: inout Desk, at now: Duration) {
  desk.answer(question: 0, choice: 0, at: now)
  desk.answer(question: 1, choice: 1, at: now)
  desk.answer(question: 2, choice: 0, at: now)
  desk.answer(question: 2, choice: 2, at: now)
  desk.answer(question: 3, choice: 1, at: now)
}

/// The answered desk, sent at 240 s.
private func sentDesk() -> Desk {
  var desk = answeredDesk()
  desk.askToSend(at: ms(230_000))
  desk.send(at: ms(240_000))
  return desk
}

struct DeskStoryTests {
  @Test
  func `the desk opens on Noor's report with nothing noted, answered or done`() {
    let desk = Desk()

    expectNoDifference(desk.place(at: .zero), Place(row: .student(.noor), page: .report))
    expectNoDifference(
      desk.pages(for: .noor, at: .zero), [.report, .run, .program, .data])
    expectNoDifference(desk.toMark(at: .zero), [.noor, .caleb, .ilse, .dev, .tove])
    expectNoDifference(desk.returned(at: .zero), [.amara, .jonas, .priya, .bram])
    expectNoDifference(
      desk.toMark(at: .zero).map { desk.pileWords(for: $0, at: .zero) },
      [
        "stopped · not read", "ran · not read", "ran · 3 notes", "second try to come",
        "ran · not read",
      ]
    )
    expectNoDifference(
      desk.checklist(for: .noor, at: .zero),
      [
        DeskPhase(
          title: "Read",
          steps: [ChecklistStep("Report", .active), ChecklistStep("Margin note", .todo)]
        ),
        DeskPhase(
          title: "Run",
          steps: [
            ChecklistStep("Run draw.py", .blocked, detail: "Stops after 3 of 5"),
            ChecklistStep("Second try", .todo),
          ]
        ),
        DeskPhase(
          title: "Decide",
          steps: [
            ChecklistStep("Four questions", .todo),
            ChecklistStep("Send it back", .todo),
          ]
        ),
      ]
    )
    expectNoDifference(desk.strip(for: .noor, at: .zero), .brief)
    expectNoDifference(desk.picture(for: .noor, at: .zero), .unfinished)
    expectNoDifference(desk.busyUntil, .zero)
  }

  @Test
  func `asking brings a reply after 4 s and the file from 6 s to 10 s`() {
    var desk = Desk()
    desk.open(.run, at: ms(70_000))
    desk.open(.report, at: ms(80_000))
    desk.saveNote(quote: "five steps", text: "Why five?", at: ms(80_000))
    expectNoDifference(desk.pileWords(for: .noor, at: ms(80_000)), "stopped · 1 note")
    desk.open(.run, at: ms(120_000))
    desk.fillDraft(at: ms(125_000))
    expectNoDifference(desk.draft(for: .noor), Content.request)
    // A press is kept at the whole 20 ms below it.
    desk.sendDraft(at: ms(130_019))

    expectNoDifference(desk.requestTime(for: .noor), ms(130_000))
    expectNoDifference(desk.draft(for: .noor), "")
    expectNoDifference(desk.canAsk(.noor, at: ms(130_000)), false)
    expectNoDifference(desk.status(for: .noor, at: ms(130_000)), .askedAgain)
    expectNoDifference(desk.busyUntil, ms(140_000))
    expectNoDifference(desk.strip(for: .noor, at: ms(133_999)), .reading)
    expectNoDifference(desk.messages(with: .noor, at: ms(133_999)).count, 2)
    expectNoDifference(
      desk.messages(with: .noor, at: ms(134_000)).map(\.text),
      [Content.question, Content.request, Content.reply]
    )
    expectNoDifference(
      desk.messages(with: .noor, at: ms(134_000)).map { LabClock.string($0.time) },
      ["15:12", "15:21", "15:21"]
    )
    expectNoDifference(
      [134_000, 135_999, 136_000, 136_199, 136_200, 139_999, 140_000].map {
        desk.strip(for: .noor, at: ms($0))
      },
      [
        .answered, .answered, .uploading(step: 0), .uploading(step: 0),
        .uploading(step: 1), .uploading(step: 19), .here,
      ]
    )
    expectNoDifference(desk.secondTryTime(for: .noor, at: ms(139_999)), nil)
    expectNoDifference(desk.secondTryTime(for: .noor, at: ms(140_000)), ms(140_000))
    expectNoDifference(desk.status(for: .noor, at: ms(140_000)), .toRun)
    expectNoDifference(desk.program(for: .noor, at: ms(139_999)), Content.firstTry)
    expectNoDifference(desk.program(for: .noor, at: ms(140_000)), Content.secondTry)
    // The teacher is on Run and sees it come.
    expectNoDifference(desk.notice(at: ms(140_000)), nil)
  }

  @Test
  func `a second run prints a line every 300 ms and is over at 2.1 s`() {
    var desk = Desk()
    desk.open(.run, at: ms(120_000))
    desk.fillDraft(at: ms(125_000))
    desk.sendDraft(at: ms(130_000))
    expectNoDifference(desk.canRun(.noor, at: ms(139_999)), false)
    desk.runSecondTry(at: ms(185_030))

    expectNoDifference(
      [185_020, 185_319, 185_320, 186_820, 187_119, 187_120].map {
        desk.printed(for: .noor, at: ms($0)).lines.count
      },
      [0, 0, 1, 6, 6, 7]
    )
    expectNoDifference(desk.printed(for: .noor, at: ms(187_119)).isRunning, true)
    expectNoDifference(desk.printed(for: .noor, at: ms(187_120)).isRunning, false)
    expectNoDifference(desk.printed(for: .noor, at: ms(187_120)).run, 2)
    expectNoDifference(desk.strip(for: .noor, at: ms(187_119)), .running)
    expectNoDifference(
      desk.strip(for: .noor, at: ms(187_120)),
      .ended(Content.secondRunEnded)
    )
    expectNoDifference(desk.status(for: .noor, at: ms(187_119)), .toRun)
    expectNoDifference(desk.status(for: .noor, at: ms(187_120)), .ran)
    expectNoDifference(desk.picture(for: .noor, at: ms(187_119)), .unfinished)
    expectNoDifference(desk.picture(for: .noor, at: ms(187_120)), .skerryPoint)
    expectNoDifference(desk.runReachedEnd(for: .noor, at: ms(187_119)), false)
    expectNoDifference(desk.runReachedEnd(for: .noor, at: ms(187_120)), true)
    expectNoDifference(desk.pages(for: .noor, at: ms(187_119)).contains(.changes), false)
    expectNoDifference(desk.pages(for: .noor, at: ms(187_120)).contains(.changes), true)
    expectNoDifference(desk.canRun(.noor, at: ms(188_000)), false)
    expectNoDifference(desk.busyUntil, ms(187_120))
  }

  @Test
  func `the four answers open the confirm with three files and the drafted letter`() {
    var desk = answeredDesk()

    expectNoDifference(desk.place(at: ms(210_000)).part, .questions)
    expectNoDifference(desk.answers(for: .noor), [[0], [1], [0, 2], [1]])
    expectNoDifference(desk.answered(for: .noor), 4)
    expectNoDifference(desk.letter(for: .noor, at: ms(210_000)), Content.letter)
    expectNoDifference(
      desk.tickedFiles(for: .noor, at: ms(210_000)),
      [.report, .output, .picture]
    )
    expectNoDifference(
      SentFile.allCases.map { desk.label(of: $0, for: .noor, at: ms(210_000)) },
      [
        "The report", "What run 2 printed", "The picture of Skerry Point",
        "What changed in draw.py",
      ]
    )
    expectNoDifference(
      desk.tickedFiles(for: .noor, at: ms(210_000)).map {
        desk.name(of: $0, for: .noor, at: ms(210_000))
      },
      ["report.md", "run-2.txt", "skerry-point.png"]
    )
    desk.askToSend(at: ms(230_000))
    expectNoDifference(desk.isConfirming, true)
    expectNoDifference(desk.place(at: ms(230_000)).part, .goesBack)
    expectNoDifference(
      desk.confirmQuestion(for: .noor, isNarrow: false, at: ms(230_000)),
      "Send Pass, 3 files and the letter to Noor?"
    )
    expectNoDifference(
      desk.confirmQuestion(for: .noor, isNarrow: true, at: ms(230_000)),
      "Send Pass and 3 files to Noor?"
    )
  }

  @Test
  func `the third file of the first sending fails at 3.12 s and Retry sends it`() {
    var desk = sentDesk()

    expectNoDifference(desk.canEdit(.noor), false)
    expectNoDifference(desk.isConfirming, false)
    expectNoDifference(
      [240_000, 241_200, 242_400, 243_060, 243_120].map { states(desk, at: $0) },
      [
        [.uploading(step: 0), .waiting, .waiting],
        [.sent, .uploading(step: 0), .waiting],
        [.sent, .sent, .uploading(step: 0)],
        [.sent, .sent, .uploading(step: 11)],
        [.sent, .sent, .failed(step: 12)],
      ]
    )
    expectNoDifference(desk.sendingUntil, ms(243_120))
    expectNoDifference(desk.hasFailedFile(.noor, at: ms(243_120)), true)
    // On Mark and return the row says it, and no toast.
    expectNoDifference(desk.notice(at: ms(243_120)), nil)
    expectNoDifference(desk.status(for: .noor, at: ms(243_120)), .ran)
    expectNoDifference(states(desk, at: 300_000).last, .failed(step: 12))

    desk.retry(at: ms(250_000))
    expectNoDifference(desk.sendingUntil, ms(251_800))
    expectNoDifference(
      [250_000, 251_199, 251_200].map { states(desk, at: $0).last },
      [.uploading(step: 0), .uploading(step: 19), .sent]
    )
    expectNoDifference(desk.isReturned(.noor, at: ms(251_799)), false)
    expectNoDifference(desk.place(at: ms(251_799)).student, .noor)
  }

  @Test
  func `after the letter the desk shows Caleb and Noor is returned`() {
    var desk = sentDesk()
    desk.retry(at: ms(250_000))
    let after = ms(251_800)

    expectNoDifference(desk.place(at: after), Place(row: .student(.caleb), page: .report))
    expectNoDifference(desk.toMark(at: after), [.caleb, .ilse, .dev, .tove])
    expectNoDifference(desk.returned(at: after), [.amara, .jonas, .priya, .bram, .noor])
    expectNoDifference(desk.status(for: .noor, at: after), .returned(.pass))
    // A header has the time the work went back.
    expectNoDifference(desk.returnedTime(for: .noor, at: ms(251_799)), nil)
    expectNoDifference(desk.returnedTime(for: .noor, at: after), after)
    expectNoDifference(
      desk.returnedTime(for: .amara, at: after).map(LabClock.string),
      "15:01"
    )
    expectNoDifference(desk.status(for: .noor, at: after).words, "returned · Pass")
    expectNoDifference(desk.notice(at: after)?.text, "Sent to Noor")
    expectNoDifference(desk.notice(at: ms(253_999))?.text, "Sent to Noor")
    expectNoDifference(desk.notice(at: ms(254_000)), nil)
    expectNoDifference(desk.checklist(for: .noor, at: after), [])
    expectNoDifference(desk.strip(for: .noor, at: after), nil)
    expectNoDifference(desk.pages(for: .noor, at: after), [.report])

    // Noor's work is now only to read.
    desk.toggleReturned()
    desk.choose(.student(.noor), at: ms(260_000))
    desk.openMark(at: ms(261_000))
    desk.setDraft("One more thing", at: ms(261_000))
    desk.sendDraft(at: ms(261_000))
    expectNoDifference(
      desk.place(at: ms(261_000)),
      Place(row: .student(.noor), page: .report)
    )
    expectNoDifference(desk.messages(with: .noor, at: ms(261_000)).count, 3)
    expectNoDifference(
      desk.saveNote(quote: "five steps", text: "Late", at: ms(261_000)),
      nil
    )
  }

  @Test
  func `removing the failed file sends the work without it`() {
    var desk = sentDesk()
    desk.removeFailed(at: ms(245_000))

    expectNoDifference(states(desk, at: 245_000), [.sent, .sent, .removed])
    expectNoDifference(desk.isReturned(.noor, at: ms(245_599)), false)
    expectNoDifference(desk.isReturned(.noor, at: ms(245_600)), true)
    expectNoDifference(
      desk.notice(at: ms(245_600))?.text,
      "Sent to Noor, without skerry-point.png"
    )
  }

  @Test
  func `a fourth file goes on after the failed one and Retry waits for it`() {
    var desk = answeredDesk()
    desk.toggleFile(.changes, at: ms(220_000))
    desk.askToSend(at: ms(230_000))
    desk.send(at: ms(240_000))

    expectNoDifference(
      states(desk, at: 243_120),
      [.sent, .sent, .failed(step: 12), .uploading(step: 0)]
    )
    desk.retry(at: ms(243_500))
    expectNoDifference(states(desk, at: 244_319)[2], .waiting)
    expectNoDifference(
      states(desk, at: 244_320),
      [.sent, .sent, .uploading(step: 0), .sent]
    )
    expectNoDifference(desk.isReturned(.noor, at: ms(246_119)), false)
    expectNoDifference(desk.isReturned(.noor, at: ms(246_120)), true)
  }

  @Test
  func `with no file ticked only the letter's 0.6 s pass and nothing fails`() {
    var desk = answeredDesk()
    for file in [SentFile.report, .output, .picture] {
      desk.toggleFile(file, at: ms(220_000))
    }
    desk.askToSend(at: ms(230_000))
    expectNoDifference(
      desk.confirmQuestion(for: .noor, isNarrow: false, at: ms(230_000)),
      "Send Pass, no files and the letter to Noor?"
    )
    expectNoDifference(
      desk.confirmQuestion(for: .noor, isNarrow: true, at: ms(230_000)),
      "Send Pass and no files to Noor?"
    )
    desk.send(at: ms(240_000))

    expectNoDifference(states(desk, at: 240_000), [])
    expectNoDifference(desk.isReturned(.noor, at: ms(240_599)), false)
    expectNoDifference(desk.isReturned(.noor, at: ms(240_600)), true)
    expectNoDifference(desk.notice(at: ms(240_600))?.text, "Sent to Noor")
  }

  @Test
  func `cancelling the confirm sends nothing and returns to the questions`() {
    var desk = answeredDesk()
    desk.askToSend(at: ms(230_000))
    desk.cancelSend(at: ms(231_000))

    expectNoDifference(desk.isConfirming, false)
    expectNoDifference(desk.place(at: ms(231_000)).part, .questions)
    expectNoDifference(desk.canEdit(.noor), true)
    desk.send(at: ms(232_000))
    expectNoDifference(desk.outgoing(for: .noor, at: ms(232_000)), [])
  }

  @Test
  func `the confirm does not open before all four are answered`() {
    var desk = Desk()
    desk.openMark(at: ms(10_000))
    desk.answer(question: 0, choice: 1, at: ms(11_000))
    desk.answer(question: 0, choice: 2, at: ms(12_000))
    desk.answer(question: 2, choice: 3, at: ms(13_000))
    desk.answer(question: 2, choice: 3, at: ms(14_000))
    desk.askToSend(at: ms(15_000))

    expectNoDifference(desk.answers(for: .noor), [[2], [], [], []])
    expectNoDifference(desk.firstUnanswered(for: .noor), 1)
    expectNoDifference(desk.isConfirming, false)
    expectNoDifference(desk.letter(for: .noor, at: ms(15_000)), "Dear Noor,")
  }

  @Test
  func `the first sending with three files is the one that fails`() {
    var desk = answeredDesk()
    desk.toggleFile(.picture, at: ms(220_000))
    desk.askToSend(at: ms(230_000))
    desk.send(at: ms(240_000))
    desk.choose(.student(.caleb), at: ms(250_000))
    desk.openMark(at: ms(250_000))
    answer(&desk, at: ms(250_000))
    desk.askToSend(at: ms(250_000))
    desk.send(at: ms(250_000))

    expectNoDifference(
      desk.outgoing(for: .caleb, at: ms(253_120)).map(\.state),
      [.sent, .sent, .failed(step: 12)]
    )
  }

  @Test
  func `choosing Dev during a sending keeps Dev when it ends`() {
    var desk = answeredDesk()
    desk.toggleFile(.picture, at: ms(220_000))
    desk.askToSend(at: ms(230_000))
    desk.send(at: ms(240_000))
    desk.choose(.student(.dev), at: ms(241_000))

    expectNoDifference(desk.place(at: ms(243_000)).student, .dev)
    expectNoDifference(desk.toMark(at: ms(243_000)), [.caleb, .ilse, .dev, .tove])
    expectNoDifference(desk.notice(at: ms(243_000))?.text, "Sent to Noor")
  }

  @Test
  func `a file that fails out of sight is told and waits for the teacher`() {
    var desk = sentDesk()
    desk.choose(.student(.dev), at: ms(241_000))

    expectNoDifference(
      desk.notice(at: ms(243_120))?.text,
      "Not everything reached Noor"
    )
    expectNoDifference(desk.notice(at: ms(248_319))?.isFailure, true)
    expectNoDifference(desk.notice(at: ms(248_320)), nil)
    expectNoDifference(desk.status(for: .noor, at: ms(300_000)), .notAllSent)
    desk.choose(.student(.noor), at: ms(300_000))
    desk.openMark(at: ms(301_000))
    expectNoDifference(desk.place(at: ms(301_000)).part, .goesBack)
    expectNoDifference(states(desk, at: 301_000).last, .failed(step: 12))
    desk.retry(at: ms(302_000))
    expectNoDifference(desk.isReturned(.noor, at: ms(303_800)), true)
  }

  @Test
  func `a sending that ends on another page of Noor's shows her report`() {
    var desk = answeredDesk()
    desk.toggleFile(.picture, at: ms(220_000))
    desk.askToSend(at: ms(230_000))
    desk.send(at: ms(240_000))
    desk.open(.run, at: ms(241_000))

    expectNoDifference(desk.place(at: ms(242_999)).page, .run)
    expectNoDifference(
      desk.place(at: ms(243_000)),
      Place(row: .student(.noor), page: .report)
    )
  }

  @Test
  func `a second try that comes out of sight is told once it is here`() {
    var desk = Desk()
    desk.setDraft("Try Skerry Point", at: ms(60_000))
    desk.sendDraft(at: ms(60_000))
    desk.choose(.student(.caleb), at: ms(61_000))

    expectNoDifference(desk.notice(at: ms(69_999)), nil)
    expectNoDifference(desk.notice(at: ms(70_000))?.text, "Noor's second try is here")
    expectNoDifference(desk.notice(at: ms(72_199))?.isFailure, false)
    expectNoDifference(desk.notice(at: ms(72_200)), nil)
    expectNoDifference(desk.status(for: .noor, at: ms(70_000)), .toRun)
    expectNoDifference(desk.place(at: ms(70_000)).student, .caleb)
  }

  @Test
  func `the notice of a second try is over once the person's run has shown`() {
    var desk = Desk()
    desk.open(.run, at: ms(60_000))
    desk.fillDraft(at: ms(60_000))
    desk.sendDraft(at: ms(60_000))
    desk.open(.report, at: ms(61_000))
    desk.open(.program, at: ms(70_100))
    expectNoDifference(desk.notice(at: ms(70_100))?.text, "Noor's second try is here")
    desk.open(.run, at: ms(70_200))
    expectNoDifference(desk.notice(at: ms(70_200)), nil)
    desk.open(.report, at: ms(70_300))
    expectNoDifference(desk.notice(at: ms(70_300)), nil)
  }

  @Test
  func
    `a typed draft is kept for each person and messages after the request get no reply`()
  {
    var desk = Desk()
    desk.setDraft("Half a thought", at: ms(10_000))
    desk.choose(.student(.caleb), at: ms(11_000))
    expectNoDifference(desk.draft(for: .caleb), "")
    desk.choose(.student(.noor), at: ms(12_000))
    desk.fillDraft(at: ms(13_000))
    expectNoDifference(desk.draft(for: .noor), "Half a thought")
    desk.sendDraft(at: ms(14_000))
    desk.setDraft("Any luck?", at: ms(30_000))
    desk.sendDraft(at: ms(30_000))
    desk.setDraft("  ", at: ms(31_000))
    desk.sendDraft(at: ms(31_000))

    expectNoDifference(
      desk.messages(with: .noor, at: ms(60_000)).map(\.text),
      [Content.question, "Half a thought", Content.reply, "Any luck?"]
    )
    expectNoDifference(desk.requestTime(for: .noor), ms(14_000))
    desk.fillDraft(at: ms(60_000))
    expectNoDifference(desk.draft(for: .noor), "  ")
  }

  @Test
  func `n goes round those still to mark`() {
    var desk = Desk()
    var seen: [Student?] = []
    for second in 1...5 {
      desk.next(at: ms(second * 1_000))
      seen.append(desk.place(at: ms(second * 1_000)).student)
    }

    expectNoDifference(seen, [.caleb, .ilse, .dev, .tove, .noor])
  }

  @Test
  func `marking all five leaves the pile with nobody waiting`() {
    var desk = Desk()
    var time = 0
    for student in [Student.noor, .caleb, .ilse, .dev, .tove] {
      time += 10_000
      expectNoDifference(desk.place(at: ms(time)).student, student)
      desk.openMark(at: ms(time))
      answer(&desk, at: ms(time))
      for file in desk.tickedFiles(for: student, at: ms(time)) {
        desk.toggleFile(file, at: ms(time))
      }
      desk.askToSend(at: ms(time))
      desk.send(at: ms(time))
    }
    let after = ms(time + 600)

    expectNoDifference(desk.place(at: after), Place(row: .returned, page: .pile))
    expectNoDifference(desk.toMark(at: after), [])
    expectNoDifference(
      desk.returned(at: after),
      [.amara, .jonas, .priya, .bram, .noor, .caleb, .ilse, .dev, .tove]
    )
    expectNoDifference(desk.pileRows(at: after), [.returned])
    expectNoDifference(desk.nextStudent(after: .returned, at: after), nil)
  }

  @Test
  func `Dev was asked before the demo and his trace leads to the first try`() {
    var desk = Desk()
    desk.choose(.student(.dev), at: ms(10_000))
    desk.open(.run, at: ms(11_000))

    expectNoDifference(
      desk.strip(for: .dev, at: ms(11_000)),
      .asked(Content.devWasAsked)
    )
    expectNoDifference(desk.status(for: .dev, at: ms(11_000)), .secondTryToCome)
    expectNoDifference(desk.canAsk(.dev, at: ms(11_000)), false)
    expectNoDifference(desk.messages(with: .dev, at: ms(11_000)), [])
    desk.showFrame(at: ms(12_000))
    expectNoDifference(
      desk.place(at: ms(12_000)),
      Place(row: .student(.dev), page: .program, line: 23)
    )
    desk.back(at: ms(13_000))
    desk.chooseFrame(1, at: ms(14_000))
    desk.open(.run, at: ms(14_000))
    desk.showFrame(at: ms(15_000))
    expectNoDifference(desk.place(at: ms(15_000)).line, 31)
  }

  @Test
  func `a frame shows the first try's line after the second try has come`() {
    var desk = Desk()
    desk.open(.run, at: ms(10_000))
    desk.fillDraft(at: ms(10_000))
    desk.sendDraft(at: ms(10_000))
    desk.showFrame(at: ms(25_000))

    expectNoDifference(desk.program(for: .noor, at: ms(25_000)), Content.firstTry)
    desk.open(.run, at: ms(26_000))
    desk.open(.program, at: ms(27_000))
    expectNoDifference(desk.program(for: .noor, at: ms(27_000)), Content.secondTry)
  }

  @Test
  func `the pages turn and Escape steps back towards the pile`() {
    var desk = Desk()
    desk.turnPage(by: -1, at: ms(1_000))
    expectNoDifference(desk.place(at: ms(1_000)).page, .report)
    desk.turnPage(by: 1, at: ms(2_000))
    expectNoDifference(desk.place(at: ms(2_000)).page, .run)
    expectNoDifference(desk.checklist(for: .noor, at: ms(2_000))[0].done, 1)
    desk.openMark(at: ms(3_000))
    desk.turnPage(by: 1, at: ms(4_000))
    expectNoDifference(desk.place(at: ms(4_000)).part, .goesBack)
    var pages: [Page] = []
    for second in 5...8 {
      desk.back(at: ms(second * 1_000))
      pages.append(desk.place(at: ms(second * 1_000)).page)
    }

    expectNoDifference(pages, [.run, .report, .pile, .pile])
    desk.choose(.student(.caleb), at: ms(9_000))
    expectNoDifference(desk.place(at: ms(9_000)).page, .pile)
  }

  @Test
  func `a newer toast takes the place of an older one for good`() {
    var desk = Desk()
    desk.open(.run, at: ms(1_000))
    desk.fillDraft(at: ms(1_500))
    desk.sendDraft(at: ms(2_000))
    desk.choose(.student(.caleb), at: ms(3_000))
    desk.openMark(at: ms(4_000))
    answer(&desk, at: ms(5_000))
    desk.askToSend(at: ms(6_000))
    desk.send(at: ms(8_000))
    desk.next(at: ms(9_000))

    expectNoDifference(
      [11_120, 12_000, 14_199, 14_200, 16_319].map { desk.notice(at: ms($0))?.text },
      [
        "Not everything reached Caleb", "Noor's second try is here",
        "Noor's second try is here", nil, nil,
      ]
    )
  }

  @Test
  func `what was sent keeps its files, words and letter when the run ends after it`() {
    var desk = Desk()
    desk.open(.run, at: ms(500))
    desk.fillDraft(at: ms(700))
    desk.sendDraft(at: ms(1_000))
    desk.openMark(at: ms(1_500))
    answer(&desk, at: ms(2_000))
    desk.open(.run, at: ms(10_500))
    desk.runSecondTry(at: ms(11_000))
    desk.openMark(at: ms(11_200))
    desk.askToSend(at: ms(11_400))
    desk.send(at: ms(11_600))
    let after = ms(13_100)

    expectNoDifference(desk.runReachedEnd(for: .noor, at: after), true)
    expectNoDifference(desk.tickedFiles(for: .noor, at: after), [.report, .output])
    expectNoDifference(desk.isEnabled(.picture, for: .noor, at: after), false)
    expectNoDifference(
      desk.label(of: .output, for: .noor, at: after), "What run 1 printed")
    expectNoDifference(desk.name(of: .output, for: .noor, at: after), "run-1.txt")
    expectNoDifference(desk.letter(for: .noor, at: after), "Dear Noor,")
  }

  @Test
  func `an answer taken back under the confirm keeps the work from going`() {
    var desk = answeredDesk()
    desk.askToSend(at: ms(230_000))
    desk.answer(question: 2, choice: 0, at: ms(231_000))
    desk.answer(question: 2, choice: 2, at: ms(231_000))
    desk.send(at: ms(232_000))

    expectNoDifference(desk.outgoing(for: .noor, at: ms(232_000)), [])
    expectNoDifference(desk.canEdit(.noor), true)
  }

  @Test
  func `a and r are off away from Noor's Run page`() {
    var desk = Desk()
    desk.fillDraft(at: ms(1_000))
    expectNoDifference(desk.canAsk(.noor, at: ms(1_000)), false)
    expectNoDifference(desk.draft(for: .noor), "")

    desk.open(.run, at: ms(2_000))
    expectNoDifference(desk.canAsk(.noor, at: ms(2_000)), true)
    desk.fillDraft(at: ms(3_000))
    desk.sendDraft(at: ms(4_000))
    desk.openMark(at: ms(20_000))
    expectNoDifference(desk.canRun(.noor, at: ms(20_000)), false)
    desk.runSecondTry(at: ms(20_000))
    expectNoDifference(desk.printed(for: .noor, at: ms(30_000)).run, 1)

    desk.open(.run, at: ms(31_000))
    expectNoDifference(desk.canRun(.noor, at: ms(31_000)), true)
  }

  @Test
  func `choosing from the narrow pile does not count a report as read`() {
    var desk = Desk()
    desk.back(at: ms(1_000))
    desk.choose(.student(.caleb), at: ms(2_000))
    desk.open(.run, at: ms(3_000))

    expectNoDifference(desk.place(at: ms(3_000)).page, .run)
    expectNoDifference(desk.pileWords(for: .caleb, at: ms(3_000)), "ran · not read")
  }

  @Test
  func `the changes scroll once they are there, to where the view says`() {
    var desk = Desk()
    desk.open(.run, at: ms(500))
    desk.fillDraft(at: ms(700))
    desk.sendDraft(at: ms(1_000))
    desk.scrollChanges(to: 8, at: ms(12_000))
    expectNoDifference(desk.changesOffset(for: .noor), 0)

    desk.runSecondTry(at: ms(13_000))
    desk.scrollChanges(to: 8, at: ms(15_100))
    expectNoDifference(desk.changesOffset(for: .noor), 8)
    desk.scrollChanges(to: 0, at: ms(16_000))
    expectNoDifference(desk.changesOffset(for: .noor), 0)
  }

  @Test
  func `the narrow Run keeps a place before the second run and another after it`() {
    var desk = Desk()
    desk.open(.run, at: ms(500))
    desk.fillDraft(at: ms(700))
    desk.sendDraft(at: ms(1_000))
    desk.scrollRun(to: 5, at: ms(2_000))
    desk.runSecondTry(at: ms(11_000))

    expectNoDifference(desk.runOffset(for: .noor, at: ms(13_099)), 5)
    expectNoDifference(desk.runOffset(for: .noor, at: ms(13_100)), 0)
    desk.scrollRun(to: 3, at: ms(14_000))
    expectNoDifference(desk.runOffset(for: .noor, at: ms(14_000)), 3)
    expectNoDifference(
      LabClock.string(desk.runTime(for: .noor, at: ms(13_099))), "15:06")
    expectNoDifference(desk.runTime(for: .noor, at: ms(13_100)), ms(11_000))
  }

  @Test
  func `a failure brings Goes back forward unless a part is chosen at that beat`() {
    var desk = sentDesk()
    desk.openPart(.letter, at: ms(241_000))
    expectNoDifference(desk.place(at: ms(243_119)).part, .letter)
    expectNoDifference(desk.place(at: ms(243_120)).part, .goesBack)

    desk.openPart(.letter, at: ms(243_120))
    expectNoDifference(desk.place(at: ms(243_120)).part, .letter)
  }

  @Test
  func `the returned stand in the order their work arrived`() {
    var desk = Desk()
    desk.choose(.student(.caleb), at: ms(1_000))
    desk.openMark(at: ms(1_000))
    answer(&desk, at: ms(2_000))
    desk.toggleFile(.picture, at: ms(3_000))
    desk.askToSend(at: ms(3_000))
    desk.send(at: ms(4_000))
    desk.choose(.student(.noor), at: ms(8_000))
    desk.openMark(at: ms(8_000))
    answer(&desk, at: ms(9_000))
    desk.askToSend(at: ms(9_000))
    desk.send(at: ms(10_000))

    expectNoDifference(
      desk.returned(at: ms(13_000)),
      [.amara, .jonas, .priya, .bram, .caleb, .noor]
    )
  }

  @Test
  func `a second try that arrives after the work went back says nothing`() {
    var desk = Desk()
    desk.open(.run, at: ms(1_000))
    desk.fillDraft(at: ms(1_500))
    desk.sendDraft(at: ms(2_000))
    desk.openMark(at: ms(3_000))
    answer(&desk, at: ms(4_000))
    desk.toggleFile(.report, at: ms(4_000))
    desk.toggleFile(.output, at: ms(4_000))
    desk.askToSend(at: ms(4_000))
    desk.send(at: ms(5_000))

    expectNoDifference(desk.isReturned(.noor, at: ms(5_600)), true)
    expectNoDifference(desk.notice(at: ms(12_000)), nil)
    desk.toggleReturned()
    desk.choose(.student(.noor), at: ms(13_000))
    desk.open(.run, at: ms(13_000))
    expectNoDifference(desk.canRun(.noor, at: ms(13_000)), false)
  }

  @Test
  func `leaving Run at the beat the file arrives needs no toast`() {
    var desk = Desk()
    desk.open(.run, at: ms(500))
    desk.fillDraft(at: ms(700))
    desk.sendDraft(at: ms(1_000))
    var earlier = desk
    desk.open(.report, at: ms(11_000))
    earlier.open(.report, at: ms(10_980))

    expectNoDifference(desk.notice(at: ms(11_000)), nil)
    expectNoDifference(
      earlier.notice(at: ms(11_000))?.text, "Noor's second try is here")
  }

  @Test
  func `the narrow pile's cursor goes to Returned with a person who was returned`() {
    var desk = sentDesk()
    desk.removeFailed(at: ms(245_000))
    desk.back(at: ms(245_100))
    desk.back(at: ms(245_100))
    desk.back(at: ms(245_100))
    var unfolded = desk
    unfolded.toggleReturned()

    expectNoDifference(
      desk.place(at: ms(245_599)), Place(row: .student(.noor), page: .pile))
    expectNoDifference(desk.place(at: ms(245_600)), Place(row: .returned, page: .pile))
    expectNoDifference(
      unfolded.place(at: ms(245_600)), Place(row: .student(.noor), page: .pile))
  }

  @Test
  func `a toggle for a file of a run that has not happened cannot be ticked`() {
    let desk = Desk()

    expectNoDifference(
      SentFile.allCases.map { desk.isEnabled($0, for: .noor, at: .zero) },
      [true, true, false, false]
    )
    expectNoDifference(
      SentFile.allCases.map { desk.isEnabled($0, for: .caleb, at: .zero) },
      [true, true, true, false]
    )
  }

  @Test
  func `a note can be changed, and deleting the last one reopens its step`() throws {
    var desk = Desk()
    let saved = desk.saveNote(quote: "five steps", text: "Why?", at: ms(1_000))
    let id = try #require(saved)
    desk.changeNote(id, text: "Why five?", at: ms(2_000))
    expectNoDifference(
      desk.notes(for: .noor),
      [Note(id: id, quote: "five steps", text: "Why five?")]
    )

    desk.deleteNote(id, at: ms(3_000))
    expectNoDifference(desk.notes(for: .noor), [])
    expectNoDifference(
      desk.checklist(for: .noor, at: ms(3_000))[0].steps[1],
      ChecklistStep("Margin note", .todo)
    )
  }

  @Test
  func `a letter the teacher typed in stays when the second run ends`() {
    var desk = Desk()
    desk.editLetter("Dear Noor, see me.", at: ms(500))
    desk.open(.run, at: ms(600))
    desk.fillDraft(at: ms(700))
    desk.sendDraft(at: ms(1_000))
    desk.runSecondTry(at: ms(11_000))

    expectNoDifference(desk.letter(for: .noor, at: ms(14_000)), "Dear Noor, see me.")
  }

  @Test
  func `the lab ends 41 minutes after the desk opens`() {
    expectNoDifference(LabClock.minutesLeft(at: .zero), 41)
    expectNoDifference(LabClock.minutesLeft(at: ms(2_459_999)), 1)
    expectNoDifference(LabClock.minutesLeft(at: ms(2_460_000)), nil)
  }
}
