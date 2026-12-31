import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Shapes
import QtQuick.Effects
import QtCore
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.Pam
import Quickshell.Widgets
import M3Shapes
import "."

QtObject {


    // === modules/NotchBarLeft.qml ===
    /**
     * NotchBarLeft: Top-attached curved notch for Left side
     *   - App launcher button
     *   - Sleek tactile workspace pills (Carbon aesthetic, no Material UI shapes)
     *   - Mouse wheel workspace scrolling
     */
    component NotchBarLeft: UiAtoms.NotchContainer {
        id: root

        implicitHeight: 34
        earWidth: 20
        contentSpacing: 7
        implicitWidth: contentImplicitWidth + (rightFillet ? filletRadius : 0) + (horizontalPadding * 2)

        signal openSpotlight()
        signal toggleSpotlight()

        /* ── Hyprland Workspace Tracking ─────────────────────────────────── */
        property int activeWs: 1
        property var activeWorkspaces: [1]

        function switchWorkspace(id) {
            if (id <= 0) return
            root.activeWs = id
            Quickshell.execDetached(["hyprctl", "dispatch", "workspace", String(id)])
        }

        Connections {
            target: Hyprland
            function onRawEvent(event) {
                const n = event.name
                if (n === "workspace" || n === "workspacev2") {
                    const id = parseInt(event.data, 10)
                    if (!isNaN(id) && id > 0) root.activeWs = id
                    listProbe.running = true
                } else if (n === "createworkspace" || n === "destroyworkspace"
                           || n === "focusedmon" || n === "focusedmonv2") {
                    listProbe.running = true
                }
            }
        }

        Connections {
            target: Hyprland.focusedMonitor
            function onActiveWorkspaceChanged() {
                if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.activeWorkspace) {
                    root.activeWs = Hyprland.focusedMonitor.activeWorkspace.id
                }
            }
        }

        Process {
            id: listProbe
            command: ["hyprctl", "workspaces", "-j"]
            running: false
            stdout: StdioCollector { id: listC; waitForEnd: true }
            onExited: {
                try {
                    const arr = JSON.parse(listC.text || "[]")
                    const ids = []
                    for (let i = 0; i < arr.length; i++) {
                        const id = parseInt(arr[i].id, 10)
                        if (!isNaN(id) && id > 0 && ids.indexOf(id) === -1) ids.push(id)
                    }
                    ids.sort((a, b) => a - b)
                    if (ids.length > 0) root.activeWorkspaces = ids
                } catch (e) {}
            }
        }

        Component.onCompleted: listProbe.running = true

        readonly property var displayWorkspaces: {
            const base = [1, 2, 3, 4]
            for (let i = 0; i < root.activeWorkspaces.length; i++) {
                const id = root.activeWorkspaces[i]
                if (id <= 10 && base.indexOf(id) === -1) base.push(id)
            }
            if (root.activeWs <= 10 && base.indexOf(root.activeWs) === -1) {
                base.push(root.activeWs)
            }
            base.sort((a, b) => a - b)
            return base
        }

        property string activeWsGlyph: (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.workspaceActiveGlyph) ? CarbonCore.theme.workspaceActiveGlyph : "◆"
        property string inactiveWsGlyph: (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.workspaceInactiveGlyph) ? CarbonCore.theme.workspaceInactiveGlyph : "◇"

        /* ── Content Row Inside Notch ────────────────────────────────────── */
        content: [
            /* 1. App Launcher / Brand Button */
            Item {
                id: launcherBtn
                width: CarbonCore.theme.px(26)
                height: CarbonCore.theme.px(26)
                anchors.verticalCenter: parent.verticalCenter
                readonly property bool isHovered: launcherMouse.containsMouse

                Rectangle {
                    anchors.fill: parent
                    radius: CarbonCore.theme.px(6)
                    color: launcherBtn.isHovered ? Qt.alpha(CarbonCore.theme.accent, 0.15) : "transparent"
                    border.color: launcherBtn.isHovered ? CarbonCore.theme.accent : "transparent"
                    border.width: 1
                    Behavior on border.color { ColorAnimation { duration: 120 } }
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                UiAtoms.CarbonLogoIcon {
                    anchors.centerIn: parent
                    width: CarbonCore.theme.px(20)
                    height: CarbonCore.theme.px(20)
                    color: launcherBtn.isHovered ? CarbonCore.theme.accent : CarbonCore.theme.fg
                }

                MouseArea {
                    id: launcherMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleSpotlight()
                }
            },

            /* Subtle Vertical Divider */
            Rectangle {
                width: 1
                height: CarbonCore.theme.px(14)
                anchors.verticalCenter: parent.verticalCenter
                color: Qt.alpha(CarbonCore.theme.fg, 0.15)
            },

            /* 2. Pure Glyph Shape Workspaces Row */
            Item {
                id: wsContainer
                implicitWidth: wsRow.implicitWidth
                implicitHeight: CarbonCore.theme.px(24)
                anchors.verticalCenter: parent.verticalCenter

                Row {
                    id: wsRow
                    spacing: CarbonCore.theme.px(8)
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: root.displayWorkspaces

                        delegate: Item {
                            id: wsItem
                            required property int modelData
                            readonly property int wsId: modelData
                            readonly property bool isActive: (wsId === root.activeWs)
                            readonly property bool isOccupied: (root.activeWorkspaces.indexOf(wsId) !== -1)
                            readonly property bool isHovered: wsMouse.containsMouse

                            width: CarbonCore.theme.px(22)
                            height: CarbonCore.theme.px(22)
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                anchors.centerIn: parent
                                text: wsItem.isActive ? root.activeWsGlyph : root.inactiveWsGlyph
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: CarbonCore.theme.fontPx(wsItem.isActive ? 16 : 14)
                                scale: wsItem.isActive ? 1.25 : (wsItem.isHovered ? 1.15 : (wsItem.isOccupied ? 1.0 : 0.85))
                                color: {
                                    if (wsItem.isActive) return CarbonCore.theme.accent
                                    if (wsItem.isHovered) return CarbonCore.theme.accentLit
                                    if (wsItem.isOccupied) return CarbonCore.theme.fg
                                    return Qt.alpha(CarbonCore.theme.fg, 0.28)
                                }

                                Behavior on scale {
                                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                                }
                                Behavior on color {
                                    ColorAnimation { duration: 220 }
                                }
                            }

                            MouseArea {
                                id: wsMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchWorkspace(wsItem.wsId)
                            }
                        }
                    }
                }

                /* Scroll wheel support: scroll up/down anywhere over workspaces to switch */
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: (wheel) => {
                        if (wheel.angleDelta.y > 0) {
                            root.switchWorkspace(Math.max(1, root.activeWs - 1))
                        } else if (wheel.angleDelta.y < 0) {
                            root.switchWorkspace(root.activeWs + 1)
                        }
                    }
                }
            }
        ]
    }
    // === modules/NotchBarCenter.qml ===
    /**
     * NotchBarCenter: Top-attached curved notch for Center (Clock & Music)
     *   - Bold two-tone Titan clock (10:19)
     *   - Vertical separator (|)
     *   - Animated spinning vinyl disc / album art
     *   - Two-line track title & artist (Do I Wanna Know? / Arctic Monkeys)
     */
    component NotchBarCenter: UiAtoms.NotchContainer {
        id: root

        property bool isExpanded: false
        clip: true
        bottomRadius: isExpanded ? CarbonCore.theme.px(20) : CarbonCore.theme.px(14)
        readonly property real dashImplicitHeight: dashLoader.item ? dashLoader.item.implicitHeight : CarbonCore.theme.px(270)
        readonly property real dashImplicitWidth: dashLoader.item ? dashLoader.item.implicitWidth : CarbonCore.theme.px(820)
        implicitHeight: isExpanded ? dashImplicitHeight : ((root.dragActive || root.isUploading) ? CarbonCore.theme.px(48) : CarbonCore.theme.px(34))
        implicitWidth: isExpanded ? dashImplicitWidth : (contentImplicitWidth + (leftFillet ? filletRadius : 0) + (rightFillet ? filletRadius : 0) + (horizontalPadding * 2))

        property int notchPage: 0
        onNotchPageChanged: {
            if (dashLoader.item && dashLoader.item.notchPage !== root.notchPage) {
                dashLoader.item.notchPage = root.notchPage
            }
        }
        function previousPage() {
            if (root.notchPage > -1) {
                root.notchPage--
                if (dashLoader.item) dashLoader.item.notchPage = root.notchPage
            }
        }
        function nextPage() {
            if (root.notchPage < 1) {
                root.notchPage++
                if (dashLoader.item) dashLoader.item.notchPage = root.notchPage
            }
        }

        earWidth: CarbonCore.theme.px(20)
        contentSpacing: CarbonCore.theme.px(8)

        signal openMusicHover()
        signal closeMusicHover()
        signal toggleMusic()
        signal openMusic()
        signal toggleControls()
        signal toggleCenterDashboard()
        signal openCenterDashboard()
        signal closeCenterDashboard()
        signal openSpatialCanvasNode(int gx, int gy)
        signal openNotifications()

        /* ── Live Notification State ─────────────────────────────────────── */
        property var activeToast: null
        property bool showNotchToast: false
        readonly property int unreadNotifCount: CarbonCore.notificationService.unreadCount || (CarbonCore.globalState.notificationsList ? (CarbonCore.globalState.notificationsList.length || 0) : 0)

        readonly property string notificationContentText: {
            if (!root.activeToast) return ""
            var app = (root.activeToast.appName || "").trim()
            var sum = (root.activeToast.summary || "").trim()
            var bod = (root.activeToast.body || "").trim()
            if (sum === app && bod.length > 0) return bod
            if (sum.length > 0 && bod.length > 0 && bod !== sum) return sum + "  " + bod
            if (sum.length > 0) return sum
            if (bod.length > 0) return bod
            return "New notification"
        }

        Timer {
            id: notchToastTimer
            interval: 3500
            repeat: false
            onTriggered: root.showNotchToast = false
        }

        Connections {
            target: CarbonCore.notificationService
            function onNotificationArrived(item) {
                if (CarbonCore.notificationService.dnd || CarbonCore.globalState.doNotDisturb) return
                root.activeToast = item
                root.showNotchToast = true
                notchToastTimer.restart()
            }
        }

        function openSpatialControlDeck() {
            root.showNotchToast = false
            root.openNotifications()
            root.openSpatialCanvasNode(0, 1)
            Quickshell.execDetached(["sh", (Quickshell.env("HOME") || "") + "/.config/hypr/scripts/carbon-ipc.sh", "spatial-media"])
        }

        property bool showVinylDisc: true
        property bool showEqualizer: true

        readonly property bool hudActive: CarbonCore.hudService.active

        focus: root.isExpanded
        Keys.enabled: root.isExpanded
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                root.closeCenterDashboard()
                event.accepted = true
            } else if (event.key === Qt.Key_Left) {
                root.previousPage()
                event.accepted = true
            } else if (event.key === Qt.Key_Right) {
                root.nextPage()
                event.accepted = true
            }
        }
        Keys.onEscapePressed: (event) => {
            root.closeCenterDashboard()
            event.accepted = true
        }

        property bool dashLoaded: false
        onIsExpandedChanged: {
            if (root.isExpanded) {
                dashUnloadTimer.stop()
                root.dashLoaded = true
                root.forceActiveFocus()
            } else {
                dashUnloadTimer.restart()
            }
        }
        Timer {
            id: dashUnloadTimer
            interval: 600
            onTriggered: {
                if (!root.isExpanded) {
                    root.dashLoaded = false
                    CarbonCore.scheduleGc()
                }
            }
        }

        mouseArea.hoverEnabled: false
        mouseArea.cursorShape: Qt.PointingHandCursor
        mouseArea.acceptedButtons: Qt.LeftButton | Qt.RightButton
        mouseArea.onClicked: (mouse) => {
            if (root.hudActive) {
                CarbonCore.hudService.dismiss()
                return
            }
            if (mouse.button === Qt.RightButton) {
                root.togglePlayPause()
            } else {
                root.toggleCenterDashboard()
            }
        }

        /* ── Live Clock State (Zero-Wakeup SystemClock.Minutes) ── */
        SystemClock { id: notchMinuteClock; precision: SystemClock.Minutes }
        readonly property var currentTime: notchMinuteClock.date
        readonly property int currentHourRaw: currentTime.getHours()
        readonly property int currentHour12: {
            let h = root.currentHourRaw % 12
            return h === 0 ? 12 : h
        }
        readonly property string hourStr: (root.currentHour12 < 10 ? "0" : "") + root.currentHour12
        readonly property string minStr: {
            let m = root.currentTime.getMinutes()
            return (m < 10 ? "0" : "") + m
        }

        /* ── MPRIS State ─────────────────────────────────────────────────── */
        readonly property var players: Mpris.players.values !== undefined ? Mpris.players.values : Mpris.players
        property var activePlayer: null

        function resolveActivePlayer() {
            if (!root.players || root.players.length === 0) return null
            for (let i = 0; i < root.players.length; i++) {
                if (root.players[i].playbackState === MprisPlaybackState.Playing)
                    return root.players[i]
            }
            for (let i = 0; i < root.players.length; i++) {
                if (root.players[i].playbackState === MprisPlaybackState.Paused
                    && (root.players[i].trackTitle || "").length > 0)
                    return root.players[i]
            }
            return root.players[0]
        }

        Connections {
            target: Mpris.players
            function onValuesChanged() { root.activePlayer = root.resolveActivePlayer() }
        }
        Component.onCompleted: root.activePlayer = root.resolveActivePlayer()

        trackTitle: activePlayer ? (activePlayer.trackTitle || "") : ""
        readonly property string trackArtist: activePlayer ? (activePlayer.trackArtist || "") : ""
        readonly property string artUrl: activePlayer ? (activePlayer.trackArtUrl || "") : ""
        isPlaying: activePlayer && activePlayer.playbackState === MprisPlaybackState.Playing
        readonly property bool hasTrack: root.activePlayer !== null && root.trackTitle.trim().length > 0

        function togglePlayPause() {
            if (root.activePlayer) root.activePlayer.togglePlaying()
        }

        property string barContent: "both"

        /* ── Content Inside Notch ────────────────────────────────────────── */
        content: [
            Item {
                id: notchContentContainer
                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: CarbonCore.theme.px(26)
                implicitWidth: root.hudActive 
                    ? dynamicPill.implicitWidth 
                    : (root.showNotchToast ? notifCapsuleItem.implicitWidth : normalNotchRow.implicitWidth)
                opacity: root.isExpanded ? 0.0 : 1.0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
                }

                Behavior on implicitWidth {
                    NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                }

                /* HUD Mode: Dynamic Island Pill */
                UiAtoms.DynamicIslandPill {
                    id: dynamicPill
                    anchors.centerIn: parent
                    opacity: root.hudActive ? 1.0 : 0.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        NumberAnimation { duration: 220; easing.type: Easing.OutQuad }
                    }
                }

                /* Notification Mode: Minimal Island Capsule */
                Item {
                    id: notifCapsuleItem
                    anchors.centerIn: parent
                    implicitHeight: CarbonCore.theme.px(26)
                    implicitWidth: Math.max(CarbonCore.theme.px(200), Math.min(CarbonCore.theme.px(420), notifCapsuleRow.implicitWidth + CarbonCore.theme.px(16)))
                    opacity: (!root.hudActive && root.showNotchToast) ? 1.0 : 0.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        NumberAnimation { duration: 220; easing.type: Easing.OutQuad }
                    }

                    Row {
                        id: notifCapsuleRow
                        anchors.centerIn: parent
                        spacing: CarbonCore.theme.px(10)

                        /* Icon Slot (App Icon or Theme Accent Bell) */
                        Item {
                            width: CarbonCore.theme.px(18)
                            height: CarbonCore.theme.px(18)
                            anchors.verticalCenter: parent.verticalCenter

                            Image {
                                id: capsuleAppIcon
                                anchors.fill: parent
                                source: (root.activeToast && root.activeToast.appIcon) ? root.activeToast.appIcon : ""
                                sourceSize: Qt.size(CarbonCore.theme.px(18), CarbonCore.theme.px(18))
                                fillMode: Image.PreserveAspectFit
                                visible: !!source && status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !capsuleAppIcon.visible
                                text: "notifications"
                                font.family: CarbonCore.theme.fontIcon
                                font.pixelSize: CarbonCore.theme.fontPx(16)
                                color: CarbonCore.theme.accent
                            }
                        }

                        /* Text Content */
                        Row {
                            spacing: CarbonCore.theme.px(6)
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: notifAppNameText
                                text: (root.activeToast && root.activeToast.appName && root.activeToast.appName !== "notify-send") ? root.activeToast.appName : ""
                                visible: text.length > 0
                                font.family: CarbonCore.theme.fontFamily
                                font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                font.weight: Font.Bold
                                color: CarbonCore.theme.accent
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                id: notifBodyText
                                text: root.notificationContentText
                                font.family: CarbonCore.theme.fontFamily
                                font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                font.weight: Font.DemiBold
                                color: CarbonCore.theme.fg
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, CarbonCore.theme.px(280))
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openSpatialControlDeck()
                    }
                }

                /* Normal Mode: Clock & Music Row */
                Row {
                    id: normalNotchRow
                    anchors.centerIn: parent
                    spacing: CarbonCore.theme.px(8)
                    opacity: (root.hudActive || root.showNotchToast) ? 0.0 : 1.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        NumberAnimation { duration: 200; easing.type: Easing.OutQuad }
                    }

                    /* 1. Center Island Clock & Notification / DND Indicator */
                    Row {
                        id: clockWithIndicatorRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: CarbonCore.theme.px(6)
                        visible: root.barContent !== "music"
                        z: 10

                        /* Notification Dot / DND Indicator (Left side of Clock) */
                        Item {
                            id: notchNotifIndicator
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property bool isDnd: CarbonCore.notificationService.dnd || CarbonCore.globalState.doNotDisturb
                            readonly property bool hasNotifs: root.unreadNotifCount > 0
                            visible: isDnd || hasNotifs
                            implicitWidth: visible ? (isDnd ? CarbonCore.theme.px(16) : CarbonCore.theme.px(8)) : 0
                            implicitHeight: CarbonCore.theme.px(16)

                            Behavior on implicitWidth {
                                NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
                            }

                            // DND Icon: replaces dot when DND is on
                            Text {
                                anchors.centerIn: parent
                                visible: notchNotifIndicator.isDnd
                                text: "notifications_off"
                                font.family: CarbonCore.theme.fontIcon
                                font.pixelSize: CarbonCore.theme.fontPx(13.5)
                                color: CarbonCore.theme.primary
                            }

                            // Simple dot: only a dot, no digit
                            Rectangle {
                                anchors.centerIn: parent
                                visible: !notchNotifIndicator.isDnd && notchNotifIndicator.hasNotifs
                                width: CarbonCore.theme.px(6)
                                height: CarbonCore.theme.px(6)
                                radius: CarbonCore.theme.px(3)
                                color: CarbonCore.theme.primary
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openSpatialControlDeck()
                            }
                        }

                        /* Center Island Clock (Click to toggle Dashboard) */
                        Item {
                            implicitWidth: centerClockItem.implicitWidth
                            implicitHeight: centerClockItem.implicitHeight
                            anchors.verticalCenter: parent.verticalCenter

                            UiAtoms.CenterClock {
                                id: centerClockItem
                                anchors.centerIn: parent
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleCenterDashboard()
                            }
                        }
                    }

            /* 2. Vertical Divider */
            Rectangle {
                width: Math.max(1, CarbonCore.theme.px(1.5))
                height: CarbonCore.theme.px(16)
                color: Qt.alpha(CarbonCore.theme.fg, 0.40)
                anchors.verticalCenter: parent.verticalCenter
                visible: root.barContent === "both"
            }

            /* 3. Music Section (Disc + Track Info) */
            Item {
                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: CarbonCore.theme.px(26)
                implicitWidth: musicRow.implicitWidth
                visible: root.barContent !== "clock"

                Row {
                    id: musicRow
                    spacing: CarbonCore.theme.px(8)
                    anchors.verticalCenter: parent.verticalCenter

                    /* Spinning Vinyl Disc / Album art */
                    Rectangle {
                        id: discContainer
                        width: CarbonCore.theme.px(22)
                        height: CarbonCore.theme.px(22)
                        radius: CarbonCore.theme.px(11)
                        color: CarbonCore.theme.bgAlt
                        border.color: CarbonCore.theme.accent
                        border.width: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        clip: true
                        visible: root.showVinylDisc

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePlayPause()
                        }

                        Image {
                            id: albumArtImg
                            anchors.fill: parent
                            source: root.artUrl
                            sourceSize: Qt.size(CarbonCore.theme.px(44), CarbonCore.theme.px(44))
                            visible: root.hasTrack && root.artUrl.length > 0
                            fillMode: Image.PreserveAspectCrop
                        }

                        Item {
                            id: vinylDisc
                            anchors.fill: parent
                            visible: !root.hasTrack || root.artUrl.length === 0

                            Text {
                                anchors.centerIn: parent
                                text: "music_note"
                                font.family: CarbonCore.theme.fontIcon
                                font.pixelSize: CarbonCore.theme.fontPx(14)
                                color: CarbonCore.theme.accent
                            }
                        }
                    }

                    /* Dynamic Island 4-Bar Equalizer Waveform */
                    Row {
                        id: eqWaveform
                        spacing: Math.max(1, CarbonCore.theme.px(2))
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.showEqualizer && root.hasTrack

                        Repeater {
                            model: [
                                { minH: CarbonCore.theme.px(3), maxH: CarbonCore.theme.px(13), dur: 380 },
                                { minH: CarbonCore.theme.px(4), maxH: CarbonCore.theme.px(15), dur: 520 },
                                { minH: CarbonCore.theme.px(3), maxH: CarbonCore.theme.px(11), dur: 440 },
                                { minH: CarbonCore.theme.px(4), maxH: CarbonCore.theme.px(14), dur: 610 }
                            ]

                            delegate: Item {
                                id: eqSlot
                                required property var modelData
                                required property int index

                                width: Math.max(2, CarbonCore.theme.px(2.5))
                                height: CarbonCore.theme.px(15)
                                anchors.verticalCenter: parent.verticalCenter

                                Rectangle {
                                    id: eqBar
                                    anchors.centerIn: parent
                                    width: parent.width
                                    height: eqSlot.modelData.maxH
                                    radius: Math.max(1, CarbonCore.theme.px(1.25))
                                    color: CarbonCore.theme.accent

                                    readonly property real minScale: Math.max(0.15, eqSlot.modelData.minH / Math.max(1, eqSlot.modelData.maxH))
                                    property real animScale: minScale

                                    SequentialAnimation on animScale {
                                        running: root.isPlaying && root.visible
                                        loops: Animation.Infinite
                                        NumberAnimation { to: 1.0; duration: eqSlot.modelData.dur; easing.type: Easing.InOutQuad }
                                        NumberAnimation { to: eqBar.minScale; duration: eqSlot.modelData.dur * 0.85; easing.type: Easing.InOutQuad }
                                    }

                                    transform: Scale {
                                        origin.x: eqBar.width / 2
                                        origin.y: eqBar.height / 2
                                        yScale: root.isPlaying ? eqBar.animScale : (Math.max(2, CarbonCore.theme.px(2.5)) / Math.max(1, eqBar.height))
                                        Behavior on yScale {
                                            enabled: !root.isPlaying
                                            NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    /* Song & Artist Info (Two lines) */
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0

                        Text {
                            text: root.hasTrack ? root.trackTitle : "Nothing Playing"
                            font.family: CarbonCore.theme.fontFamily
                            font.pixelSize: CarbonCore.theme.fontPx(11)
                            font.weight: Font.Bold
                            color: root.hasTrack ? CarbonCore.theme.fg : CarbonCore.theme.fgDim
                            elide: Text.ElideRight
                            width: Math.min(implicitWidth, CarbonCore.theme.px(150))
                        }

                        Text {
                            text: root.hasTrack ? root.trackArtist : ""
                            font.family: CarbonCore.theme.fontFamily
                            font.pixelSize: CarbonCore.theme.fontPx(9)
                            font.weight: Font.Medium
                            color: CarbonCore.theme.fgDim
                            elide: Text.ElideRight
                            width: Math.min(implicitWidth, CarbonCore.theme.px(150))
                            visible: text.length > 0
                        }
                    }
                }
            }

        }
        }
        ]

        Loader {
            id: dashLoader
            parent: root
            z: 5
            active: root.isExpanded || root.dashLoaded
            source: active ? "CenterDashboard.qml" : ""
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.leftMargin: (root.leftFillet && root.filletRadius > 0) ? root.filletRadius : 0
            anchors.right: parent.right
            anchors.rightMargin: (root.rightFillet && root.filletRadius > 0) ? root.filletRadius : 0
            visible: opacity > 0.01
            opacity: root.isExpanded ? 1.0 : 0.0
            scale: root.isExpanded ? 1.0 : 0.98
            Behavior on opacity {
                NumberAnimation { duration: root.isExpanded ? 220 : 150; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: root.isExpanded ? 260 : 180; easing.type: Easing.OutCubic }
            }
            onLoaded: {
                item.showBackground = false
                item.open = Qt.binding(() => root.isExpanded)
                item.notchPage = root.notchPage
                item.notchPageChanged.connect(() => {
                    if (item && root.notchPage !== item.notchPage) root.notchPage = item.notchPage
                })
                item.closeRequested.connect(() => root.closeCenterDashboard())
            }
            Connections {
                target: root
                function onNotchPageChanged() {
                    if (dashLoader.item && dashLoader.item.notchPage !== root.notchPage) {
                        dashLoader.item.notchPage = root.notchPage
                    }
                }
            }
        }
    }
    // === modules/NotchBarRight.qml ===
    /**
     * NotchBarRight: Top-attached curved notch for Right side
     *   - Control/Mixer button
     *   - Volume badge (speaker icon + %)
     *   - Wi-Fi status indicator
     *   - Notification Bell with unread badge counter
     *   - Battery icon with hover trigger
     *   - Power menu button
     */
    component NotchBarRight: UiAtoms.NotchContainer {
        id: root

        implicitHeight: 34
        earWidth: 20
        contentSpacing: 7

        property int notifCount: 0
        implicitWidth: contentImplicitWidth + (leftFillet ? filletRadius : 0) + (horizontalPadding * 2)

        signal openMixer()
        signal closeMixer()
        signal toggleMixer()
        signal openBrightness()
        signal closeBrightness()
        signal toggleBrightness()
        signal openBattery()
        signal closeBattery()
        signal toggleBattery()
        signal openWifi()
        signal toggleWifi()
        signal openTray()
        signal closeTray()
        signal toggleTray()
        signal openPower()

        /* ── Network State ───────────────────────────────────────────────── */
        readonly property bool wifiConnected: CarbonCore.wifiController.currentSsid.length > 0
        readonly property string wifiGlyph: {
            if (!CarbonCore.wifiController.enabled) return "󰤮"
            if (!root.wifiConnected) return "󰤭"
            const s = CarbonCore.wifiController.currentSignal
            if (s > 75) return "󰤨"
            if (s > 50) return "󰤥"
            if (s > 25) return "󰤢"
            return "󰤟"
        }

        /* ── Audio Sink State ────────────────────────────────────────────── */
        readonly property var audioSink: Pipewire.defaultAudioSink
        readonly property real volume: audioSink && audioSink.audio ? audioSink.audio.volume : 0.0
        readonly property bool muted: audioSink && audioSink.audio ? audioSink.audio.muted : false
        readonly property int volumePct: Math.round(root.volume * 100)

        readonly property string volumeGlyph: {
            if (root.muted) return "󰝟"
            if (root.volume > 0.66) return "󰕾"
            if (root.volume > 0.33) return "󰖀"
            if (root.volume > 0.0) return "󰕿"
            return "󰝟"
        }

        /* ── Battery State ───────────────────────────────────────────────── */
        readonly property var battery: UPower.displayDevice
        readonly property bool hasBattery: battery ? battery.isPresent : false
        readonly property real batteryPct: battery ? battery.percentage : 1.0
        readonly property bool isCharging: battery ? (battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.FullyCharged) : false

        readonly property string batteryGlyph: {
            if (root.isCharging) return "󰂄"
            const p = root.batteryPct * 100
            if (p > 85) return "󰁹"
            if (p > 70) return "󰂀"
            if (p > 55) return "󰁿"
            if (p > 40) return "󰁾"
            if (p > 25) return "󰁽"
            if (p > 10) return "󰁼"
            return "󰂃"
        }
        /* ── System Tray for Background App Mini Icons ──────────────────── */
        readonly property var trayItems: SystemTray.items.values.filter(function (it) {
            var key = ((it.id || "") + " " + (it.title || "") + " " + (it.tooltipTitle || "")).toLowerCase()
            return !/(nm[ _-]?applet|blueman)/.test(key)
        })

        /* ── Content Inside Notch ────────────────────────────────────────── */
        content: [
            /* 1. Wi-Fi Status Badge */
            Item {
                id: wifiBadge
                width: CarbonCore.theme.px(24)
                height: CarbonCore.theme.px(24)
                anchors.verticalCenter: parent.verticalCenter
                readonly property bool isHovered: wifiMouse.containsMouse

                Rectangle {
                    anchors.fill: parent
                    radius: CarbonCore.theme.px(6)
                    color: "transparent"
                    border.color: wifiBadge.isHovered ? CarbonCore.theme.accent : "transparent"
                    border.width: 1
                    Behavior on border.color { ColorAnimation { duration: 120 } }
                }

                Text {
                    anchors.centerIn: parent
                    text: root.wifiGlyph
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(15)
                    color: root.wifiConnected ? (wifiBadge.isHovered ? CarbonCore.theme.accentLit : CarbonCore.theme.accent) : CarbonCore.theme.fgDim
                }

                MouseArea {
                    id: wifiMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleWifi()
                }
            },

            /* 2. Volume Status Badge (Scroll wheel to adjust volume, right click to mute) */
            Item {
                id: volumeBadge
                width: CarbonCore.theme.px(24)
                height: CarbonCore.theme.px(24)
                anchors.verticalCenter: parent.verticalCenter
                readonly property bool isHovered: volMouse.containsMouse

                Rectangle {
                    anchors.fill: parent
                    radius: CarbonCore.theme.px(6)
                    color: "transparent"
                    border.color: volumeBadge.isHovered ? CarbonCore.theme.accent : "transparent"
                    border.width: 1
                    Behavior on border.color { ColorAnimation { duration: 120 } }
                }

                Text {
                    anchors.centerIn: parent
                    text: root.volumeGlyph
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(15)
                    color: root.muted ? CarbonCore.theme.fgDim : (volumeBadge.isHovered ? CarbonCore.theme.accentLit : CarbonCore.theme.fg)
                }

                MouseArea {
                    id: volMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (mouse) => {
                        if (mouse.button === Qt.RightButton) {
                            if (root.audioSink && root.audioSink.audio) {
                                root.audioSink.audio.muted = !root.audioSink.audio.muted
                            }
                        } else {
                            root.toggleMixer()
                        }
                    }
                    onWheel: (wheel) => {
                        if (root.audioSink && root.audioSink.audio) {
                            if (wheel.angleDelta.y > 0) {
                                root.audioSink.audio.volume = Math.min(1.0, root.audioSink.audio.volume + 0.05)
                            } else if (wheel.angleDelta.y < 0) {
                                root.audioSink.audio.volume = Math.max(0.0, root.audioSink.audio.volume - 0.05)
                            }
                        }
                    }
                }
            },

            /* 3. Battery Status Badge */
            Item {
                id: batteryBadge
                visible: root.hasBattery
                width: CarbonCore.theme.px(24)
                height: CarbonCore.theme.px(24)
                anchors.verticalCenter: parent.verticalCenter
                readonly property bool isHovered: batMouse.containsMouse

                Rectangle {
                    anchors.fill: parent
                    radius: CarbonCore.theme.px(6)
                    color: "transparent"
                    border.color: batteryBadge.isHovered ? CarbonCore.theme.accent : "transparent"
                    border.width: 1
                    Behavior on border.color { ColorAnimation { duration: 120 } }
                }

                Text {
                    anchors.centerIn: parent
                    text: root.batteryGlyph
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(15)
                    color: root.isCharging ? CarbonCore.theme.accent : (root.batteryPct < 0.2 ? CarbonCore.theme.err : CarbonCore.theme.fg)
                }

                MouseArea {
                    id: batMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleBattery()
                }
            },

            /* 4. System Tray Overflow: Chevron */
            Item {
                id: trayBadge
                width: CarbonCore.theme.px(22)
                height: CarbonCore.theme.px(22)
                anchors.verticalCenter: parent.verticalCenter
                visible: true
                readonly property bool isHovered: trayMouse.containsMouse

                Rectangle {
                    anchors.fill: parent
                    radius: CarbonCore.theme.px(6)
                    color: "transparent"
                    border.color: trayBadge.isHovered ? CarbonCore.theme.accent : "transparent"
                    border.width: 1
                    Behavior on border.color { ColorAnimation { duration: 120 } }
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰅀"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(15)
                    color: trayBadge.isHovered ? CarbonCore.theme.accent : CarbonCore.theme.fg
                }

                MouseArea {
                    id: trayMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleTray()
                }
            },

            /* 5. Power Menu Button */
            Item {
                id: pwrBadge
                width: CarbonCore.theme.px(24)
                height: CarbonCore.theme.px(24)
                anchors.verticalCenter: parent.verticalCenter
                readonly property bool isHovered: pwrMouse.containsMouse

                Rectangle {
                    anchors.fill: parent
                    radius: CarbonCore.theme.px(6)
                    color: "transparent"
                    border.color: pwrBadge.isHovered ? CarbonCore.theme.err : "transparent"
                    border.width: 1
                    Behavior on border.color { ColorAnimation { duration: 120 } }
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰐥"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(15)
                    color: pwrBadge.isHovered ? CarbonCore.theme.err : CarbonCore.theme.fgDim
                }

                MouseArea {
                    id: pwrMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openPower()
                }
            }
        ]
    }
}
