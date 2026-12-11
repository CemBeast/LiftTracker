//
//  Measurements.swift
//  WorkoutTracker
//

import Foundation

/// Everything the user can put a scale or a tape on. `allCases` order is
/// display order: body first, then the tape head to toe, left before right.
///
/// The app is lb and inches only — values are stored in the unit shown, so
/// there's no conversion anywhere.
enum MeasurementSite: String, CaseIterable, Identifiable, Codable {
    case weight
    case bodyFat
    case neck
    case shoulders
    case chest
    case waist
    case hips
    case leftBicep, rightBicep
    case leftForearm, rightForearm
    case leftThigh, rightThigh
    case leftCalf, rightCalf

    var id: String { rawValue }

    enum Unit { case lb, percent, inch }

    enum Side { case left, right }

    var unit: Unit {
        switch self {
        case .weight:  .lb
        case .bodyFat: .percent
        default:       .inch
        }
    }

    var side: Side? {
        switch self {
        case .leftBicep, .leftForearm, .leftThigh, .leftCalf:     .left
        case .rightBicep, .rightForearm, .rightThigh, .rightCalf: .right
        default: nil
        }
    }

    /// The other side of a left/right site, so a chart can draw both on one
    /// axis — they share a unit, and the gap between them is the point.
    var partner: MeasurementSite? {
        switch self {
        case .leftBicep:    .rightBicep
        case .rightBicep:   .leftBicep
        case .leftForearm:  .rightForearm
        case .rightForearm: .leftForearm
        case .leftThigh:    .rightThigh
        case .rightThigh:   .leftThigh
        case .leftCalf:     .rightCalf
        case .rightCalf:    .leftCalf
        default: nil
        }
    }

    var title: String {
        switch self {
        case .weight:       "Body weight"
        case .bodyFat:      "Body fat"
        case .neck:         "Neck"
        case .shoulders:    "Shoulders"
        case .chest:        "Chest"
        case .waist:        "Waist"
        case .hips:         "Hips"
        case .leftBicep:    "L bicep (flexed)"
        case .rightBicep:   "R bicep (flexed)"
        case .leftForearm:  "L forearm"
        case .rightForearm: "R forearm"
        case .leftThigh:    "L thigh"
        case .rightThigh:   "R thigh"
        case .leftCalf:     "L calf"
        case .rightCalf:    "R calf"
        }
    }

    /// How to take it the same way every time. A tape number is only
    /// comparable to one taken at the same spot in the same pose, so this is
    /// shown next to the field rather than buried in a help screen.
    var howTo: String {
        switch self {
        case .weight:
            "Morning, after the bathroom, before eating or drinking. Same scale every time."
        case .bodyFat:
            "From a smart scale, calipers or a DEXA scan. Leave it blank and it's estimated from that day's neck and waist (plus hips for women) and your height."
        case .neck:
            "Just below the Adam's apple, tape sloping slightly down toward the front. Look straight ahead, neck relaxed."
        case .shoulders:
            "Around the widest point of the shoulders, arms relaxed at your sides."
        case .chest:
            "Around the fullest part of the chest at nipple level, tape under the armpits. Arms down, after a normal breath out."
        case .waist:
            "Level with the navel, standing relaxed. After a normal breath out — don't suck in."
        case .hips:
            "Around the widest part of the glutes, feet together."
        case .leftBicep, .rightBicep:
            "Arm raised to the side at shoulder height, elbow bent, fist toward your head, flexed hard. Around the peak."
        case .leftForearm, .rightForearm:
            "Arm straight out, palm up, fist clenched. Around the widest part just below the elbow."
        case .leftThigh, .rightThigh:
            "Standing, weight on both legs. Around the widest part, just below the glute fold."
        case .leftCalf, .rightCalf:
            "Standing, weight on both legs. Around the widest part."
        }
    }

    /// Rules that apply to every tape site.
    static let tapeHowTo =
        "Tape snug on bare skin without denting it, kept level. Same time of day each time — before training, not after a pump."

