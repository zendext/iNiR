function defaults(directory, bluetoothEnabled = true, bluetoothConnected = false) {
    let bluetoothIcon = "bluetooth-symbolic.svg";
    if (!bluetoothEnabled) bluetoothIcon = "bluetooth-disabled-symbolic.svg";
    else if (bluetoothConnected) bluetoothIcon = "bluetooth-connected-symbolic.svg";

    return {
        blueman: { icon: `${directory}/${bluetoothIcon}` },
        "remmina-icon": { icon: `${directory}/remmina-symbolic.svg` },
        Orca_status_icon_1: { icon: `${directory}/orca-symbolic.svg` },
        chrome_status_icon_1: { icon: `${directory}/chatgpt-symbolic.svg`, tooltipTitle: "ChatGPT" },
        TelegramDesktop: {
            icon: `${directory}/telegram-symbolic.svg`,
            unreadIcon: `${directory}/telegram-unread.svg`,
            apps: ["telegram", "telegram-desktop", "org.telegram.desktop", "org.telegram.desktop.desktop"]
        },
        wechat: {
            icon: `${directory}/wechat-symbolic.svg`,
            unreadIcon: `${directory}/wechat-unread.svg`,
            apps: ["wechat", "wechat-universal", "微信"]
        },
        lark_status_icon_1: {
            icon: `${directory}/feishu-symbolic.svg`,
            unreadIcon: `${directory}/feishu-unread.svg`,
            apps: ["feishu", "bytedance-feishu", "lark", "飞书"]
        }
    };
}

function overrideForItem(config, item) {
    const entry = config[item.id];
    if (entry?.tooltipTitle && entry.tooltipTitle !== item.tooltipTitle) return null;
    return entry;
}

function appKey(value) {
    return String(value || "").toLowerCase().replace(/\.desktop$/, "").replace(/[\s._-]/g, "");
}

function matchesApp(id, entry, app) {
    const key = appKey(app);
    if (!key || !entry) return false;
    return (entry.apps || [id]).some(candidate => appKey(candidate) === key);
}

function afterFocus(config, unread, focusedApp) {
    return unread.filter(id => config[id] && !matchesApp(id, config[id], focusedApp));
}

function afterNotification(config, unread, notification, focusedApp) {
    const sender = notification?.desktopEntry || notification?.appName || "";
    const next = afterFocus(config, unread, focusedApp);
    for (const id in config) {
        const entry = config[id];
        if (entry?.unreadIcon && matchesApp(id, entry, sender)
                && !matchesApp(id, entry, focusedApp) && !next.includes(id))
            next.push(id);
    }
    return next;
}
