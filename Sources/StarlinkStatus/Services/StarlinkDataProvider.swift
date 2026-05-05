import Foundation

protocol StarlinkDataProvider {
    func snapshots() -> AsyncStream<StarlinkSnapshot>
    func snapshot() async -> StarlinkSnapshot
}
