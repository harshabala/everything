import SwiftUI

struct LocationBreadcrumb: View {
    let path: [String]
    
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<path.count, id: \.self) { index in
                Text(path[index])
                    .font(.subheadline)
                    .fontWeight(index == path.count - 1 ? .bold : .regular)
                    .foregroundColor(index == path.count - 1 ? .white : .secondary)
                
                if index < path.count - 1 {
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
    }
}
