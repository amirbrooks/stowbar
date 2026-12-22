import Foundation

public struct JSONStashConfigurationPersistence {
    public let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL) {
        self.fileURL = fileURL
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
    }

    public func load() throws -> StashConfiguration? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }

        let data = try Data(contentsOf: fileURL)
        return try decoder.decode(StashConfiguration.self, from: data)
    }

    public func save(_ configuration: StashConfiguration) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let data = try encoder.encode(configuration)
        try data.write(to: fileURL, options: .atomic)
    }

    public static func live() throws -> JSONStashConfigurationPersistence {
        return JSONStashConfigurationPersistence(fileURL: try StashLocations.configurationURL())
    }
}
