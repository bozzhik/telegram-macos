import Foundation
import PlatformServices
import SwiftSignalKit
import Postbox
import Strings

public func clearUserDefaultsObject(forKeyPrefix prefix: String) {
    #if canImport(Darwin)
    let domain = CFPreferencesCopyMultiple(nil, kCFPreferencesCurrentApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as NSDictionary
    let defaults = UserDefaults.settings
    let lowercase = UInt8(ascii: "a")...UInt8(ascii: "z")
    let literal = !prefix.isEmpty && prefix.utf8.allSatisfy { lowercase.contains($0) || $0 == UInt8(ascii: "_") }
    let keys = domain.keyEnumerator()
    while let item = keys.nextObject() {
        guard let stored = item as? NSString else { continue }
        if literal {
            guard CFStringGetLength(stored) >= prefix.utf8.count else { continue }
            let matches = prefix.utf8.enumerated().allSatisfy { index, byte in
                CFStringGetCharacterAtIndex(stored, index) == UInt16(byte)
            }
            guard matches else { continue }
        }
        let key = stored as String
        if key.hasPrefix(prefix) {
            defaults.removeObject(forKey: key)
        }
    }
    #else
    let defaults = UserDefaults.settings
    defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix(prefix) }.forEach(defaults.removeObject)
    #endif
}

public enum SendingType :String {
    case enter = "enter"
    case cmdEnter = "cmdEnter"
}

public enum EntertainmentState : Int32 {
    case emoji = 0
    case stickers = 1
    case gifs = 2
}

public enum RecordingStateSettings : Int32 {
    case voice = 0
    case video = 1
}

public enum ForceTouchAction: Int32 {
    case edit
    case reply
    case forward
    case previewMedia
    case react
}

public enum BotPemissionKey: String {
    case contact = "PermissionInlineBotContact"
}


private struct Preference<Value> {
    private let key: String
    private let synchronize: Bool
    private let read: (String) -> Value
    private let write: (Value, String) -> Void

    init(_ key: String, synchronize: Bool = false, read: @escaping (String) -> Value, write: @escaping (Value, String) -> Void) {
        self.key = key
        self.synchronize = synchronize
        self.read = read
        self.write = write
    }

    init(_ key: String, synchronize: Bool = false, inverted: Bool = false, readBool: @escaping (String) -> Bool = { UserDefaults.settings.bool(forKey: $0) }) where Value == Bool {
        self.init(key, synchronize: synchronize, read: { readBool($0) != inverted }, write: { UserDefaults.settings.set($0 != inverted, forKey: $1) })
    }

    init(_ key: String, objectDefault fallback: Bool, synchronize: Bool = false) where Value == Bool {
        self.init(key, synchronize: synchronize, readBool: { UserDefaults.settings.object(forKey: $0) as? Bool ?? fallback })
    }

    init<Stored>(_ key: String, readOptional: @escaping (String) -> Stored?) where Value == Stored? {
        self.init(key, read: readOptional, write: { UserDefaults.settings.set($0, forKey: $1) })
    }

    init(_ key: String, synchronize: Bool = false, readRaw: @escaping (String) -> Value.RawValue?, fallback: Value) where Value: RawRepresentable {
        self.init(key, synchronize: synchronize, read: { readRaw($0).flatMap(Value.init(rawValue:)) ?? fallback }, write: { UserDefaults.settings.set($0.rawValue, forKey: $1) })
    }

    var value: Value {
        get { read(key) }
        nonmutating set {
            write(newValue, key)
            if synchronize { UserDefaults.settings.synchronize() }
        }
    }
}

