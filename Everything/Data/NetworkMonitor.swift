import Foundation
import Network

@MainActor
class NetworkMonitor: ObservableObject {
    nonisolated(unsafe) private static var _shared_NetworkMonitor: NetworkMonitor = {
        var instance: NetworkMonitor!
        MainActor.assumeIsolated {
            instance = NetworkMonitor()
        }
        return instance
    }()
    nonisolated(unsafe) static var shared: NetworkMonitor { _shared_NetworkMonitor }
    
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.everything.NetworkMonitor")
    
    @Published var isConnected: Bool = true
    @Published var connectionType: String = ""
    @Published var isExpensive: Bool = false
    
    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self = self else { return }
            DispatchQueue.main.async {
                self.isConnected = path.status == .satisfied
                self.isExpensive = path.isExpensive
                
                if path.usesInterfaceType(.wifi) {
                    self.connectionType = "wifi"
                } else if path.usesInterfaceType(.cellular) {
                    self.connectionType = "cellular"
                } else if path.usesInterfaceType(.wiredEthernet) {
                    self.connectionType = "wired"
                } else {
                    self.connectionType = "unknown"
                }
            }
        }
        monitor.start(queue: queue)
    }
}
