import Combine
import Foundation

@MainActor
final class StarlinkMonitor: ObservableObject {
    @Published private(set) var snapshot: StarlinkSnapshot
    @Published private(set) var lastRefresh: Date

    private var provider: StarlinkDataProvider
    private var streamTask: Task<Void, Never>?

    init(provider: StarlinkDataProvider) {
        self.provider = provider
        snapshot = .initial
        lastRefresh = Date()
    }

    func start() {
        guard streamTask == nil else {
            return
        }

        let stream = provider.snapshots()
        streamTask = Task { [weak self] in
            for await nextSnapshot in stream {
                await MainActor.run {
                    self?.snapshot = nextSnapshot
                    self?.lastRefresh = Date()
                }
            }
        }
    }

    func stop() {
        streamTask?.cancel()
        streamTask = nil
    }

    func useProvider(_ provider: StarlinkDataProvider) {
        stop()
        self.provider = provider
        snapshot = .initial
        start()
    }

    func refreshNow() {
        Task { [weak self] in
            guard let self else {
                return
            }

            let nextSnapshot = await provider.snapshot()
            await MainActor.run {
                self.snapshot = nextSnapshot
                self.lastRefresh = Date()
            }
        }
    }
}
