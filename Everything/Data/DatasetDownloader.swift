import Foundation
import Combine
import CryptoKit

/// Checks a finished download before it is accepted as a dataset.
enum DatasetFileVerifier {
    enum Failure: Error, Equatable, LocalizedError {
        case httpStatus(Int)
        case emptyFile
        case checksumMismatch

        var errorDescription: String? {
            switch self {
            case .httpStatus(let code): return "Server returned HTTP \(code)"
            case .emptyFile: return "Downloaded file is empty"
            case .checksumMismatch: return "Checksum does not match the catalogue"
            }
        }
    }

    static func verify(fileURL: URL, response: URLResponse?, expectedSHA256: String?) throws {
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw Failure.httpStatus(http.statusCode)
        }
        let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard size > 0 else { throw Failure.emptyFile }
        guard let expected = expectedSHA256?.lowercased(), !expected.isEmpty else { return }
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        let actual = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        guard actual == expected else { throw Failure.checksumMismatch }
    }
}

enum DownloadStatus {
    case queued, downloading, paused, verifying, completed, failed(String)
}

struct DownloadTask: Identifiable {
    let id: String
    var status: DownloadStatus
    var bytesDownloaded: Int64
    var totalBytes: Int64
    
    var progress: Double {
        totalBytes > 0 ? Double(bytesDownloaded) / Double(totalBytes) : 0.0
    }
    var startedAt: Date
    var urlSessionTask: URLSessionDownloadTask?
    var resumeData: Data?
}

@MainActor
class DatasetDownloader: NSObject, ObservableObject {
    nonisolated(unsafe) private static var _shared_DatasetDownloader: DatasetDownloader = {
        var instance: DatasetDownloader!
        MainActor.assumeIsolated {
            instance = DatasetDownloader()
        }
        return instance
    }()
    nonisolated(unsafe) static var shared: DatasetDownloader { _shared_DatasetDownloader }
    
    @Published var tasks: [String: DownloadTask] = [:]
    
    private var session: URLSession!
    private var sessionDelegate: SessionDelegate!
    private let maxConcurrent = 3
    private var queue: [String] = []
    
    private override init() {
        super.init()
        // A background session needs an app bundle identifier, which a SwiftPM executable lacks.
        let config = URLSessionConfiguration.default
        sessionDelegate = SessionDelegate(downloader: self)
        self.session = URLSession(configuration: config, delegate: sessionDelegate, delegateQueue: nil)
    }
    
    func enqueue(datasetID: String) {
        if tasks[datasetID] != nil { return }
        tasks[datasetID] = DownloadTask(id: datasetID, status: .queued, bytesDownloaded: 0, totalBytes: 0, startedAt: Date(), urlSessionTask: nil, resumeData: nil)
        queue.append(datasetID)
        processQueue()
    }
    
    func enqueueAll(priority: DataPriority) {
        let registry = DatasetRegistry.shared
        for ds in registry.datasets.values where ds.priority == priority && !ds.isDownloaded {
            enqueue(datasetID: ds.id)
        }
    }
    
    func cancel(id: String) {
        if let task = tasks[id] {
            task.urlSessionTask?.cancel()
            tasks.removeValue(forKey: id)
            queue.removeAll { $0 == id }
            processQueue()
        }
    }
    
    func pause(id: String) {
        guard let task = tasks[id], case .downloading = task.status else { return }
        task.urlSessionTask?.cancel { data in
            DispatchQueue.main.async {
                self.tasks[id]?.resumeData = data
                self.tasks[id]?.status = .paused
                self.processQueue()
            }
        }
    }
    
    func resume(id: String) {
        guard var task = tasks[id], case .paused = task.status else { return }
        task.status = .queued
        tasks[id] = task
        if !queue.contains(id) { queue.append(id) }
        processQueue()
    }
    
