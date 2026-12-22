import Foundation

struct AppVersionInfo {
    let shortVersion: String
    let buildNumber: String

    init(bundle: Bundle = .main) {
        self.shortVersion = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        self.buildNumber = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "dev"
    }

    var displayText: String {
        "Stowbar \(shortVersion) (\(buildNumber))"
    }
}
