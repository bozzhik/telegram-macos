import Foundation
import Postbox
import SwiftSignalKit
import TelegramCore

final class ClientSamplePeers: ClientPeers {
    private let postbox: Postbox
    private let own: PeerId
    private let labels: ClientLabels
    private let refusing = PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(6))
    private let online = PeerId(namespace: Namespaces.Peer.CloudUser, id: PeerId.Id._internalFromInt64Value(2))
    private var rosters: [PeerId: [ChannelParticipant]]
    private var secretChats: Int64 = 0

    init(_ postbox: Postbox, own: PeerId, labels: ClientLabels) {
        (self.postbox, self.own, self.labels, rosters) = (postbox, own, labels, ClientSampleChannels.rosters(own))
    }

    private static func member(_ id: PeerId, admin: ChannelParticipantAdminInfo? = nil) -> ChannelParticipant {
        .member(id: id, invitedAt: Int32(Date().timeIntervalSince1970), adminInfo: admin, banInfo: nil, rank: nil, subscriptionUntilDate: nil)
    }

    private func answer<T, E>(_ work: @escaping () -> Signal<T, E>) -> Signal<T, E> {
        Signal<Void, E>.single(()) |> delay(0.3, queue: .mainQueue()) |> mapToSignal { work() }
    }

    func search(_ text: String) -> Signal<[Peer], NoError> { .single(ClientSampleChannels.flyers.filter { labels.person($0).lowercased().hasPrefix(text) }) }

    func members(_ id: PeerId, after offset: Int) -> Signal<[ClientMember]?, NoError> {
        answer { [self] in .single((rosters[id] ?? []).dropFirst(offset).prefix(ClientMemberList.page).map { ClientMember($0) }) }
    }

    func add(_ person: PeerId, to peer: Peer) -> Signal<ClientMember?, ClientFailure> {
        answer { [self] in
            guard person != refusing else { return .fail(.restricted(person)) }
            if peer is TelegramGroup { return group(peer.id) { $0 + [.member(id: person, invitedBy: self.own, invitedAt: 0, rank: nil)] } |> map { _ in nil } |> castError(ClientFailure.self) }
            let member = Self.member(person)
            return roster(peer.id) { [member] + $0 } |> map { _ in ClientMember(member) } |> castError(ClientFailure.self)
        }
    }

    func change(_ action: ClientMemberAction, _ person: PeerId, in peer: Peer, rights: TelegramChatAdminRightsFlags) -> Signal<ClientMember?, ClientFailure> {
        answer { [self] in
            if peer is TelegramGroup {
                return group(peer.id) { members in
                    members.compactMap { member in
                        guard member.peerId == person else { return member }
                        switch action {
                        case .promote: return .admin(id: person, invitedBy: self.own, invitedAt: 0, rank: nil)
                        case .demote: return .member(id: person, invitedBy: self.own, invitedAt: 0, rank: nil)
                        case .remove: return nil
                        }
                    }
                } |> map { _ in nil } |> castError(ClientFailure.self)
            }
            let admin = action == .promote ? ChannelParticipantAdminInfo(rights: TelegramChatAdminRights(rights: rights), promotedBy: own, canBeEditedByAccountPeer: true) : nil
            let changed = action == .remove ? nil : Self.member(person, admin: admin)
            return roster(peer.id) { $0.compactMap { $0.peerId == person ? changed : $0 } } |> map { _ in changed.map { ClientMember($0) } } |> castError(ClientFailure.self)
        }
    }

    func startSecretChat(_ person: PeerId) -> Signal<PeerId, CreateSecretChatError> {
        guard person != refusing else { return answer { [postbox] in postbox.transaction { $0.getPeer(person) } |> castError(CreateSecretChatError.self) |> mapToSignal { .fail($0.map { .premiumRequired(EnginePeer($0)) } ?? .generic) } } }
        secretChats += 1
        let id = PeerId(namespace: Namespaces.Peer.SecretChat, id: PeerId.Id._internalFromInt64Value(secretChats)), time = Int32(Date().timeIntervalSince1970)
        let chat = TelegramSecretChat(id: id, creationDate: time, regularPeerId: person, accessHash: 1, role: .creator, embeddedState: .handshake, messageAutoremoveTimeout: nil)
        let state = SecretChatState(role: .creator, embeddedState: .handshake(.accepting), keychain: SecretChatKeychain(keys: []), keyFingerprint: nil, messageAutoremoveTimeout: nil)
        return answer { [postbox, online] in
            postbox.transaction { transaction in
                transaction.updatePeersInternal([chat]) { $1 }
                transaction.setPeerChatState(id, state: state)
                transaction.updatePeerChatListInclusion(id, inclusion: .ifHasMessagesOrOneOf(groupId: .root, pinningIndex: nil, minTimestamp: time))
                let start = MessageIndex.lowerBound(peerId: id)
                let unread = PeerReadState.indexBased(maxIncomingReadIndex: start, maxOutgoingReadIndex: start, count: 0, markedUnread: false)
                transaction.resetIncomingReadStates([id: [Namespaces.Message.SecretIncoming: unread, Namespaces.Message.Local: unread]])
                return id
            } |> afterNext { [postbox] _ in
                guard person == online else { return }
                let _ = (Signal<Void, NoError>.single(()) |> delay(1, queue: .mainQueue()) |> mapToSignal { Self.answerSecretChat(id, accepts: true, in: postbox) }).start()
            } |> castError(CreateSecretChatError.self)
        }
    }

    static func answerSecretChat(_ id: PeerId, accepts: Bool, in postbox: Postbox) -> Signal<Void, NoError> {
        postbox.transaction { transaction in
            guard let chat = transaction.getPeer(id) as? TelegramSecretChat, let state = transaction.getPeerChatState(id) as? SecretChatState else { return }
            let sha1 = SecretChatKeySha1Fingerprint(digest: Data((0 ..< 20).map { UInt8(truncatingIfNeeded: $0 * 73 + 41) }))
            let sha256 = SecretChatKeySha256Fingerprint(digest: Data((0 ..< 32).map { UInt8(truncatingIfNeeded: $0 * 151 + 87) }))
            let key = SecretChatKey(fingerprint: 1, key: MemoryBuffer(data: Data((0 ..< 256).map { UInt8(truncatingIfNeeded: $0 * 37 + 11) })), validity: .indefinite, useCount: 0)
            let answered = state.withUpdatedEmbeddedState(accepts ? .basicLayer : .terminated).withUpdatedKeyFingerprint(accepts ? SecretChatKeyFingerprint(sha1: sha1, sha256: sha256) : nil)
                .withUpdatedKeychain(SecretChatKeychain(keys: accepts ? [key] : []))
            transaction.setPeerChatState(id, state: answered)
            transaction.updatePeersInternal([chat.withUpdatedEmbeddedState(answered.embeddedState.peerState)]) { $1 }
        }
    }

    private func roster(_ id: PeerId, _ change: ([ChannelParticipant]) -> [ChannelParticipant]) -> Signal<Void, NoError> {
        let members = change(rosters[id] ?? [])
        rosters[id] = members
        return postbox.transaction { transaction in
            transaction.updatePeerCachedData(peerIds: [id]) { _, data in
                guard let data = data as? CachedChannelData else { return data }
                return data.withUpdatedParticipantsSummary(data.participantsSummary.withUpdatedMemberCount(Int32(members.count)))
            }
        } |> deliverOnMainQueue
    }

    private func group(_ id: PeerId, _ change: @escaping ([GroupParticipant]) -> [GroupParticipant]) -> Signal<Void, NoError> {
        postbox.transaction { transaction in
            guard let group = transaction.getPeer(id) as? TelegramGroup, let data = transaction.getPeerCachedData(peerId: id) as? CachedGroupData, let old = data.participants else { return }
            let members = change(old.participants)
            transaction.updatePeersInternal([group.updateParticipantCount(members.count)]) { $1 }
            transaction.updatePeerCachedData(peerIds: [id]) { _, _ in data.withUpdatedParticipants(CachedGroupParticipants(participants: members, version: old.version + 1)) }
        } |> deliverOnMainQueue
    }
}