public class FastSettings {
    private static let sending = Preference("kSendingType", synchronize: true, readRaw: { UserDefaults.settings.object(forKey: $0) as? String },
        fallback: SendingType.enter)
    private static let entertainment = Preference("kEntertainmentType", synchronize: true, readRaw: int32Preference, fallback: EntertainmentState.emoji)
    private static let kSidebarType = "kSidebarType1"
    private static let kSidebarShownType = "kSidebarShownType2"
    private static let kSidebarAlwaysEnabled = "kSidebarAlwaysEnabled1"
    private static let webAppDebug = Preference("kDebugWebApp")
    private static let kRecordingStateType = "kRecordingStateType"
    private static let sounds = Preference("kInAppSoundsType", synchronize: true, inverted: true)
    private static let replaceEmoji = Preference("kAutomaticConvertEmojiesType2", synchronize: true, inverted: true)
    private static let swapEmoji = Preference("kSuggestSwapEmoji", objectDefault: true, synchronize: true)
    private static let forceTouch = Preference("kForceTouchAction", synchronize: true, readRaw: { UserDefaults.settings.object(forKey: $0) == nil ? nil : int32Preference($0) },
        fallback: ForceTouchAction.react)
    private static let channelIntro = Preference("kNeedShowChannelIntro", inverted: true)

    private static let audioRate = playbackRate("kPlayingRate2")
    private static let musicRate = playbackRate("kPlayingMusicRate")
    private static let videoRate = playbackRate("kPlayingVideoRate")

    private static let kSVCShareMicro = "kSVCShareMicro"


    private static let audioVolume = volume("kVolumeRate")
    private static let storyVolume = volume("kStoryVolumeRate")

    private static let kLeftColumnWidth = "kLeftColumnWidth"

    private static let showEmptyTips = Preference("kShowEmptyTips", objectDefault: true)

    
    private static let kConfirmWebApp = "kConfirmWebApp"

    private static let inputEmojiAnimation = Preference("kAnimateInputEmoji")
    private static let nativeGraphicContext = Preference("kUseNativeGraphicContext", objectDefault: true)

    
    private static let kPhotoSize = "kPhotoSize"

    private static let shortcutData = Preference<Data?>("kKeyboardShortcuts", readOptional: { UserDefaults.settings.data(forKey: $0) })
    public static var keyboardShortcuts: Data? {
        get { shortcutData.value }
        set { shortcutData.value = newValue }
    }
    
    private static func int32Preference(_ key: String) -> Int32? {
        Int32(exactly: UserDefaults.settings.integer(forKey: key))
    }

    private static let contactOrder = Preference<ContactsSort>("kContactsSort", readRaw: { (UserDefaults.settings.object(forKey: $0) as? NSNumber)?.int32Value },
        fallback: .lastSeen)
    public static var contactsSort: ContactsSort {
        get { contactOrder.value }
        set { contactOrder.value = newValue }
    }


    private static let hashtagChannel = Preference<Bool>("kHashtagChannel")
    public static var hasHashtagChannelBadge: Bool {
        get { hashtagChannel.value }
        set { hashtagChannel.value = newValue }
    }
    
    public static var sendingType: SendingType { sending.value }
    
    
    public static var entertainmentState: EntertainmentState { entertainment.value }
    
    public static func changeEntertainmentState(_ state: EntertainmentState) { entertainment.value = state }
    
    public static func changeSendingType(_ type: SendingType) { sending.value = type }
    
    public static func checkSendingAbility(for event: PlatformInputEvent) -> Bool {
        return event.isReturn(withCommand: sendingType == .cmdEnter)
    }
    
    public static func isChannelMessagesMuted(_ peerId: PeerId) -> Bool {
        return UserDefaults.settings.bool(forKey: "\(peerId)_m_muted")
    }
    
    public static func toggleChannelMessagesMuted(_ peerId: PeerId) -> Void {
        UserDefaults.settings.set(!isChannelMessagesMuted(peerId), forKey: "\(peerId)_m_muted")
    }
    
    public static func monoforumState(_ peerId: PeerId) -> MonoforumUIState {
        let int = UserDefaults.settings.integer(forKey: "\(peerId)_monoforum_state")
        return MonoforumUIState(rawValue: int) ?? .vertical
    }
    
