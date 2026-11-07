//
//  MuscleMasks.swift
//  WorkoutTracker
//
//  GENERATED — do not hand-edit. Run `python3 BodyReferences/segment.py masks`.
//
//  Which muscle groups have a mask on each plate, from
//  BodyReferences/muscle_regions.json. Masks are template images named
//  `<plate>-<group>` in Assets.xcassets/MuscleMasks.
//

enum MuscleMasks {
    static let groups: [String: [MuscleGroup]] = [
        "BodyMaleFront": [.chest, .frontDeltoids, .sideDeltoids, .biceps, .triceps, .forearms, .traps, .core, .quads, .adductors, .calves],
        "BodyMaleBack": [.sideDeltoids, .rearDeltoids, .triceps, .forearms, .lats, .lowerBack, .traps, .core, .hamstrings, .glutes, .adductors, .abductors, .calves],
    ]
}
