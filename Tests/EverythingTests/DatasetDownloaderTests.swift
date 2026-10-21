import Testing
import Foundation
@testable import Everything

struct DatasetDownloaderTests {

    private func tempFile(_ contents: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("everything-test-\(UUID().uuidString)")
        try Data(contents.utf8).write(to: url)
        return url
    }

    private func response(_ status: Int) -> HTTPURLResponse {
        HTTPURLResponse(url: URL(string: "https://example.org/x")!, statusCode: status, httpVersion: nil, headerFields: nil)!
    }

    // sha256("hello")
    private let helloSHA = "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"

    @Test func acceptsMatchingChecksum() throws {
        let file = try tempFile("hello")
        defer { try? FileManager.default.removeItem(at: file) }
        try DatasetFileVerifier.verify(fileURL: file, response: response(200), expectedSHA256: helloSHA)
    }

    @Test func checksumComparisonIgnoresCase() throws {
        let file = try tempFile("hello")
        defer { try? FileManager.default.removeItem(at: file) }
        try DatasetFileVerifier.verify(fileURL: file, response: response(200), expectedSHA256: helloSHA.uppercased())
    }

    @Test func rejectsChecksumMismatch() throws {
        let file = try tempFile("tampered")
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(throws: DatasetFileVerifier.Failure.checksumMismatch) {
            try DatasetFileVerifier.verify(fileURL: file, response: response(200), expectedSHA256: helloSHA)
        }
    }

    @Test func rejectsHTTPErrorPages() throws {
        let file = try tempFile("<html>Not Found</html>")
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(throws: DatasetFileVerifier.Failure.httpStatus(404)) {
            try DatasetFileVerifier.verify(fileURL: file, response: response(404), expectedSHA256: nil)
        }
    }

    @Test func rejectsEmptyFiles() throws {
        let file = try tempFile("")
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(throws: DatasetFileVerifier.Failure.emptyFile) {
            try DatasetFileVerifier.verify(fileURL: file, response: response(200), expectedSHA256: nil)
        }
    }

    @Test func acceptsUnpinnedNonEmptyFile() throws {
        let file = try tempFile("1 25544U ...")
        defer { try? FileManager.default.removeItem(at: file) }
        try DatasetFileVerifier.verify(fileURL: file, response: response(200), expectedSHA256: nil)
    }
}