    public static func setMonoforumState(_ peerId: PeerId, state: MonoforumUIState) -> Void {
        UserDefaults.settings.set(state.rawValue, forKey: "\(peerId)_monoforum_state")
    }

    
    public static var photoDimension: CGFloat {
        if let largePhotos = UserDefaults.settings.object(forKey: kPhotoSize) as? Bool {
            return largePhotos ? 2560 : 1280
        } else {
            return 1280
        }
    }
    
    public static var sendLargePhotos: Bool {
        return UserDefaults.settings.bool(forKey: kPhotoSize)
    }
    
    public static func sendLargePhotos(_ value: Bool) {
        UserDefaults.settings.set(value, forKey: kPhotoSize)
    }

    
    public static func needConfirmPaid(_ peerId: PeerId, price: Int) -> Bool {
        return UserDefaults.settings.bool(forKey: "\(peerId)_confirm_paid_\(price)_4")
    }
    
    public static func toggleCofirmPaid(_ peerId: PeerId, price: Int) -> Void {
        UserDefaults.settings.set(!needConfirmPaid(peerId, price: price), forKey: "\(peerId)_confirm_paid_\(price)_4")
    }
    
    public static func shouldConfirmWebApp(_ peerId: PeerId, accountId: PeerId) -> Bool {
        let value = UserDefaults.settings.object(forKey: "\(peerId)_\(kConfirmWebApp)_\(accountId.toInt64())")
        return value as? Bool ?? true
    }
    
    public static func markWebAppAsConfirmed(_ peerId: PeerId, accountId: PeerId) -> Void {
        UserDefaults.settings.set(false, forKey: "\(peerId)_\(kConfirmWebApp)_\(accountId.toInt64())")
    }
    
    public static func botAccessTo(_ captureType: Int, peerId: PeerId, accountId: PeerId) -> Bool {
        return UserDefaults.settings.object(forKey: "wk2_bot_access_\(captureType)_\(accountId.toInt64())_\(peerId.toInt64())") as? Bool ?? false
    }
    
    public static func allowBotAccessToBiometric(peerId: PeerId, accountId: PeerId) {
        FastSettings.setBotAccessToBiometricRequested(peerId: peerId, accountId: accountId)
        UserDefaults.settings.set(true, forKey: "_biometric_bot_\(peerId.toInt64())_\(accountId.toInt64())")
        UserDefaults.settings.synchronize()
    }
    public static func setBotAccessToBiometricRequested(peerId: PeerId, accountId: PeerId) {
        UserDefaults.settings.set(true, forKey: "_biometric_bot_\(peerId.toInt64())_requested_\(accountId.toInt64())")
        UserDefaults.settings.synchronize()
    }
    
    
    public static func allowBotAccessTo(_ captureType: Int, peerId: PeerId, accountId: PeerId) {
        UserDefaults.settings.set(true, forKey: "wk2_bot_access_\(captureType)_\(accountId.toInt64())_\(peerId.toInt64())")
        UserDefaults.settings.synchronize()
    }

    private static func playbackRate(_ key: String) -> Preference<Double> {
        Preference(key, read: { key in
            let rate = UserDefaults.settings.double(forKey: key)
            return rate == 0 ? 1 : min(max(rate, 0.2), 2.5)
        }, write: { UserDefaults.settings.set($0, forKey: $1) })
    }

    public static let interfaceScales = [0] + Array(stride(from: 50, through: 200, by: 5))
    private static let scaleKey = "interfaceScale" + (ProcessInfo.processInfo.environment["TG_ISOLATED_PROFILE"].map { "." + $0 } ?? "")
    private static let scaleChanges = ValuePromise<Int>(interfaceScale, ignoreRepeated: true)
    public static var interfaceScaleSignal: Signal<Int, NoError> { scaleChanges.get() }

