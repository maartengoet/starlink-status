import Foundation
import GRPCCore
import GRPCNIOTransportHTTP2

@available(macOS 15.0, *)
struct LocalStarlinkProvider: StarlinkDataProvider {
    let endpoint: StarlinkEndpoint

    init(endpoint: String) {
        self.endpoint = StarlinkEndpoint(endpoint)
    }

    func snapshots() -> AsyncStream<StarlinkSnapshot> {
        AsyncStream { continuation in
            let task = Task {
                while !Task.isCancelled {
                    continuation.yield(await snapshot())
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                }

                continuation.finish()
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    func snapshot() async -> StarlinkSnapshot {
        do {
            return try await withTimeout(seconds: 4) {
                try await fetchLocalSnapshot()
            }
        } catch {
            return unreachableSnapshot(error: error)
        }
    }

    private func fetchLocalSnapshot() async throws -> StarlinkSnapshot {
        try await withGRPCClient(
            transport: .http2NIOPosix(
                target: .dns(host: endpoint.host, port: endpoint.port),
                transportSecurity: .plaintext
            )
        ) { client in
            let device = SpaceX_API_Device_Device.Client(wrapping: client)
            let status = try? await fetchStatus(using: device)
            let history = try? await fetchHistory(using: device)
            let diagnostics = try? await fetchDiagnostics(using: device)

            guard status != nil || diagnostics != nil else {
                throw LocalStarlinkError.unexpectedResponse
            }

            return snapshot(status: status, history: history, diagnostics: diagnostics)
        }
    }

    private func fetchStatus<Client: SpaceX_API_Device_Device.ClientProtocol>(
        using device: Client
    ) async throws -> SpaceX_API_Device_DishGetStatusResponse {
        var request = SpaceX_API_Device_Request()
        request.getStatus = SpaceX_API_Device_GetStatusRequest()

        let response = try await device.handle(request)

        if case .dishGetStatus(let status)? = response.response {
            return status
        }

        throw LocalStarlinkError.unexpectedResponse
    }

    private func fetchHistory<Client: SpaceX_API_Device_Device.ClientProtocol>(
        using device: Client
    ) async throws -> SpaceX_API_Device_DishGetHistoryResponse {
        var request = SpaceX_API_Device_Request()
        request.getHistory = SpaceX_API_Device_GetHistoryRequest()

        let response = try await device.handle(request)

        if case .dishGetHistory(let history)? = response.response {
            return history
        }

        throw LocalStarlinkError.unexpectedResponse
    }

    private func fetchDiagnostics<Client: SpaceX_API_Device_Device.ClientProtocol>(
        using device: Client
    ) async throws -> SpaceX_API_Device_DishGetDiagnosticsResponse {
        var request = SpaceX_API_Device_Request()
        request.getDiagnostics = SpaceX_API_Device_GetDiagnosticsRequest()

        let response = try await device.handle(request)

        if case .dishGetDiagnostics(let diagnostics)? = response.response {
            return diagnostics
        }

        throw LocalStarlinkError.unexpectedResponse
    }

    private func snapshot(
        status: SpaceX_API_Device_DishGetStatusResponse?,
        history: SpaceX_API_Device_DishGetHistoryResponse?,
        diagnostics: SpaceX_API_Device_DishGetDiagnosticsResponse?
    ) -> StarlinkSnapshot {
        let connectionState = connectionState(status: status, diagnostics: diagnostics)
        let measuredAlignment = diagnostics.map { alignmentState(from: $0) } ?? .unknown
        let alignment = alignmentState(measuredAlignment, connectionState: connectionState)
        let historyMetrics = historyMetrics(from: history)
        let latency = status.flatMap { positiveDouble($0.popPingLatencyMs) } ?? historyMetrics.latencyHistoryMs.last
        let packetLoss = status.flatMap { percentFromDropRate($0.popPingDropRate) } ?? historyMetrics.packetLossHistoryPercent.last
        let obstruction = obstructionPercent(status: status, diagnostics: diagnostics)
        let download = status.flatMap { megabits(fromBps: $0.downlinkThroughputBps) } ?? historyMetrics.downloadHistoryMbps.last
        let upload = status.flatMap { megabits(fromBps: $0.uplinkThroughputBps) } ?? historyMetrics.uploadHistoryMbps.last
        let availability = availabilityPercent(from: historyMetrics.packetLossHistoryPercent)
        let collectedAlerts = uniqueAlerts(
            (diagnostics.map { alerts(from: $0, alignment: alignment) } ?? [])
                + (status.map { alerts(from: $0, obstructionPercent: obstruction) } ?? [])
        )
        let health = healthLevel(
            status: status,
            diagnostics: diagnostics,
            alerts: collectedAlerts,
            latencyMs: latency,
            packetLossPercent: packetLoss
        )
        return StarlinkSnapshot(
            timestamp: Date(),
            connectionState: connectionState,
            healthLevel: health,
            latencyMs: latency,
            packetLossPercent: packetLoss,
            availabilityPercent: availability,
            downloadMbps: download,
            uploadMbps: upload,
            obstructionPercent: obstruction,
            alignmentState: alignment,
            activeAlerts: collectedAlerts,
            lastOutage: lastOutage(status: status, history: history),
            latencyHistoryMs: historyMetrics.latencyHistoryMs,
            packetLossHistoryPercent: historyMetrics.packetLossHistoryPercent,
            downloadHistoryMbps: historyMetrics.downloadHistoryMbps,
            uploadHistoryMbps: historyMetrics.uploadHistoryMbps
        )
    }

    private func unreachableSnapshot(error: Error? = nil) -> StarlinkSnapshot {
        let detail: String
        if let error {
            detail = "\(endpoint.host):\(endpoint.port) - \(String(describing: error))"
        } else {
            detail = "\(endpoint.host):\(endpoint.port)"
        }

        return StarlinkSnapshot(
            timestamp: Date(),
            connectionState: .unreachable,
            healthLevel: .critical,
            latencyMs: nil,
            packetLossPercent: nil,
            availabilityPercent: nil,
            downloadMbps: nil,
            uploadMbps: nil,
            obstructionPercent: nil,
            alignmentState: .unknown,
            activeAlerts: [
                StarlinkAlert(
                    id: "local-api-unreachable",
                    title: "Local Starlink unreachable",
                    detail: detail,
                    severity: .critical
                )
            ],
            lastOutage: nil,
            latencyHistoryMs: [],
            packetLossHistoryPercent: [],
            downloadHistoryMbps: [],
            uploadHistoryMbps: []
        )
    }

    private func connectionState(
        status: SpaceX_API_Device_DishGetStatusResponse?,
        diagnostics: SpaceX_API_Device_DishGetDiagnosticsResponse?
    ) -> ConnectionState {
        if diagnostics?.stowed == true || status?.stowRequested == true {
            return .stowed
        }

        if let status {
            switch status.state {
            case .connected:
                return .online
            case .searching:
                return .searching
            case .booting:
                return .booting
            case .unknown, .UNRECOGNIZED(_):
                break
            }
        }

        if let diagnostics {
            return connectionState(from: diagnostics)
        }

        return .unreachable
    }

    private func connectionState(from diagnostics: SpaceX_API_Device_DishGetDiagnosticsResponse) -> ConnectionState {
        if diagnostics.stowed {
            return .stowed
        }

        if diagnostics.disablementCode != .okay && diagnostics.disablementCode != .unknown {
            return .offline
        }

        return .online
    }

    private func healthLevel(
        status: SpaceX_API_Device_DishGetStatusResponse?,
        diagnostics: SpaceX_API_Device_DishGetDiagnosticsResponse?,
        alerts: [StarlinkAlert],
        latencyMs: Double?,
        packetLossPercent: Double?
    ) -> HealthLevel {
        if diagnostics?.stowed == true || status?.stowRequested == true {
            return .critical
        }

        if let diagnostics, diagnostics.disablementCode != .okay && diagnostics.disablementCode != .unknown {
            return .critical
        }

        let serviceImpactingAlerts = alerts.filter { !Self.advisoryAlertIDs.contains($0.id) }

        if serviceImpactingAlerts.contains(where: { $0.severity == .critical }) {
            return .critical
        }

        if let packetLossPercent, packetLossPercent >= 15 {
            return .critical
        }

        if serviceImpactingAlerts.contains(where: { $0.severity == .warning }) {
            return .warning
        }

        if status?.state == .searching || status?.state == .booting {
            return .warning
        }

        if let packetLossPercent, packetLossPercent >= 1 {
            return .warning
        }

        if let latencyMs, latencyMs >= 120 {
            return .warning
        }

        if status?.obstructionStats.currentlyObstructed == true {
            return .warning
        }

        return .good
    }

    private func alignmentState(from diagnostics: SpaceX_API_Device_DishGetDiagnosticsResponse) -> AlignmentState {
        guard diagnostics.hasAlignmentStats else {
            return .unknown
        }

        let stats = diagnostics.alignmentStats
        guard stats.desiredBoresightAzimuthDeg != 0 || stats.desiredBoresightElevationDeg != 0 else {
            return .unknown
        }

        let azimuthDelta = circularDelta(stats.desiredBoresightAzimuthDeg, stats.boresightAzimuthDeg)
        let elevationDelta = abs(stats.desiredBoresightElevationDeg - stats.boresightElevationDeg)
        let worstDelta = max(azimuthDelta, elevationDelta)

        switch worstDelta {
        case ..<5:
            return .good
        case ..<15:
            return .needsAdjustment
        default:
            return .poor
        }
    }

    private func alignmentState(
        _ measuredAlignment: AlignmentState,
        connectionState: ConnectionState
    ) -> AlignmentState {
        guard measuredAlignment == .unknown, connectionState == .online else {
            return measuredAlignment
        }

        return .good
    }

    private func circularDelta(_ first: Float, _ second: Float) -> Float {
        let rawDelta = abs(first - second).truncatingRemainder(dividingBy: 360)
        return min(rawDelta, 360 - rawDelta)
    }

    private func alerts(
        from diagnostics: SpaceX_API_Device_DishGetDiagnosticsResponse,
        alignment: AlignmentState
    ) -> [StarlinkAlert] {
        var alerts: [StarlinkAlert] = []
        let dishAlerts = diagnostics.alerts

        append(&alerts, id: "dish-is-heating", condition: dishAlerts.dishIsHeating, severity: .warning)
        append(&alerts, id: "dish-thermal-throttle", condition: dishAlerts.dishThermalThrottle, severity: .warning)
        append(&alerts, id: "dish-thermal-shutdown", condition: dishAlerts.dishThermalShutdown, severity: .critical)
        append(&alerts, id: "power-supply-thermal-throttle", condition: dishAlerts.powerSupplyThermalThrottle, severity: .warning)
        append(&alerts, id: "motors-stuck", condition: dishAlerts.motorsStuck, severity: .critical)
        append(&alerts, id: "mast-not-near-vertical", condition: dishAlerts.mastNotNearVertical, severity: .warning)
        append(&alerts, id: "slow-ethernet-speeds", condition: dishAlerts.slowEthernetSpeeds, severity: .warning)
        append(&alerts, id: "software-install-pending", condition: dishAlerts.softwareInstallPending, severity: .warning)
        append(&alerts, id: "moving-too-fast", condition: dishAlerts.movingTooFastForPolicy, severity: .critical)
        append(&alerts, id: "obstructed", condition: dishAlerts.obstructed, severity: .warning)
        append(&alerts, id: "alignment-needs-adjustment", condition: alignment == .needsAdjustment, severity: .warning)
        append(&alerts, id: "alignment-poor", condition: alignment == .poor, severity: .warning)

        if diagnostics.disablementCode != .okay && diagnostics.disablementCode != .unknown {
            alerts.append(
                StarlinkAlert(
                    id: "disablement",
                    title: "Service restriction active",
                    detail: String(describing: diagnostics.disablementCode),
                    severity: .critical
                )
            )
        }

        if diagnostics.stowed {
            alerts.append(
                StarlinkAlert(
                    id: "stowed",
                    title: "Dish is stowed",
                    detail: "",
                    severity: .critical
                )
            )
        }

        return alerts
    }

    private func alerts(
        from status: SpaceX_API_Device_DishGetStatusResponse,
        obstructionPercent: Double?
    ) -> [StarlinkAlert] {
        var alerts: [StarlinkAlert] = []
        let dishAlerts = status.alerts

        append(&alerts, id: "dish-is-heating", condition: dishAlerts.isHeating, severity: .warning)
        append(&alerts, id: "dish-thermal-throttle", condition: dishAlerts.thermalThrottle, severity: .warning)
        append(&alerts, id: "dish-thermal-shutdown", condition: dishAlerts.thermalShutdown, severity: .critical)
        append(&alerts, id: "power-supply-thermal-throttle", condition: dishAlerts.powerSupplyThermalThrottle, severity: .warning)
        append(&alerts, id: "motors-stuck", condition: dishAlerts.motorsStuck, severity: .critical)
        append(&alerts, id: "mast-not-near-vertical", condition: dishAlerts.mastNotNearVertical, severity: .warning)
        append(&alerts, id: "slow-ethernet-speeds", condition: dishAlerts.slowEthernetSpeeds || dishAlerts.slowEthernetSpeeds100, severity: .warning)
        append(&alerts, id: "software-install-pending", condition: dishAlerts.installPending, severity: .warning)
        append(&alerts, id: "moving-too-fast", condition: dishAlerts.movingTooFastForPolicy, severity: .critical)
        append(&alerts, id: "moving-while-not-mobile", condition: dishAlerts.movingWhileNotMobile, severity: .critical)
        append(&alerts, id: "unexpected-location", condition: dishAlerts.unexpectedLocation, severity: .critical)
        append(&alerts, id: "lower-signal-than-predicted", condition: dishAlerts.lowerSignalThanPredicted, severity: .warning)
        append(&alerts, id: "low-motor-current", condition: dishAlerts.lowMotorCurrent, severity: .warning)
        append(&alerts, id: "dbf-telemetry-stale", condition: dishAlerts.dbfTelemStale, severity: .warning)
        append(&alerts, id: "roaming", condition: dishAlerts.roaming, severity: .warning)

        let isObstructed = status.hasObstructionStats
            && (status.obstructionStats.currentlyObstructed || (obstructionPercent ?? 0) >= 1)
        append(&alerts, id: "obstructed", condition: isObstructed, severity: .warning)

        return alerts
    }

    private func historyMetrics(from history: SpaceX_API_Device_DishGetHistoryResponse?) -> HistoryMetrics {
        guard let history else {
            return .empty
        }

        return HistoryMetrics(
            latencyHistoryMs: latestValues(history.popPingLatencyMs, current: history.current, limit: 24) {
                positiveDouble($0)
            },
            packetLossHistoryPercent: latestValues(history.popPingDropRate, current: history.current, limit: 24) {
                percentFromDropRate($0)
            },
            downloadHistoryMbps: latestValues(history.downlinkThroughputBps, current: history.current, limit: 24) {
                megabits(fromBps: $0)
            },
            uploadHistoryMbps: latestValues(history.uplinkThroughputBps, current: history.current, limit: 24) {
                megabits(fromBps: $0)
            }
        )
    }

    private func latestValues(
        _ values: [Float],
        current: UInt64,
        limit: Int,
        transform: (Float) -> Double?
    ) -> [Double] {
        guard !values.isEmpty, limit > 0 else {
            return []
        }

        let validCount: Int
        if current == 0 {
            validCount = values.count
        } else {
            validCount = min(values.count, Int(min(current, UInt64(values.count))))
        }

        let chronological: [Float]
        if current == 0 || current < UInt64(values.count) {
            chronological = Array(values.prefix(validCount))
        } else {
            let first = Int(current % UInt64(values.count))
            chronological = values.indices.map { offset in
                values[(first + offset) % values.count]
            }
        }

        return chronological
            .suffix(limit)
            .compactMap(transform)
    }

    private func obstructionPercent(
        status: SpaceX_API_Device_DishGetStatusResponse?,
        diagnostics: SpaceX_API_Device_DishGetDiagnosticsResponse?
    ) -> Double? {
        if let status, status.hasObstructionStats {
            // `fractionObstructed` is the learned sky-map obstruction fraction and can drift upward
            // as the dish observes more patches. `timeObstructed` is the service-impacting percentage.
            return percentFromObstructionFraction(status.obstructionStats.timeObstructed)
        }

        if diagnostics?.alerts.obstructed == true {
            return 5.0
        }

        if diagnostics != nil {
            return 0.0
        }

        return nil
    }

    private func availabilityPercent(from packetLossHistoryPercent: [Double]) -> Double? {
        guard !packetLossHistoryPercent.isEmpty else {
            return nil
        }

        let averagePacketLoss = packetLossHistoryPercent.reduce(0, +) / Double(packetLossHistoryPercent.count)
        return max(0, min(100, 100 - averagePacketLoss))
    }

    private func lastOutage(
        status: SpaceX_API_Device_DishGetStatusResponse?,
        history: SpaceX_API_Device_DishGetHistoryResponse?
    ) -> StarlinkOutage? {
        if let status, status.hasOutage, let outage = outage(from: status.outage) {
            return outage
        }

        return history?.outages
            .sorted { $0.startTimestampNs > $1.startTimestampNs }
            .compactMap(outage(from:))
            .first
    }

    private func outage(from outage: SpaceX_API_Device_DishOutage) -> StarlinkOutage? {
        guard outage.startTimestampNs > 0, outage.durationNs > 0 else {
            return nil
        }

        let startedAt = Date(timeIntervalSince1970: Double(outage.startTimestampNs) / 1_000_000_000)
        let duration = Double(outage.durationNs) / 1_000_000_000
        let endedAt = startedAt.addingTimeInterval(duration)
        let earliestPlausibleDate = Date(timeIntervalSince1970: 1_577_836_800)

        guard endedAt >= earliestPlausibleDate, endedAt <= Date().addingTimeInterval(60) else {
            return nil
        }

        return StarlinkOutage(
            endedAt: endedAt,
            durationSeconds: duration,
            reason: outageReason(outage.cause)
        )
    }

    private func outageReason(_ cause: SpaceX_API_Device_DishOutage.Cause) -> String {
        switch cause {
        case .unknown:
            return "Unknown"
        case .booting:
            return "Booting"
        case .stowed:
            return "Stowed"
        case .thermalShutdown:
            return "Thermal shutdown"
        case .noSchedule:
            return "No schedule"
        case .noSats:
            return "No satellites"
        case .obstructed:
            return "Obstructed"
        case .noDownlink:
            return "No downlink"
        case .noPings:
            return "No pings"
        case .actuatorActivity:
            return "Actuator activity"
        case .cableTest:
            return "Cable test"
        case .sleeping:
            return "Sleeping"
        case .movingWhileNotAllowed:
            return "Moving while not allowed"
        case .UNRECOGNIZED(let value):
            return "Unknown \(value)"
        }
    }

    private func positiveDouble(_ value: Float) -> Double? {
        guard let double = nonNegativeDouble(value), double > 0 else {
            return nil
        }

        return double
    }

    private func nonNegativeDouble(_ value: Float) -> Double? {
        let double = Double(value)
        guard double.isFinite, double >= 0 else {
            return nil
        }

        return double
    }

    private func percentFromDropRate(_ value: Float) -> Double? {
        guard let dropRate = nonNegativeDouble(value) else {
            return nil
        }

        return max(0, min(100, dropRate * 100))
    }

    private func percentFromObstructionFraction(_ value: Float) -> Double? {
        guard let fraction = nonNegativeDouble(value) else {
            return nil
        }

        return max(0, min(100, fraction * 100))
    }

    private func megabits(fromBps value: Float) -> Double? {
        guard let bps = nonNegativeDouble(value) else {
            return nil
        }

        return bps / 1_000_000
    }

    private func uniqueAlerts(_ alerts: [StarlinkAlert]) -> [StarlinkAlert] {
        var ids = Set<String>()
        return alerts.filter { alert in
            ids.insert(alert.id).inserted
        }
    }

    private func append(
        _ alerts: inout [StarlinkAlert],
        id: String,
        condition: Bool,
        severity: HealthLevel
    ) {
        guard condition else {
            return
        }

        alerts.append(
            StarlinkAlert(
                id: id,
                title: id,
                detail: "",
                severity: severity
            )
        )
    }

    private func withTimeout<T: Sendable>(
        seconds: UInt64,
        operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask {
                try await operation()
            }
            group.addTask {
                try await Task.sleep(nanoseconds: seconds * 1_000_000_000)
                throw TimeoutError()
            }

            guard let result = try await group.next() else {
                throw TimeoutError()
            }

            group.cancelAll()
            return result
        }
    }
}

@available(macOS 15.0, *)
private extension LocalStarlinkProvider {
    static let advisoryAlertIDs: Set<String> = [
        "obstructed",
        "roaming"
    ]
}

private struct HistoryMetrics {
    let latencyHistoryMs: [Double]
    let packetLossHistoryPercent: [Double]
    let downloadHistoryMbps: [Double]
    let uploadHistoryMbps: [Double]

    static let empty = HistoryMetrics(
        latencyHistoryMs: [],
        packetLossHistoryPercent: [],
        downloadHistoryMbps: [],
        uploadHistoryMbps: []
    )
}

private struct TimeoutError: Error {}

private enum LocalStarlinkError: Error {
    case unexpectedResponse
}