    private func processQueue() {
        var activeCount = tasks.values.filter { if case .downloading = $0.status { return true } else { return false } }.count
        while activeCount < maxConcurrent, !queue.isEmpty {
            let id = queue.removeFirst()
            startDownload(datasetID: id)
            activeCount += 1
        }
    }
    
    private func startDownload(datasetID: String) {
        guard let ds = DatasetRegistry.shared.datasets[datasetID], let url = URL(string: ds.downloadURL) else {
            tasks[datasetID]?.status = .failed("Invalid URL")
            return
        }
        
        let sessionTask: URLSessionDownloadTask
        if let resumeData = tasks[datasetID]?.resumeData {
            sessionTask = session.downloadTask(withResumeData: resumeData)
        } else {
            sessionTask = session.downloadTask(with: url)
        }
        sessionTask.taskDescription = datasetID
        sessionDelegate.setExpectedSHA256(ds.sha256, for: datasetID)
        
        tasks[datasetID]?.status = .downloading
        tasks[datasetID]?.urlSessionTask = sessionTask
        sessionTask.resume()
    }
    
    /// `stagedURL` is a verified file the session delegate already moved out of URLSession's temp area.
    func markFinished(datasetID: String, stagedURL: URL) {
        guard let ds = DatasetRegistry.shared.datasets[datasetID] else { return }
        let dest = DatasetRegistry.shared.datasetsDirectory().appendingPathComponent(ds.localFilename)
        try? FileManager.default.removeItem(at: dest)
        do {
            try FileManager.default.moveItem(at: stagedURL, to: dest)
            DatasetRegistry.shared.markDownloaded(id: datasetID, at: dest)
            tasks[datasetID]?.status = .completed
            EventSystem.post(.datasetDownloaded, userInfo: ["id": datasetID])
        } catch {
            try? FileManager.default.removeItem(at: stagedURL)
            tasks[datasetID]?.status = .failed(error.localizedDescription)
        }
        processQueue()
    }
    
    func updateProgress(datasetID: String, written: Int64, total: Int64) {
        tasks[datasetID]?.bytesDownloaded = written
        tasks[datasetID]?.totalBytes = total
    }
    
    func markFailed(datasetID: String, error: Error) {
        tasks[datasetID]?.status = .failed(error.localizedDescription)
        processQueue()
    }
}

class SessionDelegate: NSObject, URLSessionDownloadDelegate {
    weak var downloader: DatasetDownloader?
    init(downloader: DatasetDownloader) { self.downloader = downloader }
    
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let id = downloadTask.taskDescription else { return }
        // URLSession deletes `location` when this method returns, so verify and move it now.
        let expectedSHA = expectedSHA256(for: id)
        do {
            try DatasetFileVerifier.verify(fileURL: location, response: downloadTask.response, expectedSHA256: expectedSHA)
            let staged = FileManager.default.temporaryDirectory.appendingPathComponent("everything-\(id)-\(UUID().uuidString)")
            try FileManager.default.moveItem(at: location, to: staged)
            Task { @MainActor in downloader?.markFinished(datasetID: id, stagedURL: staged) }
        } catch {
            Task { @MainActor in downloader?.markFailed(datasetID: id, error: error) }
        }
    }

    // The registry is main-actor bound, so checksums are copied here when a download starts.
    private let lock = NSLock()
    private var expectedChecksums: [String: String] = [:]

    func setExpectedSHA256(_ sha: String?, for id: String) {
        lock.lock(); defer { lock.unlock() }
        expectedChecksums[id] = sha
    }

    private func expectedSHA256(for id: String) -> String? {
        lock.lock(); defer { lock.unlock() }
        return expectedChecksums[id]
    }
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let id = downloadTask.taskDescription else { return }
        Task { @MainActor in downloader?.updateProgress(datasetID: id, written: totalBytesWritten, total: totalBytesExpectedToWrite) }
    }
    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let err = error, let id = task.taskDescription {
            Task { @MainActor in downloader?.markFailed(datasetID: id, error: err) }
        }
    }
}
