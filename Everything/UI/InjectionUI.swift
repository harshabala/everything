import SwiftUI

struct BlackHoleCreatorSheet: View {
    @EnvironmentObject var appState: AppState
    
    @State private var massLog: Double = 1.0 // 10^1 = 10 M_sun
    @State private var spin: Double = 0.0
    @State private var hasAccretionDisk = true
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Inject Black Hole").font(.headline)
            
            VStack(alignment: .leading) {
                Text("Mass: \(formattedMass)")
                Slider(value: $massLog, in: 0...10) // 1 to 10 billion M_sun
                
                HStack {
                    presetButton("10 M☉", val: 1.0)
                    presetButton("1,000 M☉", val: 3.0)
                    presetButton("10⁶ M☉", val: 6.0)
                    presetButton("M87*", val: 9.81) // ~6.5 billion
                }
            }
            
            VStack(alignment: .leading) {
                Text(String(format: "Spin parameter (a): %.3f", spin))
                Slider(value: $spin, in: 0...0.998)
            }
            
            Toggle("Accretion Disk", isOn: $hasAccretionDisk)
            
            HStack {
                Button("Cancel", role: .cancel) { appState.showBlackHoleCreator = false }
                Spacer()
                Button("Inject") {
                    let massValue = pow(10, massLog)
                    EventSystem.post(.injectBlackHole, userInfo: ["mass": massValue, "spin": spin, "disk": hasAccretionDisk])
                    appState.showBlackHoleCreator = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(width: 360)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
    }
    
    var formattedMass: String {
        let val = pow(10, massLog)
        if val < 1000 { return String(format: "%.1f M☉", val) }
        if val < 1_000_000 { return String(format: "%.1fk M☉", val / 1000) }
        if val < 1_000_000_000 { return String(format: "%.1fM M☉", val / 1_000_000) }
        return String(format: "%.2fB M☉", val / 1_000_000_000)
    }
    
    private func presetButton(_ label: String, val: Double) -> some View {
        Button(label) { massLog = val }
            .font(.caption)
            .buttonStyle(.bordered)
    }
}

struct CometCreatorSheet: View {
    @EnvironmentObject var appState: AppState
    
    @State private var semiMajorAxis = 17.8
    @State private var eccentricity = 0.967
    @State private var inclination = 162.3
    @State private var tailLength = 1.0
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Inject Comet").font(.headline)
            
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading) {
                    Text(String(format: "Semi-major Axis: %.1f AU", semiMajorAxis))
                    Slider(value: $semiMajorAxis, in: 0.5...500)
                }
                VStack(alignment: .leading) {
                    Text(String(format: "Eccentricity: %.4f", eccentricity))
                    Slider(value: $eccentricity, in: 0.1...0.9999)
                }
                VStack(alignment: .leading) {
                    Text(String(format: "Inclination: %.1f°", inclination))
                    Slider(value: $inclination, in: 0...180)
                }
                VStack(alignment: .leading) {
                    Text(String(format: "Tail Length Mul: %.1fx", tailLength))
                    Slider(value: $tailLength, in: 0.1...5.0)
                }
                
                HStack {
                    presetButton("Halley", a: 17.8, e: 0.967, i: 162.3)
                    presetButton("Hale-Bopp", a: 186.0, e: 0.995, i: 89.4)
                    presetButton("Sun-grazer", a: 90.0, e: 0.9999, i: 25.0)
                }
            }
            
            HStack {
                Button("Cancel", role: .cancel) { appState.showCometCreator = false }
                Spacer()
                Button("Spawn") {
                    EventSystem.post(.injectComet, userInfo: [
                        "a": semiMajorAxis, "e": eccentricity, "i": inclination, "tail": tailLength
                    ])
                    appState.showCometCreator = false
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(width: 340)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
    }
    
    private func presetButton(_ label: String, a: Double, e: Double, i: Double) -> some View {
        Button(label) {
            semiMajorAxis = a
            eccentricity = e
            inclination = i
        }
        .font(.caption2)
        .buttonStyle(.bordered)
    }
}
