import QtQuick
import QtTest
import "../modules/common/functions/TrayIcons.js" as TrayIcons

TestCase {
    name: "TrayIcons"
    readonly property var config: ({
        wechat: { icon: "/wechat.svg", unreadIcon: "/wechat-unread.svg", apps: ["wechat", "wechat-universal"] },
        lark: { icon: "/feishu.svg", unreadIcon: "/feishu-unread.svg", apps: ["feishu", "飞书"] },
        other: { icon: "/other.svg", unreadIcon: "/other-unread.svg" }
    })

    Image { id: artwork }

    function test_message_sets_badge() {
        compare(TrayIcons.afterNotification(config, [], { appName: "WeChat" }, "anki"), ["wechat"])
    }

    function test_app_aliases_and_desktop_entries_match() {
        compare(TrayIcons.afterNotification(config, [], { appName: "微信", desktopEntry: "wechat-universal.desktop" }, "anki"), ["wechat"])
    }

    function test_localized_notification_without_desktop_entry_sets_badge() {
        compare(TrayIcons.afterNotification(config, [], { appName: "飞书", desktopEntry: "" }, "anki"), ["lark"])
    }

    function test_unrelated_notifications_do_not_set_badge() {
        compare(TrayIcons.afterNotification(config, [], { appName: "spotify" }, "anki"), [])
    }

    function test_duplicate_messages_keep_one_badge() {
        compare(TrayIcons.afterNotification(config, ["wechat"], { appName: "wechat" }, "anki"), ["wechat"])
    }

    function test_focusing_app_clears_only_its_badge() {
        compare(TrayIcons.afterFocus(config, ["wechat", "other"], "wechat"), ["other"])
    }

    function test_message_while_focused_does_not_badge() {
        compare(TrayIcons.afterNotification(config, [], { appName: "wechat" }, "wechat"), [])
    }

    function test_badge_survives_other_events_until_focus() {
        compare(TrayIcons.afterFocus(config, ["wechat"], "anki"), ["wechat"])
        compare(TrayIcons.afterNotification(config, ["wechat"], { appName: "spotify" }, "anki"), ["wechat"])
    }

    function test_removed_configuration_clears_stale_badge() {
        compare(TrayIcons.afterFocus(config, ["removed", "wechat"], "anki"), ["wechat"])
    }

    function test_bundled_icons_work_from_another_checkout() {
        const bundled = TrayIcons.defaults("/another/device/iNiR/assets/tray-icons")
        compare(bundled["remmina-icon"].icon, "/another/device/iNiR/assets/tray-icons/remmina-symbolic.svg")
        compare(bundled.wechat.unreadIcon, "/another/device/iNiR/assets/tray-icons/wechat-unread.svg")
        compare(bundled.lark_status_icon_1.unreadIcon, "/another/device/iNiR/assets/tray-icons/feishu-unread.svg")
        compare(TrayIcons.afterNotification(bundled, [], { appName: "飞书" }, "anki"), ["lark_status_icon_1"])
        compare(TrayIcons.afterNotification(bundled, [], { appName: "WeChat" }, "anki"), ["wechat"])
    }

    function test_all_bundled_artwork_loads() {
        const bundled = TrayIcons.defaults(Qt.resolvedUrl("../assets/tray-icons").toString())
        for (const entry of Object.values(bundled)) {
            artwork.source = entry.icon
            tryCompare(artwork, "status", Image.Ready)
            if (entry.unreadIcon) {
                artwork.source = entry.unreadIcon
                tryCompare(artwork, "status", Image.Ready)
            }
        }
    }

    function test_selected_app_can_use_native_icon_without_affecting_others() {
        const selected = Object.assign({}, TrayIcons.defaults("/assets/tray-icons"), { wechat: false })
        compare(TrayIcons.afterNotification(selected, [], { appName: "WeChat" }, "anki"), [])
        compare(TrayIcons.afterFocus(selected, ["wechat", "lark_status_icon_1"], "anki"), ["lark_status_icon_1"])
        compare(TrayIcons.afterNotification(selected, [], { appName: "飞书" }, "anki"), ["lark_status_icon_1"])
    }
}
