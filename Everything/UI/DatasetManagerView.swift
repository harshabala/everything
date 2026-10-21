import SwiftUI

struct DatasetManagerView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var storage: StorageManager
    @EnvironmentObject var downloader: DatasetDownloader
    @EnvironmentObject var registry: DatasetRegistry
    
    @State private var selectedTab = 0
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Datasets").font(.headline)
                Spacer()
                Button { withAnimation { appState.showDatasetManager = false } } label: {
                    Image(systemName: "xmark").foregroundColor(.secondary)
                }.buttonStyle(.plain)
                .accessibilityLabel("Close")
                .help("Close")
            }
            .padding()
            
            VStack(spacing: 4) {
                StorageGauge(usedBytes: storage.usedBytes, totalBytes: storage.budgetBytes)
                    .frame(height: 8)
                HStack {
                    Text("Used: " + storage.formattedUsage())
                    Spacer()
                    Text("Free: \(storage.systemFreeBytes / 1_000_000_000) GB")
                }
                .font(.caption2)
                .foregroundColor(.secondary)
                
                BudgetSlider(budget: $storage.budgetBytes)
                    .padding(.top, 8)
            }
            .padding(.horizontal)
            .padding(.bottom)
            
            Picker("", selection: $selectedTab) {
                Text("Available").tag(0)
                Text("Downloaded").tag(1)
                Text("Active").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            
            Divider().padding(.top)
            
            ScrollView {
                LazyVStack(spacing: 0) {
                    if selectedTab == 0 {
                        // Available
                        ForEach(DataCategory.allCases, id: \.self) { cat in
                            let items = registry.datasetsByCategory()[cat]?.filter { !$0.isDownloaded } ?? []
                            if !items.isEmpty {
                                Section(header: Text(cat.rawValue.capitalized).font(.caption.bold()).frame(maxWidth: .infinity, alignment: .leading).padding().background(Color.white.opacity(0.05))) {
                                    ForEach(items) { ds in
                                        DatasetRow(dataset: ds)
                                    }
                                }
                            }
                        }
                    } else if selectedTab == 1 {
                        // Downloaded
                        let downloaded = registry.datasets.values.filter { $0.isDownloaded }
                        ForEach(Array(downloaded)) { ds in
                            DatasetRow(dataset: ds)
                        }
                    } else {
                        // Active
                        ForEach(Array(downloader.tasks.values)) { task in
                            ActiveDownloadRow(task: task)
                        }
                    }
                }
            }
            
            Divider()
            
            HStack {
                Button("Clear Optional") {
                    let optional = DatasetRegistry.shared.datasets.values.filter { $0.priority == .optional && $0.isDownloaded }
                    let fm = FileManager.default
                    for ds in optional {
                        if let url = DatasetRegistry.shared.localURL(for: ds.id) {
                            try? fm.removeItem(at: url)
                        }
                        if var updated = DatasetRegistry.shared.datasets[ds.id] {
                            updated.isDownloaded = false
                            DatasetRegistry.shared.datasets[ds.id] = updated
                        }
                    }
                    DatasetRegistry.shared.persist()
                    StorageManager.shared.refresh()
                }
                .buttonStyle(.bordered)
                
                Spacer()
                
                Button("Download All Standard") {
                    downloader.enqueueAll(priority: .standard)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .frame(width: 350)
        .frame(maxHeight: 600)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
        .padding(.leading, 20)
    }
}

struct DatasetRow: View {
    let dataset: DatasetInfo
    @EnvironmentObject var downloader: DatasetDownloader
    @EnvironmentObject var registry: DatasetRegistry
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(dataset.name).font(.subheadline)
                HStack {
                    Text(priorityString)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(priorityColor.opacity(0.3))
                        .cornerRadius(4)
                    
                    Text("\(dataset.sizeEstimateBytes / 1_000_000) MB")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
            
            if dataset.isDownloaded {
                Button {
                    // Pin/unpin
                    if dataset.isPinned { StorageManager.shared.unpin(dataset.id) }
                    else { StorageManager.shared.pin(dataset.id) }
                } label: {
                    Image(systemName: dataset.isPinned ? "pin.fill" : "pin")
                }
                .buttonStyle(.plain)
                .accessibilityLabel(dataset.isPinned ? "Unpin \(dataset.name)" : "Pin \(dataset.name)")
                .help(dataset.isPinned ? "Unpin: allow automatic eviction" : "Pin: never evict automatically")
                .foregroundColor(dataset.isPinned ? .blue : .secondary)
                
                Button {
                    StorageManager.shared.remove(dataset.id)
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete \(dataset.name)")
                .help("Delete downloaded file")
                .foregroundColor(.red)
            } else {
                Button {
                    downloader.enqueue(datasetID: dataset.id)
                } label: {
                    Image(systemName: "icloud.and.arrow.down")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Download \(dataset.name)")
                .help("Download")
                .foregroundColor(.accentColor)
            }
        }
        .padding()
        Divider()
    }
    
    var priorityString: String {
        switch dataset.priority {
        case .essential: return "Essential"
        case .standard: return "Standard"
        case .optional: return "Optional"
        }
    }
    
    var priorityColor: Color {
        switch dataset.priority {
        case .essential: return .red
        case .standard: return .blue
        case .optional: return .gray
        }
    }
}

struct ActiveDownloadRow: View {
    let task: DownloadTask
    @EnvironmentObject var downloader: DatasetDownloader
    
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(DatasetRegistry.shared.datasets[task.id]?.name ?? task.id)
                    .font(.subheadline)
                Spacer()
                Button {
                    downloader.cancel(id: task.id)
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                }.buttonStyle(.plain)
                .accessibilityLabel("Cancel download")
                .help("Cancel download")
            }
            ProgressView(value: task.progress)
            HStack {
                Text(statusText).font(.caption2).foregroundColor(.secondary)
                Spacer()
                Text("\(task.bytesDownloaded / 1_000_000) / \(task.totalBytes / 1_000_000) MB")
                    .font(.caption2.monospaced())
            }
        }
        .padding()
        Divider()
    }
    
    var statusText: String {
        switch task.status {
        case .queued: return "Queued"
        case .downloading: return "Downloading..."
        case .paused: return "Paused"
        case .verifying: return "Verifying..."
        case .completed: return "Completed"
        case .failed(let err): return "Failed: \(err)"
        }
    }
}

struct StorageGauge: View {
    let usedBytes: Int64
    let totalBytes: Int64
    
    var body: some View {
        GeometryReader { geo in
            let ratio = min(1.0, Double(usedBytes) / Double(max(1, totalBytes)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.1))
                Capsule().fill(fillColor(ratio: ratio))
                    .frame(width: max(0, geo.size.width * ratio))
            }
        }
    }
    
    // Updated threshold based on spec
    func fillColor(ratio: Double) -> Color {
        if ratio > 0.90 { return .red }
        if ratio > 0.70 { return .orange }
        return .blue
    }
}

struct BudgetSlider: View {
    @Binding var budget: Int64
    @State private var sliderVal: Double = 25.0
    
    var body: some View {
        HStack {
            Text("Limit:")
            Slider(value: $sliderVal, in: 5...40, step: 1)
                .onChange(of: sliderVal) { _, val in
                    StorageManager.shared.setBudget(Int64(val) * 1_000_000_000)
                }
                .onAppear {
                    sliderVal = Double(budget) / 1_000_000_000
                }
            Text("\(Int(sliderVal)) GB")
                .frame(width: 45, alignment: .trailing)
        }
        .font(.caption)
    }
}
