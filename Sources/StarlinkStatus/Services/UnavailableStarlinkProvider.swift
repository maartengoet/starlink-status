import Foundation

struct UnavailableStarlinkProvider: StarlinkDataProvider {
    let reason: String

    func snapshots() -> AsyncStream<StarlinkSnapshot> {
        AsyncStream { continuation in
            continuation.yield(makeSnapshot())
            continuation.finish()
        }
    }

    func snapshot() async -> StarlinkSnapshot {
        makeSnapshot()
    }

    private func makeSnapshot() -> StarlinkSnapshot {
        StarlinkSnapshot(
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
                    id: "local-api-unavailable",
                    title: "Local Starlink unavailable",
                    detail: reason,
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
}