    /// What a stored value may be. Anything outside is a typo or a corrupt
    /// file and is dropped, not clamped: a clamped measurement would be a
    /// number the user never took.
    var validRange: ClosedRange<Double> {
        switch unit {
        case .lb:      20...1_000
        case .percent: 1...75
        case .inch:    1...100
        }
    }
}

/// One sitting: a date and whichever sites were measured. Partial by design —
/// weigh in on Monday, tape on Sunday, and each chart skips the gaps.
struct MeasurementEntry: Codable, Identifiable, Equatable {
    let id: UUID
    var date: Date
    /// Keyed by `MeasurementSite.rawValue` for the same reason as
    /// `Goals.weeklySets`: an unknown key from another build is ignored
    /// instead of failing the whole file.
    private(set) var values: [String: Double]
    /// Progress photos: `PhotoPose.rawValue` → a filename in `PhotoStore`.
    /// Only the name lives in the JSON; the image is a file of its own.
    private(set) var photos: [String: String]

    init(id: UUID = UUID(), date: Date = .now, values: [MeasurementSite: Double] = [:]) {
        self.id = id
        self.date = date
        self.values = [:]
        self.photos = [:]
        for (site, value) in values { set(value, for: site) }
    }

    func value(for site: MeasurementSite) -> Double? {
        values[site.rawValue]
    }

    /// `nil`, or a value outside the site's range, clears the site.
    mutating func set(_ value: Double?, for site: MeasurementSite) {
        values[site.rawValue] = value.flatMap { site.validRange.contains($0) ? $0 : nil }
    }

    func photo(for pose: PhotoPose) -> String? {
        photos[pose.rawValue]
    }

    /// `nil` clears the slot. Only the reference — the file is `PhotoStore`'s.
    mutating func setPhoto(_ filename: String?, for pose: PhotoPose) {
        photos[pose.rawValue] = filename
    }

    var photoFilenames: Set<String> { Set(photos.values) }

    var hasPhotos: Bool { !photos.isEmpty }

    /// A photos-only sitting is a real entry.
    var isEmpty: Bool { values.isEmpty && photos.isEmpty }

    private enum CodingKeys: String, CodingKey { case id, date, values, photos }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        date = try c.decode(Date.self, forKey: .date)
        // Validated on the way in, so the UI never sees a value `set` would refuse.
        values = (try c.decodeIfPresent([String: Double].self, forKey: .values) ?? [:])
            .filter { key, value in
                guard let site = MeasurementSite(rawValue: key) else { return true }
                return site.validRange.contains(value)
            }
        // Unlike `values`, an unknown pose is dropped: its file would have no
        // slot to show in, and keeping the name would keep the file forever.
        photos = (try c.decodeIfPresent([String: String].self, forKey: .photos) ?? [:])
            .filter { PhotoPose(rawValue: $0.key) != nil }
    }
}

/// The three progress-photo angles, in shooting order.
enum PhotoPose: String, CaseIterable, Codable, Identifiable {
    case front, side, back

    var id: String { rawValue }

    var title: String {
        switch self {
        case .front: "Front"
        case .side:  "Side"
        case .back:  "Back"
        }
    }

    /// Four letters, so three slot captions sit the same width.
    var short: String {
        switch self {
        case .front: "FRNT"
        case .side:  "SIDE"
        case .back:  "BACK"
        }
    }
}

extension Collection<MeasurementEntry> {
    /// The newest value logged for a site, with its date — the log form's
    /// placeholder and the table's "now".
    func latest(_ site: MeasurementSite) -> (date: Date, value: Double)? {
        self.compactMap { e in e.value(for: site).map { (e.date, $0) } }
            .max { $0.0 < $1.0 }
    }
}

extension Collection<MeasurementEntry> {
    /// The camera's ghost: the newest photo of a pose from an entry dated
    /// before `date`. `excluding` keeps an entry being edited from ghosting
    /// itself.
    func latestPhoto(_ pose: PhotoPose, before date: Date, excluding id: UUID?) -> String? {
        self.filter { $0.id != id && $0.date < date }
            .compactMap { e in e.photo(for: pose).map { (e.date, $0) } }
            .max { $0.0 < $1.0 }?.1
    }
}

