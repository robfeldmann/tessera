// The times of a sending.
private let fileTakes = Duration.milliseconds(1_200)
private let fileStep = Duration.milliseconds(60)
private let failingFile = 2
private let failingStep = 12
private let letterTakes = Duration.milliseconds(600)

extension Desk {
  // MARK: - The sending

  /// The files on their way or arrived, or none before the work is sent.
  func outgoing(for student: Student, at now: Duration) -> [Outgoing] {
    guard let sending = work(student).sending else {
      return []
    }
    let fails = hasFailingFile(sending)
    return sending.files.enumerated().map { index, attachment in
      let start = sending.since + startOfFile(index, fails: fails)
      let state: FileState =
        if fails && index == failingFile {
          failingState(sending, start: start, at: now)
        } else {
          state(from: start, at: now)
        }
      return Outgoing(file: attachment.file, name: attachment.name, state: state)
    }
  }

  /// Whether files or the letter are still to arrive.
  func isSending(_ student: Student, at now: Duration) -> Bool {
    work(student).sending != nil && !isReturned(student, at: now)
  }

  /// Whether a file waits for Retry or `×`.
  func hasFailedFile(_ student: Student, at now: Duration) -> Bool {
    guard let failure = failureTime(student), let sending = work(student).sending else {
      return false
    }
    return failure <= now && sending.retriedAt == nil && sending.removedAt == nil
  }

  private func state(from start: Duration, at now: Duration) -> FileState {
    if now < start {
      return .waiting
    }
    return now < start + fileTakes
      ? .uploading(step: steps(of: fileStep, in: now - start)) : .sent
  }

  private func failingState(
    _ sending: Sending,
    start: Duration,
    at now: Duration
  ) -> FileState {
    let failure = start + fileStep * failingStep
    if now < failure {
      return state(from: start, at: now)
    }
    if let removed = sending.removedAt, removed <= now {
      return .removed
    }
    if let retried = sending.retriedAt, retried <= now {
      return state(from: max(retried, queueEnd(sending)), at: now)
    }
    return .failed(step: failingStep)
  }

  /// The third file fails of the first sending in the demo that has three.
  private func hasFailingFile(_ sending: Sending) -> Bool {
    sending.files.count > failingFile
      && !Student.allCases.contains {
        work($0).sending.map {
          $0.files.count > failingFile && $0.since < sending.since
        } ?? false
      }
  }

  /// When the file at `index` starts, after the send: each follows the one before, and the
  /// one after the failed file starts when that one stops.
  private func startOfFile(_ index: Int, fails: Bool) -> Duration {
    let whole = fileTakes * index
    return fails && index > failingFile
      ? whole - fileTakes + fileStep * failingStep : whole
  }

  /// When the last file of the first round is through, or has failed.
  func queueEnd(_ sending: Sending) -> Duration {
    let count = sending.files.count
    let fails = hasFailingFile(sending)
    if count == 0 {
      return sending.since
    }
    let last = count - 1
    let takes =
      fails && last == failingFile ? fileStep * failingStep : fileTakes
    return sending.since + startOfFile(last, fails: fails) + takes
  }

  /// The name of the failed file the teacher took off, or `nil` while it is part of the
  /// sending.
  func nameLeftOut(of sending: Sending) -> String? {
    sending.removedAt == nil ? nil : sending.files[failingFile].name
  }

  func failureTime(_ student: Student) -> Duration? {
    guard let sending = work(student).sending, hasFailingFile(sending) else {
      return nil
    }
    return sending.since + startOfFile(failingFile, fails: true) + fileStep * failingStep
  }

  /// When the letter of a sending is through and the work counts as returned; `nil` before
  /// it is sent, and while a failed file waits for the teacher.
  func arrivalTime(_ student: Student) -> Duration? {
    guard let sending = work(student).sending else {
      return nil
    }
    let filesDone: Duration
    if !hasFailingFile(sending) {
      filesDone = queueEnd(sending)
    } else if let removed = sending.removedAt {
      filesDone = max(removed, queueEnd(sending))
    } else if let retried = sending.retriedAt {
      filesDone = max(retried, queueEnd(sending)) + fileTakes
    } else {
      return nil
    }
    return filesDone + letterTakes
  }
}
