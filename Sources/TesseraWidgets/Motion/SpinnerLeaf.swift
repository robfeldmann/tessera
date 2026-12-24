import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The frame of a spinner at the time it is drawn, and the word that follows it, if any.
///
/// It is as wide in every frame, so a frame that changes draws it again without measuring
/// or placing anything, and it keeps that width however little it is offered: a row short of
/// room shortens what stands beside it. Only ``SpinnerFrames/dots``, three cells wide, draws
/// ``SpinnerFrames/braille`` in less. It asks to be drawn again at each frame of its set,
/// except on a surface that moves a spinner itself. Where motion is reduced it keeps the
/// first frame and asks for nothing.
struct _SpinnerLeaf: _TickingLeaf, Equatable {
  typealias Body = Never

  let frames: SpinnerFrames
  /// The role the frame and the word draw in.
  let role: StyleRole
  /// The word after the frame and its gap, one cell per character.
  var word: String?

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let glyph = fitted(proposal.width).frame(0, in: environment.charset)
    let mark = glyph.endsInGap ? glyph.cells - 1 : glyph.cells
    // The word starts after the gap, which a Nerd Font glyph holds and another one needs.
    let columns =
      word.map { glyph.cells + (glyph.endsInGap ? 0 : 1) + $0.count } ?? mark
    return TerminalSize(columns: columns, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let frames = fitted(region.bounds.size.columns)
    let glyph = frames.currentFrame(in: environment)
    let style = environment.defaultStyle.merging(environment.styleRoles[role])
    region.write(glyph.text, at: TerminalPosition(column: 0, row: 0), style: style)
    guard let word else {
      return
    }
    var column = glyph.cells
    if !glyph.endsInGap {
      region.write(" ", at: TerminalPosition(column: column, row: 0), style: style)
      column += 1
    }
    region.write(word, at: TerminalPosition(column: column, row: 0), style: style)
  }

  /// The set that draws in `columns`: ``SpinnerFrames/braille`` where the three cells of
  /// ``SpinnerFrames/dots`` do not fit.
  private func fitted(_ columns: Int?) -> SpinnerFrames {
    guard frames == .dots, let columns, columns < 3 else {
      return frames
    }
    return .braille
  }

  func tickRequirement(
    state: Void, size: TerminalSize, environment: EnvironmentValues
  ) -> TickRequirement {
    fitted(size.columns).tickRequirement(in: environment)
  }
}

extension SpinnerFrames {
  /// The frame a spinner of this set draws now: the first where motion is reduced.
  func currentFrame(in environment: EnvironmentValues) -> Glyph {
    environment.reducesMotion
      ? frame(0, in: environment.charset)
      : frame(at: environment.now, in: environment.charset)
  }

  /// When a spinner of this set that is in sight is to be drawn again.
  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    TickRequirement.every(interval(in: environment.charset)).decorative(in: environment)
  }
}
