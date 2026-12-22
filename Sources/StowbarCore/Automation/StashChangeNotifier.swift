import Foundation

public protocol StashChangeNotifying: Sendable {
    func postMutation()
}

public enum StashAutomation {
    public static let mutationNotificationName = Notification.Name("com.amirbrooks.stowbar.mutated")
}

public struct DistributedStashChangeNotifier: StashChangeNotifying {
    public init() {}

    public func postMutation() {
        DistributedNotificationCenter.default().post(
            name: StashAutomation.mutationNotificationName,
            object: nil,
            userInfo: [
                "timestamp": Date().timeIntervalSince1970,
            ]
        )
    }
}

public struct NoopStashChangeNotifier: StashChangeNotifying {
    public init() {}

    public func postMutation() {}
}
