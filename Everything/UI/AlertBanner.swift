import SwiftUI

struct AlertBanner: View {
    let alert: AppAlert
    var onDismiss: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .foregroundColor(iconColor)
                .font(.title2)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(alert.title)
                    .font(.headline)
                    .foregroundColor(.primary)
                Text(alert.message)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer()
            
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .foregroundColor(.secondary)
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityLabel("Dismiss alert")
        }
        .padding()
        .background(Color(NSColor.windowBackgroundColor).opacity(0.95))
        .cornerRadius(8)
        .shadow(color: Color.black.opacity(0.3), radius: 5, x: 0, y: 3)
    }
    
    private var iconName: String {
        switch alert.severity {
        case .info: return "info.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }
    
    private var iconColor: Color {
        switch alert.severity {
        case .info: return .blue
        case .warning: return .orange
        case .error: return .red
        }
    }
}
