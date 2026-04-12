import Foundation

enum AlertSeverity {
    case info
    case warning
    case error
}

struct AppAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    let severity: AlertSeverity
    let autoDismiss: TimeInterval?
}

@MainActor
class AlertManager: ObservableObject {
    nonisolated(unsafe) private static var _shared_AlertManager: AlertManager = {
        var instance: AlertManager!
        MainActor.assumeIsolated {
            instance = AlertManager()
        }
        return instance
    }()
    nonisolated(unsafe) static var shared: AlertManager { _shared_AlertManager }
    
    @Published var activeAlerts: [AppAlert] = []
    
    func show(title: String, message: String, severity: AlertSeverity = .info, autoDismiss: TimeInterval? = 5.0) {
        let alert = AppAlert(title: title, message: message, severity: severity, autoDismiss: autoDismiss)
        activeAlerts.append(alert)
        
        if let delay = autoDismiss {
            let alertID = alert.id
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                self?.dismiss(id: alertID)
            }
        }
    }
    
    func dismiss(id: UUID) {
        activeAlerts.removeAll { $0.id == id }
    }
}
