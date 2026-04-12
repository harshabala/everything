import SwiftUI

struct CometCreator: View {
    @State var semiMajorAxis: Double = 5.0
    @State var eccentricity: Double = 0.9
    @State var inclination: Double = 45.0
    @State var tailLength: Double = 1.0
    var onConfirm: (OrbitalElements) -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Text("Inject Comet")
                .font(.headline)
            
            HStack {
                Text("Semi-Major Axis (AU):")
                Slider(value: $semiMajorAxis, in: 0.1...100)
                Text(String(format: "%.1f", semiMajorAxis))
                    .frame(width: 50)
            }
            
            HStack {
                Text("Eccentricity:")
                Slider(value: $eccentricity, in: 0...0.999)
                Text(String(format: "%.3f", eccentricity))
                    .frame(width: 50)
            }
            
            HStack {
                Text("Inclination (°):")
                Slider(value: $inclination, in: 0...180)
                Text(String(format: "%.1f", inclination))
                    .frame(width: 50)
            }
            
            HStack {
                Text("Tail Scale:")
                Slider(value: $tailLength, in: 0...10)
                Text(String(format: "%.1f", tailLength))
                    .frame(width: 50)
            }
            
            Button("Inject") {
                let auToM = 1.496e11
                let elements = OrbitalElements(
                    semiMajorAxis: semiMajorAxis * auToM,
                    eccentricity: eccentricity,
                    inclination: inclination * .pi / 180.0,
                    longitudeOfAscendingNode: 0,
                    argumentOfPeriapsis: 0,
                    meanAnomalyAtEpoch: 0,
                    epoch: 0,
                    mu: 1.327e20
                )
                onConfirm(elements)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(width: 350)
        .background(Color(NSColor.windowBackgroundColor))
        .cornerRadius(12)
        .shadow(radius: 10)
    }
}
