import Foundation

enum HealthLevel: String, Codable, Sendable {
    case good
    case warning
    case critical
    case unknown

    var title: String {
        switch self {
        case .good:
            return "Gezond"
        case .warning:
            return "Let op"
        case .critical:
            return "Kritiek"
        case .unknown:
            return "Onbekend"
        }
    }
}

enum ConnectionState: String, Codable, Sendable {
    case online
    case searching
    case booting
    case offline
    case stowed
    case unreachable

    var title: String {
        switch self {
        case .online:
            return "Online"
        case .searching:
            return "Zoekt satellieten"
        case .booting:
            return "Start op"
        case .offline:
            return "Offline"
        case .stowed:
            return "Ingeklapt"
        case .unreachable:
            return "Niet bereikbaar"
        }
    }
}

enum AlignmentState: String, Codable, Sendable {
    case good
    case needsAdjustment
    case poor
    case unknown

    var title: String {
        switch self {
        case .good:
            return "Goed"
        case .needsAdjustment:
            return "Verbeteren"
        case .poor:
            return "Slecht"
        case .unknown:
            return "Onbekend"
        }
    }
}

struct StarlinkAlert: Identifiable, Codable, Sendable {
    let id: String
    let title: String
    let detail: String
    let severity: HealthLevel
}

struct StarlinkOutage: Codable, Sendable {
    let endedAt: Date
    let durationSeconds: TimeInterval
    let reason: String

    var compactSummary: String {
        let secondsAgo = max(0, Int(Date().timeIntervalSince(endedAt)))
        return "\(secondsAgo)s geleden, \(Int(durationSeconds))s"
    }
}

struct StarlinkSnapshot: Codable, Sendable {
    let timestamp: Date
    let connectionState: ConnectionState
    let healthLevel: HealthLevel
    let latencyMs: Double?
    let packetLossPercent: Double?
    let availabilityPercent: Double?
    let downloadMbps: Double?
    let uploadMbps: Double?
    let obstructionPercent: Double?
    let alignmentState: AlignmentState
    let activeAlerts: [StarlinkAlert]
    let lastOutage: StarlinkOutage?
    let latencyHistoryMs: [Double]
    let packetLossHistoryPercent: [Double]
    let downloadHistoryMbps: [Double]
    let uploadHistoryMbps: [Double]

    static let initial = StarlinkSnapshot(
        timestamp: Date(),
        connectionState: .unreachable,
        healthLevel: .unknown,
        latencyMs: nil,
        packetLossPercent: nil,
        availabilityPercent: nil,
        downloadMbps: nil,
        uploadMbps: nil,
        obstructionPercent: nil,
        alignmentState: .unknown,
        activeAlerts: [],
        lastOutage: nil,
        latencyHistoryMs: [],
        packetLossHistoryPercent: [],
        downloadHistoryMbps: [],
        uploadHistoryMbps: []
    )

    var menuBarMetric: String {
        guard connectionState == .online else {
            return connectionState.title
        }

        guard let latencyMs else {
            return "-- ms"
        }

        return "\(Int(latencyMs.rounded())) ms"
    }

    var menuBarTooltip: String {
        let latency = latencyMs.map { "\(Int($0.rounded())) ms" } ?? "-- ms"
        let loss = packetLossPercent.map { String(format: "%.1f%% loss", $0) } ?? "-- loss"
        return "Starlink Mini: \(connectionState.title) - \(latency), \(loss)"
    }

    var isPlaceholder: Bool {
        connectionState == .unreachable
            && healthLevel == .unknown
            && latencyMs == nil
            && packetLossPercent == nil
            && availabilityPercent == nil
            && downloadMbps == nil
            && uploadMbps == nil
            && obstructionPercent == nil
            && alignmentState == .unknown
            && activeAlerts.isEmpty
            && lastOutage == nil
            && latencyHistoryMs.isEmpty
            && packetLossHistoryPercent.isEmpty
            && downloadHistoryMbps.isEmpty
            && uploadHistoryMbps.isEmpty
    }

    var diagnosticsText: String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        guard
            let data = try? encoder.encode(self),
            let text = String(data: data, encoding: .utf8)
        else {
            return "Starlink diagnostics konden niet worden opgebouwd."
        }

        return text
    }
}
