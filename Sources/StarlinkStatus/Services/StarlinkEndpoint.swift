import Foundation

struct StarlinkEndpoint: Equatable, Sendable {
    let host: String
    let port: Int

    init(_ rawValue: String) {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ":", maxSplits: 1).map(String.init)

        host = parts.first?.isEmpty == false ? parts[0] : "192.168.100.1"

        if parts.count > 1, let parsedPort = Int(parts[1]) {
            port = parsedPort
        } else {
            port = 9200
        }
    }
}
