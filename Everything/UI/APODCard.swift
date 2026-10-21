import SwiftUI

struct APODCard: View {
    let entry: APODEntry
    @State private var isExpanded = false
    @State private var opacity: Double = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var expandAnimation: Animation {
        reduceMotion ? .linear(duration: 0.05) : .easeInOut(duration: 0.2)
    }

    private var fadeAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.1) : .easeOut(duration: 0.5)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "photo")
                    .foregroundColor(.blue)
                Text("Astronomy Picture of the Day").font(.caption.bold())
                Spacer()
                Button {
                    withAnimation(expandAnimation) { isExpanded.toggle(); opacity = 1.0 }
                } label: {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundColor(.secondary)
                }.buttonStyle(.plain)
                .accessibilityLabel(isExpanded ? "Collapse picture of the day" : "Expand picture of the day")
            }

            Text(entry.title)
                .font(.subheadline.bold())
                .lineLimit(2)

            if isExpanded {
                Text(entry.explanation)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button("Open Full Image") {
                    NSWorkspace.shared.open(entry.hdURL ?? entry.url)
                }
                .buttonStyle(.bordered)
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 4)
            }
        }
        .padding()
        .frame(maxWidth: 300)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
        .opacity(opacity)
        .animation(fadeAnimation, value: opacity)
        .onAppear {
            if !isExpanded {
                DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
                    if !isExpanded {
                        withAnimation(fadeAnimation) {
                            opacity = 0.0
                        }
                    }
                }
            }
        }
    }
}
