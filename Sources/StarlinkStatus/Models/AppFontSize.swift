import Foundation

enum AppFontSize: String, CaseIterable, Hashable, Identifiable, Sendable {
    case normal
    case large
    case extraLarge

    var id: String {
        rawValue
    }
}
