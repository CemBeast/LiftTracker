# Calendar: multi-session day cells — short design

**Intent.** On a day with more than one session (e.g. Pull then Chest/Back)
the calendar square should show every split's colour, not just the first.
Today the second session is a 4pt bottom stripe that's easy to miss, and a
third doesn't show at all.

**Goals.** Every session of the day visible in the square, in its true split
fill (hatch/dot textures included), with a count label.
**Non-goals.** Changing the day panel, the tile, or how splits are ranked.
**Anti-goal.** A cell so busy the day number can't be read.

**Approaches.**
- *Chosen:* clip the existing `SplitFillView` to wedge shapes — reuses the
  textured fills as-is, one `Shape` describes every layout.
- *Rejected:* redraw fills in one `Canvas` per cell — duplicates the
  texture code in `SplitFillView`.
- *Rejected:* keep the stripe and make it thicker — still unreadable past two.

**Decided (by the user).**
- 1 session: full fill, split token under the day number (unchanged).
- 2: diagonal halves, top-left→bottom-right cut. A = upper-right, B = lower-left.
- 3: three lines meeting at the centre — from the top-left corner, the
  top-right corner, and the bottom middle. A = top wedge, B = left, C = right.
- 4: lines from all four corners to the centre (an X). A top, B right,
  C bottom, D left.
- Order is chronological; A is the day's first session.
- Label `2×` / `3×` / `4×` replaces the token.
- 5+: the 4× layout with the first four sessions, labelled with the true
  count (`5×`).
- The bottom stripe is removed.

**Builder's calls.**
- Multi-session number + label sit on a small `BP.Color.base` chip with
  `textPrimary` text, since every cut meets behind them.
- CLAUDE.md gains a note: a multi-session square drops the token; the day
  panel's heading swatches carry them, one tap away.
