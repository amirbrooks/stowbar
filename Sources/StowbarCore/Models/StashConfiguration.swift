import Foundation

public struct StashConfiguration: Codable, Hashable, Sendable {
    public var maxItems: Int
    public var trimWhitespace: Bool
    public var expirationInterval: TimeInterval?

    public init(
        maxItems: Int = 64,
        trimWhitespace: Bool = true,
        expirationInterval: TimeInterval? = nil
    ) {
        self.maxItems = maxItems
        self.trimWhitespace = trimWhitespace
        self.expirationInterval = expirationInterval
    }

    public static let `default` = Self()
}