    public static func steppedScale(_ selected: Int, displayed: Int, step: Int) -> Int {
        if step == 0 { return selected == 0 ? 0 : 100 }
        let current = selected == 0 ? displayed : selected
        let manual = [100, 110, 125, 150, 175, 200]
        return (step > 0 ? manual.first { $0 > current } : manual.last { $0 < current }) ?? selected
    }

    public static var interfaceScale: Int {
        get { UserDefaults.settings.object(forKey: scaleKey) as? Int ?? 100 }
        set {
            guard interfaceScales.contains(newValue), newValue != interfaceScale else { return }
            UserDefaults.settings.set(newValue, forKey: scaleKey)
            scaleChanges.set(newValue)
        }
    }

    public static var playingRate: Double { audioRate.value }
    
    public static func setPlayingRate(_ rate: Double) { audioRate.value = rate }
    
    public static var playingMusicRate: Double { musicRate.value }
    
    public static func setPlayingMusicRate(_ rate: Double) { musicRate.value = rate }
    
    public static var playingVideoRate: Double { videoRate.value }
    
    public static func setPlayingVideoRate(_ rate: Double) { videoRate.value = rate }
    
    private static func volume(_ key: String) -> Preference<Float> {
        Preference(key, read: { key in
            guard UserDefaults.settings.object(forKey: key) != nil else { return 0.8 }
            return min(max(UserDefaults.settings.float(forKey: key), 0), 1)
        }, write: { UserDefaults.settings.set($0, forKey: $1) })
    }

    public static var volumeRate: Float { audioVolume.value }
    public static var volumeStoryRate: Float { storyVolume.value }

    public static func setStoryVolumeRate(_ rate: Float) { storyVolume.value = rate }
    
    public static func setVolumeRate(_ rate: Float) { audioVolume.value = rate }
    
    private static let minimize = Preference<Bool>("kIsMinimisizeType")
    public static var isMinimisize: Bool {
        get { minimize.value }
        set { minimize.value = newValue }
    }
    private static let accessibilityTree = Preference<Bool>("kAccessibilityTreeEnabled", objectDefault: true)
    public static var accessibilityTreeEnabled: Bool {
        get { accessibilityTree.value }
        set { accessibilityTree.value = newValue }
    }

    private static let accessibilityServer = Preference<Bool>("kAccessibilityServerDisabled")
    public static var accessibilityServerDisabled: Bool {
        get { accessibilityServer.value }
        set { accessibilityServer.value = newValue }
    }

    public static var accessibilityTreeEffective: Bool {
        return accessibilityTreeEnabled && !accessibilityServerDisabled
    }

    private static let peerIdVisible = Preference<Bool>("kCanViewPeerId")
    public static var canViewPeerId: Bool {
        get { peerIdVisible.value }
        set { peerIdVisible.value = newValue }
    }

    private static let skipNewsReadHistory = Preference<Bool>("kNewsSkipReadHistory")
    public static var newsSkipReadHistory: Bool {
        get { skipNewsReadHistory.value }
        set { skipNewsReadHistory.value = newValue }
    }
    
    
    
    private static let migrateSidebarAlwaysEnabled: Void = {
        let defaults = UserDefaults.settings
        guard !defaults.bool(forKey: kSidebarAlwaysEnabled) else {
            return
        }
        if !defaults.bool(forKey: kSidebarType) {
            defaults.set(true, forKey: kSidebarShownType)
        }
        defaults.removeObject(forKey: kSidebarType)
        defaults.set(true, forKey: kSidebarAlwaysEnabled)
    }()

    public static var sidebarShown: Bool {
        _ = migrateSidebarAlwaysEnabled
        return !UserDefaults.settings.bool(forKey: kSidebarShownType)
    }
    
    public static var debugWebApp: Bool { webAppDebug.value }
    
    public static func toggleDebugWebApp() { webAppDebug.value.toggle() }
    
