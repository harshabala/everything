import Testing
import Foundation
@testable import Everything

struct DatasetRegistryTests {

    private func entry(_ id: String, url: String, file: String, downloaded: Bool, pinned: Bool) -> DatasetInfo {
        DatasetInfo(id: id, name: "Old", description: "", category: .stars, priority: .essential,
                    downloadURL: url, mirrorURLs: [], sizeEstimateBytes: 1, sha256: nil,
                    localFilename: file, isDownloaded: downloaded, isPinned: pinned,
                    lastAccessed: Date(timeIntervalSince1970: 42), downloadedAt: nil, version: nil, readme: "")
    }

    @Test func defaultsUseRealHTTPSURLs() {
        for ds in DatasetRegistry.defaultDatasets {
            #expect(ds.downloadURL.hasPrefix("https://"), "\(ds.id)")
            #expect(!ds.downloadURL.contains("example.com"), "\(ds.id)")
        }
    }

    @Test func essentialCatalogsArePinnedToAChecksum() {
        let essential = DatasetRegistry.defaultDatasets.filter { $0.priority == .essential }
        #expect(Set(essential.map(\.id)) == ["hyg-v3", "opengcn"])
        for ds in essential {
            #expect(ds.sha256?.count == 64, "\(ds.id)")
        }
    }

    @Test func unusedEphemerisIsNotEssential() {
        let de440 = DatasetRegistry.defaultDatasets.first { $0.id == "de440-planets" }
        #expect(de440?.priority == .optional)
    }

    @Test func mergeRefreshesCatalogFieldsAndKeepsUserState() {
        let persisted = ["opengcn": entry("opengcn", url: "https://example.com/opengcn.csv", file: "opengcn.csv", downloaded: false, pinned: false)]
        let merged = DatasetRegistry.merged(persisted: persisted, defaults: DatasetRegistry.defaultDatasets)
        let ngc = merged["opengcn"]
        #expect(ngc?.downloadURL.contains("OpenNGC") == true)
        #expect(ngc?.sha256 != nil)
        #expect(ngc?.isPinned == false)
        #expect(ngc?.lastAccessed == Date(timeIntervalSince1970: 42))
    }

    @Test func mergeKeepsDownloadOnlyWhenFileIsUnchanged() {
        let defaults = DatasetRegistry.defaultDatasets
        let tle = defaults.first { $0.id == "tle-stations" }!
        let persisted = [
            "tle-stations": entry("tle-stations", url: "https://celestrak.com/old.txt", file: tle.localFilename, downloaded: true, pinned: false),
            "hyg-v3": entry("hyg-v3", url: "https://example.com/hyg-v3.csv", file: "hyg-v3.csv", downloaded: true, pinned: true),
        ]
        let merged = DatasetRegistry.merged(persisted: persisted, defaults: defaults)
        #expect(merged["tle-stations"]?.isDownloaded == true)
        #expect(merged["hyg-v3"]?.isDownloaded == false)
        #expect(merged["hyg-v3"]?.isPinned == true)
    }

    @Test func mergeKeepsUserAddedDatasets() {
        let custom = entry("my-catalog", url: "https://example.org/mine.csv", file: "mine.csv", downloaded: true, pinned: false)
        let merged = DatasetRegistry.merged(persisted: ["my-catalog": custom], defaults: DatasetRegistry.defaultDatasets)
        #expect(merged["my-catalog"]?.downloadURL == "https://example.org/mine.csv")
        #expect(merged.count == DatasetRegistry.defaultDatasets.count + 1)
    }
}
