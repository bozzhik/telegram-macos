@testable import ClientApp
import Foundation
import LoomCore
import Postbox
import SwiftSignalKit
import TelegramCore
import XCTest

final class ClientSecretChatsTests: XCTestCase {
    private func header(_ sample: SampleApp) -> [String: Value]? { sample.app.window?.value("chat").fields }

    private func current(_ sample: SampleApp) -> PeerId? { sample.app.main?.history?.place.peerId }

    private func start(_ id: Int64, _ sample: SampleApp) throws {
        sample.app.main?.pages.profile(SamplePeers.id(id))
        try sample.tap("secret")
        try sample.settle("the question") { !sample.dialog.isEmpty }
    }

    private func opened(_ sample: SampleApp) throws -> PeerId {
        try start(4, sample)
        try sample.tap("dialog-ok")
        try sample.settle("a secret chat") { header(sample)?["waitsFor"]?.asString?.isEmpty == false }
        return try XCTUnwrap(current(sample))
    }

    private func answer(_ id: PeerId, _ accepts: Bool, _ sample: SampleApp) throws {
        var isDone = false
        let _ = (ClientSamplePeers.answerSecretChat(id, accepts: accepts, in: sample.account.postbox) |> deliverOnMainQueue).start(completed: { isDone = true })
        try sample.settle("an answer") { isDone }
    }

    private func line(_ id: PeerId, _ sample: SampleApp) -> [String: Value]? {
        guard let rows = sample.app.screens["chats"]?.value("rows").fields else { return nil }
        let all: [Value] = (rows["pinned"]?.asList ?? []) + (rows["rest"]?.asList ?? []), key = Value.string(String(id.toInt64()))
        for row in all where row.fields?["peerId"] == key { return row.fields }
        return nil
    }

    private func text(_ id: PeerId, _ sample: SampleApp) -> String? { line(id, sample)?["text"]?.asList?.first?.fields?["text"]?.asString }

    func testASecretChatWaitsForTheOtherSideAndThenOpens() throws {
        let sample = try SampleApp(self, opensSettings: false), id = try opened(sample)
        XCTAssertEqual(id.namespace, Namespaces.Peer.SecretChat)
        XCTAssertTrue(sample.shows("chat-waiting"))
        XCTAssertFalse(sample.shows("draft"))
        try sample.settle("the row") { text(id, sample) == "Waiting to come online" }
        XCTAssertEqual(line(id, sample)?["secret"], true)
        try answer(id, true, sample)
        try sample.settle("the message field") { sample.shows("draft") && !sample.shows("chat-waiting") }
        XCTAssertTrue(sample.shows("secret-notes"))
        try sample.settle("the row of the open chat") { text(id, sample)?.hasSuffix("joined your secret chat.") == true }
    }

    func testACanceledSecretChatCanOnlyBeDeleted() throws {
        let sample = try SampleApp(self, opensSettings: false), id = try opened(sample)
        try answer(id, false, sample)
        try sample.settle("the row") { text(id, sample) == "Secret chat canceled" }
        XCTAssertFalse(sample.shows("draft"))
        try sample.tap("chat-delete")
        try sample.settle("no chat") { current(sample) == nil && line(id, sample) == nil }
    }

    func testTheProfileOfASecretChatShowsItsKey() throws {
        let sample = try SampleApp(self, opensSettings: false), id = try opened(sample)
        sample.app.main?.pages.profile(id)
        try sample.settle("the profile") { sample.shows("mute") }
        XCTAssertFalse(sample.shows("key"))
        XCTAssertFalse(sample.shows("secret"))
        try answer(id, true, sample)
        try sample.open("key", "Encryption Key")
        try sample.settle("the key") { sample.shows("identicon") && sample.shows("hex") }
        XCTAssertEqual(sample.page?.value("secret").fields?["sha1"]?.asList?.count, 20)
        XCTAssertEqual(sample.page?.value("secret").fields?["sha256"]?.asList?.count, 32)
    }

    func testASecretChatCanBeRefused() throws {
        let sample = try SampleApp(self, opensSettings: false)
        try start(6, sample)
        try sample.tap("dialog-ok")
        try sample.settle("the reason") { sample.dialog.hasSuffix("only accepts secret chats from contacts and Premium users.") }
        XCTAssertNil(current(sample))
    }

    func testAPersonOnlineJoinsAtOnce() throws {
        let sample = try SampleApp(self, opensSettings: false)
        try start(2, sample)
        try sample.tap("dialog-ok")
        try sample.settle("the message field") { current(sample)?.namespace == Namespaces.Peer.SecretChat && sample.shows("draft") }
    }

    func testAMessageWaitsForTheNetwork() throws {
        let sample = try SampleApp(self, opensSettings: false), id = try opened(sample)
        try answer(id, true, sample)
        try sample.settle("the message field") { sample.shows("draft") }
        sample.type("Hello")
        _ = sample.app.main?.handle("send", [])
        func sent() -> StoreMessageFlags? {
            let flags = first(sample.account.postbox.transaction { transaction -> [StoreMessageFlags] in
                guard let top = transaction.getTopPeerMessageId(peerId: id, namespace: Namespaces.Message.Local), let message = transaction.getMessage(top), message.text == "Hello" else { return [] }
                return [StoreMessageFlags(message.flags)]
            })
            return flags?.first
        }
        try sample.settle("the message") { sent()?.contains(.Sending) == true }
        sample.draw(40)
        XCTAssertEqual(sent()?.contains(.Failed), false)
    }

    func testAFileWaitsForTheNetwork() throws {
        let sample = try SampleApp(self, opensSettings: false), id = try opened(sample)
        XCTAssertFalse(sample.shows("attach"))
        try answer(id, true, sample)
        try sample.settle("the paper clip") { sample.shows("attach") }
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../app/assets/sample/music.mp3").standardized
        XCTAssertEqual(sample.app.window?.emitted?("dropped", [[.string(file.path)]]), true)
        try sample.settle("the file") { sample.app.window?.value("attached").asList?.first?.fields?["ready"] == true }
        sample.type("Listen")
        _ = sample.app.main?.handle("send", [])
        func sent() -> Message? {
            first(sample.account.postbox.transaction { transaction in transaction.getTopPeerMessageId(peerId: id, namespace: Namespaces.Message.Local).flatMap(transaction.getMessage) }) ?? nil
        }
        try sample.settle("the message") { sent()?.text == "Listen" }
        sample.draw(40)
        let message = try XCTUnwrap(sent())
        XCTAssertEqual((message.media.first as? TelegramMediaFile)?.fileName, "music.mp3")
        XCTAssertTrue(message.flags.contains(.Unsent))
        XCTAssertFalse(message.flags.contains(.Failed))
    }

    func testTheTimerOffersEveryPeriodOnce() {
        XCTAssertEqual(ClientLabels.secretTimers, Array(Set(ClientLabels.secretTimers)).sorted())
        XCTAssertEqual(ClientLabels.secretTimers.first, 1)
        XCTAssertEqual(ClientLabels.secretTimers.last, 604_800)
    }
}
