import Foundation

enum AppLanguage: String, CaseIterable, Hashable, Identifiable, Sendable {
    case nl
    case en

    var id: String {
        rawValue
    }

    var displayName: String {
        switch self {
        case .nl:
            return "Nederlands"
        case .en:
            return "English"
        }
    }
}
