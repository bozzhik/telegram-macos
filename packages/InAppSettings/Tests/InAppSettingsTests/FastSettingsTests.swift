import Foundation
import InAppSettings
import XCTest

final class FastSettingsTests: XCTestCase {
    private func check<Value: Equatable>(_ key: String, absent: Value, malformed: Value, read: () -> Value, write: (Value) -> Void, values: [(input: Value, stored: Any?, output: Value)]) {
        let defaults = UserDefaults.standard
        let original = defaults.object(forKey: key)
        defer { defaults.set(original, forKey: key) }
        defaults.removeObject(forKey: key)
        XCTAssertEqual(read(), absent, "Absent \(key)")
        defaults.set([42], forKey: key)
        XCTAssertEqual(read(), malformed, "Malformed \(key)")
        for (input, stored, output) in values {
            defaults.set(stored, forKey: key)
            XCTAssertEqual(read(), output, "Legacy value for \(key)")
            defaults.set([42], forKey: key)
            write(input)
            XCTAssertEqual(defaults.object(forKey: key) as? NSObject, stored as? NSObject, "Written value for \(key)")
            XCTAssertEqual(read(), output, "Round trip for \(key)")
        }
    }

    func testFixedPreferences() {
        func flag(_ key: String, absent: Bool = false, malformed: Bool = false, inverted: Bool = false, read: () -> Bool, write: (Bool) -> Void) {
            check(key, absent: absent, malformed: malformed, read: read, write: write, values: [false, true].map { ($0, $0 != inverted, $0) })
        }
        func toggle(_ key: String, absent: Bool = false, malformed: Bool = false, read: () -> Bool, flip: () -> Void) {
            flag(key, absent: absent, malformed: malformed, read: read) { value in
                UserDefaults.standard.set(!value, forKey: key)
                flip()
            }
        }
        flag("kHashtagChannel", read: { FastSettings.hasHashtagChannelBadge }, write: { FastSettings.hasHashtagChannelBadge = $0 })
        flag("kIsMinimisizeType", read: { FastSettings.isMinimisize }, write: { FastSettings.isMinimisize = $0 })
        flag("kAccessibilityTreeEnabled", absent: true, malformed: true, read: { FastSettings.accessibilityTreeEnabled }, write: { FastSettings.accessibilityTreeEnabled = $0 })
        flag("kAccessibilityServerDisabled", read: { FastSettings.accessibilityServerDisabled }, write: { FastSettings.accessibilityServerDisabled = $0 })
        flag("kCanViewPeerId", read: { FastSettings.canViewPeerId }, write: { FastSettings.canViewPeerId = $0 })
        flag("kNewsSkipReadHistory", read: { FastSettings.newsSkipReadHistory }, write: { FastSettings.newsSkipReadHistory = $0 })
        toggle("kDebugWebApp", read: { FastSettings.debugWebApp }, flip: FastSettings.toggleDebugWebApp)
        flag("kNeedCollage", absent: true, read: { FastSettings.isNeedCollage }, write: { FastSettings.isNeedCollage = $0 })
        flag("kRTFEnable", absent: true, malformed: true, inverted: true, read: { FastSettings.enableRTF }, write: { FastSettings.enableRTF = $0 })
        flag("kShowEmptyTips", absent: true, malformed: true, read: { FastSettings.emptyTips }, write: FastSettings.updateEmptyTips)
        flag("kInAppSoundsType", absent: true, malformed: true, inverted: true, read: { FastSettings.inAppSounds }, write: FastSettings.toggleInAppSouds)
        flag("kAutomaticConvertEmojiesType2", absent: true, malformed: true, inverted: true, read: { FastSettings.isPossibleReplaceEmojies }, write: FastSettings.toggleAutomaticReplaceEmojies)
        flag("kSuggestSwapEmoji", absent: true, malformed: true, read: { FastSettings.suggestSwapEmoji }, write: FastSettings.toggleSwapEmoji)
        flag("kStoryMuted", read: { FastSettings.storyIsMuted }, write: { FastSettings.storyIsMuted = $0 })
        toggle("kAnimateInputEmoji", read: { FastSettings.animateInputEmoji }, flip: FastSettings.toggleAnimateInputEmoji)
        toggle("kUseNativeGraphicContext", absent: true, malformed: true, read: { FastSettings.useNativeGraphicContext }, flip: FastSettings.toggleNativeGraphicContext)
        flag("kNeedShowChannelIntro", absent: true, malformed: true, inverted: true, read: { FastSettings.needShowChannelIntro }) { value in
            if value { UserDefaults.standard.set(false, forKey: "kNeedShowChannelIntro") } else { FastSettings.markChannelIntroHasSeen() }
        }
        check("kKeyboardShortcuts", absent: nil, malformed: nil, read: { FastSettings.keyboardShortcuts }, write: { FastSettings.keyboardShortcuts = $0 }, values: [(Data([1]), Data([1]), Data([1])), (Data([2]), Data([2]), Data([2])), (nil, nil, nil)])
        check("kContactsSort", absent: .lastSeen, malformed: .lastSeen, read: { FastSettings.contactsSort }, write: { FastSettings.contactsSort = $0 }, values: [(.name, 1, .name), (.lastSeen, 0, .lastSeen)])
        check("kSendingType", absent: .enter, malformed: .enter, read: { FastSettings.sendingType }, write: FastSettings.changeSendingType, values: [(.cmdEnter, "cmdEnter", .cmdEnter), (.enter, "enter", .enter)])
        check("kEntertainmentType", absent: .emoji, malformed: .emoji, read: { FastSettings.entertainmentState }, write: FastSettings.changeEntertainmentState, values: [(.stickers, 1, .stickers), (.gifs, 2, .gifs)])
        check("kAgeVerification2", absent: nil, malformed: nil, read: { FastSettings.lastAgeVerification }, write: { FastSettings.lastAgeVerification = $0 }, values: [(10.5, 10.5, 10.5), (20.5, 20.5, 20.5), (nil, nil, nil)])
        check("kForceTouchAction", absent: .react, malformed: .edit, read: { FastSettings.forceTouchAction }, write: FastSettings.toggleForceTouchAction, values: [(.reply, 1, .reply), (.react, 4, .react)])
        check("kArchiveIsHidden", absent: .normal, malformed: .normal, read: { FastSettings.archiveStatus }, write: { FastSettings.archiveStatus = $0 }, values: [(.collapsed, 1, .collapsed), (.hidden(false), 2, .hidden(true))])
        let rates = [("kPlayingRate2", { FastSettings.playingRate }, FastSettings.setPlayingRate), ("kPlayingMusicRate", { FastSettings.playingMusicRate }, FastSettings.setPlayingMusicRate), ("kPlayingVideoRate", { FastSettings.playingVideoRate }, FastSettings.setPlayingVideoRate)]
        for (key, read, write) in rates {
            check(key, absent: 1, malformed: 1, read: read, write: write, values: [(0, 0.0, 1), (0.125, 0.125, 0.2), (3, 3.0, 2.5)])
        }
        let volumes = [("kVolumeRate", { FastSettings.volumeRate }, FastSettings.setVolumeRate), ("kStoryVolumeRate", { FastSettings.volumeStoryRate }, FastSettings.setStoryVolumeRate)]
        for (key, read, write) in volumes {
            check(key, absent: 0.8, malformed: 0, read: read, write: write, values: [(-0.5, -0.5, 0), (1.5, 1.5, 1)])
        }
    }
}