    public static var recordingState: RecordingStateSettings {
        let value = UserDefaults.settings.integer(forKey: kRecordingStateType)
        return Int32(exactly: value).flatMap(RecordingStateSettings.init(rawValue:)) ?? .voice
    }
    
    private static let collage = Preference<Bool>("kNeedCollage", synchronize: true, readBool: { UserDefaults.settings.object(forKey: $0) == nil || UserDefaults.settings.bool(forKey: $0) })
    public static var isNeedCollage: Bool {
        get { collage.value }
        set { collage.value = newValue }
    }
    
    private static let rtf = Preference<Bool>("kRTFEnable", synchronize: true, inverted: true)
    public static var enableRTF: Bool {
        get { rtf.value }
        set { rtf.value = newValue }
    }
    
    public static func updateVCShareMicro(_ value: Bool) {
        UserDefaults.settings.set(value, forKey: kSVCShareMicro)
    }
    
    public static var emptyTips: Bool { showEmptyTips.value }
    public static func updateEmptyTips(_ value: Bool) { showEmptyTips.value = value }
    
    public static func systemUnsupported(_ _: Int32?) -> Bool {
        return false
    }
    
    public static func toggleRecordingState() {
        UserDefaults.settings.set((recordingState == .voice ? RecordingStateSettings.video : RecordingStateSettings.voice).rawValue, forKey: kRecordingStateType)
    }
    
    public static var needShowChannelIntro: Bool { channelIntro.value }
    
    public static func markChannelIntroHasSeen() { channelIntro.value = false }
    
    private static let ageVerification = Preference<TimeInterval?>("kAgeVerification2", readOptional: { UserDefaults.settings.object(forKey: $0) as? TimeInterval })
    public static var lastAgeVerification: TimeInterval? {
        get { ageVerification.value }
        set { ageVerification.value = newValue }
    }
    
    public static var forceTouchAction: ForceTouchAction { forceTouch.value }
    
    public static func toggleForceTouchAction(_ action: ForceTouchAction) { forceTouch.value = action }
    
    private static func incrementShownCount(_ key: String) -> Int {
        let defaults = UserDefaults.settings
        let value = defaults.integer(forKey: key)
        if value < Int.max {
            defaults.set(value + 1, forKey: key)
        }
        return value
    }

    public static func craftAboutShownCountAndIncrement() -> Int {
        return incrementShownCount("craft_about_shown_count")
    }

    public static func disableSharingModalShownCountAndIncrement() -> Int {
        return incrementShownCount("disable_sharing_modal_shown_count_v4")
    }
    
    public static func openInQuickLook(_ ext: String) -> Bool {
        return !UserDefaults.settings.bool(forKey: "open_in_quick_look_\(ext)")
    }
    public static func toggleSidebarShown(_ enable: Bool) {
        _ = migrateSidebarAlwaysEnabled
        UserDefaults.settings.set(!enable, forKey: kSidebarShownType)
        UserDefaults.settings.synchronize()
    }
    
    public static func toggleInAppSouds(_ enable: Bool) { sounds.value = enable }
    
    
    public static var inAppSounds: Bool { sounds.value }
    
    public static func toggleAutomaticReplaceEmojies(_ enable: Bool) { replaceEmoji.value = enable }
    
    public static var suggestSwapEmoji: Bool { swapEmoji.value }
    public static func toggleSwapEmoji(_ value: Bool) -> Void { swapEmoji.value = value }
    
    public static var isPossibleReplaceEmojies: Bool { replaceEmoji.value }
    
    private static let archive = Preference("kArchiveIsHidden", synchronize: true, read: { key in
        ItemHideStatus(rawValue: UserDefaults.settings.integer(forKey: key)) ?? .normal
    }, write: { UserDefaults.settings.set($0.rawValue, forKey: $1) })
    public static var archiveStatus: ItemHideStatus {
        get { archive.value }
        set { archive.value = newValue }
    }
    
