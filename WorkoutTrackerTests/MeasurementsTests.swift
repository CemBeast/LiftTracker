//
//  MeasurementsTests.swift
//  WorkoutTrackerTests
//

import Foundation
import Testing
@testable import WorkoutTracker

/// Pins the measurement file format, value validation, and the Navy body-fat
/// estimate — the numbers every Measurements screen will be built on.
@MainActor
struct MeasurementsTests {

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    // MARK: Sites

    @Test func everySidedSiteHasAMirroredPartner() throws {
        for site in MeasurementSite.allCases {
            if let side = site.side {
                let partner = try #require(site.partner)
                #expect(partner.partner == site)
                #expect(partner.side != side)
            } else {
                #expect(site.partner == nil)
            }
        }
    }

    // MARK: Entries

    @Test func outOfRangeValuesAreDroppedNotClamped() {
        var entry = MeasurementEntry(values: [.weight: 180, .waist: 0, .bodyFat: 90])
        #expect(entry.value(for: .weight) == 180)
        #expect(entry.value(for: .waist) == nil)
        #expect(entry.value(for: .bodyFat) == nil)

        entry.set(nil, for: .weight)
        #expect(entry.isEmpty)
    }

    @Test func entryRoundTrips() throws {
        let entry = MeasurementEntry(values: [.weight: 182.4, .leftBicep: 15.25])
        let back = try JSONDecoder().decode(MeasurementEntry.self,
                                            from: JSONEncoder().encode(entry))
        #expect(back == entry)
    }

    /// A key from another build survives; a bad value for a known site doesn't.
    @Test func decodeKeepsUnknownKeysAndDropsBadValues() throws {
        let entry = try decode(MeasurementEntry.self, """
            {"id":"\(UUID().uuidString)","date":0,
             "values":{"weight":-5,"neck":15,"glowingAura":3}}
            """)
        #expect(entry.value(for: .weight) == nil)
        #expect(entry.value(for: .neck) == 15)
        #expect(!entry.isEmpty)
    }

    @Test func latestSkipsEntriesWithoutTheSite() {
        let day = 86_400.0
        let entries = [
            MeasurementEntry(date: Date(timeIntervalSince1970: 0), values: [.weight: 180, .chest: 40]),
            MeasurementEntry(date: Date(timeIntervalSince1970: 2 * day), values: [.weight: 178]),
            MeasurementEntry(date: Date(timeIntervalSince1970: day), values: [.chest: 41]),
        ]
        #expect(entries.latest(.weight)?.value == 178)
        #expect(entries.latest(.chest)?.value == 41)
        #expect(entries.latest(.leftCalf) == nil)
    }

    // MARK: Profile

    @Test func profileDecodesPartialAndUnknownSex() throws {
        #expect(try decode(BodyProfile.self, "{}") == BodyProfile())

        let p = try decode(BodyProfile.self, #"{"sex":"other","heightInches":70}"#)
        #expect(p.sex == nil)
        #expect(p.heightInches == 70)

        #expect(try decode(BodyProfile.self, #"{"heightInches":500}"#).heightInches == nil)
    }

    // MARK: Body fat

    /// Hand-computed from the published inch formulas.
    @Test func navyEstimateMatchesFormula() throws {
        let male = try #require(NavyBodyFat.estimate(
            sex: .male, heightInches: 70, neck: 15, waist: 34, hips: nil))
        #expect(abs(male - 17.52) < 0.05)

