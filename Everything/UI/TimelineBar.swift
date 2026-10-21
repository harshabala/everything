import SwiftUI

struct TimelineBar: View {
    @EnvironmentObject var timeController: TimeController
    @State private var sliderValue: Double = 0.5 // 0.5 = 1.0x speed
    
    var body: some View {
        HStack(spacing: 16) {
            HStack(spacing: 4) {
                speedButton(icon: "backward.end.alt.fill", label: "Rewind at a million times speed", action: { timeController.setSpeed(-1_000_000) })
                speedButton(icon: "backward.end.fill", label: "Rewind one day per second", action: { timeController.setSpeed(-86400) })
                speedButton(icon: "backward.fill", label: "Rewind one hour per second", action: { timeController.setSpeed(-3600) })
                
                Button { timeController.togglePause() } label: {
                    Image(systemName: timeController.isPaused ? "play.fill" : "pause.fill")
                        .font(.title3)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(timeController.isPaused ? "Play" : "Pause")
                .help(timeController.isPaused ? "Play" : "Pause")
                
                speedButton(icon: "forward.fill", label: "Fast-forward one hour per second", action: { timeController.setSpeed(3600) })
                speedButton(icon: "forward.end.fill", label: "Fast-forward one day per second", action: { timeController.setSpeed(86400) })
                speedButton(icon: "forward.end.alt.fill", label: "Fast-forward at a million times speed", action: { timeController.setSpeed(1_000_000) })
            }
            
            Divider().frame(height: 30)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(timeController.formattedDate)
                    .font(.callout.monospaced())
                    .fontWeight(.bold)
                Text(timeController.formattedScale)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(width: 220, alignment: .center)
            
            Divider().frame(height: 30)
            
            LogarithmicTimeSlider(timeScale: $timeController.timeScale)
                .frame(width: 150)
            
            Button("Now") {
                timeController.jumpToNow()
                sliderValue = 0.5
                timeController.setSpeed(1.0)
            }
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.white.opacity(0.1))
            .cornerRadius(6)
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
    }
    
    private func speedButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body)
                .foregroundColor(.secondary)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
    }
}

struct LogarithmicTimeSlider: View {
    @Binding var timeScale: Double
    @State private var sliderPosition: Double = 0.5

    // Maps slider [0, 1] → timeScale [1, 1_000_000] logarithmically
    private func sliderToScale(_ v: Double) -> Double {
        let clamped = max(0, min(1, v))
        return pow(10, clamped * 6) // 10^0 = 1, 10^6 = 1,000,000
    }

    private func scaleToSlider(_ s: Double) -> Double {
        let absScale = max(1, abs(s))
        return log10(absScale) / 6.0
    }

    var body: some View {
        VStack(spacing: 2) {
            Slider(value: $sliderPosition, in: 0...1) { editing in
                if !editing {
                    // Snap to nearest detent
                    let detents: [Double] = [0, 1.0/6, 2.0/6, 3.0/6, 4.0/6, 5.0/6, 1.0]
                    let nearest = detents.min(by: { abs($0 - sliderPosition) < abs($1 - sliderPosition) })!
                    if abs(sliderPosition - nearest) < 0.05 { sliderPosition = nearest }
                }
            }
            .onChange(of: sliderPosition) { _, v in
                let newScale = sliderToScale(v)
                timeScale = timeScale < 0 ? -newScale : newScale
            }

            // Detent labels
            HStack {
                Text("1x").font(.system(size: 8))
                Spacer()
                Text("10x").font(.system(size: 8))
                Spacer()
                Text("1K").font(.system(size: 8))
                Spacer()
                Text("1M").font(.system(size: 8))
            }
            .foregroundStyle(.tertiary)
        }
        .frame(width: 200)
        .onAppear { sliderPosition = scaleToSlider(timeScale) }
    }
}
