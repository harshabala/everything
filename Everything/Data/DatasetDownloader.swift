import Foundation
import Combine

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
    private let maxConcurrent = 3
    private var queue: [String] = []
    
    private override init() {
        super.init()
        let config = URLSessionConfiguration.background(withIdentifier: "com.everything.downloads")
        self.session = URLSession(configuration: config, delegate: SessionDelegate(downloader: self), delegateQueue: nil)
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
        let activeCount = tasks.values.filter { if case .downloading = $0.status { return true } else { return false } }.count
        if activeCount >= maxConcurrent { return }
        
        while activeCount < maxConcurrent, !queue.isEmpty {
            let id = queue.removeFirst()
            startDownload(datasetID: id)
        }
    }
    
    private func startDownload(datasetID: String) {
        guard let ds = DatasetRegistry.shared.datasets[datasetID], let url = URL(string: ds.downloadURL) else {
            tasks[datasetID]?.status = .failed("Invalid URL")
            return
        }
        
        var sessionTask: URLSessionDownloadTask
        if let resumeData = tasks[datasetID]?.resumeData {
            sessionTask = session.downloadTask(withResumeData: resumeData)
        } else {
            sessionTask = session.downloadTask(with: url)
            sessionTask.taskDescription = datasetID
        }
        
        tasks[datasetID]?.status = .downloading
        tasks[datasetID]?.urlSessionTask = sessionTask
        sessionTask.resume()
    }
    
    func markFinished(datasetID: String, tempURL: URL) {
        guard let ds = DatasetRegistry.shared.datasets[datasetID] else { return }
        tasks[datasetID]?.status = .verifying
        
        let dest = DatasetRegistry.shared.datasetsDirectory().appendingPathComponent(ds.localFilename)
        try? FileManager.default.removeItem(at: dest)
        do {
            try FileManager.default.moveItem(at: tempURL, to: dest)
            DatasetRegistry.shared.markDownloaded(id: datasetID, at: dest)
            tasks[datasetID]?.status = .completed
            EventSystem.post(.datasetDownloaded, userInfo: ["id": datasetID])
        } catch {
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
        Task { @MainActor in downloader?.markFinished(datasetID: id, tempURL: location) }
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