        let female = try #require(NavyBodyFat.estimate(
            sex: .female, heightInches: 65, neck: 13, waist: 28, hips: 38))
        #expect(abs(female - 25.93) < 0.05)
    }

    @Test func navyRefusesImpossibleInput() {
        #expect(NavyBodyFat.estimate(sex: .male, heightInches: 70, neck: 16, waist: 15, hips: nil) == nil)
        #expect(NavyBodyFat.estimate(sex: .female, heightInches: 65, neck: 13, waist: 28, hips: nil) == nil)
    }

    @Test func enteredBodyFatBeatsEstimate() {
        let profile = BodyProfile(sex: .male, heightInches: 70)
        let entry = MeasurementEntry(values: [.bodyFat: 15, .neck: 15, .waist: 34])
        #expect(entry.bodyFat(profile: profile) == .measured(15))
    }

    @Test func estimateNeedsProfileAndSameDayTape() {
        let tape = MeasurementEntry(values: [.neck: 15, .waist: 34])
        #expect(tape.bodyFat(profile: BodyProfile()) == nil)
        #expect(tape.bodyFat(profile: BodyProfile(sex: .male)) == nil)

        let reading = tape.bodyFat(profile: BodyProfile(sex: .male, heightInches: 70))
        #expect(reading?.isEstimate == true)

        let weightOnly = MeasurementEntry(values: [.weight: 180])
        #expect(weightOnly.bodyFat(profile: BodyProfile(sex: .male, heightInches: 70)) == nil)
    }

    // MARK: Display helpers

    @Test func fieldTextKeepsOneDecimalAndTwoPlaces() {
        func clean(_ t: String, _ whole: Int = 3) -> String {
            MeasurementFieldText.sanitized(t, maxWholeDigits: whole)
        }
        #expect(clean("15.25") == "15.25")
        #expect(clean("15.257") == "15.25")
        #expect(clean("15,5") == "15.5")
        #expect(clean("1.2.3") == "1.23")
        #expect(clean("1234") == "123")
        #expect(clean("1234", 4) == "1234")
        #expect(clean("a1b") == "1")
        #expect(MeasurementFieldText.value("15.") == 15)
        #expect(MeasurementFieldText.value("") == nil)
    }

    @Test func changeIsSignedAndZeroIsPlain() {
        #expect(MeasurementSite.waist.change(0.5) == "+0.5")
        #expect(MeasurementSite.waist.change(-1.25) == "−1.25")
        #expect(MeasurementSite.waist.change(0.001) == "0")
    }

    @Test func pairsShareOneChartAndTitle() {
        #expect(MeasurementSite.rightBicep.chartSite == .leftBicep)
        #expect(MeasurementSite.leftBicep.chartSite == .leftBicep)
        #expect(MeasurementSite.rightCalf.pairTitle == "Calf")
        #expect(MeasurementSite.leftBicep.pairTitle == "Bicep (flexed)")
        #expect(MeasurementSite.Group.allCases.flatMap(\.sites) == MeasurementSite.allCases)
    }

    @Test func bodyFatPointsMixReadingsAndEstimates() {
        let profile = BodyProfile(sex: .male, heightInches: 70)
        let entries = [
            MeasurementEntry(date: Date(timeIntervalSince1970: 86_400), values: [.bodyFat: 15]),
            MeasurementEntry(date: Date(timeIntervalSince1970: 0), values: [.neck: 15, .waist: 34]),
            MeasurementEntry(date: Date(timeIntervalSince1970: 2 * 86_400), values: [.weight: 180]),
        ]
        let points = entries.points(.bodyFat, profile: profile)
        #expect(points.count == 2)
        #expect(points[0].isEstimate)
        #expect(points[1] == MeasurementPoint(entry: entries[0].id,
                                              date: entries[0].date, value: 15))
    }

    @Test func heightTextIsFeetAndInches() {
        #expect(BodyProfile(heightInches: 70).heightText == "5'10\"")
        #expect(BodyProfile().heightText == "—")
    }

    @Test func scaleCoversValuesOnRoundSteps() {
        let scale = MeasurementScale(values: [33.5, 34.25])
        #expect(scale.domain.contains(33.5) && scale.domain.contains(34.25))
        #expect(scale.ticks.count >= 2)
        let step = scale.ticks[1] - scale.ticks[0]
        #expect([0.25, 0.5, 1].contains(step))

        let flat = MeasurementScale(values: [180])
        #expect(flat.domain.lowerBound < 180 && flat.domain.upperBound > 180)
    }

    // MARK: Photos

    @Test func oldFilesWithoutPhotosStillDecode() throws {
        let entry = try decode(MeasurementEntry.self, """
            {"id":"\(UUID().uuidString)","date":0,"values":{"weight":180}}
            """)
        #expect(entry.photos.isEmpty)
        #expect(entry.value(for: .weight) == 180)
    }

    @Test func photosRoundTripAndUnknownPosesAreDropped() throws {
        let entry = try decode(MeasurementEntry.self, """
            {"id":"\(UUID().uuidString)","date":0,
             "photos":{"front":"a.jpg","elbow":"b.jpg"}}
            """)
        #expect(entry.photo(for: .front) == "a.jpg")
        #expect(entry.photoFilenames == ["a.jpg"])
        let back = try JSONDecoder().decode(MeasurementEntry.self,
                                            from: JSONEncoder().encode(entry))
        #expect(back == entry)
    }

    @Test func photoOnlyEntryIsNotEmpty() {
        var entry = MeasurementEntry()
        entry.setPhoto("a.jpg", for: .side)
        #expect(!entry.isEmpty)
        #expect(entry.hasPhotos)
        entry.setPhoto(nil, for: .side)
        #expect(entry.isEmpty)
    }

    @Test func latestPhotoSkipsSelfAndLaterEntries() {
        func day(_ d: Double) -> Date { Date(timeIntervalSince1970: d * 86_400) }
        var a = MeasurementEntry(date: day(0));  a.setPhoto("a", for: .front)
        var b = MeasurementEntry(date: day(31)); b.setPhoto("b", for: .front)
        var c = MeasurementEntry(date: day(59)); c.setPhoto("c", for: .front)
        let entries = [a, b, c]
        #expect(entries.latestPhoto(.front, before: day(45), excluding: c.id) == "b")
        #expect(entries.latestPhoto(.front, before: day(14), excluding: nil) == "a")
        #expect(entries.latestPhoto(.front, before: day(60), excluding: c.id) == "b")
        #expect(entries.latestPhoto(.back, before: day(60), excluding: nil) == nil)
    }
}
