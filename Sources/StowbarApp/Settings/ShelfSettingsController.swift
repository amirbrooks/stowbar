import Foundation
import Observation
import StowbarCore

@MainActor
@Observable
final class ShelfSettingsController {
    enum RetentionPolicy: String, CaseIterable, Identifiable {
        case oneDay
        case sevenDays
        case untilDeleted

        var id: String { rawValue }

        var title: String {
            switch self {
            case .oneDay:
                return "24 hours"
            case .sevenDays:
                return "7 days"
            case .untilDeleted:
                return "Until I delete them"
            }
        }

        var expirationInterval: TimeInterval? {
            switch self {
            case .oneDay:
                return 60 * 60 * 24
            case .sevenDays:
                return 60 * 60 * 24 * 7
            case .untilDeleted:
                return nil
            }
        }

        init(expirationInterval: TimeInterval?) {
            switch expirationInterval {
            case nil:
                self = .untilDeleted
            case let value? where value >= 60 * 60 * 24 * 7:
                self = .sevenDays
            default:
                self = .oneDay
            }
        }
    }

    private let persistence: JSONStashConfigurationPersistence
    private let onChange: (StashConfiguration) -> Void
    private var configuration: StashConfiguration

    var maxItems: Int {
        get { configuration.maxItems }
        set {
            let value = min(max(newValue, 8), 1000)
            guard value != configuration.maxItems else { return }
            configuration.maxItems = value
            persist()
        }
    }

    var retentionPolicy: RetentionPolicy {
        get { RetentionPolicy(expirationInterval: configuration.expirationInterval) }
        set {
            guard newValue.expirationInterval != configuration.expirationInterval else { return }
            configuration.expirationInterval = newValue.expirationInterval
            persist()
        }
    }

    init(
        configuration: StashConfiguration,
        persistence: JSONStashConfigurationPersistence,
        onChange: @escaping (StashConfiguration) -> Void
    ) {
        self.configuration = configuration
        self.persistence = persistence
        self.onChange = onChange
    }

    var summary: String {
        switch retentionPolicy {
        case .oneDay:
            return "Unsorted items older than 24 hours are permanently deleted. When the shelf is full, older unsorted items move to an archive until then. You can restore them with stowbarctl."
        case .sevenDays:
            return "Unsorted items older than 7 days are permanently deleted. When the shelf is full, older unsorted items move to an archive until then. You can restore them with stowbarctl."
        case .untilDeleted:
            return "Items stay until you remove them. When the shelf is full, older unsorted items move to an archive you can restore with stowbarctl."
        }
    }

    func applyExternal(_ configuration: StashConfiguration) {
        self.configuration = configuration
    }

    private func persist() {
        let configuration = configuration
        try? persistence.save(configuration)
        onChange(configuration)
    }
}
