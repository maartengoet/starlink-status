import AppKit
import Dispatch

@main
enum StarlinkStatusApp {
    @MainActor
    static func main() {
        if CommandLine.arguments.contains("--probe-local") {
            runLocalProbe()
            return
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()

        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    private static func runLocalProbe() {
        let endpoint = CommandLine.arguments.dropFirst().first { !$0.hasPrefix("--") } ?? "192.168.100.1:9200"
        let semaphore = DispatchSemaphore(value: 0)

        Task.detached {
            if #available(macOS 15.0, *) {
                let snapshot = await LocalStarlinkProvider(endpoint: endpoint).snapshot()
                print(snapshot.diagnosticsText)
            } else {
                print("Local Starlink probing requires macOS 15 or newer.")
            }

            semaphore.signal()
        }

        semaphore.wait()
    }
}
