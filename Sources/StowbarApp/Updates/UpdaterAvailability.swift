import Foundation
import Security

struct UpdaterBundleConfiguration {
    let bundleURL: URL
    let staticFeedURL: String?
    let publicEDKey: String?

    init(
        bundleURL: URL,
        staticFeedURL: String?,
        publicEDKey: String?
    ) {
        self.bundleURL = bundleURL
        self.staticFeedURL = staticFeedURL
        self.publicEDKey = publicEDKey
    }

    init(bundle: Bundle) {
        self.bundleURL = bundle.bundleURL
        self.staticFeedURL = (bundle.object(forInfoDictionaryKey: "SUFeedURL") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.publicEDKey = (bundle.object(forInfoDictionaryKey: "SUPublicEDKey") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct UpdaterAvailability {
    let isAvailable: Bool
    let unavailableReason: String?

    static func evaluate(
        bundleConfiguration: UpdaterBundleConfiguration,
        signatureValidator: (URL) -> Bool = isDeveloperIDSigned
    ) -> UpdaterAvailability {
        guard bundleConfiguration.bundleURL.pathExtension == "app" else {
            return UpdaterAvailability(
                isAvailable: false,
                unavailableReason: "Updates are only available from the packaged app bundle."
            )
        }

        guard signatureValidator(bundleConfiguration.bundleURL) else {
            return UpdaterAvailability(
                isAvailable: false,
                unavailableReason: "Updates are enabled in signed Developer ID builds."
            )
        }

        guard let feedURL = bundleConfiguration.staticFeedURL, !feedURL.isEmpty else {
            return UpdaterAvailability(
                isAvailable: false,
                unavailableReason: "This build does not have an update feed configured yet."
            )
        }

        guard let publicKey = bundleConfiguration.publicEDKey, !publicKey.isEmpty else {
            return UpdaterAvailability(
                isAvailable: false,
                unavailableReason: "This build is missing the Sparkle public signing key."
            )
        }

        _ = feedURL
        _ = publicKey

        return UpdaterAvailability(isAvailable: true, unavailableReason: nil)
    }
}

private func isDeveloperIDSigned(bundleURL: URL) -> Bool {
    var staticCode: SecStaticCode?
    guard SecStaticCodeCreateWithPath(bundleURL as CFURL, SecCSFlags(), &staticCode) == errSecSuccess,
          let code = staticCode
    else {
        return false
    }

    var infoCF: CFDictionary?
    guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &infoCF) == errSecSuccess,
          let info = infoCF as? [String: Any],
          let certificates = info[kSecCodeInfoCertificates as String] as? [SecCertificate],
          let leaf = certificates.first
    else {
        return false
    }

    guard let summary = SecCertificateCopySubjectSummary(leaf) as String? else {
        return false
    }

    return summary.hasPrefix("Developer ID Application:")
}
