import XCTest
import SwiftSignalKit
@testable import TelegramMediaImages

final class PreparedAttachmentsTests: XCTestCase {
    private func prepare(_ attachments: [(data: Data, name: String)]) -> [URL] {
        let done = expectation(description: "attachments")
        var result: [URL] = []
        let disposable = prepareTextAttachments(attachments).start(next: { result = $0 }, completed: { done.fulfill() })
        wait(for: [done], timeout: 30)
        disposable.dispose()
        addTeardownBlock { result.forEach { try? FileManager.default.removeItem(at: $0) } }
        return result
    }

    func testEveryAttachmentIsWrittenWhole() throws {
        let id = UUID().uuidString
        let names = ["\(id).txt", "\(id): final.txt", "\(id)?*|<>\".txt", "\(id)", "\(id)", "folder/\(id).txt"]
        let attachments = names.enumerated().map { (data: Data("attachment \($0.offset)".utf8), name: $0.element) }
        let urls = prepare(attachments)
        XCTAssertEqual(urls.count, names.count)
        XCTAssertEqual(try urls.map { try Data(contentsOf: $0) }, attachments.map(\.data))
        XCTAssertEqual(Set(try FileManager.default.contentsOfDirectory(atPath: NSTemporaryDirectory()).filter { $0.contains(id) }), Set(urls.map(\.lastPathComponent)))
    }

    func testAttachmentsWithoutANameAreSkipped() throws {
        let id = UUID().uuidString
        let urls = prepare([(data: Data([1]), name: ""), (data: Data([2]), name: "\(id).bin")])
        XCTAssertEqual(urls.map(\.lastPathComponent), ["\(id).bin"])
    }

    #if os(Windows)
    func testNamesThatWindowsRejectsAreReplaced() throws {
        let id = UUID().uuidString
        let urls = prepare(["C:\\folder\\\(id).txt", "\(id): a?.txt", "\(id).pdf. "].map { (data: Data([1]), name: $0) })
        XCTAssertEqual(urls.map(\.lastPathComponent), ["\(id).txt", "\(id)_ a_.txt", "\(id).pdf"])
        let device = try XCTUnwrap(prepare([(data: Data([1]), name: "NUL.txt")]).first)
        XCTAssertTrue(device.lastPathComponent.hasPrefix("_NUL"), device.lastPathComponent)
        XCTAssertEqual(try Data(contentsOf: device), Data([1]))
    }
    #endif
}
