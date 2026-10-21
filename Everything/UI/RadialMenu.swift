import SwiftUI

struct RadialMenu: View {
    @EnvironmentObject var appState: AppState
    let position: CGPoint
    @State private var isAppeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let radius: CGFloat = 90

    private var staggerAnimation: Animation {
        reduceMotion ? .linear(duration: 0.05) : .spring(response: 0.4, dampingFraction: 0.6, blendDuration: 0)
    }
    
    struct MenuItem {
        let icon: String
        let label: String
        let action: () -> Void
    }
    
    var body: some View {
        ZStack {
            // Invisible background to catch taps outside
            Color.black.opacity(0.01)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation { appState.showRadialMenu = false }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            ZStack {
                let items: [MenuItem] = [
                    MenuItem(icon: "dot.circle.viewfinder", label: "Black Hole") { appState.showBlackHoleCreator = true },
                    MenuItem(icon: "sparkles", label: "Comet") { appState.showCometCreator = true },
                    MenuItem(icon: "plus.circle", label: "Custom") { appState.showCustomObjectCreator = true },
                    MenuItem(icon: "camera.viewfinder", label: "Screenshot") { EventSystem.post(.screenshotRequested) },
                    MenuItem(icon: "textformat", label: "Labels") { appState.showLabels.toggle(); EventSystem.post(.settingsChanged) },
                    MenuItem(icon: "rhombus", label: "Constellations") { appState.showConstellations.toggle(); EventSystem.post(.settingsChanged) },
                    MenuItem(icon: "camera.filters", label: "Trails") { AppSettings.shared.showTrails.toggle(); AppSettings.shared.save() },
                    MenuItem(icon: "gearshape", label: "Settings") { appState.showSettings = true }
                ]
                
                ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                    let angle = Angle(degrees: Double(i) / Double(items.count) * 360 - 90)
                    let xOffset = cos(angle.radians) * radius
                    let yOffset = sin(angle.radians) * radius
                    
                    RadialItemView(item: item)
                        .offset(x: isAppeared ? xOffset : 0, y: isAppeared ? yOffset : 0)
                        .scaleEffect(isAppeared ? 1 : 0.1)
                        .opacity(isAppeared ? 1 : 0)
                        .animation(staggerAnimation.delay(Double(i) * 0.03), value: isAppeared)
                }
            }
        }
        .onAppear { isAppeared = true }
    }
}

struct RadialItemView: View {
    let item: RadialMenu.MenuItem
    @State private var isHovered = false
    @EnvironmentObject var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hoverAnimation: Animation {
        reduceMotion ? .linear(duration: 0.02) : .spring(response: 0.2, dampingFraction: 0.8)
    }

    var body: some View {
        Button {
            withAnimation { appState.showRadialMenu = false }
            item.action()
        } label: {
            ZStack {
                Circle()
                    .fill(isHovered ? Color.blue.opacity(0.8) : Color.white.opacity(0.1))
                    .animation(hoverAnimation, value: isHovered)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
                    .shadow(color: .black.opacity(0.3), radius: 5)
                
                Image(systemName: item.icon)
                    .font(.title3)
                    .foregroundColor(.white)
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(isHovered ? 1.15 : 1.0)
        .animation(hoverAnimation, value: isHovered)
        .onHover { h in isHovered = h }
        .help(item.label)
        .accessibilityLabel(item.label)
    }
}