// MARK: - Body profile

/// The two facts the body-fat formula needs that aren't measurements: they
/// don't change week to week, so they live once in `profile.json` instead of
/// on every entry.
struct BodyProfile: Codable, Equatable {
    enum Sex: String, Codable, CaseIterable { case male, female }

    var sex: Sex?
    /// Inches. `nil` until set.
    private(set) var heightInches: Double?

    static let heightRange: ClosedRange<Double> = 36...96

    init(sex: Sex? = nil, heightInches: Double? = nil) {
        self.sex = sex
        setHeight(heightInches)
    }

    mutating func setHeight(_ inches: Double?) {
        heightInches = inches.flatMap { Self.heightRange.contains($0) ? $0 : nil }
    }

    private enum CodingKeys: String, CodingKey { case sex, heightInches }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // `try?` so an unknown sex value from another build reads as unset
        // rather than losing the height with it.
        sex = try? c.decodeIfPresent(Sex.self, forKey: .sex)
        setHeight(try c.decodeIfPresent(Double.self, forKey: .heightInches))
    }
}

// MARK: - Body fat

/// A body-fat figure and where it came from. Kept apart so the UI can mark an
/// estimate (`EST`, hollow chart point) — the formula is good to roughly ±3–4
/// points, not the same thing as a scale or a scan.
enum BodyFatReading: Equatable {
    case measured(Double)
    case estimated(Double)

    var value: Double {
        switch self {
        case .measured(let v), .estimated(let v): v
        }
    }

    var isEstimate: Bool {
        if case .estimated = self { true } else { false }
    }
}

/// The US Navy circumference method, inch form.
enum NavyBodyFat {
    /// `nil` when an input is missing or the tape numbers can't be right
    /// (waist not bigger than neck makes the log undefined). A result outside
    /// `MeasurementSite.bodyFat.validRange` is also refused rather than shown.
    static func estimate(sex: BodyProfile.Sex, heightInches: Double,
                         neck: Double, waist: Double, hips: Double?) -> Double? {
        let percent: Double
        switch sex {
        case .male:
            guard waist > neck else { return nil }
            percent = 86.010 * log10(waist - neck) - 70.041 * log10(heightInches) + 36.76
        case .female:
            guard let hips, waist + hips > neck else { return nil }
            percent = 163.205 * log10(waist + hips - neck) - 97.684 * log10(heightInches) - 78.387
        }
        guard percent.isFinite, MeasurementSite.bodyFat.validRange.contains(percent) else { return nil }
        return percent
    }
}

extension MeasurementEntry {
    /// The entered body fat if there is one; otherwise a Navy estimate from
    /// this entry's own tape numbers.
    ///
    /// Computed, never stored: fix your height and every past estimate
    /// follows, and an estimate can't be mistaken for a reading later.
    /// Only this entry's tape is used — borrowing a neck from three weeks
    /// earlier would quietly blend two different days into one figure.
    func bodyFat(profile: BodyProfile) -> BodyFatReading? {
        if let entered = value(for: .bodyFat) { return .measured(entered) }
        guard let sex = profile.sex, let height = profile.heightInches,
              let neck = value(for: .neck), let waist = value(for: .waist),
              let estimate = NavyBodyFat.estimate(sex: sex, heightInches: height,
                                                  neck: neck, waist: waist,
                                                  hips: value(for: .hips))
        else { return nil }
        return .estimated(estimate)
    }
}

// MARK: - Display

extension MeasurementSite {

    /// The table's sections, in order.
    enum Group: String, CaseIterable, Identifiable {
        case body, torso, arms, legs
        var id: String { rawValue }

        var title: String {
            switch self {
            case .body:  "Body"
            case .torso: "Torso"
            case .arms:  "Arms"
            case .legs:  "Legs"
            }
        }

        var sites: [MeasurementSite] { MeasurementSite.allCases.filter { $0.group == self } }
    }

