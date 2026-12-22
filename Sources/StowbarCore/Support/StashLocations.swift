import Foundation

public enum StashLocations {
    public static func appSupportDirectory() throws -> URL {
        try appSupportDirectory(fileManager: .default)
    }

    static func appSupportDirectory(fileManager: FileManager) throws -> URL {
        appSupportDirectory(in: try baseApplicationSupportDirectory(fileManager: fileManager))
    }

    static func appSupportDirectory(in baseDirectory: URL) -> URL {
        baseDirectory.appendingPathComponent("Stowbar", isDirectory: true)
    }

    public static func databaseURL() throws -> URL {
        try appSupportDirectory().appendingPathComponent("stowbar.sqlite", isDirectory: false)
    }

    public static func configurationURL() throws -> URL {
        try appSupportDirectory().appendingPathComponent("stowbar-configuration.json", isDirectory: false)
    }

    private static func baseApplicationSupportDirectory(fileManager: FileManager) throws -> URL {
        try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
    }
}
