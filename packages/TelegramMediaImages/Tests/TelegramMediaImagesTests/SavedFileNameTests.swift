import XCTest
import Postbox
import TelegramCore
@testable import TelegramMediaImages

final class SavedFileNameTests: XCTestCase {
    func testSavedNamesKeepTheGregorianDateInEveryRegion() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 14, minute: 5, second: 33)))
        XCTAssertEqual(savedFileDate(date), "2026-12-23 14.05.33")
        XCTAssertEqual(fileNameDateFormatter("yyyy").locale.identifier, "en_US_POSIX")

        let year = calendar.component(.year, from: Date())
        let name = mediaResourceName(from: nil, ext: "jpg")
        XCTAssertTrue(name.hasPrefix("FILE \(year)-"), name)
        #if os(Windows)
        let pattern = #"^FILE [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}\.[0-9]{2}\.[0-9]{2}\.jpg$"#
        #else
        let pattern = #"^FILE [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}\.jpg$"#
        #endif
        XCTAssertNotNil(name.range(of: pattern, options: .regularExpression), name)
    }

    func testAFileCanBeCopiedUnderTheNameOfAPhoto() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appendingPathComponent("source")
        try Data([1, 2, 3]).write(to: source)
        let photo = TelegramMediaImage(imageId: MediaId(namespace: 0, id: 1), representations: [], immediateThumbnailData: nil, reference: nil, partialReference: nil, flags: [])
        let name = mediaResourceName(from: photo, ext: "jpg")
        XCTAssertTrue(name.hasPrefix("IMAGE "), name)
        try FileManager.default.copyItem(at: source, to: folder.appendingPathComponent(name))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted(), [name, "source"])
    }
}
