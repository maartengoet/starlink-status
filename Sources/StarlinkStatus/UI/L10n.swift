import Foundation

struct L10n {
    let language: AppLanguage

    var latency: String { text(nl: "Latency", en: "Latency") }
    var packetLoss: String { text(nl: "Packet loss", en: "Packet loss") }
    var health: String { text(nl: "Status", en: "Health") }
    var download: String { text(nl: "Download", en: "Download") }
    var upload: String { text(nl: "Upload", en: "Upload") }
    var availability: String { text(nl: "Beschikbaarheid", en: "Availability") }
    var outage: String { text(nl: "Onderbreking", en: "Outage") }
    var obstruction: String { text(nl: "Obstructie", en: "Obstruction") }
    var alignment: String { text(nl: "Uitlijning", en: "Alignment") }
    var noActiveWarnings: String { text(nl: "Geen actieve waarschuwingen", en: "No active warnings") }
    var refresh: String { text(nl: "Ververs", en: "Refresh") }
    var diagnostics: String { text(nl: "Diagnose", en: "Diagnostics") }
    var diagnosticsCopied: String { text(nl: "Gekopieerd", en: "Copied") }
    var diagnosticsHelp: String { text(nl: "Kopieer diagnose als JSON", en: "Copy diagnostics as JSON") }
    var settings: String { text(nl: "Instellingen", en: "Settings") }
    var closeApp: String { text(nl: "Sluiten", en: "Quit") }
    var settingsTitle: String { text(nl: "Instellingen", en: "Settings") }
    var languageLabel: String { text(nl: "Taal", en: "Language") }
    var fontSize: String { text(nl: "Tekstgrootte", en: "Text size") }
    var notifications: String { text(nl: "Notificaties", en: "Notifications") }
    var warningNotifications: String { text(nl: "Warnings tonen", en: "Show warnings") }
    var startAtLogin: String { text(nl: "Opstarten", en: "Startup") }
    var startAtLoginToggle: String { text(nl: "Start bij login", en: "Start at login") }
    var startAtLoginApprovalHelp: String {
        text(
            nl: "macOS vraagt nog toestemming via Systeeminstellingen > Algemeen > Inloggen.",
            en: "macOS still requires approval in System Settings > General > Login Items."
        )
    }
    var notificationsDeniedHelp: String {
        text(
            nl: "macOS staat meldingen nog niet toe voor Starlink Status. Zet dit aan via Systeeminstellingen > Meldingen.",
            en: "macOS does not allow notifications for Starlink Status yet. Enable them in System Settings > Notifications."
        )
    }
    var notificationAppTitle: String { text(nl: "Starlink Status", en: "Starlink Status") }
    var outageNotificationTitle: String { text(nl: "Starlink onderbreking", en: "Starlink outage") }
    var dishEndpoint: String { text(nl: "Schoteladres", en: "Dish endpoint") }
    var monitoring: String { text(nl: "Monitoring", en: "Monitoring") }
    var done: String { text(nl: "Gereed", en: "Done") }
    var realProviderPending: String {
        text(
            nl: "Lokale Starlink gebruikt gRPC op het opgegeven schoteladres.",
            en: "Local Starlink uses gRPC at the configured dish endpoint."
        )
    }

    func updated(_ time: String) -> String {
        text(nl: "Bijgewerkt \(time)", en: "Updated \(time)")
    }

    func localUpdated(_ time: String) -> String {
        text(nl: "Lokaal - \(time)", en: "Local - \(time)")
    }

    func connectionState(_ state: ConnectionState) -> String {
        switch (language, state) {
        case (.nl, .online): return "Online"
        case (.nl, .searching): return "Zoekt satellieten"
        case (.nl, .booting): return "Start op"
        case (.nl, .offline): return "Offline"
        case (.nl, .stowed): return "Ingeklapt"
        case (.nl, .unreachable): return "Niet bereikbaar"
        case (.en, .online): return "Online"
        case (.en, .searching): return "Searching"
        case (.en, .booting): return "Booting"
        case (.en, .offline): return "Offline"
        case (.en, .stowed): return "Stowed"
        case (.en, .unreachable): return "Unreachable"
        }
    }

    func healthLevel(_ level: HealthLevel) -> String {
        switch (language, level) {
        case (.nl, .good): return "Gezond"
        case (.nl, .warning): return "Let op"
        case (.nl, .critical): return "Kritiek"
        case (.nl, .unknown): return "Onbekend"
        case (.en, .good): return "Good"
        case (.en, .warning): return "Warning"
        case (.en, .critical): return "Critical"
        case (.en, .unknown): return "Unknown"
        }
    }

    func alignmentState(_ state: AlignmentState) -> String {
        switch (language, state) {
        case (.nl, .good): return "Goed"
        case (.nl, .needsAdjustment): return "Verbeteren"
        case (.nl, .poor): return "Slecht"
        case (.nl, .unknown): return "Onbekend"
        case (.en, .good): return "Good"
        case (.en, .needsAdjustment): return "Adjust"
        case (.en, .poor): return "Poor"
        case (.en, .unknown): return "Unknown"
        }
    }

