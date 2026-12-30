# Muscle mix on Split Mix — design (small change)

## Intent
Split Mix says how sessions divide between splits. Show the same for muscles,
overall and per split, so gaps stand out ("who is missing calves on leg days?").

## Decided with Cem
- Split Mix gets tabs: `SPLITS | MUSCLES | BY SPLIT`.
- One time range shared by all three: All Time, or the last 1–12 weeks. A single
  button opens a spinning wheel under it; tapping again closes it.
- **Muscles:** every muscle ranked by share of counted sets, 0% ones included.
- **By Split:** pick one built-in split (Cardio and user-made ones aren't
  offered; the split buttons show on this tab only). Its own muscles always show,
  even at 0%; anything else trained on those days goes under ALSO HIT.
- Counting is `setsByMuscle`: 1 per main muscle, ½ per secondary, no cardio.
  Shares are of all counted sets, so they add up to about 100%.

## Approaches
- **A. Tabs in Split Mix (picked).** Same question as the split view.
- B. Advanced Metrics row — a tap deeper, away from the split version.
- C. Own History tile — near-copy of Split Mix on a full grid.

## My calls
- Weeks are rolling (1W = last 7 days, today included), not Sunday–Saturday,
  which would leave 1W nearly empty every Sunday.
- The screen opens on All Time, matching the History tile, which stays all time.
- Bars are accent, not trace hues: those mean "which split".
- Custom wheel (`BPWheel`): the system one brings its own grey look.
- By Split opens on the built-in trained most; its muscles are the user's edited
  list, or the shipped one if the split is hidden.

## Build steps
1. Range button and wheel, Muscles tab, tests. SE and Pro Max check.
2. By Split tab, tests. SE and Pro Max check.
