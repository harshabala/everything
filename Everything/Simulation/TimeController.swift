import Foundation

@MainActor
class TimeController: ObservableObject {
    nonisolated(unsafe) private static var _shared_TimeController: TimeController = {
        var instance: TimeController!
        MainActor.assumeIsolated {
            instance = TimeController()
        }
        return instance
    }()
    nonisolated(unsafe) static var shared: TimeController { _shared_TimeController }
    
    @Published var currentDate: Date = Date()
    @Published var timeScale: Double = 1.0
    @Published var isPaused: Bool = false
    
    @Published var formattedDate: String = ""
    @Published var julianDate: Double = 0.0
    
    var formattedScale: String {
        if isPaused { return "Paused" }
        if timeScale == 1.0 { return "Real-time" }
        if timeScale == -1.0 { return "Reverse Real-time" }
        if abs(timeScale) < 60 { return String(format: "%.1fx", timeScale) }
        if abs(timeScale) < 3600 { return String(format: "%.1f min/s", timeScale / 60) }
        if abs(timeScale) < 86400 { return String(format: "%.1f hr/s", timeScale / 3600) }
        return String(format: "%.1f day/s", timeScale / 86400)
    }
    
    private var timer: Timer?
    private var lastTickTime: TimeInterval = 0
    
    private init() {
        updateStrings()
    }
    
    func start() {
        stop()
        lastTickTime = CFAbsoluteTimeGetCurrent()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() } // scheduled on the main run loop
        }
    }
    
    func stop() {
        timer?.invalidate()
        timer = nil
    }
    
    func tick() {
        let now = CFAbsoluteTimeGetCurrent()
        let dt = now - lastTickTime
        lastTickTime = now
        
        if !isPaused {
            let simDelta = dt * timeScale
            currentDate.addTimeInterval(simDelta)
            updateStrings()
            
            if abs(simDelta) > 0.1 {
                EventSystem.post(.timeChanged, userInfo: ["date": currentDate, "jd": julianDate])
            }
        }
    }
    
    func pause() {
        isPaused = true
    }
    
    func resume() {
        isPaused = false
    }
    
    func togglePause() {
        isPaused.toggle()
    }
    
    func setSpeed(_ scale: Double) {
        timeScale = max(-1_000_000, min(1_000_000, scale))
    }
    
    func reverseTime() {
        timeScale = -timeScale
    }
    
    func jumpToDate(_ date: Date) {
        currentDate = date
        updateStrings()
        EventSystem.post(.timeChanged, userInfo: ["date": currentDate, "jd": julianDate])
    }
    
    func jumpToNow() {
        jumpToDate(Date())
    }
    
    func realTime() { setSpeed(1.0) }
    func minutePerSecond() { setSpeed(60.0) }
    func hourPerSecond() { setSpeed(3600.0) }
    func dayPerSecond() { setSpeed(86400.0) }
    func yearPerSecond() { setSpeed(31557600.0) }
    
    nonisolated static func toJulianDate(_ date: Date) -> Double {
        return (date.timeIntervalSince1970 / 86400.0) + 2440587.5
    }
    
    private func updateStrings() {
        self.julianDate = TimeController.toJulianDate(currentDate)
        
        let formatter = DateFormatter()
        if abs(timeScale) < 3600 {
            formatter.dateStyle = .medium
            formatter.timeStyle = .medium
        } else if abs(timeScale) < 86400 {
            formatter.dateStyle = .medium
            formatter.timeStyle = .short
        } else {
            formatter.dateStyle = .long
            formatter.timeStyle = .none
        }
        self.formattedDate = formatter.string(from: currentDate)
    }
}