    public static func removePromoTitle(for peerId: PeerId) {
        UserDefaults.settings.set(false, forKey: "promo_\(peerId)_1")
        UserDefaults.settings.synchronize()
    }
    
    public static func isSecretChatWebPreviewAvailable(for accountId: Int64) -> Bool? {
        return UserDefaults.settings.object(forKey: "IsSecretChatWebPreviewAvailable_\(accountId)") as? Bool
    }
    
    public static func setSecretChatWebPreviewAvailable(for accountId: Int64, value: Bool) -> Void {
        UserDefaults.settings.set(value, forKey: "IsSecretChatWebPreviewAvailable_\(accountId)")
        UserDefaults.settings.synchronize()
    }
    
    private static let storyMuted = Preference<Bool>("kStoryMuted", objectDefault: false)
    public static var storyIsMuted: Bool {
        get { storyMuted.value }
        set { storyMuted.value = newValue }
    }
    
    
    private static let kDefaultScreenShareKey = "kDefaultScreenShare"
    private static let kDefaultVideoShare = "kDefaultVideoShare"
    public static func defaultScreenShare() -> String? {
        return UserDefaults.settings.object(forKey: kDefaultScreenShareKey) as? String
    }
    public static func setDefaultScreenShare(_ uniqueId: String?) -> Void {
        if let uniqueId = uniqueId {
            UserDefaults.settings.set(uniqueId, forKey: kDefaultScreenShareKey)
        } else {
            UserDefaults.settings.removeObject(forKey: kDefaultScreenShareKey)
        }
        UserDefaults.settings.synchronize()
    }
    public static func defaultVideoShare() -> String? {
        return UserDefaults.settings.object(forKey: kDefaultVideoShare) as? String
    }
    public static func setDefaultVideoShare(_ uniqueId: String?) -> Void {
        if let uniqueId = uniqueId {
            UserDefaults.settings.set(uniqueId, forKey: kDefaultVideoShare)
        } else {
            UserDefaults.settings.removeObject(forKey: kDefaultVideoShare)
        }
        UserDefaults.settings.synchronize()
    }
    
    
    
    
    private static func validLeftColumnWidth(_ width: CGFloat) -> CGFloat? {
        let rounded = round(width)
        guard rounded > 0, Int(exactly: rounded) != nil else { return nil }
        return rounded
    }

    public static func updateLeftColumnWidth(_ width: CGFloat) {
        guard let rounded = validLeftColumnWidth(width) else { return }
        let defaults = UserDefaults.settings
        defaults.set(Double(rounded), forKey: kLeftColumnWidth)
        defaults.synchronize()
    }

    public static var leftColumnWidth: CGFloat {
        guard let stored = UserDefaults.settings.object(forKey: kLeftColumnWidth) as? NSNumber else { return 300 }
        return validLeftColumnWidth(CGFloat(stored.doubleValue)) ?? 300
    }
    
    private static func dismissedRequestIds(_ defaults: UserDefaults, key: String) -> [Int64]? {
        guard let stored = defaults.object(forKey: key) as? NSArray else { return nil }
        var ids: [Int64] = []
        ids.reserveCapacity(stored.count)
        for index in 0..<stored.count {
            guard let number = stored.object(at: index) as? NSNumber, let id = Int64(exactly: number) else { return nil }
            ids.append(id)
        }
        return ids
    }

    public static func dismissPendingRequests(_ peerIds: [PeerId], for peerId: PeerId) {
        let defaults = UserDefaults.settings
        let key = "pendingRequests2_\(peerId)"
        let stored = dismissedRequestIds(defaults, key: key)
        var seen = Set<Int64>(minimumCapacity: (stored?.count ?? 0) + peerIds.count)
        var peers = stored?.filter { seen.insert($0).inserted } ?? []
        for peer in peerIds {
            let id = peer.toInt64()
            if seen.insert(id).inserted {
                peers.append(id)
            }
        }
        guard peers != stored else { return }
        defaults.set(peers, forKey: key)
        defaults.synchronize()
    }

