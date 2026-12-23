import Foundation
import LoomCore
import Postbox
import SwiftSignalKit
import TelegramCore

extension ClientChatHeader {
    mutating func enter(_ chat: TelegramSecretChat?, with person: String) {
        waitsFor = chat?.embeddedState == .handshake ? person : ""
        isEnded = chat?.embeddedState == .terminated
        isSecret = chat != nil
    }
}

extension ClientLabels {
    func secret(_ rendered: RenderedPeer, isEmpty: Bool) -> String? {
        guard let chat = rendered.peer as? TelegramSecretChat else { return nil }
        switch chat.embeddedState {
        case .terminated: return text("ChatList.SecretChat.Terminated")
        case .handshake: return text("ChatList.SecretChat.ExKeys")
        case .active: return isEmpty ? text(chat.role == .creator ? "ChatList.SecretChat.Joined" : "ChatList.SecretChat.Created", title(rendered.chatMainPeer)) : nil
        }
    }

    static let secretTimers: [Int] = Array(1 ... 30) + [1, 2, 3, 4, 5, 10, 15, 30].map { $0 * 60 } + [1, 2, 3, 5, 8, 12].map { $0 * 3600 } + (1 ... 7).map { $0 * 86_400 }
}

extension ClientAccount {
    func secretChat(_ id: PeerId) -> Signal<Value, NoError> {
        engine.data.subscribe(TelegramEngine.EngineData.Item.Peer.Peer(id: id), TelegramEngine.EngineData.Item.Peer.SecretChatKeyFingerprint(id: id)) |> map { peer, key in
            guard case let .secretChat(chat)? = peer else { return .null }
            func bytes(_ data: Data?) -> Value { data.map { .list($0.map { .int(Int($0)) }) } ?? .null }
            return ["id": .string(String(id.toInt64())), "userId": .string(String(chat.regularPeerId.toInt64())), "sha1": bytes(key?.sha1.data()), "sha256": bytes(key?.sha256.data())]
        }
    }
}

extension ClientPages {
    func startSecretChat(_ id: PeerId) {
        let postbox = account.account.postbox, own = account.account.peerId
        let people = postbox.transaction { ($0.getPeer(id), $0.getPeer(own)?.isPremium == true) }
        let read = combineLatest(people, account.engine.data.get(TelegramEngine.EngineData.Item.Peer.IsPremiumRequiredForMessaging(id: id)))
        let _ = (read |> deliverOnMainQueue).start(next: { [weak self] people, needsPremium in
            guard let self, let person = people.0 else { return }
            if needsPremium, !people.1 { return self.refuseSecretChat(.premiumRequired(EnginePeer(person))) }
            let labels = self.labels
            let question = ClientDialog(title: labels.text("PeerInfo.Confirm.SecretChat.Header"), text: labels.text("PeerInfo.Confirm.StartSecretChat", labels.person(person)), ok: labels.text("PeerInfo.Confirm.SecretChat.OK"))
            self.ask(question) { [weak self] in
                guard $0 == "ok", let self else { return }
                let _ = (self.account.peers.startSecretChat(id) |> deliverOnMainQueue).start(next: { [weak self] in self?.chat($0) }, error: { [weak self] in self?.refuseSecretChat($0) })
            }
        })
    }

    private func refuseSecretChat(_ error: CreateSecretChatError) {
        let message: String
        switch error {
        case .generic: message = labels.text("UnknownError")
        case .limitExceeded: message = labels.text("Login.FloodWait")
        case let .premiumRequired(person): message = labels.text("Chat.SecretChat.PremiumRequired", labels.short(person._asPeer()))
        }
        ask(ClientDialog(text: message, single: true))
    }
}
