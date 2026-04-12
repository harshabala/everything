import Foundation

enum LogLevel: String {
    case debug = "DEBUG"
    case info = "INFO"
    case warning = "WARN"
    case error = "ERROR"
    case critical = "CRITICAL"
}

enum Subsystem: String {
    case rendering = "RENDER"
    case data = "DATA"
    case simulation = "SIM"
    case ui = "UI"
    case network = "NET"
    case storage = "STORE"
}

struct LogEntry {
    let timestamp: Date
    let level: LogLevel
    let subsystem: Subsystem
    let message: String
    let file: String
    let line: Int
}

class EverythingLogger {
    static let shared = EverythingLogger()
    private var logCache: [LogEntry] = []
    private let logQueue = DispatchQueue(label: "com.everything.logger")
    private let maxFileSize: UInt64 = 10 * 1024 * 1024
    
    private init() {}
    
    func log(_ level: LogLevel, _ subsystem: Subsystem, _ message: String, file: String = #file, line: Int = #line) {
        let entry = LogEntry(
            timestamp: Date(),
            level: level,
            subsystem: subsystem,
            message: message,
            file: (file as NSString).lastPathComponent,
            line: line
        )
        
        logQueue.async {
            if self.logCache.count > 5000 {
                self.logCache.removeFirst(1000)
            }
            self.logCache.append(entry)
            self.printToConsole(entry)
            self.writeToFile(entry)
        }
    }
    
    private func printToConsole(_ entry: LogEntry) {
        #if DEBUG
        let formatter = ISO8601DateFormatter()
        let timeString = formatter.string(from: entry.timestamp)
        print("[\(timeString)] [\(entry.level.rawValue)] [\(entry.subsystem.rawValue)] \(entry.file):\(entry.line) - \(entry.message)")
        #endif
    }
    
    private func writeToFile(_ entry: LogEntry) {
        let fileManager = FileManager.default
        guard let libraryURL = fileManager.urls(for: .libraryDirectory, in: .userDomainMask).first else { return }
        let logDir = libraryURL.appendingPathComponent("Logs/Everything")
        let logFile = logDir.appendingPathComponent("everything.log")
        
        do {
            if !fileManager.fileExists(atPath: logDir.path) {
                try fileManager.createDirectory(at: logDir, withIntermediateDirectories: true)
            }
            
            if fileManager.fileExists(atPath: logFile.path) {
                let attr = try fileManager.attributesOfItem(atPath: logFile.path)
                if let size = attr[.size] as? UInt64, size > maxFileSize {
                    rotateLogs(in: logDir)
                }
            } else {
                fileManager.createFile(atPath: logFile.path, contents: nil)
            }
            
            let formatter = ISO8601DateFormatter()
            let timeString = formatter.string(from: entry.timestamp)
            let str = "[\(timeString)] [\(entry.level.rawValue)] [\(entry.subsystem.rawValue)] \(entry.file):\(entry.line) - \(entry.message)\n"
            
            if let fileHandle = try? FileHandle(forWritingTo: logFile) {
                fileHandle.seekToEndOfFile()
                if let data = str.data(using: .utf8) {
                    fileHandle.write(data)
                }
                fileHandle.closeFile()
            }
        } catch {
            print("Logger failed to write: \(error)")
        }
    }
    
    private func rotateLogs(in directory: URL) {
        let fileManager = FileManager.default
        let logFile = directory.appendingPathComponent("everything.log")
        let oldLog3 = directory.appendingPathComponent("everything.3.log")
        let oldLog2 = directory.appendingPathComponent("everything.2.log")
        let oldLog1 = directory.appendingPathComponent("everything.1.log")
        
        try? fileManager.removeItem(at: oldLog3)
        if fileManager.fileExists(atPath: oldLog2.path) { try? fileManager.moveItem(at: oldLog2, to: oldLog3) }
        if fileManager.fileExists(atPath: oldLog1.path) { try? fileManager.moveItem(at: oldLog1, to: oldLog2) }
        if fileManager.fileExists(atPath: logFile.path) { try? fileManager.moveItem(at: logFile, to: oldLog1) }
    }
    
    func getLogs(subsystem: Subsystem? = nil, since: Date? = nil) -> [LogEntry] {
        return logQueue.sync {
            return logCache.filter { entry in
                if let s = subsystem, entry.subsystem != s { return false }
                if let d = since, entry.timestamp < d { return false }
                return true
            }
        }
    }
}
