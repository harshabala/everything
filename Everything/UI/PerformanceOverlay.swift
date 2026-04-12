import SwiftUI

struct PerformanceOverlay: View {
    @ObservedObject var monitor: PerformanceMonitor
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(String(format: "FPS: %.1f", monitor.fps))
                .foregroundColor(fpsColor(monitor.fps))
                .fontWeight(.bold)
            
            Text(String(format: "CPU: %.1f ms", monitor.cpuTime))
            Text(String(format: "GPU: %.1f ms", monitor.gpuTime))
            Text(String(format: "RAM: %.1f MB", Double(monitor.memoryUsage) / 1048576.0))
            Text(String(format: "VRAM: %.1f MB", Double(monitor.vramUsage) / 1048576.0))
        }
        .font(.system(.caption, design: .monospaced))
        .padding(8)
        .background(Color.black.opacity(0.6))
        .foregroundColor(.white)
        .cornerRadius(6)
    }
    
    private func fpsColor(_ fps: Double) -> Color {
        if fps >= 55 { return .green }
        if fps >= 30 { return .yellow }
        return .red
    }
}
