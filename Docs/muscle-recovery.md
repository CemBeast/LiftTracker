# Muscle recovery: research notes and proposed model

This is research for the Avatar's recovery heat map. The plan, as agreed:

1. Colour each muscle by that day's sets, exactly like the calendar: **red** 6+, **orange** 3–5½, **yellow** ½–2½.
2. Then **fade** that colour toward grey over the muscle's recovery time.

---

## TL;DR: recommended recovery times

Times below are for **full recovery from a hard session**: 6+ sets, taken near failure, by someone who trains regularly. Lighter sessions finish sooner (see the model below).

| Muscle | Recovery time | Plausible range | Evidence | Note |
|---|---|---|---|---|
| Quads | **72 h** | 48–72 | ●●○ | Heavy multi-joint lifts (squat, leg press) are the slowest measured. Leg extension alone recovers sooner. |
| Hamstrings | **72 h** | 48–96 | ●●○ | The knee flexors are measurably *more* damage-prone than the quads. RDLs and Nordics load them at long muscle length. |
| Lower Back | **72 h** | 48–72 | ●○○ | Heavy soreness in studies, but strength returns fairly fast. The 72 h figure is coaching consensus, not measured. |
| Chest | **48 h** | 48–72 | ●●○ | In one study 70% of lifters were back to baseline on bench at 48 h, so a hard bench day can need 72 h. |
| Back (lats) | **48 h** | 48–72 | ●○○ | Pulldowns recovered on a similar timeline to curls in one study. Heavy rows sit at the long end. |
| Glutes | **48 h** | 48–72 | ●○○ | Hip thrusts at short length cause little damage. Deep squats and lunges take longer. |
| Adductors | **48 h** | 48–72 | ●○○ | Easy to make sore with deep or wide squats when you're not used to them. |
| Front Delts | **48 h** | 36–48 | ●○○ | They take secondary work from every press, which piles up. |
| Triceps | **48 h** | 36–72 | ●●○ | In lab studies the arm muscles (elbow flexors and extensors) show *more* damage than leg muscles. |
| Biceps | **36 h** | 24–72 | ●●○ | See "Your 24 h instinct" below. The lab data says biceps damage easily. |
| Traps | **36 h** | 24–48 | ●○○ | Heavy daily use, short range of motion and little eccentric stretch, so they recover quickly. |
| Side Delts | **36 h** | 24–48 | ●○○ | RP-style guidance trains them 2–6× a week. |
| Rear Delts | **36 h** | 24–48 | ●○○ | Same as side delts. |
| Calves | **36 h** | 24–48 | ●●○ | The gastrocnemius is "relatively resilient to damage", likely because its fibres are steeply angled (high pennation). |
| Abductors | **36 h** | 24–48 | ●○○ | Small, low-damage, machine work. |
| Forearms | **24 h** | 24–36 | ●○○ | Grip is used all day. RP-style guidance trains forearms 3–6× a week. |
| Core | **24 h** | 24–48 | ●○○ | RP-style guidance trains abs 3–5× a week. There's almost no direct lab data. |

**Evidence key**
- ●●○ means there is a direct study of that muscle or lift.
- ●○○ means the figure comes from coaching consensus or training-frequency practice, inferred rather than measured.

No row is ●●●. Nobody has measured hour-by-hour recovery for all 17 muscles in trained lifters, so treat every number here as a **reasonable default to tune**, not a fact.

### Your 24 h instinct for biceps

Forearms and core at 24 h are well supported by practice. Biceps are the exception, because they are the muscle the damage literature studies *most*, and they score as **more** fragile than legs:
- Chen 2011 compared four limb muscles under maximal eccentrics. The elbow flexors and extensors were damaged most.
- A study of trained men found curls caused more soreness at 24, 48 and 72 h than seated rows.

Those studies used brutal, unfamiliar eccentric protocols. Regular training blunts damage heavily, through the "repeated bout effect" covered below. So 36 h is my compromise: 4 sets of curls (orange) would be clear in about a day.

---

## What actually drives recovery time

Recovery isn't one clock. Three things recover on different timelines:
- **Neuromuscular fatigue** (how fast and strong you are): hours to about 48 h.
- **Muscle damage and soreness:** 24–96 h.
- **Systemic fatigue.**

The ranges above blend them. In order of how much each factor matters:

| Factor | Effect on recovery | Source |
|---|---|---|
| **Proximity to failure** | The biggest single lever. 3×10 to failure was still impaired at 24–48 h, while the same work stopped short of failure recovered faster. In another study, failure and 1-RIR sessions were still about 3% slower at 24 h, but 3-RIR sessions were fully back, and all were equal by 48 h. | Morán-Navarro 2017; Refalo 2023 |
| **Volume (sets)** | More sets, longer recovery. A single set to failure needed 4–48 h. 8-set sessions show damage markers still elevated at about 4 days. This supports colouring by sets, then fading. | Reviews summarised by Weightology |
| **Multi-joint vs single-joint** | Big barbell lifts (squat, bench, deadlift) were the slowest back to baseline. 80% of lifters were within one rep of baseline at 48 h on most lifts, but only 60% on deadlift and 70% on bench. The authors suggest 72 h for multi-joint lifts. | Korak 2015 |
| **Muscle length / eccentric stretch** | Training at long muscle lengths (RDL, overhead extension, deep squat) causes more damage than short-length work (hip thrust, pushdown). | Isometric length study (PMC11286269) |
| **Load vs reps** | Lighter loads taken far into a set fatigue *more* than heavy short sets. 60% 1RM to a 40% velocity loss was the slowest to recover of four squat protocols. | Pareja-Blanco 2019 |
| **Which muscle** | Arms are more damage-prone than legs, and hamstrings more than quads. The calves are resilient. | Chen 2011; Chen 2019; calf heel-drop study |
| **Training history** | Repeated bout effect: the second exposure to an exercise causes much less damage, similarly across all muscles. New exercises and comebacks after a layoff hurt more. | Chen 2019; eccentric bench study |

