import SwiftUI

struct ObjectInspector: View {
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading) {
                    Text(appState.selectedObjectName ?? "Unknown")
                        .font(.title2.bold())
                    Text(appState.selectedObjectType ?? "Object")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button {
                    appState.clearSelection()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close inspector")
            }
            .padding()
            
            Divider()
            
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    
                    if !appState.selectedObjectStats.isEmpty {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(appState.selectedObjectStats.sorted(by: { $0.key < $1.key }), id: \.key) { key, value in
                                VStack(alignment: .leading) {
                                    Text(key).font(.caption2).foregroundColor(.secondary)
                                    Text(value).font(.caption.monospaced()).lineLimit(1)
                                }
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.white.opacity(0.05))
                                .cornerRadius(6)
                            }
                        }
                    }
                    
                    if !appState.selectedObjectLiveData.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Live Data", systemImage: "antenna.radiowaves.left.and.right")
                                .font(.caption.bold())
                                .foregroundColor(.orange)
                            
                            ForEach(appState.selectedObjectLiveData.sorted(by: { $0.key < $1.key }), id: \.key) { key, value in
                                HStack {
                                    Text(key).font(.caption2).foregroundColor(.secondary)
                                    Spacer()
                                    Text(value).font(.caption.monospaced().bold()).foregroundColor(.orange)
                                }
                            }
                        }
                        .padding(12)
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(8)
                    }
                    
                    if let desc = appState.selectedObjectDescription {
                        Text(desc)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    
                    if !appState.selectedObjectFacts.isEmpty {
                        DisclosureGroup("Fun Facts") {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(appState.selectedObjectFacts, id: \.self) { fact in
                                    HStack(alignment: .top) {
                                        Text("•").foregroundColor(.secondary)
                                        Text(fact).font(.caption2).foregroundColor(.secondary)
                                    }
                                }
                            }
                            .padding(.top, 4)
                        }
                        .font(.caption.bold())
                    }
                    
                    HStack(spacing: 12) {
                        Button {
                            // Action Go To
                            EventSystem.post(.focusCamera)
                        } label: {
                            Label("Track", systemImage: "eye")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        
                        if let wiki = appState.selectedObjectWikipediaURL {
                            Button {
                                NSWorkspace.shared.open(wiki)
                            } label: {
                                Image(systemName: "globe")
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding()
            }
        }
        .frame(width: 300)
        .frame(maxHeight: 500)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
        .padding(.trailing, 20)
    }
}
