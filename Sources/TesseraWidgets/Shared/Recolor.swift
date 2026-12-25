import TesseraCore
import TesseraTerminalCore

/// Gives the cells already drawn under it the style of one role and keeps their glyphs,
/// whatever colours their own views gave them: content that is in sight and not current.
///
/// It is drawn after the view it recolours, in a later place over the same cells, and it
/// fills what it is proposed. No fill is left under it: a shape that its fill alone would
/// show draws as it does without one (``Style/fillEnd``). A glyph two cells wide follows
/// its first cell, links stay, and it takes no press and no focus.
package struct Recolor: _BlankLeafView {
  private let role: StyleRole

  package init(_ role: StyleRole) {
    self.role = role
  }

  package func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  package func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.restyle(environment.styleRoles[role])
  }
}