### What the app can and can't see today

- ✅ **Sets.** Already counted per muscle.
- ✅ **Which muscle.** This is the per-muscle recovery time in the table.
- ⚠️ **Exercise type** (multi-joint, long-length). Knowable from the movement, but not modelled yet. This is a possible later add-on: *+24 h to the primary muscle for squat, deadlift, RDL and good morning*.
- ❌ **Proximity to failure.** Not logged. The optional RPE/RIR field on the roadmap would unlock this.
- ❌ **Warm-ups.** Not flagged, so they inflate the set count. This is already on the to-do list.
- ❌ **Novelty / layoff.** Could be inferred later ("first time in 3+ weeks").

---

## Proposed model: "colour by sets, step down over time"

Each muscle has one recovery time **T** from the table. The colour starts at that day's set band and **steps down one band every T/3**:

```
heavy (6+)    red ──T/3── orange ──T/3── yellow ──T/3── grey      full T
moderate (3+) orange ──T/3── yellow ──T/3── grey                  ⅔ T
light (½+)    yellow ──T/3── grey                                 ⅓ T
```

For example:

| Session | T | Timeline |
|---|---|---|
| 8 sets quads | 72 h | red 24 h → orange 24 h → yellow 24 h → grey at **72 h** |
| 2 sets quads | 72 h | yellow 24 h → grey at **24 h** |
| 6 sets wrist curls | 24 h | red 8 h → orange 8 h → yellow 8 h → grey at **24 h** ✅ your requirement |
| 4 sets curls | 36 h | orange 12 h → yellow 12 h → grey at **24 h** |

Why this shape:
- **The exercise, through its muscle, sets the clock.** Sets set the starting point. That's the "exercise first, then sets" priority you asked for.
- **The colours mean the same thing on both screens.** A muscle that's orange on the calendar starts orange on the Avatar.
- **Lighter days fade proportionally faster.** This matches the volume finding. Two sets of quads being clear by tomorrow is consistent with the single-set data (4–48 h).

**Stacking.** When a muscle is hit again before it has recovered, show whichever colour is hotter: the new session's, or what's left of the old one. Adding the old session's leftover sets would be closer to the physiology, but harder to explain on the map. Taking the hotter colour is a reasonable first version.

**Alternative timing.** Your original wording was "orange at about half, yellow when nearly recovered". That would split the time as red ½T, orange ⅓T, yellow ⅙T instead of equal thirds. It keeps red on screen longer and yellow very short. I'd start with equal thirds so all three colours are visible for a meaningful stretch, and tune later.

---

## Sources

- Korak, Green & O'Neal (2015), *Resistance training recovery: single vs multi-joint, upper vs lower body*. Int J Exerc Sci. [WKU](https://digitalcommons.wku.edu/ijes/vol8/iss1/10) · [ResearchGate](https://www.researchgate.net/publication/271135793_Resistance_Training_Recovery_Considerations_For_Single_Vs_Multi-joint_Movements_And_Upper_Vs_Lower_Body_Muscles)
- Morán-Navarro et al. (2017), *Time course of recovery following resistance training leading or not to failure*. Eur J Appl Physiol. [PubMed 28965198](https://pubmed.ncbi.nlm.nih.gov/28965198/)
- Refalo et al. (2023), *Influence of resistance training proximity-to-failure on fatigue and recovery*. Sports Med Open. [DOAJ](https://doaj.org/article/f6bb205b05c84a62965ab9a86d839c83)
- Pareja-Blanco et al. (2019), *Time course of recovery with different loading magnitudes and velocity loss*. Sports 7(3):59. [MDPI](https://www.mdpi.com/2075-4663/7/3/59/htm)
- Chen et al. (2011), *Comparison in eccentric exercise-induced muscle damage among four limb muscles*. Eur J Appl Physiol. [QxMD](https://read.qxmd.com/read/20852880/comparison-in-eccentric-exercise-induced-muscle-damage-among-four-limb-muscles)
- Chen et al. (2019), *Damage and the repeated bout effect of arm, leg, and trunk muscles*. Scand J Med Sci Sports. [PubMed 30663816](https://pubmed.ncbi.nlm.nih.gov/30663816/)
- Single- vs multi-joint recovery in highly trained men (curl vs row). [Gentil summary](https://www.paulogentil.com/2017/04/12/dissociated-time-course-of-muscle-damage-recovery-between-single-and-multi-joint-exercises-in-highly-resistance-trained-men/)
- Calf resilience: *Increased muscle force does not induce greater stretch-induced damage to calf muscles*. [PMC10363059](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC10363059/)
- Muscle length and recovery: [PMC11286269](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11286269/) · quadriceps single- vs multi-joint: [PMC10286608](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC10286608/)
- Repeated bout effect in trained men: [ECU](https://ro.ecu.edu.au/ecuworkspost2013/289) · [muscle-specific variations](https://pubmed.ncbi.nlm.nih.gov/25647658/)
- Volume and recovery review: [Weightology, training frequency](https://weightology.net/the-members-area/evidence-based-guides/training-frequency-for-hypertrophy-the-evidence-based-bible/)
- RP-style frequency ranges (third-party copies, not official): [table copy](https://davidroesener.blogspot.com/2020/05/rp-hypertrophy.html)
