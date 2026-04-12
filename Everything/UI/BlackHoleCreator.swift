import SwiftUI

struct BlackHoleCreator: View {
    @State var mass: Double = 10.0
    @State var spinParameter: Double = 0.0
    @State var showAccretionDisk: Bool = true
    var onConfirm: (Double, Double, Bool) -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Text("Inject Black Hole")
                .font(.headline)
            
            HStack {
                Text("Mass (M☉):")
                Slider(value: $mass, in: 1...1000)
                Text(String(format: "%.1f", mass))
                    .frame(width: 50)
            }
            
            HStack {
                Text("Spin:")
                Slider(value: $spinParameter, in: 0...0.998)
                Text(String(format: "%.3f", spinParameter))
                    .frame(width: 50)
            }
            
            Toggle("Accretion Disk", isOn: $showAccretionDisk)
            
            Button("Inject") {
                onConfirm(mass, spinParameter, showAccretionDisk)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(width: 300)
        .background(Color(NSColor.windowBackgroundColor))
        .cornerRadius(12)
        .shadow(radius: 10)
    }
}
