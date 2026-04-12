import SwiftUI

struct SpaceWeatherIndicator: View {
    let level: AlertLevel
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var pulseAnimation: Animation {
        if reduceMotion {
            return .linear(duration: 0.05)
        }
        return .easeInOut(duration: 1.0).repeatForever()
    }

    private var pulseScale: CGFloat {
        pulse && level != .quiet ? 1.5 : 1.0
    }

    private var pulseOpacity: Double {
        pulse && level != .quiet ? 0.7 : 1.0
    }

    var body: some View {
        Button {
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(alertColor)
                    .frame(width: 8, height: 8)
                    .scaleEffect(pulseScale)
                    .opacity(pulseOpacity)
                    .animation(pulseAnimation, value: pulse)
                    .animation(pulseAnimation, value: level)
                    .onAppear { pulse = true }

                if level != .quiet {
                    Text(level.label)
                        .font(.caption.bold())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
        }
        .buttonStyle(.plain)
        .popover(isPresented: .constant(false)) {
            VStack {
                Text("Space Weather").font(.headline)
                Text(level.label).font(.largeTitle).foregroundColor(alertColor)
                Text("Data from NASA DONKI").font(.caption).foregroundColor(.secondary)
            }.padding()
        }
    }

    var alertColor: Color {
        switch level {
        case .quiet: return .green
        case .active: return .yellow
        case .moderate: return .orange
        case .strong: return .red
        case .severe: return .purple
        case .extreme: return .purple
        }
    }
}
