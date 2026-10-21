import SwiftUI

struct SearchBar: View {
    @EnvironmentObject var appState: AppState
    @State private var query = ""
    @State private var isSearching = false
    @State private var results: [SearchResult] = []
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                
                TextField("Search object, constellation, satellite...", text: $query)
                    .textFieldStyle(PlainTextFieldStyle())
                    .onChange(of: query) { _, newValue in
                        debounceSearch(newValue)
                    }
                    .onKeyPress(.escape) {
                        appState.showSearch = false
                        return .handled
                    }
                
                if isSearching {
                    ProgressView().controlSize(.small)
                } else if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }.buttonStyle(PlainButtonStyle())
                    .accessibilityLabel("Clear search")
                }
            }
            .padding()
            .background(.ultraThinMaterial)
            
            if !query.isEmpty || !results.isEmpty {
                Divider()
                ScrollView {
                    LazyVStack(spacing: 0) {
                        if query.isEmpty {
                            ForEach(popularResults(), id: \.entry.id) { r in
                                SearchResultRow(result: r)
                                    .onTapGesture { select(r) }
                            }
                        } else {
                            ForEach(results, id: \.entry.id) { r in
                                SearchResultRow(result: r)
                                    .onTapGesture { select(r) }
                            }
                        }
                    }
                }
                .frame(maxHeight: 300)
                .background(.ultraThinMaterial)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .cornerRadius(12)
        .frame(width: 400)
    }
    
    private func select(_ r: SearchResult) {
        appState.selectObject(
            id: r.entry.id,
            name: r.entry.name,
            type: r.entry.type.rawValue,
            stats: [:],
            description: r.entry.description
        )
        EventSystem.post(.cameraFlyTo, userInfo: ["target": r.entry.id, "type": r.entry.type.rawValue])
        query = ""
        withAnimation { appState.showSearch = false }
    }
    
    private func debounceSearch(_ q: String) {
        isSearching = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard query == q else { return }
            if q.isEmpty {
                withAnimation { results = [] }
            } else {
                withAnimation { results = AppCoordinator.shared.searchIndex.search(query: q, limit: 20) }
            }
            isSearching = false
        }
    }
    
    private func popularResults() -> [SearchResult] {
        AppCoordinator.shared.searchIndex.popularSearches().map {
            SearchResult(entry: $0, relevanceScore: 1.0, matchedOn: $0.name)
        }
    }
}

struct SearchResultRow: View {
    let result: SearchResult
    @State private var hover = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hoverAnimation: Animation {
        reduceMotion ? .linear(duration: 0.02) : .easeInOut(duration: 0.15)
    }

    var body: some View {
        HStack {
            Image(systemName: iconName)
                .foregroundColor(.blue)
                .frame(width: 24)
            Text(result.entry.name)
            if result.matchedOn != result.entry.name {
                Text("(\(result.matchedOn))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Text(result.entry.type.rawValue.capitalized)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(hover ? Color.white.opacity(0.1) : Color.clear)
        .animation(hoverAnimation, value: hover)
        .onHover { h in hover = h }
    }
    
    private var iconName: String {
        switch result.entry.type {
        case .star: return "star.fill"
        case .planet: return "globe"
        case .moon: return "moon.fill"
        case .satellite: return "antenna.radiowaves.left.and.right"
        case .deepSky: return "sparkles"
        case .dwarfPlanet: return "circle.dotted"
        case .constellation: return "star.circle"
        }
    }
}
