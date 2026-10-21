import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var appState: AppState
    /// Kept only in the Keychain (APIKeyManager), never in the UserDefaults-backed settings.
    @State private var nasaAPIKey = ""
    @State private var nasaKeyStatus: String?
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Settings").font(.headline)
                Spacer()
                Button { appState.showSettings = false } label: {
                    Image(systemName: "xmark").foregroundColor(.secondary)
                }
                .accessibilityLabel("Close settings").buttonStyle(.plain)
            }
            .padding()
            
            Divider()
            
            TabView {
                Form {
                    Section("Graphics Quality") {
                        Picker("Preset", selection: $settings.qualityPreset) {
                            Text("Low").tag(QualityPreset.low)
                            Text("Medium").tag(QualityPreset.medium)
                            Text("High").tag(QualityPreset.high)
                            Text("Ultra").tag(QualityPreset.ultra)
                        }
                        Slider(value: $settings.resolutionScale, in: 0.5...2.0, step: 0.1) { Text("Resolution Scale") }
                        Picker("MSAA", selection: $settings.msaaSamples) {
                            Text("Off").tag(1)
                            Text("2x").tag(2)
                            Text("4x").tag(4)
                            Text("8x").tag(8)
                        }
                        Toggle("VSync", isOn: $settings.vsyncEnabled)
                    }
                }
                .padding()
                .tabItem { Label("Graphics", systemImage: "display") }
                
                Form {
                    Section("Post Processing") {
                        Toggle("Bloom", isOn: $settings.bloomEnabled)
                        if settings.bloomEnabled {
                            Slider(value: $settings.bloomIntensity, in: 0...2) { Text("Bloom Intensity") }
                        }
                        Toggle("Anamorphic Flares", isOn: $settings.anamorphicEnabled)
                        Toggle("Lens Flare", isOn: $settings.lensFlareEnabled)
                        Toggle("Film Grain", isOn: $settings.filmGrainEnabled)
                        Toggle("Chromatic Aberration", isOn: $settings.chromaticAberrationEnabled)
                    }
                    Section("Stellar Rendering") {
                        Toggle("Star Twinkle", isOn: $settings.starTwinkleEnabled)
                        Toggle("Atmosphere", isOn: $settings.atmosphereEnabled)
                        Toggle("Solar Granulation", isOn: $settings.granulationEnabled)
                        Toggle("Solar Prominences", isOn: $settings.prominencesEnabled)
                    }
                }
                .padding()
                .tabItem { Label("Effects", systemImage: "wand.and.stars") }
                
                Form {
                    Section("Camera Control") {
                        Slider(value: $settings.fieldOfView, in: 30...120, step: 1) { Text("Field of View") }
                        Slider(value: $settings.mouseSensitivity, in: 0.1...5.0) { Text("Mouse Sensitivity") }
                        Slider(value: $settings.scrollSensitivity, in: 0.1...5.0) { Text("Scroll Sensitivity") }
                        Toggle("Invert Y Axis", isOn: $settings.invertMouseY)
                        Toggle("Smooth Camera", isOn: $settings.smoothCamera)
                    }
                }
                .padding()
                .tabItem { Label("Camera", systemImage: "camera") }
                
                Form {
                    Section("Overlays") {
                        Picker("Star Labels", selection: $settings.starLabelMode) {
                            Text("None").tag(StarLabelMode.none)
                            Text("Named Only").tag(StarLabelMode.namedOnly)
                            Text("All").tag(StarLabelMode.all)
                        }
                        Toggle("Planet Labels", isOn: $settings.planetLabels)
                        Toggle("Deep Sky Labels", isOn: $settings.deepSkyLabels)
                        Toggle("Constellation Lines", isOn: $settings.constellationLines)
                        Toggle("Orbit Lines", isOn: $settings.orbitLines)
                        Toggle("FPS Counter", isOn: $settings.fpsCounterEnabled)
                    }
                }
                .padding()
                .tabItem { Label("Display", systemImage: "eye") }
                
                Form {
                    Section("Network & API") {
                        Toggle("Live Data Connections", isOn: $settings.liveDataEnabled)
                        Toggle("Auto-download Standard Datasets", isOn: $settings.autoDownloadStandard)
                        Toggle("Offline Mode", isOn: $settings.offlineMode)
                        SecureField("NASA API Key", text: $nasaAPIKey, prompt: Text("DEMO_KEY (rate-limited)"))
                            .onSubmit(saveNASAKey)
                            .help("Free key from api.nasa.gov. Stored in your Keychain. Press Return to save.")
                        if let nasaKeyStatus {
                            Text(nasaKeyStatus).font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
                .padding()
                .tabItem { Label("Data", systemImage: "network") }
                
                Form {
                    Section("Physics") {
                        Toggle("Enable N-Body Gravity", isOn: $settings.nBodyEnabled)
                        if settings.nBodyEnabled {
                            Text("Warning: N-Body physics overrides Keplerian orbits and may cause system instability.").font(.caption).foregroundColor(.orange)
                        }
                        Toggle("Show Trails", isOn: $settings.showTrails)
                        if settings.showTrails {
                            Slider(value: Binding(get: { Double(settings.trailLength) }, set: { settings.trailLength = Int($0) }), in: 50...1000, step: 10) { Text("Trail Length") }
                        }
                    }
                }
                .padding()
                .tabItem { Label("Simulation", systemImage: "atom") }
            }
        }
        .frame(width: 560, height: 400)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
    }

    private func saveNASAKey() {
        let key = nasaAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            if key.isEmpty {
                try APIKeyManager.shared.deleteKey(for: .nasa)
                nasaKeyStatus = "Using DEMO_KEY."
            } else {
                try APIKeyManager.shared.setKey(key, for: .nasa)
                nasaKeyStatus = "Saved to Keychain."
            }
            nasaAPIKey = ""
        } catch {
            nasaKeyStatus = "Could not save key: \(error.localizedDescription)"
        }
    }
}
