import Foundation
import UserNotifications

final class StarlinkNotificationController: NSObject, UNUserNotificationCenterDelegate {
    private let center: UNUserNotificationCenter
    private var enabled = false
    private var hasBaseline = false
    private var activeAlertEventIDs = Set<String>()
    private var lastOutageEventID: String?
    private var lastConnectionState: ConnectionState?

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
        super.init()
        center.delegate = self
    }

    func requestAuthorization(completion: @escaping (Bool) -> Void) {
        center.getNotificationSettings { [center] settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                completion(true)
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound]) { granted, error in
                    if let error {
                        NSLog("Starlink Status notification authorization failed: \(error.localizedDescription)")
                    }
                    NSLog("Starlink Status notification authorization granted: \(granted)")
                    completion(granted)
                }
            case .denied:
                NSLog("Starlink Status notification authorization denied by macOS")
                completion(false)
            @unknown default:
                NSLog("Starlink Status notification authorization status unknown: \(settings.authorizationStatus.rawValue)")
                completion(false)
            }
        }
    }

    func authorizationState(completion: @escaping (NotificationAuthorizationState) -> Void) {
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional:
                completion(.allowed)
            case .notDetermined:
                completion(.notDetermined)
            case .denied:
                completion(.denied)
            @unknown default:
                completion(.denied)
            }
        }
    }

    func setEnabled(_ enabled: Bool) {
        self.enabled = enabled
    }

    func prime(with snapshot: StarlinkSnapshot) {
        guard !snapshot.isPlaceholder else {
            return
        }

        activeAlertEventIDs = Set(alertEvents(from: snapshot).map(\.id))
        lastOutageEventID = outageEventID(from: snapshot.lastOutage)
        lastConnectionState = snapshot.connectionState
        hasBaseline = true
    }

    func handle(snapshot: StarlinkSnapshot, language: AppLanguage) {
        guard enabled, !snapshot.isPlaceholder else {
            return
        }

        guard hasBaseline else {
            prime(with: snapshot)
            return
        }

        let l10n = L10n(language: language)
        let currentAlertEvents = alertEvents(from: snapshot)
        let currentAlertEventIDs = Set(currentAlertEvents.map(\.id))

        for event in currentAlertEvents where !activeAlertEventIDs.contains(event.id) {
            post(title: l10n.notificationTitle(for: event.alert), body: l10n.notificationBody(for: event.alert))
        }

        let currentOutageEventID = outageEventID(from: snapshot.lastOutage)
        if let outage = snapshot.lastOutage,
           let currentOutageEventID,
           currentOutageEventID != lastOutageEventID {
            post(title: l10n.outageNotificationTitle, body: l10n.outageNotificationBody(outage))
        }

        if snapshot.connectionState != .online,
           let lastConnectionState,
           snapshot.connectionState != lastConnectionState {
            post(
                title: l10n.notificationAppTitle,
                body: l10n.connectionNotificationBody(snapshot.connectionState)
            )
        }

        activeAlertEventIDs = currentAlertEventIDs
        lastOutageEventID = currentOutageEventID
        lastConnectionState = snapshot.connectionState
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    private func alertEvents(from snapshot: StarlinkSnapshot) -> [AlertEvent] {
        snapshot.activeAlerts
            .filter { $0.severity == .warning || $0.severity == .critical }
            .map { AlertEvent(id: "alert:\($0.id):\($0.severity.rawValue)", alert: $0) }
    }

    private func outageEventID(from outage: StarlinkOutage?) -> String? {
        outage.map { "outage:\(Int($0.endedAt.timeIntervalSince1970))" }
    }

    private func post(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "starlink-status-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )

        center.add(request) { error in
            if let error {
                NSLog("Starlink Status notification scheduling failed: \(error.localizedDescription)")
            }
        }
    }
}

private struct AlertEvent {
    let id: String
    let alert: StarlinkAlert
}

enum NotificationAuthorizationState {
    case allowed
    case denied
    case notDetermined
}
