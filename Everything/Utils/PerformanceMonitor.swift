import Foundation
import Combine
import CoreGraphics
import Darwin

@MainActor
class PerformanceMonitor: ObservableObject {
    @Published var fps: Double = 0.0
    @Published var gpuTime: Double = 0.0
    @Published var cpuTime: Double = 0.0
    @Published var memoryUsage: Int64 = 0
    @Published var vramUsage: Int64 = 0
    
    private var frameStartTime: CFAbsoluteTime = 0
    private var frameCount: Int = 0
    private var lastFpsTime: CFAbsoluteTime = 0
    private var timer: Timer?
    
    init() {
        lastFpsTime = CFAbsoluteTimeGetCurrent()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateMemory() } // scheduled on the main run loop
        }
    }
    
    func startFrame() {
        frameStartTime = CFAbsoluteTimeGetCurrent()
    }
    
    func endFrame() {
        let now = CFAbsoluteTimeGetCurrent()
        cpuTime = (now - frameStartTime) * 1000.0
        
        frameCount += 1
        if now - lastFpsTime >= 1.0 {
            fps = Double(frameCount) / (now - lastFpsTime)
            frameCount = 0
            lastFpsTime = now
        }
    }
    
    func recordGPUTime(_ ms: Double) {
        gpuTime = ms
    }
    
    func updateMemory() {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size)/4
        
        let kerr: kern_return_t = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_,
                          task_flavor_t(MACH_TASK_BASIC_INFO),
                          $0,
                          &count)
            }
        }
        
        if kerr == KERN_SUCCESS {
            DispatchQueue.main.async {
                self.memoryUsage = Int64(info.resident_size)
            }
        }
    }
    
    func report() -> String {
        return String(format: "FPS: %.1f | CPU: %.1fms | GPU: %.1fms | RAM: %d MB", 
                      fps, cpuTime, gpuTime, memoryUsage / 1048576)
    }
}
