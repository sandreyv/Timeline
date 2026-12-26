import Foundation

public enum TimelineStoreError: Error, LocalizedError {
    case invalidData(URL, Error)

    public var errorDescription: String? {
        switch self {
        case .invalidData(let url, let error):
            return "Could not read Timeline data at \(url.path): \(error.localizedDescription)"
        }
    }
}

public final class TimelineStore {
    public let fileURL: URL

    public init(fileURL: URL = TimelineStore.defaultFileURL()) {
        self.fileURL = fileURL
    }

    public static func defaultFileURL(
        fileManager: FileManager = .default
    ) -> URL {
        let supportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return supportURL
            .appendingPathComponent("Timeline", isDirectory: true)
            .appendingPathComponent("timeline.json")
    }

    public func loadOrCreate(seedDate: Date = Date()) throws -> TimelineDocument {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: fileURL.path) else {
            let document = TimelineSeed.make(now: seedDate)
            try save(document)
            return document
        }

        do {
            let data = try Data(contentsOf: fileURL)
            return try Self.decoder.decode(TimelineDocument.self, from: data)
        } catch {
            throw TimelineStoreError.invalidData(fileURL, error)
        }
    }

    public func save(_ document: TimelineDocument) throws {
        let fileManager = FileManager.default
        let directoryURL = fileURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: directoryURL.path) {
            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }

        var updatedDocument = document
        updatedDocument.updatedAt = Date()
        let data = try Self.encoder.encode(updatedDocument)
        try data.write(to: fileURL, options: [.atomic])
    }

    public func backupUnreadableFile(now: Date = Date()) -> URL? {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return nil
        }

        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd-HHmmss"

        let directoryURL = fileURL.deletingLastPathComponent()
        let baseName = fileURL.deletingPathExtension().lastPathComponent
        let ext = fileURL.pathExtension.isEmpty ? "json" : fileURL.pathExtension
        let backupURL = directoryURL.appendingPathComponent("\(baseName).corrupt-\(formatter.string(from: now)).\(ext)")
        do {
            if fileManager.fileExists(atPath: backupURL.path) {
                try fileManager.removeItem(at: backupURL)
            }
            try fileManager.copyItem(at: fileURL, to: backupURL)
            return backupURL
        } catch {
            return nil
        }
    }

    public static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    public static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { container in
            let single = try container.singleValueContainer()
            let string = try single.decode(String.self).trimmingCharacters(in: .whitespacesAndNewlines)
            if let date = parseISO8601Date(string) {
                return date
            }
            throw DecodingError.dataCorruptedError(
                in: single,
                debugDescription: "Invalid ISO-8601 date string: \(string)"
            )
        }
        return decoder
    }()

    private static func parseISO8601Date(_ string: String) -> Date? {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: string) {
            return date
        }

        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        if let date = standard.date(from: string) {
            return date
        }

        let dateOnly = ISO8601DateFormatter()
        dateOnly.formatOptions = [.withFullDate]
        if let date = dateOnly.date(from: string) {
            return date
        }

        return nil
    }
}
