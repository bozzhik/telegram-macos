import AudioFeatureExtraction
import MediaPlayerCore
import SwiftSignalKit
import XCTest
@testable import TelegramMedia

final class MediaPlayerAudioFeatureTapTests: XCTestCase {
    func testFramesFollowTheStreamWhileSomeoneListens() {
        let tap = MediaPlayerAudioFeatureTap(), player: any MediaPlayerAudioTap = tap
        let rate = 44100.0, count = 8192
        let samples = (0 ..< count).flatMap { index -> [Int16] in
            let value = Int16(16000 * sin(2 * .pi * 100 * Double(index) / rate))
            return [value, value]
        }
        let sound = samples.withUnsafeBytes { Data($0) }
        XCTAssertFalse(player.tapIsActive)

        var batches: [[AudioFeatureFrame]] = []
        let received = expectation(description: "three batches"); received.expectedFulfillmentCount = 3
        let listener = (tap.frames |> deliverOnMainQueue).start(next: { batches.append($0); received.fulfill() })
        XCTAssertTrue(player.tapIsActive)
        XCTAssertEqual(player.tapActivation, 1)
        for index in [0, count + 20, 441_000] { player.feedAudioTap(sound, sampleIndex: Int64(index), restart: false) }
        wait(for: [received], timeout: 5)

        let hop = AudioFeatureExtractor.hop
        XCTAssertEqual(batches.map(\.count), [13, 16, 13])
        XCTAssertEqual(batches.map { Int(($0[0].time * rate).rounded()) }, [0, 13 * hop, 441_000])
        XCTAssertGreaterThan(batches[0][0].bassDB, 50)
        listener.dispose()
        XCTAssertFalse(player.tapIsActive)
    }
}