    public static func canBeShownPendingRequests(_ peerIds: [PeerId], for peerId: PeerId) -> Bool {
        guard !peerIds.isEmpty else { return false }
        let key = "pendingRequests2_\(peerId)"
        guard let stored = dismissedRequestIds(.standard, key: key), !stored.isEmpty else { return true }
        if peerIds.count <= 3 || stored.count <= 3 {
            return peerIds.contains { !stored.contains($0.toInt64()) }
        }
        let dismissed = Set(stored)
        return peerIds.contains { !dismissed.contains($0.toInt64()) }
    }

    public static var animateInputEmoji: Bool { inputEmojiAnimation.value }
    public static func toggleAnimateInputEmoji() { inputEmojiAnimation.value.toggle() }
    public static var useNativeGraphicContext: Bool { nativeGraphicContext.value }
    public static func toggleNativeGraphicContext() { nativeGraphicContext.value.toggle() }
    
    
    public static var premiumPerks: [String] {
        let perks = [PremiumValue.stories.rawValue,
                     PremiumValue.wallpapers.rawValue,
                     PremiumValue.peer_colors.rawValue,
                     PremiumValue.saved_tags.rawValue,
                     PremiumValue.last_seen.rawValue,
                     PremiumValue.message_privacy.rawValue,
                     PremiumValue.business.rawValue,
                     PremiumValue.folder_tags.rawValue,
                     PremiumValue.business_intro.rawValue,
                     PremiumValue.business_bots.rawValue,
                     PremiumValue.business_links.rawValue]
        var remaining = perks
        let count = visitDismissedPerks { name in
            if let position = remaining.firstIndex(of: name) {
                remaining.remove(at: position)
            }
        }
        return count == nil ? perks : remaining
    }

    private static func visitDismissedPerks(_ visit: (String) -> Void) -> Int? {
        guard let stored = UserDefaults.settings.object(forKey: "dismissedPerks") as? NSArray else { return nil }
        for index in 0..<stored.count {
            guard let name = stored.object(at: index) as? NSString else { return nil }
            visit(name as String)
        }
        return stored.count
    }

    public static func dismissPremiumPerk(_ string: String) {
        var unique: [String] = []
        let count = visitDismissedPerks { name in
            if !unique.contains(name) {
                unique.append(name)
            }
        }
        if count == nil {
            unique = [string]
        } else if !unique.contains(string) {
            unique.append(string)
        } else if unique.count == count {
            return
        }
        UserDefaults.settings.set(unique, forKey: "dismissedPerks")
    }

    public static func getUUID(_ id: Int64) -> UUID? {
        let stored = UserDefaults.settings.string(forKey: "_uuid_\(id)")
        if let stored = stored {
            return .init(uuidString: stored)
        } else {
            let uuid: UUID = UUID()
            UserDefaults.settings.set(uuid.uuidString, forKey: "_uuid_\(id)")
            return uuid
        }
    }
    
    public static func defaultUUID() -> UUID? {
        let stored = UserDefaults.settings.string(forKey: "_uuid_default")
        if let stored = stored {
            return .init(uuidString: stored)
        } else {
            let uuid: UUID = UUID()
            UserDefaults.settings.set(uuid.uuidString, forKey: "_uuid_default")
            return uuid
        }
    }
    
    public static func isDefaultAccount(_ id: Int64) -> Bool {
        let accountId = UserDefaults.settings.object(forKey: "_default_account_id")
        
        if let accountId = (accountId as? NSNumber)?.int64Value {
            return accountId == id
        } else {
            UserDefaults.settings.set(id, forKey: "_default_account_id")
            return true
        }

    }
    
    public static func clear_uuid(_ id: Int64) {
        if #available(macOS 14.0, *) {
            _ = FastSettings.getUUID(id)
        }
    }
}
