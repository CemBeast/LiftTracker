//
//  JSONStore.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import Foundation

/// Reads and writes `Codable` values as JSON files in the app's documents directory.
///
/// Stateless on purpose — same pattern as `ExerciseLibrary`. There is nothing to
/// instantiate, so callers just say `JSONStore.save(...)`.
enum JSONStore {

    private static func url(for filename: String) -> URL {
        URL.documentsDirectory.appending(path: filename)
    }

    static func save<T: Encodable>(_ value: T, to filename: String) {
        do {
            let data = try JSONEncoder().encode(value)
            // .atomic writes to a temp file and renames, so a crash mid-write
            // can't leave a half-written file on disk.
            try data.write(to: url(for: filename), options: .atomic)
        } catch {
            print("JSONStore couldn't save \(filename): \(error)")
        }
    }

    /// Returns `nil` when the file doesn't exist yet or can't be decoded.
    /// Callers decide what the empty case means for them.
    static func load<T: Decodable>(_ type: T.Type, from filename: String) -> T? {
        do {
            let data = try Data(contentsOf: url(for: filename))
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            return nil
        }
    }

    /// Deletes the file if it exists. Missing file is not an error.
    static func remove(_ filename: String) {
        try? FileManager.default.removeItem(at: url(for: filename))
    }
}