    func fontSizeTitle(_ fontSize: AppFontSize) -> String {
        switch (language, fontSize) {
        case (.nl, .normal): return "Normaal"
        case (.nl, .large): return "Groot"
        case (.nl, .extraLarge): return "Extra groot"
        case (.en, .normal): return "Normal"
        case (.en, .large): return "Large"
        case (.en, .extraLarge): return "Extra large"
        }
    }

    func outageSummary(_ outage: StarlinkOutage?) -> String {
        guard let outage else {
            return text(nl: "Geen", en: "None")
        }

        let secondsAgo = max(0, Int(Date().timeIntervalSince(outage.endedAt)))
        let duration = Int(outage.durationSeconds)

        switch language {
        case .nl:
            return "\(secondsAgo)s geleden, \(duration)s"
        case .en:
            return "\(secondsAgo)s ago, \(duration)s"
        }
    }

    func alertTitle(_ alert: StarlinkAlert) -> String {
        switch alert.id {
        case "light-obstruction":
            return text(nl: "Lichte obstructie gedetecteerd", en: "Minor obstruction detected")
        case "dish-is-heating":
            return text(nl: "Verwarming actief", en: "Heating active")
        case "dish-thermal-throttle":
            return text(nl: "Schotel is te warm", en: "Dish thermal throttle")
        case "dish-thermal-shutdown":
            return text(nl: "Schotel uit door temperatuur", en: "Dish thermal shutdown")
        case "power-supply-thermal-throttle":
            return text(nl: "Voeding is te warm", en: "Power supply thermal throttle")
        case "motors-stuck":
            return text(nl: "Motoren geblokkeerd", en: "Motors stuck")
        case "mast-not-near-vertical":
            return text(nl: "Mast staat niet verticaal", en: "Mast not near vertical")
        case "slow-ethernet-speeds":
            return text(nl: "Langzame ethernetlink", en: "Slow ethernet link")
        case "software-install-pending":
            return text(nl: "Update klaar voor reboot", en: "Update pending reboot")
        case "moving-too-fast":
            return text(nl: "Beweegt te snel", en: "Moving too fast")
        case "moving-while-not-mobile":
            return text(nl: "Bewegen niet toegestaan", en: "Moving not allowed")
        case "unexpected-location":
            return text(nl: "Onverwachte locatie", en: "Unexpected location")
        case "lower-signal-than-predicted":
            return text(nl: "Signaal lager dan verwacht", en: "Signal lower than expected")
        case "low-motor-current":
            return text(nl: "Lage motorstroom", en: "Low motor current")
        case "dbf-telemetry-stale":
            return text(nl: "Telemetrie loopt achter", en: "Telemetry is stale")
        case "roaming":
            return text(nl: "Roaming actief", en: "Roaming active")
        case "obstructed":
            return text(nl: "Obstructie aanwezig", en: "Obstruction present")
        case "alignment-needs-adjustment":
            return text(nl: "Uitlijning verbeteren", en: "Improve alignment")
        case "alignment-poor":
            return text(nl: "Uitlijning slecht", en: "Poor alignment")
        case "disablement":
            return text(nl: "Servicebeperking actief", en: "Service restriction active")
        case "stowed":
            return text(nl: "Schotel is ingeklapt", en: "Dish is stowed")
        case "local-api-unreachable":
            return text(nl: "Lokale Starlink niet bereikbaar", en: "Local Starlink unreachable")
        case "local-api-unavailable":
            return text(nl: "Lokale Starlink niet beschikbaar", en: "Local Starlink unavailable")
        default:
            return alert.title
        }
    }

    func notificationTitle(for alert: StarlinkAlert) -> String {
        switch alert.severity {
        case .critical:
            return text(nl: "Starlink kritieke waarschuwing", en: "Starlink critical warning")
        case .warning:
            return text(nl: "Starlink waarschuwing", en: "Starlink warning")
        case .good, .unknown:
            return text(nl: "Starlink melding", en: "Starlink notification")
        }
    }

    func notificationBody(for alert: StarlinkAlert) -> String {
        let title = alertTitle(alert)
        guard !alert.detail.isEmpty else {
            return title
        }

        return "\(title): \(alert.detail)"
    }

    func connectionNotificationBody(_ state: ConnectionState) -> String {
        text(
            nl: "Verbinding is nu \(connectionState(state).lowercased()).",
            en: "Connection is now \(connectionState(state).lowercased())."
        )
    }

    func outageNotificationBody(_ outage: StarlinkOutage) -> String {
        let duration = Int(outage.durationSeconds)
        switch language {
        case .nl:
            return "Onderbreking gedetecteerd: \(duration) seconden."
        case .en:
            return "Outage detected: \(duration) seconds."
        }
    }

    func menuBarTooltip(_ snapshot: StarlinkSnapshot) -> String {
        let latency = snapshot.latencyMs.map { "\(Int($0.rounded())) ms" } ?? "-- ms"
        let loss = snapshot.packetLossPercent.map { String(format: "%.1f%% loss", $0) } ?? "-- loss"
        return "Starlink Mini: \(connectionState(snapshot.connectionState)) - \(latency), \(loss)"
    }

    private func text(nl: String, en: String) -> String {
        switch language {
        case .nl:
            return nl
        case .en:
            return en
        }
    }
}