    var group: Group {
        switch self {
        case .weight, .bodyFat:                                   .body
        case .neck, .shoulders, .chest, .waist, .hips:            .torso
        case .leftBicep, .rightBicep, .leftForearm, .rightForearm: .arms
        case .leftThigh, .rightThigh, .leftCalf, .rightCalf:      .legs
        }
    }

    /// The name without its side — what a left/right pair's shared chart is
    /// called. `L bicep (flexed)` → `Bicep (flexed)`.
    var pairTitle: String {
        guard side != nil else { return title }
        let bare = title.dropFirst(2)
        return bare.prefix(1).uppercased() + bare.dropFirst()
    }

    /// The left site of a pair, else itself — so tapping either side of a
    /// pair opens the same chart.
    var chartSite: MeasurementSite {
        side == .right ? (partner ?? self) : self
    }

    /// A value with no unit, for columns and gridlines. Two decimals at most
    /// so quarter inches survive; trailing zeros dropped.
    func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...(unit == .percent ? 1 : 2))))
    }

    /// `182.4 lb`, `17.5 %`, `15.25 in`.
    func readout(_ value: Double) -> String {
        "\(format(value)) \(unit.label)"
    }

    /// `+0.25` / `−1.5` / `0` — a change, signed. Neutral wording and, in the
    /// UI, neutral colour: whether a bigger waist is good news depends on
    /// whether you're cutting or bulking, which the app doesn't know.
    func change(_ delta: Double) -> String {
        let magnitude = format(abs(delta))
        if magnitude == format(0) { return "0" }
        return (delta > 0 ? "+" : "−") + magnitude
    }

    /// What a field may hold while typing — see `MeasurementFieldText`.
    var maxWholeDigits: Int { unit == .lb ? 4 : 3 }
}

extension MeasurementSite.Unit {
    var label: String {
        switch self {
        case .lb:      "lb"
        case .percent: "%"
        case .inch:    "in"
        }
    }
}

/// What a measurement field may hold while typing: digits and one decimal
/// point (a comma from a European keypad counts as one), at most two places.
/// Filtered per keystroke like `GoalFieldText`, so the field never shows
/// something that won't parse.
enum MeasurementFieldText {
    static func sanitized(_ text: String, maxWholeDigits: Int) -> String {
        var whole = ""
        var fraction: String?
        for ch in text.replacingOccurrences(of: ",", with: ".") {
            if ch == "." {
                if fraction == nil { fraction = "" }
            } else if ch.isASCII, ch.isNumber {
                if fraction == nil {
                    if whole.count < maxWholeDigits { whole.append(ch) }
                } else if fraction!.count < 2 {
                    fraction!.append(ch)
                }
            }
        }
        return fraction.map { "\(whole).\($0)" } ?? whole
    }

    /// `nil` for an empty field; `"15."` reads as 15.
    static func value(_ text: String) -> Double? {
        Double(text.hasSuffix(".") ? String(text.dropLast()) : text)
    }
}

/// One plotted value: which entry it came from (so a tap can open it), and
/// for body fat whether it was estimated.
struct MeasurementPoint: Identifiable, Equatable {
    let entry: UUID
    let date: Date
    let value: Double
    var isEstimate = false
    var id: UUID { entry }
}

extension Collection<MeasurementEntry> {
    /// Every value for a site, oldest first. Body fat includes Navy estimates
    /// for entries without an entered figure, marked as such.
    func points(_ site: MeasurementSite, profile: BodyProfile) -> [MeasurementPoint] {
        sorted { $0.date < $1.date }.compactMap { entry in
            if site == .bodyFat {
                return entry.bodyFat(profile: profile).map {
                    MeasurementPoint(entry: entry.id, date: entry.date,
                                     value: $0.value, isEstimate: $0.isEstimate)
                }
            }
            return entry.value(for: site).map {
                MeasurementPoint(entry: entry.id, date: entry.date, value: $0)
            }
        }
    }
}

extension BodyProfile {
    /// `5'10"`, or `—` until set.
    var heightText: String {
        guard let heightInches else { return "—" }
        let total = Int(heightInches.rounded())
        return "\(total / 12)'\(total % 12)\""
    }

    var isComplete: Bool { sex != nil && heightInches != nil }
}
