# Exercise audit & catalog backlog

Started 2026-12-10. Results of the catalog audit (one research agent per
`MuscleGroup`) plus catalog follow-ups. Strike an item off by deleting it in
the commit that does it.

## To do

1. **Tempo on custom exercises (weighted only).** Built-in lifts get the
   Standard / Slow / Paused axis from `Movement.addingTempo()`, which is only
   applied in `MovementCatalog.all`. Custom movements (`vm.customMovements`,
   `exercises.json`) skip that path, so they never offer tempo. Give every
   custom movement whose set type is **weighted** (`.external`) the tempo
   toggle — bodyweight and timed customs stay without it, same rule as the
   catalog. Likely shape: run customs through `addingTempo()` where
   `vm.library` assembles catalog + custom (not when saving, so
   `exercises.json` stays axis-free and the rule can change later). Tempo's
   default is Standard and omitted from the key, so already-logged custom
   history keeps its ids.

## Audit findings (2026-12-10)

Scope: 64 movements → 1,790 variants; 670 once Slow/Paused tempo is set
aside (tempo is uniform and wasn't audited). Every flagged name below was
checked against a dump of the real resolved variants. Nothing here is
built yet. Each item needs Cem's yes/no.

**Source caveat.** ExRx returned HTTP 403 to every agent, so ExRx claims
come from search snippets and URL paths, not the full pages. Most of the
"Nippard ranks it S-tier" claims come from write-ups of his rankings
(BarBend, FitnessVolt), not the videos themselves. The peer-reviewed links
(PubMed/PMC) and the ACE/NSCA pages are the solid ones.

**History safety.** Gating a combo off hides it from the picker only:
already-logged entries keep their key and still show in History. A rename
changes the catalog name, but logged entries carry a name snapshot, so old
sessions keep the old name unless we rewrite snapshots the way
`updateCustomMovement` does.

### A + B — done 2026-12-10

Gated off every combination in A (1,790 → 1,641 variants; tempo included)
and fixed B's credit. Pinned in `ExerciseAuditTests`. Calls made along the way:

- **Timed** is now offered on *bodyweight* core lifts only; `Movement.holds`
  covers the exceptions (crunch machine, toes-to-bar, sit-up never).
- **Which key survives.** Where the hidden combo was impossible, people
  logging it were doing the real lift, so that lift keeps the key:
  "Standing Leg Curl", "Leaning Cable Lateral Raise" (one arm, unsaid),
  "Cable Rear Delt Fly" (now means the standing reverse crossover).
  The two-hand landmine row was a real (T-bar) lift, so Meadows takes the
  single-arm key instead and reads **"Single-Arm Meadows Row"** — the
  prefix can't be dropped without an engine change.
- Machine row: one home, "Seated Machine Row". Logged "Chest-Supported
  Machine Bent-Over Row" history stays under its old key, unmerged.
- `Movement.coPrimary` added (deadlift → glutes, good morning →
  hamstrings) instead of promoting on every option.
- Machine dips promote triceps but stay filed under chest. Hammer curl
  left as is (forearms secondary). Erectors stay secondary on deadlifts.
- Scapular Pull-Up re-filed under lats (traps secondary).
- Muscles are snapshotted into each logged entry, so B and the scapular
  move count from the next session on. Old sessions keep their credit.

### C–F — done 2026-12-10

64 → 68 movements, 1,641 → 1,650 variants (tempo included). Pinned in
`ExerciseAuditFollowUpTests`. Engine additions: `Choice.rewrite` (swaps a
phrase in the finished name, e.g. Captain's Chair for "Hanging") and a
load-time name refresh (`Variant.withCatalogName`). Renamed catalog lifts
now read under their new name in old sessions and templates too, when
the key is unchanged. Muscles stay frozen.

- **New movements:** High Row, Rear Delt Row, JM Press, Bicycle Crunch.
- **New options:** Bodyweight Calf Raise, Tricep Dip (upright), Bayesian
  curl, Reverse Crunch, Split Squat, Dumbbell/Kettlebell Squat (hanging) +
  plié, Machine Back Extension, Cable/Dumbbell Leg Curl, Pendlay Row, Wide
  neutral bar (pulldown + row), Reverse-Grip Bench, B-Stance + Bodyweight
  Hip Thrust, Incline Dumbbell Shrug, Machine Tricep Extension; single-arm
  machine OHP / machine lateral raise / cable + machine rear delt fly /
  D-handle straight-arm pulldown.
- **Renames keep their keys:** Leg Press / Smith Calf Raise, Machine Chest
  Press, High-to-Low / Low-to-High Crossover, Captain's Chair Leg/Knee
  Raise, Behind-the-Back Wrist Curl, Chest-Supported … Row, Seated Barbell
  Overhead Press, Cable Glute Kickback; Machine Bicep Curl and Cable Tricep
  Kickback are now the single machine/one-arm lift.
- **Removed:** Band ad/abduction (both, not just abduction: same unloggable
  load), rope pulldown, KB press except single-arm standing.

**Not done, deliberately:**
- *Smith behind-the-neck seated only, machine single-arm pulldown, Zercher
  standard stance only.* Each needs an OR gate, or would gate out lifts
  that have no position axis (belt/pendulum squats). Revisit if `Gate`
  ever grows OR.
- *Seal Row as its own name.* Barbell chest-supported reads "Chest-Supported
  Row".
- *Hip thrust single-leg machine vs Smith:* left as is (machine real, Smith
  awkward).
- *Cable Pullover:* kept as the lying version.
- *Cable Pull-Through (Straight Bar):* suffix is the house style.
- *Hyperextension rename:* skipped.
- *Hip thrust + quads/adductors:* optional, skipped.
- *Trap-bar deadlift:* quads were already secondary.
- *Hammer curl forearm credit:* still secondary.

### Still open

**Optional / weaker:** Cable Y-Raise and Behind-the-Back Cable Lateral Raise ·
Lean-in DB lateral raise · Landmine Press (new; barely studied) · Neutral-grip
DB OHP · Cable rope / EZ front raise · Cable upright row rope · Wrist Roller
(new; only non-trusted sources) · Seated Good Morning · Glute-focus Back
Extension · Hip Abduction lean-forward · Heel-Elevated Squat · Low-Incline
bench angle · Side-lying rear delt raise · Single-arm shrug · Dragon Flag ·
Drag Curl · Calf raise lengthened partials · Hack-squat calf raise.
*Neutral-grip DB bench press conflicts with the catalog note that keeps the
squeeze press a separate movement, so decide which one it is.*

**Rejected by the agents (below the "every bodybuilder knows" bar):**
kettlebell swing, Copenhagen, Cossack, clamshell / band walks, Pallof, L-sit,
hollow hold, V-up, push press, Z press, pike / HSPU, floor press, Svend,
tibialis raise, frog pumps, reverse Nordic, pistol, overhead shrug.
