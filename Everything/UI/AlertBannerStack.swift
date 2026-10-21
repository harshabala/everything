import SwiftUI

struct AlertBannerStack: View {
    @ObservedObject var alertManager: AlertManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var alertAnimation: Animation {
        reduceMotion ? .linear(duration: 0.05) : .spring(response: 0.35, dampingFraction: 0.75)
    }

    var body: some View {
        VStack(spacing: 8) {
            ForEach(alertManager.activeAlerts) { alert in
                AlertBannerView(alert: alert) {
                    withAnimation(alertAnimation) {
                        alertManager.dismiss(id: alert.id)
                    }
                }
                .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity),
                                        removal: .move(edge: .top).combined(with: .opacity)))
            }
            Spacer()
        }
        .padding(.top, 40)
        .padding(.horizontal)
        .animation(alertAnimation, value: alertManager.activeAlerts.count)
    }
}

struct AlertBannerView: View {
    let alert: AppAlert
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: alert.severity == .info ? "info.circle.fill" : (alert.severity == .warning ? "exclamationmark.triangle.fill" : "xmark.octagon.fill"))
                .foregroundColor(color)
                .font(.title2)

            VStack(alignment: .leading, spacing: 2) {
                Text(alert.title)
                    .font(.subheadline.bold())
                Text(alert.message)
                    .font(.caption)
            }

            Spacer()

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss alert")
        }
        .padding()
        .background(backgroundColor)
        .cornerRadius(8)
        .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
        .frame(maxWidth: 350)
    }

    var color: Color {
        switch alert.severity {
        case .info: return .blue
        case .warning: return .orange
        case .error: return .red
        }
    }

    var backgroundColor: Color {
        switch alert.severity {
        case .info: return Color.blue.opacity(0.15)
        case .warning: return Color.orange.opacity(0.15)
        case .error: return Color.red.opacity(0.15)
        }
    }
}
