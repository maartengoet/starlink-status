import Combine
import Foundation

@MainActor
final class AppSettings: ObservableObject {
    @Published var language: AppLanguage {
        didSet {
            userDefaults.set(language.rawValue, forKey: Keys.language)
        }
    }

    @Published var dishEndpoint: String {
        didSet {
            userDefaults.set(dishEndpoint, forKey: Keys.dishEndpoint)
        }
    }

    @Published var fontSize: AppFontSize {
        didSet {
            userDefaults.set(fontSize.rawValue, forKey: Keys.fontSize)
        }
    }

    @Published var notificationsEnabled: Bool {
        didSet {
            userDefaults.set(notificationsEnabled, forKey: Keys.notificationsEnabled)
        }
    }

    @Published var notificationsPermissionDenied = false

    @Published var launchAtLoginEnabled: Bool {
        didSet {
            userDefaults.set(launchAtLoginEnabled, forKey: Keys.launchAtLoginEnabled)
        }
    }

    @Published var launchAtLoginRequiresApproval = false

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults

        let storedLanguage = userDefaults.string(forKey: Keys.language)
            .flatMap(AppLanguage.init(rawValue:))
        language = storedLanguage ?? .nl

        if let storedEndpoint = userDefaults.string(forKey: Keys.dishEndpoint), !storedEndpoint.isEmpty {
            dishEndpoint = storedEndpoint
        } else {
            dishEndpoint = "192.168.100.1:9200"
        }

        let storedFontSize = userDefaults.string(forKey: Keys.fontSize)
            .flatMap(AppFontSize.init(rawValue:))
        fontSize = storedFontSize ?? .normal

        notificationsEnabled = userDefaults.bool(forKey: Keys.notificationsEnabled)
        launchAtLoginEnabled = userDefaults.bool(forKey: Keys.launchAtLoginEnabled)
    }
}

private enum Keys {
    static let language = "settings.language"
    static let dishEndpoint = "settings.dishEndpoint"
    static let fontSize = "settings.fontSize"
    static let notificationsEnabled = "settings.notificationsEnabled"
    static let launchAtLoginEnabled = "settings.launchAtLoginEnabled"
}
