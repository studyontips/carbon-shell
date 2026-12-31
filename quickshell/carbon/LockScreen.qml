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

/**
 * LockScreen:
 * Wraps Quickshell WlSessionLock protocol.
 * Implements lock-first architecture: session lock activates at t=0,
 * and LockSurface is the stage for the entire transition.
 */
Scope {
    id: root

    property alias locked: sessionLock.locked
    property var notificationServer: null

    function lock() {
        if (CarbonCore.lockState.cairoModeEnabled) {
            CarbonCore.lockState.lock()
            return
        }
        if (CarbonCore.lockTransition.lockSync) {
            sessionLock.locked = true
            CarbonCore.lockTransition.startLock(false)
        } else {
            // Legacy asynchronous lock
            if (CarbonCore.lockTransition.phase === "idle") {
                CarbonCore.lockTransition.startLock(false)
            } else {
                sessionLock.locked = true
            }
        }
    }

    function unlock() {
        if (CarbonCore.lockState.cairoModeEnabled) {
            CarbonCore.lockState.unlock()
            return
        }
        CarbonCore.lockTransition.startUnlock()
    }

    Connections {
        target: CarbonCore.lockTransition
        function onHandoffToSessionLock() {
            sessionLock.locked = true
        }
        function onUnlockComplete() {
            sessionLock.locked = false
        }
    }

    signal testNotifRequested()
    signal testNotifCenterRequested()
    signal testNotifClearRequested()

    function testNotif() {
        root.testNotifRequested()
    }

    function testNotifCenter() {
        root.testNotifCenterRequested()
    }

    function testNotifClear() {
        root.testNotifClearRequested()
    }

    Timer {
        id: unlockReleaseTimer
        interval: 1
        repeat: false
        onTriggered: {
            sessionLock.locked = false
        }
    }

    WlSessionLock {
        id: sessionLock

        LockSurface {
            id: surf
            sessionLock: sessionLock
            notificationServer: root.notificationServer

            onRequestUnlock: {
                console.log("[LockScreen] Received onRequestUnlock -> unlocking session lock immediately")
                CarbonCore.lockTransition.finishUnlock()
                unlockReleaseTimer.restart()
            }

            onRequestUnlockFinish: {
                console.log("[LockScreen] Received onRequestUnlockFinish -> dropping session lock for smooth desktop reveal")
                unlockReleaseTimer.restart()
            }

            Connections {
                target: root
                function onTestNotifRequested() { if (surf) surf.testNotif() }
                function onTestNotifCenterRequested() { if (surf) surf.testNotifCenter() }
                function onTestNotifClearRequested() { if (surf) surf.testNotifClear() }
            }
        }
    }



    // === modules/lock/LockSurface.qml ===
    /**
     * LockSurface:
     * Fullscreen WlSessionLockSurface that serves as the single stage for
     * both lock and unlock transitions (lock-first architecture).
     *
     * Implements:
     * 1. Sharp wallpaper + pre-blurred cached texture cross-fade with 1.0 -> 1.1 scale.
     * 2. Dim layer (rgba(6,8,12, 0.34)) underneath all UI and visualizer.
     * 3. Seamless desktop resting nucleus handoff:
     *    - 62px disc with HH:mm and shockwave ring at t=0
     *    - Shrinks to 0.677 into the Carbon logo nucleus position
     *    - Logo appears at 300ms and plays full vector intro
     *    - On unlock: logo exits, disc springs back 0.677 -> 1.0 at u=1300ms
     * 4. Password card opening pill (46px circle -> 312px) and check mark morph.
     * 5. Clock and media card staggered entrances and resting positions.
     * 6. Top-edge Cava visualizer maintained at z: 100 with real-time audio pipeline.
     */
    component LockSurface: WlSessionLockSurface {
        id: root

        signal requestUnlock()
        signal requestUnlockFinish()
        property var sessionLock: null
        property var notificationServer: null
        readonly property string home: Quickshell.env("HOME") || ""

        color: "transparent"

        readonly property string phase: CarbonCore.lockTransition.phase
        readonly property real t: CarbonCore.lockTransition.t
        readonly property real u: CarbonCore.lockTransition.u
        readonly property real centerX: root.width / 2
        readonly property real centerY: root.height / 2 - 20

        // Surface reveal progress: 1.0 during locking/locked; smoothly glides 1.0 -> 0.0 between u=1250ms and 1800ms to reveal underlying open apps
        readonly property real surfaceRevealProgress: {
            if (CarbonCore.lockTransition.reducedMotion) return ((root.phase === "unlocking" || root.phase === "post_unlock") ? 0.0 : 1.0)
            if (root.phase === "unlocking" || root.phase === "post_unlock") {
                if (root.u < 1250.0) return 1.0
                var p = Math.max(0.0, Math.min(1.0, (root.u - 1250.0) / 550.0))
                return Math.max(0.0, 1.0 - root.easeInOutCubic(p))
            }
            return 1.0
        }

        function easeInCubic(p) {
            var x = Math.max(0.0, Math.min(1.0, p))
            return x * x * x
        }

        function easeOutCubic(p) {
            var x = Math.max(0.0, Math.min(1.0, p))
            return 1.0 - Math.pow(1.0 - x, 3.0)
        }

        function easeInOutCubic(p) {
            var x = Math.max(0.0, Math.min(1.0, p))
            return x < 0.5 ? 4.0 * x * x * x : 1.0 - Math.pow(-2.0 * x + 2.0, 3.0) / 2.0
        }

        function easeOutBack(p) {
            var c1 = 1.70158
            var c3 = c1 + 1.0
            var x = Math.max(0.0, Math.min(1.0, p))
            return 1.0 + c3 * Math.pow(x - 1.0, 3.0) + c1 * Math.pow(x - 1.0, 2.0)
        }

        /* ── First-Frame Safety & Unlock Finalization ────────────────────────── */
        property bool firstFrameSeen: false
        property bool waitingUnlockFinalFrame: false

        FrameAnimation {
            id: surfaceFrameDriver
            running: true
            onTriggered: {
                if (!root.firstFrameSeen) {
                    root.firstFrameSeen = true
                    console.log("[LockSurface] First rendered frame detected -> starting lock transition")
                    CarbonCore.lockTransition.notifyLockSurfaceReady()
                }
                if (root.waitingUnlockFinalFrame) {
                    root.waitingUnlockFinalFrame = false
                    console.log("[LockSurface] Final unlock frame reached -> requesting session lock release")
                    root.requestUnlockFinish()
                }
            }
        }

        Connections {
            target: CarbonCore.lockTransition
            function onUnlockAnimationFinished() {
                root.waitingUnlockFinalFrame = true
            }
        }

        Component.onCompleted: {
            pwdCard.revealed = false
            pwdCard.forceActiveFocus()
        }

        function startUnlock() {
            CarbonCore.lockTransition.startUnlock()
        }

        function testNotif() {
            notifOverlay.showToast("Test Notification", "Lock Screen Preview", "Notifications pop smoothly above the music overlay.")
        }

        function testNotifCenter() {
            notifOverlay.toggleCenter()
        }

        function testNotifClear() {
            notifOverlay.clearAll()
        }

        // Capture clicks anywhere on the lock screen to restore password card focus
        MouseArea {
            anchors.fill: parent
            onClicked: {
                pwdCard.forceActiveFocus()
            }
        }

        /* ── 1. Wallpaper Background (Sharp base + Pre-Blurred Cached Cross-Fade) ── */
        // Scale: 1.0 -> 1.1 over 1400ms at lock; 1.1 -> 1.0 over 1100ms at u=760ms
        readonly property real wpScaleProgress: Math.max(0.0, Math.min(1.0, root.t / 1400.0))
        readonly property real wpScaleUnlockProgress: Math.max(0.0, Math.min(1.0, (root.u - 760.0) / 1100.0))
        readonly property real wallpaperScale: {
            if (CarbonCore.lockTransition.reducedMotion) return 1.0
            if (root.phase === "locking") {
                return 1.0 + 0.10 * root.easeOutCubic(root.wpScaleProgress)
            }
            if (root.phase === "unlocking" || root.phase === "post_unlock") {
                if (root.u < 760.0) return 1.10
                return 1.10 - 0.10 * root.easeOutCubic(root.wpScaleUnlockProgress)
            }
            if (root.phase === "locked") return 1.10
            return 1.0
        }

        // Blur & darken cross-fade: 0 -> 1 over 800ms at lock; 1 -> 0 over 1100ms at u=760ms
        readonly property real blurFadeLockProgress: Math.max(0.0, Math.min(1.0, root.t / 800.0))
        readonly property real blurFadeUnlockProgress: Math.max(0.0, Math.min(1.0, (root.u - 760.0) / 1100.0))
        readonly property real blurLayerOpacity: {
            if (CarbonCore.lockTransition.reducedMotion) return (root.phase === "locked" ? 1.0 : 0.0)
            if (root.phase === "locking") return root.easeOutCubic(root.blurFadeLockProgress)
            if (root.phase === "unlocking" || root.phase === "post_unlock") {
                if (root.u < 760.0) return 1.0
                return Math.max(0.0, 1.0 - root.easeOutCubic(root.blurFadeUnlockProgress))
            }
            if (root.phase === "locked") return 1.0
            return 0.0
        }

        // Base background layer; fades out on unlock to smoothly reveal open desktop windows
        Rectangle {
            id: surfaceBaseBg
            anchors.fill: parent
            color: "#050508"
            z: -1
            opacity: root.surfaceRevealProgress
        }

        Item {
            id: wallpaperLayer
            anchors.fill: parent
            scale: root.wallpaperScale
            transformOrigin: Item.Center
            z: 0
            opacity: root.surfaceRevealProgress

            Image {
                id: bgSharp
                anchors.fill: parent
                source: "file://" + root.home + "/.cache/carbon/wallpaper_scaled.jpg"
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: true
            }

            Image {
                id: bgBlurred
                anchors.fill: parent
                source: "file://" + root.home + "/.cache/carbon/wallpaper_blurred.jpg"
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: true
                opacity: root.blurLayerOpacity
            }
        }

        // Dim layer (rgba(6,8,12, .34)) fades in over 1200ms; fades out over 1100ms at u=760ms
        Rectangle {
            id: dimLayer
            anchors.fill: parent
            color: "#06080c"
            z: 1
            opacity: {
                var baseDim = 0.0
                if (CarbonCore.lockTransition.reducedMotion) baseDim = (root.phase === "locked" ? 0.34 : 0.0)
                else if (root.phase === "locking") {
                    var p = Math.max(0.0, Math.min(1.0, root.t / 700.0))
                    baseDim = 0.34 * root.easeOutCubic(p)
                } else if (root.phase === "unlocking" || root.phase === "post_unlock") {
                    if (root.u < 760.0) baseDim = 0.34
                    else {
                        var up = Math.max(0.0, Math.min(1.0, (root.u - 760.0) / 1100.0))
                        baseDim = Math.max(0.0, 0.34 * (1.0 - root.easeOutCubic(up)))
                    }
                } else if (root.phase === "locked") baseDim = 0.34
                return baseDim * root.surfaceRevealProgress
            }
        }

        /* ── 2. Center Assembly: Desktop Nucleus Handoff & Carbon Logo ──────── */
        // Desktop resting nucleus: 62px circle with time text, shrinks to 0.677 onto logo center
        Item {
            id: desktopRestingNucleus
            x: root.centerX - 31
            y: root.centerY - 31
            width: 62
            height: 62
            z: 2
            visible: opacity > 0.001

            scale: {
                if (CarbonCore.lockTransition.reducedMotion) return (root.phase === "locked" ? 0.0 : 1.0)
                if (root.phase === "locking") {
                    var p = Math.max(0.0, Math.min(1.0, root.t / 320.0))
                    return 1.0 - (1.0 - 0.677) * root.easeInOutCubic(p)
                }
                if (root.phase === "unlocking" || root.phase === "post_unlock") return 0.677
                if (root.phase === "locked") return 0.0
                return 1.0
            }

            opacity: {
                if (CarbonCore.lockTransition.reducedMotion) return 0.0
                if (root.phase === "locking") {
                    if (root.t < 120.0) return 1.0
                    return Math.max(0.0, 1.0 - (root.t - 120.0) / 200.0)
                }
                if (root.phase === "unlocking" || root.phase === "post_unlock" || root.phase === "locked") return 0.0
                if (root.phase === "idle") return 1.0
                return 0.0
            }

            // Outer glow disc (r=44, diam 88, 8% opacity)
            Rectangle {
                anchors.centerIn: parent
                width: 88; height: 88; radius: 44
                color: Qt.rgba(1, 1, 1, 0.08)
                antialiasing: true
                smooth: true
            }

            // Mid glow disc (r=37, diam 74, 20% opacity)
            Rectangle {
                anchors.centerIn: parent
                width: 74; height: 74; radius: 37
                color: Qt.rgba(1, 1, 1, 0.20)
                antialiasing: true
                smooth: true
            }

            // Core white disc 62px
            Rectangle {
                anchors.fill: parent
                radius: 31
                color: "#FFFFFF"
                antialiasing: true
                smooth: true

                Text {
                    id: nucTimeText
                    anchors.centerIn: parent
                    text: Qt.formatTime(new Date(), "hh:mm")
                    font.family: "Google Sans Flex"
                    font.pixelSize: 15
                    font.weight: Font.ExtraBold
                    color: "#0c0f12"
                    opacity: {
                        if (root.phase === "locking") return Math.max(0.0, 1.0 - root.t / 160.0)
                        if (root.phase === "unlocking" || root.phase === "post_unlock" || root.phase === "locked") return 0.0
                        if (root.phase === "idle") return 1.0
                        return 0.0
                    }
                }
            }
        }

        Timer {
            interval: 1000
            running: true
            repeat: true
            onTriggered: {
                if (desktopRestingNucleus.visible) {
                    nucTimeText.text = Qt.formatTime(new Date(), "hh:mm")
                }
            }
        }

        // Shockwave Ring: 62px expanding to 9x (558px), opacity 0.65 to 0 over 750ms
        Rectangle {
            id: nucShockwave
            x: root.centerX - 31
            y: root.centerY - 31
            width: 62
            height: 62
            radius: 31
            z: 2
            color: "transparent"
            border.color: Qt.rgba(1, 1, 1, 0.70)
            border.width: 1.5
            antialiasing: true
            smooth: true

            readonly property real shockP: Math.max(0.0, Math.min(1.0, root.t / 750.0))
            readonly property real shockEased: root.easeOutCubic(shockP)

            scale: 1.0 + 8.0 * shockEased
            opacity: {
                if (CarbonCore.lockTransition.reducedMotion) return 0.0
                if (root.phase === "locking") return Math.max(0.0, 0.65 * (1.0 - shockEased))
                return 0.0
            }
            visible: opacity > 0.005
        }

        // Animated Carbon Logo Mark (replaces UnifiedCarbonAtom)
        CarbonLogoMark {
            id: logoMark
            x: root.centerX - width / 2
            y: root.centerY - height / 2
            width: 200
            height: 200
            z: 2

            opacity: {
                if (CarbonCore.lockTransition.reducedMotion) return (root.phase === "locked" ? 1.0 : 0.0)
                if (root.phase === "locking") {
                    if (root.t < 180.0) return 0.0
                    return 1.0
                }
                if (root.phase === "unlocking" || root.phase === "post_unlock") {
                    if (root.u < 900.0) return 1.0
                    return Math.max(0.0, 1.0 - (root.u - 900.0) / 320.0)
                }
                if (root.phase === "locked") return 1.0
                return 0.0
            }
            visible: opacity > 0.001
        }

        // Password Card (Horizontal center at root.centerX, resting top lowered to root.centerY + 126 to prevent overlap with logo mark)
        PasswordCard {
            id: pwdCard
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.centerY + 126
            z: 2
            logoComponent: logoMark
            revealed: false
            onUnlocked: root.startUnlock()
        }

        /* ── 3. Bottom Widgets (Pixel-identical resting positions) ───────────── */
        // Bottom-Right Clock
        LockClock {
            id: lockClock
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 40
            anchors.bottomMargin: 36
            stageDriven: true
            z: 2
        }

        // Bottom-Left Media Card
        LockMediaOverlay {
            id: mediaOverlay
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: 36
            anchors.bottomMargin: 36
            stageDriven: true
            z: 2
        }

        // Notifications Overlay (Anchored above media card)
        LockNotificationOverlay {
            id: notifOverlay
            notificationServer: root.notificationServer
            anchors.left: parent.left
            anchors.leftMargin: 36
            anchors.bottomMargin: 14
            anchors.bottom: mediaOverlay.top
            z: 3
            opacity: (root.phase === "unlocking" || root.phase === "post_unlock") ? Math.max(0.0, 1.0 - (root.u - 520.0) / 250.0) : 1.0
        }

        /* ── 4. Top Cava Visualizer (Top z-order 100, active real-time pipeline) ─ */
        LockCavaVisualizer {
            id: topVisualizer
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 70
            z: 100
        }
    }
    // === modules/lock/LockClock.qml ===
    /**
     * LockClock:
     * Sleek, animated clock with day and date displayed in the bottom-right corner of the lock screen.
     * Matches the styling of the former desktop clock:
     *   - Bold high-contrast time readout
     *   - Day of the week in cursive "Caveat" font
     *   - Clean date string with a sleek vertical divider
     *   - Soft drop shadow for legibility over blurred backgrounds
     *   - Smooth fluid sliding and fading entrance animation
     */
    component LockClock: Item {
        id: root

        implicitWidth: clockCol.implicitWidth + 8
        implicitHeight: clockCol.implicitHeight + 8

        property string timeStr: Qt.formatTime(new Date(), "hh:mm")
        property string dayStr: Qt.formatDate(new Date(), "dddd")
        property string dateStr: Qt.formatDate(new Date(), "d MMMM")
        readonly property var splashes: [
            "Woo, animations!",
            "It's like Hypr, but better.",
            "Release 1.0 when?",
            "It's not awesome, it's Hyprland!",
            "\"I commit too often, people can't catch up lmao\" - Vaxry",
            "This text is random.",
            "\"There are reasons to not use rust.\" - Boga",
            "Read the wiki.",
            "\"Hello everyone this is YOUR daily dose of ‘read the wiki’\" - Vaxry",
            "h",
            "\"‘why no work’, bro I haven't hacked your pc to get live feeds yet\" - Vaxry",
            "Compile, wait for 20 minutes, notice a new commit, compile again.",
            "To rice, or not to rice, that is the question.",
            "Now available on Fedora!",
            "\"Hyprland is so good it starts with a capital letter\" - Hazel",
            "\"please make this message a splash\" - eriedaberrie",
            "\"the only wayland compositor powered by fried chicken\" - raf",
            "\"This will never get into Hyprland\" - Flafy",
            "\"Hyprland only gives you up on -git\" - fazzi",
            "Segmentation fault (core dumped)",
            "\"disabling hyprland logo is a war crime\" - Vaxry",
            "some basic startup code",
            "\"I think I am addicted to hyprland\" - mathisbuilder",
            "Thanks Brodie!",
            "Thanks fufexan!",
            "Thanks raf!",
            "You can't use --splash to change this message :)",
            "Hyprland will overtake Gnome in popularity by [insert year]",
            "Designed in California - Assembled in China",
            "\"something <time here> and still no new splash\" - snowman",
            "My name is Land. Hypr Land. One red bull, shaken not stirred.",
            "\"Glory To The Emperor\" - raf",
            "Help I forgot to install kitty",
            "Go to settings to activate Hyprland",
            "Why is there code??? Make a damn .exe file and give it to me.",
            "Hyprland: sleek, fluid, and unstoppable"
        ]

        property string splashStr: root.splashes[Math.floor(Math.random() * root.splashes.length)]

        function pickRandomSplash() {
            var next = root.splashes[Math.floor(Math.random() * root.splashes.length)]
            if (next === root.splashStr && root.splashes.length > 1) {
                next = root.splashes[(root.splashes.indexOf(next) + 1) % root.splashes.length]
            }
            root.splashStr = next
        }

        function refresh() {
            var d = new Date()
            root.timeStr = Qt.formatTime(d, "hh:mm")
            root.dayStr = Qt.formatDate(d, "dddd")
            root.dateStr = Qt.formatDate(d, "d MMMM")
        }

        Timer {
            interval: 1000
            running: true
            repeat: true
            triggeredOnStart: true
            onTriggered: root.refresh()
        }

        // Refresh the splash quote every 45 seconds or on every entrance
        Timer {
            interval: 45000
            running: true
            repeat: true
            onTriggered: root.pickRandomSplash()
        }

        /* ── Read Lock Screen Configuration ───────────────────────────────────── */
        readonly property string configPath: (Quickshell.env("HOME") || "") + "/.config/hypr/carbon-lockscreen.json"
        property bool enabledSetting: true

        FileView {
            id: cfgFile
            path: root.configPath
            onFileChanged: root.reloadConfig()
            onLoaded: root.reloadConfig()
        }

        function reloadConfig() {
            try {
                const txt = cfgFile.text().trim()
                if (txt.length > 0) {
                    const parsed = JSON.parse(txt)
                    if (parsed.clock !== undefined) {
                        root.enabledSetting = parsed.clock
                    }
                }
            } catch (e) {}
        }

        Component.onCompleted: root.reloadConfig()

        function easeOutCubic(p) {
            var x = Math.max(0.0, Math.min(1.0, p))
            return 1.0 - Math.pow(1.0 - x, 3.0)
        }

        /* ── Smooth Animated Visibility & Entrance ───────────────────────────── */
        property bool stageDriven: false
        property bool entered: stageDriven

        readonly property real exitOpacity: {
            if (CarbonCore.lockTransition.phase === "unlocking") {
                if (CarbonCore.lockTransition.u < 520.0) return 1.0
                return Math.max(0.0, 1.0 - (CarbonCore.lockTransition.u - 520.0) / 450.0)
            }
            if (CarbonCore.lockTransition.phase === "post_unlock") return 0.0
            return 1.0
        }

        visible: opacity > 0.01
        opacity: ((entered && enabledSetting) ? 1.0 : 0.0) * root.exitOpacity
        transform: Translate {
            id: transOffset
            y: root.stageDriven ? 0 : (root.entered ? 0 : 36)
            x: root.stageDriven ? 0 : (root.entered ? 0 : 16)

            Behavior on y {
                enabled: !root.stageDriven
                NumberAnimation {
                    duration: 650
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on x {
                enabled: !root.stageDriven
                NumberAnimation {
                    duration: 650
                    easing.type: Easing.OutCubic
                }
            }
        }

        Behavior on opacity {
            enabled: !root.stageDriven
            NumberAnimation {
                duration: 520
                easing.type: Easing.OutQuad
            }
        }

        Timer {
            id: introDelay
            interval: 180
            running: !root.stageDriven
            onTriggered: {
                root.pickRandomSplash()
                root.entered = true
            }
        }

        /* ── Drop Shadow Component ───────────────────────────────────────────── */
        Component {
            id: shadowFx
            MultiEffect {
                shadowEnabled: true
                shadowColor: "#000000"
                shadowOpacity: 0.55
                shadowBlur: 0.65
            }
        }

        /* ── Clock Display ──────────────────────────────────────────────────── */
        Column {
            id: clockCol
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 2

            // Time Readout with staggered digit roll-in (1000ms, 900ms duration, 70ms stagger)
            Row {
                id: timeRow
                anchors.right: parent.right
                spacing: 0

                Repeater {
                    model: root.timeStr.length

                    Item {
                        id: charWrapper
                        required property int index
                        readonly property string charText: root.timeStr.charAt(index)

                        width: charTextLabel.implicitWidth
                        height: charTextLabel.implicitHeight

                        readonly property real charStartTime: 580.0 + index * 40.0
                        readonly property real charProgress: {
                            if (CarbonCore.lockTransition.reducedMotion) return 1.0
                            if (CarbonCore.lockTransition.phase === "locked") return 1.0
                            if (CarbonCore.lockTransition.phase === "locking") {
                                if (CarbonCore.lockTransition.t < charStartTime) return 0.0
                                return Math.min(1.0, (CarbonCore.lockTransition.t - charStartTime) / 450.0)
                            }
                            if (CarbonCore.lockTransition.phase === "unlocking") return 1.0
                            return 0.0
                        }

                        readonly property real charEased: root.easeOutCubic(charProgress)

                        Text {
                            id: charTextLabel
                            text: charWrapper.charText
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(68)
                            font.weight: Font.Bold
                            color: "#FFFFFF"
                            opacity: charWrapper.charEased
                            transform: Translate {
                                y: (1.0 - charWrapper.charEased) * (charTextLabel.font.pixelSize * 0.45)
                            }

                            layer.enabled: true
                            layer.effect: shadowFx
                        }
                    }
                }
            }

            // Ambient Hyprland Splash Quote (enters at 750ms, 400ms duration, 14px rise)
            readonly property real greetProgress: {
                if (CarbonCore.lockTransition.reducedMotion) return 1.0
                if (CarbonCore.lockTransition.phase === "locked") return 1.0
                if (CarbonCore.lockTransition.phase === "locking") {
                    if (CarbonCore.lockTransition.t < 750.0) return 0.0
                    return Math.min(1.0, (CarbonCore.lockTransition.t - 750.0) / 400.0)
                }
                if (CarbonCore.lockTransition.phase === "unlocking") return 1.0
                return 0.0
            }
            readonly property real greetEased: root.easeOutCubic(clockCol.greetProgress)

            Text {
                id: greetingText
                anchors.right: parent.right
                text: CarbonCore.greetingEngine.currentLine
                font.family: "Caveat"
                font.pixelSize: CarbonCore.theme.fontPx(22)
                font.weight: Font.Bold
                color: CarbonCore.theme.accentLit ? CarbonCore.theme.accentLit : (CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF")
                horizontalAlignment: Text.AlignRight
                wrapMode: Text.WordWrap
                width: Math.min(460, root.parent ? root.parent.width * 0.45 : 460)
                opacity: clockCol.greetEased
                transform: Translate {
                    y: 14.0 * (1.0 - clockCol.greetEased)
                }

                layer.enabled: true
                layer.effect: shadowFx

                Behavior on opacity {
                    NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
                }
            }

            // Day and Date Row (enters at 820ms, 400ms duration, 14px rise)
            readonly property real dateProgress: {
                if (CarbonCore.lockTransition.reducedMotion) return 1.0
                if (CarbonCore.lockTransition.phase === "locked") return 1.0
                if (CarbonCore.lockTransition.phase === "locking") {
                    if (CarbonCore.lockTransition.t < 820.0) return 0.0
                    return Math.min(1.0, (CarbonCore.lockTransition.t - 820.0) / 400.0)
                }
                if (CarbonCore.lockTransition.phase === "unlocking") return 1.0
                return 0.0
            }
            readonly property real dateEased: root.easeOutCubic(clockCol.dateProgress)

            Row {
                anchors.right: parent.right
                spacing: 12
                opacity: clockCol.dateEased
                transform: Translate {
                    y: 14.0 * (1.0 - clockCol.dateEased)
                }

                // Day of the week in cursive Caveat
                Text {
                    id: dayText
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.dayStr
                    font.family: "Caveat"
                    font.pixelSize: CarbonCore.theme.fontPx(34)
                    font.weight: Font.Bold
                    color: CarbonCore.theme.accentLit

                    layer.enabled: true
                    layer.effect: shadowFx
                }

                // Sleek Divider
                Rectangle {
                    width: 1.5
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter
                    color: Qt.rgba(1, 1, 1, 0.25)
                }

                // Date string
                Text {
                    id: dateText
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.dateStr
                    font.family: CarbonCore.theme.font
                    font.pixelSize: CarbonCore.theme.fontPx(16)
                    font.weight: Font.Medium
                    color: "#CBD5E1"

                    layer.enabled: true
                    layer.effect: shadowFx
                }
            }
        }
    }
    // === modules/lock/LockMediaOverlay.qml ===
    /**
     * LockMediaOverlay:
     * Minimalist, animated media card displayed in the bottom-left corner of the lock screen.
     * Displays only:
     *   - Album / cover art
     *   - Track name
     *   - Artist name
     *   - Sleek progress bar with elapsed & total time
     * Strictly NO pause, play, or skip buttons.
     */
    component LockMediaOverlay: Item {
        id: root

        implicitWidth: 350
        implicitHeight: 86

        /* ── MPRIS Player Resolution ─────────────────────────────────────────── */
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
                    && (root.players[i].trackTitle || "") !== "")
                    return root.players[i]
            }
            return root.players[0] || null
        }

        function syncPlayer() {
            root.activePlayer = root.resolveActivePlayer()
        }

        onPlayersChanged: root.syncPlayer()

        Timer {
            interval: 1000
            repeat: true
            running: true
            triggeredOnStart: true
            onTriggered: root.syncPlayer()
        }

        /* ── Metadata & Track Properties ─────────────────────────────────────── */
        readonly property string trackTitle: activePlayer ? (activePlayer.trackTitle || "") : ""
        readonly property string trackArtist: activePlayer ? (activePlayer.trackArtist || "") : ""
        readonly property string artUrl: activePlayer ? (activePlayer.trackArtUrl || "") : ""
        readonly property bool isPlaying: activePlayer && activePlayer.playbackState === MprisPlaybackState.Playing
        readonly property bool hasTrack: root.trackTitle.trim().length > 0

        /* Track Duration & Position */
        readonly property real totalLength: {
            if (!activePlayer) return 0
            if (activePlayer.metadata && activePlayer.metadata["mpris:length"]) {
                const raw = Number(activePlayer.metadata["mpris:length"])
                if (isFinite(raw) && raw > 0) return raw / 1000000
            }
            return 0
        }

        readonly property real currentPosition: {
            if (!activePlayer) return 0
            return activePlayer.position || 0
        }

        readonly property real progress: totalLength > 0
            ? Math.max(0, Math.min(1, currentPosition / totalLength)) : 0

        /* Position poller to keep progress bar updating smoothly while playing */
        Timer {
            id: posPoller
            interval: 300
            running: root.isPlaying && root.hasTrack
            repeat: true
            triggeredOnStart: true
            onTriggered: {
                if (root.activePlayer && root.activePlayer.positionSupported) {
                    root.activePlayer.positionChanged()
                }
            }
        }

        function formatTime(sec) {
            if (!sec || isNaN(sec) || sec <= 0) return "0:00"
            const m = Math.floor(sec / 60)
            const s = Math.floor(sec % 60)
            return m + ":" + (s < 10 ? "0" : "") + s
        }

        /* ── Read Lock Screen Configuration ───────────────────────────────────── */
        readonly property string configPath: (Quickshell.env("HOME") || "") + "/.config/hypr/carbon-lockscreen.json"
        property bool enabledSetting: true

        FileView {
            id: cfgFile
            path: root.configPath
            onFileChanged: root.reloadConfig()
            onLoaded: root.reloadConfig()
        }

        function reloadConfig() {
            try {
                const txt = cfgFile.text().trim()
                if (txt.length > 0) {
                    const parsed = JSON.parse(txt)
                    if (parsed.mediaOverlay !== undefined) {
                        root.enabledSetting = Boolean(parsed.mediaOverlay)
                    } else if (parsed.showMedia !== undefined) {
                        root.enabledSetting = Boolean(parsed.showMedia)
                    }
                }
            } catch (e) {}
        }

        Component.onCompleted: root.reloadConfig()

        function easeOutCubic(p) {
            var x = Math.max(0.0, Math.min(1.0, p))
            return 1.0 - Math.pow(1.0 - x, 3.0)
        }

        // Enter motion: at t = 680ms, slides up 26px and fades in over 480ms
        readonly property real mediaEnterProgress: {
            if (CarbonCore.lockTransition.reducedMotion) return 1.0
            if (CarbonCore.lockTransition.phase === "locked") return 1.0
            if (CarbonCore.lockTransition.phase === "locking") {
                if (CarbonCore.lockTransition.t < 680.0) return 0.0
                return Math.min(1.0, (CarbonCore.lockTransition.t - 680.0) / 480.0)
            }
            if (CarbonCore.lockTransition.phase === "unlocking") return 1.0
            return 0.0
        }
        readonly property real mediaEnterEased: root.easeOutCubic(mediaEnterProgress)

        // Exit motion: at u >= 520ms, fades out over 450ms
        readonly property real mediaExitProgress: {
            if (CarbonCore.lockTransition.phase === "unlocking") {
                if (CarbonCore.lockTransition.u < 520.0) return 1.0
                return Math.max(0.0, 1.0 - (CarbonCore.lockTransition.u - 520.0) / 450.0)
            }
            if (CarbonCore.lockTransition.phase === "post_unlock") return 0.0
            return 1.0
        }

        // Progress bar fills in over 550ms starting at t = 720ms
        readonly property real progressBarFillFactor: {
            if (CarbonCore.lockTransition.reducedMotion) return 1.0
            if (CarbonCore.lockTransition.phase === "locked") return 1.0
            if (CarbonCore.lockTransition.phase === "locking") {
                if (CarbonCore.lockTransition.t < 720.0) return 0.0
                return Math.min(1.0, (CarbonCore.lockTransition.t - 720.0) / 550.0)
            }
            if (CarbonCore.lockTransition.phase === "unlocking") return 1.0
            return 0.0
        }
        readonly property real progressBarFillEased: root.easeOutCubic(progressBarFillFactor)

        /* ── Smooth Animated Visibility ──────────────────────────────────────── */
        property bool stageDriven: false
        property bool entered: stageDriven
        property bool showing: entered && enabledSetting

        visible: opacity > 0.01
        opacity: (root.showing ? 1.0 : 0.0) * root.mediaEnterEased * root.mediaExitProgress
        transform: Translate {
            id: transOffset
            y: root.stageDriven ? (26.0 * (1.0 - root.mediaEnterEased)) : (root.showing ? 0 : 36)
            x: root.stageDriven ? 0 : (root.showing ? 0 : -16)

            Behavior on y {
                enabled: !root.stageDriven
                NumberAnimation {
                    duration: 650
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on x {
                enabled: !root.stageDriven
                NumberAnimation {
                    duration: 650
                    easing.type: Easing.OutCubic
                }
            }
        }

        Behavior on opacity {
            enabled: !root.stageDriven
            NumberAnimation {
                duration: 520
                easing.type: Easing.OutQuad
            }
        }

        Timer {
            id: introDelay
            interval: 180
            running: !root.stageDriven
            onTriggered: root.entered = true
        }

        /* ── Frosted Glass Background Card (Anchored at bottom, height 86) ──── */
        Rectangle {
            id: cardBg
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 86
            radius: 20
            color: "#24111319"
            border.color: "#28FFFFFF"
            border.width: 1

            // Inner glowing ambient accent tint
            Rectangle {
                anchors.fill: parent
                radius: 20
                color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.04)
            }
        }

        /* ── Moon Doodle (top-right inside card) ─────────────────────────────── */
        Image {
            id: moonDoodle
            anchors.top: cardBg.top
            anchors.right: cardBg.right
            anchors.topMargin: 7
            anchors.rightMargin: 10
            width: 38
            height: 38
            source: CarbonCore.theme.isDark
                ? Qt.resolvedUrl("modules/lock/doodles/doodle_moon_white.png")
                : Qt.resolvedUrl("modules/lock/doodles/doodle_moon_black.png")
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
            opacity: root.showing ? 0.72 : 0.0
            visible: root.showing
            Behavior on opacity { NumberAnimation { duration: 350 } }

            // Gentle slow float
            SequentialAnimation on y {
                running: root.showing
                loops: Animation.Infinite
                NumberAnimation { to: -3; duration: 2200; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0;  duration: 2200; easing.type: Easing.InOutSine }
            }
        }



        /* ── Content Layout ─────────────────────────────────────────────────── */
        RowLayout {
            anchors.left: cardBg.left
            anchors.right: cardBg.right
            anchors.top: cardBg.top
            anchors.bottom: cardBg.bottom
            anchors.margins: 11
            spacing: 13

            /* Album Artwork with Masked Rounded Corners */
            Item {
                Layout.preferredWidth: 64
                Layout.preferredHeight: 64
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    id: artBg
                    anchors.fill: parent
                    radius: 14
                    color: "#181B22"
                    border.color: "#25FFFFFF"
                    border.width: 1

                    // Fallback Music Glyph if no cover or idle
                    Text {
                        anchors.centerIn: parent
                        text: "music_note"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 24
                        color: root.hasTrack ? "#66FFFFFF" : "#44FFFFFF"
                        visible: !root.hasTrack || artImg.status !== Image.Ready
                    }
                }

                Item {
                    id: artMask
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    Rectangle {
                        anchors.fill: parent
                        radius: 14
                        color: "#FFFFFFFF"
                    }
                }

                Item {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: artMask
                    }

                    Image {
                        id: artImg
                        anchors.fill: parent
                        source: root.artUrl
                        sourceSize: Qt.size(128, 128)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        visible: root.hasTrack && root.artUrl !== "" && status === Image.Ready

                        Behavior on opacity {
                            NumberAnimation { duration: 300 }
                        }
                    }
                }

                // Subtle outer border ring
                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: "transparent"
                    border.color: "#33FFFFFF"
                    border.width: 1
                }
            }

            /* Track Info & Sleek Progress Bar (No Skip / Pause) */
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                // Track Title
                Text {
                    Layout.fillWidth: true
                    text: root.hasTrack ? root.trackTitle : "Nothing Playing"
                    font.family: CarbonCore.theme.font
                    font.pixelSize: CarbonCore.theme.fontPx(14)
                    font.weight: Font.DemiBold
                    color: root.hasTrack ? "#F4F6FB" : "#94A3B8"
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                // Artist Name
                Text {
                    Layout.fillWidth: true
                    text: root.hasTrack ? root.trackArtist : "No media active"
                    font.family: CarbonCore.theme.font
                    font.pixelSize: CarbonCore.theme.fontPx(11)
                    font.weight: Font.Normal
                    color: root.hasTrack ? "#9CA3AF" : "#5A6578"
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Item { Layout.preferredHeight: 2 }

                // Sleek Progress Bar
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 5

                    // Background Track
                    Rectangle {
                        anchors.fill: parent
                        radius: 2.5
                        color: "#28FFFFFF"
                    }

                    // Progress Fill with Smooth Glide
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        radius: 2.5
                        width: root.hasTrack ? Math.max(0, Math.min(parent.width, parent.width * root.progress * root.progressBarFillEased)) : 0
                        color: CarbonCore.theme.accent

                        Behavior on width {
                            NumberAnimation {
                                duration: 280
                                easing.type: Easing.Linear
                            }
                        }

                        // Round Doodle Thumb Knob (matching reference)
                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.rightMargin: -4
                            width: 10
                            height: 10
                            radius: 5
                            color: "#FFFFFF"
                            border.width: 1.8
                            border.color: CarbonCore.theme.accent
                            visible: root.hasTrack && root.progress > 0.01 && root.progress < 0.99
                        }
                    }
                }

                // Time Labels (Elapsed & Total Duration)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        text: root.hasTrack ? root.formatTime(root.currentPosition) : "0:00"
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(9)
                        color: "#8E9AA8"
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: (root.hasTrack && root.totalLength > 0) ? root.formatTime(root.totalLength) : "--:--"
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(9)
                        color: "#8E9AA8"
                    }
                }
            }
        }
    }
    // === modules/lock/LockNotificationOverlay.qml ===
    /**
     * LockNotificationOverlay:
     * Positioned directly above the LockMediaOverlay in the bottom-left corner.
     * Features:
     *   1. Toast Mode: Incoming notifications pop up directly above the music overlay
     *      and auto-dismiss after 5.5s (with a close button).
     *   2. Notification Center Mode: Hovering near the bottom-left area above the music overlay
     *      smoothly expands a full notification hub with a scrollable list, clear button,
     *      and clean empty state.
     */
    component LockNotificationOverlay: Item {
        id: root

        property var notificationServer: null
        property bool enabledSetting: true

        width: 350
        height: 234

        /* ── Read Lock Screen Configuration ───────────────────────────────────── */
        readonly property string configPath: (Quickshell.env("HOME") || "") + "/.config/hypr/carbon-lockscreen.json"

        FileView {
            id: cfgFile
            path: root.configPath
            onFileChanged: root.reloadConfig()
            onLoaded: root.reloadConfig()
        }

        function reloadConfig() {
            try {
                const txt = cfgFile.text().trim()
                if (txt.length > 0) {
                    const parsed = JSON.parse(txt)
                    if (parsed.notificationPopup !== undefined) {
                        root.enabledSetting = parsed.notificationPopup
                    }
                }
            } catch (e) {
                console.log("Failed to parse lockscreen config in LockNotificationOverlay:", e)
            }
        }

        Component.onCompleted: root.reloadConfig()

        /* ── Notifications Model & Count ──────────────────────────────────────── */
        readonly property var notifModel: (notificationServer && notificationServer.trackedNotifications)
            ? notificationServer.trackedNotifications : null
        readonly property int notifCount: notifList ? notifList.count : 0

        /* ── Toast Notification State ─────────────────────────────────────────── */
        property string toastApp: ""
        property string toastSummary: ""
        property string toastBody: ""
        property bool toastShowing: false

        function showToast(app, summary, body) {
            if (!root.enabledSetting) return
            root.toastApp = app || "System"
            root.toastSummary = summary || (app || "Notification")
            root.toastBody = body || ""
            root.toastShowing = true
            toastTimer.restart()
        }

        function dismissToast() {
            toastTimer.stop()
            root.toastShowing = false
        }

        Timer {
            id: toastTimer
            interval: 5500
            onTriggered: {
                if (!sensorHover.hovered && !cardHover.hovered) {
                    root.dismissToast()
                }
            }
        }

        // External listener for incoming system notifications
        Connections {
            target: root.notificationServer
            ignoreUnknownSignals: true

            function onNotification(n) {
                if (!n || !root.enabledSetting) return
                n.tracked = true
                root.showToast(n.appName || "Notification", n.summary || "", n.body || "")
            }
        }

        /* ── Notification Center (Hover Mode) State ───────────────────────────── */
        property bool centerOpen: false

        function toggleCenter() {
            root.centerOpen = !root.centerOpen
        }

        function clearAll() {
            if (root.notifModel && root.notifModel.values) {
                const list = [...root.notifModel.values]
                for (let i = 0; i < list.length; i++) {
                    if (list[i] && typeof list[i].dismiss === "function") {
                        list[i].dismiss()
                    }
                }
            }
            root.dismissToast()
        }

        readonly property bool isAnyHovered: sensorHover.hovered || (root.centerOpen && cardHover.hovered)

        Timer {
            id: enterTimer
            interval: 100
            onTriggered: {
                if (sensorHover.hovered && root.enabledSetting) {
                    leaveTimer.stop()
                    root.centerOpen = true
                }
            }
        }

        Timer {
            id: leaveTimer
            interval: 350
            onTriggered: {
                if (!sensorHover.hovered && !cardHover.hovered) {
                    root.centerOpen = false
                }
            }
        }

        function checkHoverState() {
            if (sensorHover.hovered || (root.centerOpen && cardHover.hovered)) {
                leaveTimer.stop()
                if (!root.centerOpen && !enterTimer.running && root.enabledSetting) {
                    enterTimer.start()
                }
            } else {
                enterTimer.stop()
                if (root.centerOpen && !leaveTimer.running) {
                    leaveTimer.start()
                }
            }
        }

        /* ── Bottom-Left Hover Hitbox ─────────────────────────────────────────── */
        Item {
            id: hoverHitbox
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 64

            HoverHandler {
                id: sensorHover
                onHoveredChanged: root.checkHoverState()
            }
        }

        /* ── 1. Toast Notification Card (Visible when toast active & center closed) */
        Rectangle {
            id: toastCard
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            width: parent.width
            height: 68
            radius: 18
            color: "#F0101319"
            border.color: "#30FFFFFF"
            border.width: 1

            visible: opacity > 0.001
            opacity: (root.toastShowing && !root.centerOpen) ? 1.0 : 0.0
            scale: (root.toastShowing && !root.centerOpen) ? 1.0 : 0.92
            transform: Translate {
                y: (root.toastShowing && !root.centerOpen) ? 0 : 16
                Behavior on y {
                    enabled: CarbonCore.lockTransition.phase === "locked"
                    NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                }
            }

            Behavior on opacity {
                enabled: CarbonCore.lockTransition.phase === "locked"
                NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
            }
            Behavior on scale {
                enabled: CarbonCore.lockTransition.phase === "locked"
                NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
            }

            // Left accent bar
            Rectangle {
                anchors.left: parent.left
                anchors.leftMargin: 3
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.topMargin: 12
                anchors.bottomMargin: 12
                width: 3.5
                radius: 2
                color: CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 12
                anchors.topMargin: 8
                anchors.bottomMargin: 8
                spacing: 10

                // Icon glyph
                Rectangle {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    radius: 10
                    color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.18)
                    border.color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.35)
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "notifications"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 18
                        color: CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
                    }
                }

                // Summary and Body
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: root.toastApp
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(10)
                            font.weight: Font.Medium
                            color: CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
                            elide: Text.ElideRight
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: "Just now"
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(9)
                            color: "#66FFFFFF"
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.toastSummary
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(12)
                        font.weight: Font.DemiBold
                        color: "#FFFFFF"
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.toastBody
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(11)
                        color: "#A0FFFFFF"
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        visible: text.length > 0
                    }
                }

                // Dismiss X Button
                Rectangle {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    radius: 11
                    color: closeHover.hovered ? Qt.rgba(1, 1, 1, 0.20) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "close"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 14
                        color: "#99FFFFFF"
                    }

                    HoverHandler { id: closeHover }
                    TapHandler {
                        onTapped: root.dismissToast()
                    }
                }
            }
        }

        /* ── 2. Expanded Notification Center Popup (Hover-Activated) ───────────── */
        Rectangle {
            id: centerCard
            anchors.fill: parent
            radius: 18
            color: "#F0101319"
            border.color: root.centerOpen ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.5) : "#28FFFFFF"
            border.width: 1

            visible: opacity > 0.001
            opacity: root.centerOpen ? 1.0 : 0.0
            scale: root.centerOpen ? 1.0 : 0.94
            transform: Translate {
                y: root.centerOpen ? 0 : 20
                Behavior on y {
                    enabled: CarbonCore.lockTransition.phase === "locked"
                    NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                }
            }

            Behavior on opacity {
                enabled: CarbonCore.lockTransition.phase === "locked"
                NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
            }
            Behavior on scale {
                enabled: CarbonCore.lockTransition.phase === "locked"
                NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
            }
            Behavior on border.color {
                enabled: CarbonCore.lockTransition.phase === "locked"
                ColorAnimation { duration: 250 }
            }

            HoverHandler {
                id: cardHover
                onHoveredChanged: root.checkHoverState()
            }

            TapHandler {}

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 11
                spacing: 8

                // Header Bar
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 3
                    Layout.rightMargin: 3
                    spacing: 7

                    Text {
                        text: "notifications"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 16
                        color: CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
                    }

                    Text {
                        text: "Notifications"
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(13)
                        font.weight: Font.DemiBold
                        color: "#FFFFFF"
                    }

                    Text {
                        text: "(" + root.notifCount + ")"
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(11)
                        font.weight: Font.Medium
                        color: "#77FFFFFF"
                    }

                    Item { Layout.fillWidth: true }

                    // Clear All Button
                    Rectangle {
                        visible: root.notifCount > 0
                        width: clearText.contentWidth + 14
                        height: 22
                        radius: 11
                        color: clearBtnHover.hovered ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                        border.color: clearBtnHover.hovered ? "#33FFFFFF" : "#1AFFFFFF"
                        border.width: 1

                        Text {
                            id: clearText
                            anchors.centerIn: parent
                            text: "Clear all"
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(10)
                            font.weight: Font.Medium
                            color: clearBtnHover.hovered ? "#FFFFFF" : "#B0FFFFFF"
                        }

                        HoverHandler { id: clearBtnHover }
                        TapHandler {
                            onTapped: root.clearAll()
                        }
                    }
                }

                // Separator line
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: "#18FFFFFF"
                }

                // Empty State View
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.notifCount === 0

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "check"
                            font.family: CarbonCore.theme.fontIcon
                            font.pixelSize: 24
                            color: "#44FFFFFF"
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "No notifications"
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(12)
                            font.weight: Font.Medium
                            color: "#66FFFFFF"
                        }
                    }
                }

                // Scrollable Notifications List
                ListView {
                    id: notifList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.notifCount > 0
                    clip: true
                    spacing: 5
                    model: root.notifModel

                    delegate: Rectangle {
                        id: delegateCard
                        required property int index
                        required property var modelData

                        width: notifList.width
                        height: 48
                        radius: 12
                        color: dHover.hovered
                            ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.16)
                            : "#1AFFFFFF"
                        border.color: dHover.hovered
                            ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.45)
                            : "#14FFFFFF"
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        HoverHandler { id: dHover }

                        TapHandler {
                            onTapped: {
                                if (delegateCard.modelData) delegateCard.modelData.dismiss()
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 7
                            spacing: 8

                            Rectangle {
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 26
                                radius: 13
                                color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.22)

                                Text {
                                    anchors.centerIn: parent
                                    text: "•"
                                    font.pixelSize: CarbonCore.theme.fontPx(15)
                                    color: CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: delegateCard.modelData
                                        ? (delegateCard.modelData.summary || delegateCard.modelData.appName || "Notification")
                                        : ""
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                    font.weight: Font.DemiBold
                                    color: "#FFFFFF"
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: delegateCard.modelData ? (delegateCard.modelData.body || "") : ""
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                    color: "#99FFFFFF"
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // Dismiss button per card
                            Rectangle {
                                Layout.preferredWidth: 18
                                Layout.preferredHeight: 18
                                radius: 9
                                color: itemCloseHover.hovered ? Qt.rgba(1, 1, 1, 0.22) : "transparent"
                                visible: dHover.hovered

                                Text {
                                    anchors.centerIn: parent
                                    text: "close"
                                    font.family: CarbonCore.theme.fontIcon
                                    font.pixelSize: 13
                                    color: "#A0FFFFFF"
                                }

                                HoverHandler { id: itemCloseHover }
                                TapHandler {
                                    onTapped: {
                                        if (delegateCard.modelData) delegateCard.modelData.dismiss()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    // === modules/lock/LockCavaVisualizer.qml ===
    /**
     * LockCavaVisualizer:
     * Full-width continuous audio-reactive wavy visualizer attached to the top edge of the lock screen.
     * Spans completely from left to right edge with smooth bezier wave crests and neon glowing fill.
     * Configurable via ~/.config/hypr/carbon-lockscreen.json (enabled/disabled).
     */
    component LockCavaVisualizer: Item {
        id: root

        property bool active: true
        readonly property int barsCount: 48
        readonly property real maxWaveHeight: 58

        property var rawTargetValues: []
        property var smoothedValues: []
        property bool enabledSetting: true

        implicitWidth: 1366
        implicitHeight: 70

        /* ── Read Lock Screen Configuration ───────────────────────────────────── */
        readonly property string configPath: (Quickshell.env("HOME") || "") + "/.config/hypr/carbon-lockscreen.json"

        FileView {
            id: cfgFile
            path: root.configPath
            onFileChanged: root.reloadConfig()
            onLoaded: root.reloadConfig()
        }

        function reloadConfig() {
            try {
                const txt = cfgFile.text().trim()
                if (txt.length > 0) {
                    const parsed = JSON.parse(txt)
                    if (parsed.visualizer !== undefined) {
                        root.enabledSetting = parsed.visualizer
                    }
                }
            } catch (e) {
                console.log("Failed to parse lockscreen config:", e)
            }
        }

        Component.onCompleted: {
            var initial = []
            for (var i = 0; i < root.barsCount; i++) {
                initial.push(0)
            }
            root.rawTargetValues = initial.slice()
            root.smoothedValues = initial.slice()
            root.reloadConfig()
        }

        /* ── Cava Subprocess Pipeline ────────────────────────────────────────── */
        Process {
            id: cavaProc
            command: ["cava", "-p", (Quickshell.env("HOME") || "") + "/.config/hypr/cava-lock.conf"]
            running: root.enabledSetting && root.active && root.visible
            stdout: SplitParser {
                splitMarker: "\n"
                onRead: line => {
                    var parts = line.trim().split(";")
                    if (parts.length >= root.barsCount) {
                        var vals = []
                        for (var i = 0; i < root.barsCount; i++) {
                            vals.push(parseInt(parts[i]) || 0)
                        }
                        root.rawTargetValues = vals
                    }
                }
            }
        }

        /* ── Smooth Waveform Lerp & Decay Animation ──────────────────────────── */
        FrameAnimation {
            id: smoothAnim
            running: root.showing && root.active && root.visible
            onTriggered: {
                var targets = root.rawTargetValues
                var cur = root.smoothedValues
                if (!targets || !cur || targets.length < root.barsCount || cur.length < root.barsCount) return

                var dt = (frameTime && frameTime > 0.0) ? Math.min(0.05, Math.max(0.005, frameTime)) : 0.016
                var attackRate = Math.min(1.0, dt * 15.0)
                var decayRate = Math.min(1.0, dt * 5.5)

                var changed = false
                for (var i = 0; i < root.barsCount; i++) {
                    var t = targets[i] || 0
                    var c = cur[i] || 0
                    var diff = t - c
                    if (Math.abs(diff) > 0.15) {
                        if (diff > 0) {
                            cur[i] = c + diff * attackRate
                        } else {
                            cur[i] = c + diff * decayRate
                        }
                        changed = true
                    } else if (c !== t) {
                        cur[i] = t
                        changed = true
                    }
                }
                if (changed) {
                    waveCanvas.requestPaint()
                }
            }
        }

        /* ── Smooth Animated Visibility & Entrance ───────────────────────────── */
        property bool stageDriven: false
        property bool entered: stageDriven
        property bool showing: (root.entered && root.enabledSetting)

        visible: opacity > 0.01
        opacity: showing ? 1.0 : 0.0
        transform: Translate {
            id: transOffset
            y: root.stageDriven ? 0 : (root.showing ? 0 : -root.height)

            Behavior on y {
                enabled: !root.stageDriven
                NumberAnimation {
                    duration: 650
                    easing.type: Easing.OutCubic
                }
            }
        }

        Behavior on opacity {
            enabled: !root.stageDriven
            NumberAnimation {
                duration: 520
                easing.type: Easing.OutQuad
            }
        }

        Timer {
            id: introDelay
            interval: 180
            running: !root.stageDriven
            onTriggered: root.entered = true
        }

        /* ── Continuous Wavy Canvas ─────────────────────────────────────────── */
        Canvas {
            id: waveCanvas
            anchors.fill: parent
            renderTarget: Canvas.FramebufferObject
            renderStrategy: Canvas.Threaded
            antialiasing: true

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                var w = width
                var h = height
                if (w <= 0 || h <= 0) return

                var vals = root.smoothedValues
                if (!vals || vals.length < 2) return

                var n = vals.length
                var points = []

                // Construct spline points spanning full width from x=0 to x=w
                for (var i = 0; i < n; i++) {
                    var x = (i / (n - 1)) * w
                    // Edge window envelope to smoothly ground ends at the bezels
                    var env = Math.min(1.0, Math.sin((i / (n - 1)) * Math.PI) * 1.85)
                    var amp = ((vals[i] || 0) / 100.0) * root.maxWaveHeight * env
                    var y = Math.max(0, Math.min(h - 2, amp))
                    points.push({ x: x, y: y })
                }

                var accent = CarbonCore.theme.accent ? CarbonCore.theme.accent : Qt.rgba(0, 0.94, 1, 1)

                // 1. Translucent Gradient Wave Fill
                ctx.beginPath()
                ctx.moveTo(0, 0)
                ctx.lineTo(points[0].x, points[0].y)
                for (var i = 0; i < points.length - 1; i++) {
                    var xc = (points[i].x + points[i + 1].x) / 2
                    var yc = (points[i].y + points[i + 1].y) / 2
                    ctx.quadraticCurveTo(points[i].x, points[i].y, xc, yc)
                }
                ctx.quadraticCurveTo(
                    points[points.length - 1].x,
                    points[points.length - 1].y,
                    points[points.length - 1].x,
                    points[points.length - 1].y
                )
                ctx.lineTo(w, 0)
                ctx.closePath()

                var fillGrad = ctx.createLinearGradient(0, 0, 0, root.maxWaveHeight + 8)
                fillGrad.addColorStop(0.0, Qt.rgba(accent.r, accent.g, accent.b, 0.35))
                fillGrad.addColorStop(0.55, Qt.rgba(accent.r, accent.g, accent.b, 0.14))
                fillGrad.addColorStop(1.0, Qt.rgba(accent.r, accent.g, accent.b, 0.00))
                ctx.fillStyle = fillGrad
                ctx.fill()

                // 2. Bright Glowing Neon Crest Stroke
                ctx.beginPath()
                ctx.moveTo(points[0].x, points[0].y)
                for (var i = 0; i < points.length - 1; i++) {
                    var xc = (points[i].x + points[i + 1].x) / 2
                    var yc = (points[i].y + points[i + 1].y) / 2
                    ctx.quadraticCurveTo(points[i].x, points[i].y, xc, yc)
                }
                ctx.quadraticCurveTo(
                    points[points.length - 1].x,
                    points[points.length - 1].y,
                    points[points.length - 1].x,
                    points[points.length - 1].y
                )
                ctx.strokeStyle = accent
                ctx.lineWidth = 2.2
                ctx.stroke()

                // 3. Specular Bright Core Highlight Line
                ctx.beginPath()
                ctx.moveTo(points[0].x, points[0].y)
                for (var i = 0; i < points.length - 1; i++) {
                    var xc = (points[i].x + points[i + 1].x) / 2
                    var yc = (points[i].y + points[i + 1].y) / 2
                    ctx.quadraticCurveTo(points[i].x, points[i].y, xc, yc)
                }
                ctx.quadraticCurveTo(
                    points[points.length - 1].x,
                    points[points.length - 1].y,
                    points[points.length - 1].x,
                    points[points.length - 1].y
                )
                ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.65)
                ctx.lineWidth = 0.8
                ctx.stroke()

                // 4. Subtle Top Edge Boundary Line
                ctx.beginPath()
                ctx.moveTo(0, 0.5)
                ctx.lineTo(w, 0.5)
                var topGrad = ctx.createLinearGradient(0, 0, w, 0)
                topGrad.addColorStop(0.0, Qt.rgba(accent.r, accent.g, accent.b, 0.0))
                topGrad.addColorStop(0.2, Qt.rgba(accent.r, accent.g, accent.b, 0.55))
                topGrad.addColorStop(0.8, Qt.rgba(accent.r, accent.g, accent.b, 0.55))
                topGrad.addColorStop(1.0, Qt.rgba(accent.r, accent.g, accent.b, 0.0))
                ctx.strokeStyle = topGrad
                ctx.lineWidth = 1.0
                ctx.stroke()
            }
        }
    }
    // === modules/lock/PasswordCard.qml ===
    /**
     * PasswordCard:
     * A highly animative rectangular card with curved corners (radius 26px):
     *   - Each password character gets a unique geometric shape (MaterialShape)
     *   - Bouncy spring-scale & rotation entrance on each keystroke
     *   - Continuous fluid sine-wave floating motion across the shapes
     *   - Reactive lock glyph tilt on every keystroke
     *   - Border energy pulse on keypress
     *   - Glowing pulsing submit arrow button
     *   - Elastic shake on incorrect password & smooth unlock dissolve
     */
    component PasswordCard: Item {
        id: cardRoot

        signal unlocked()

        property real xOffset: 0
        property string buffer: ""
        property bool isAuthenticating: false
        property bool isError: false
        property bool isSuccess: false

        // Unique geometric shapes assigned to each character
        readonly property var shapePalette: [
            MaterialShape.Gem,
            MaterialShape.Diamond,
            MaterialShape.Sunny,
            MaterialShape.Cookie4Sided,
            MaterialShape.SoftBurst,
            MaterialShape.Clover4Leaf,
            MaterialShape.Heart,
            MaterialShape.Slanted,
            MaterialShape.Flower,
            MaterialShape.ClamShell,
            MaterialShape.Pentagon,
            MaterialShape.Triangle,
            MaterialShape.Arch,
            MaterialShape.Boom,
            MaterialShape.PuffyDiamond,
            MaterialShape.Ghostish
        ]

        property var logoComponent: null

        function easeOutBack(p) {
            var c1 = 1.70158
            var c3 = c1 + 1.0
            var x = Math.max(0.0, Math.min(1.0, p))
            return 1.0 + c3 * Math.pow(x - 1.0, 3.0) + c1 * Math.pow(x - 1.0, 2.0)
        }

        function easeInOutCubic(p) {
            var x = Math.max(0.0, Math.min(1.0, p))
            return x < 0.5 ? 4.0 * x * x * x : 1.0 - Math.pow(-2.0 * x + 2.0, 3.0) / 2.0
        }

        // Opening progression during lock-in (550ms -> 1100ms)
        readonly property real openProgress: {
            if (CarbonCore.lockTransition.phase === "locking") {
                if (CarbonCore.lockTransition.t < 550.0) return 0.0
                return Math.max(0.0, Math.min(1.0, (CarbonCore.lockTransition.t - 550.0) / 550.0))
            }
            if (CarbonCore.lockTransition.phase === "locked") return 1.0
            if (CarbonCore.lockTransition.phase === "unlocking") return 1.0
            return 0.0
        }

        // Collapse progression during unlock-out (520ms -> 1020ms)
        readonly property real collapseProgress: {
            if (CarbonCore.lockTransition.phase === "unlocking" || CarbonCore.lockTransition.phase === "post_unlock") {
                if (CarbonCore.lockTransition.u < 520.0) return 0.0
                return Math.max(0.0, Math.min(1.0, (CarbonCore.lockTransition.u - 520.0) / 500.0))
            }
            return 0.0
        }

        implicitWidth: 312
        implicitHeight: 50
        width: {
            if (CarbonCore.lockTransition.reducedMotion) return 312.0
            if (cardRoot.revealProgress < 0.999) {
                return 46.0 + 266.0 * cardRoot.easeOutBack(cardRoot.revealProgress)
            }
            if ((CarbonCore.lockTransition.phase === "unlocking" || CarbonCore.lockTransition.phase === "post_unlock") && cardRoot.collapseProgress > 0.001) {
                return Math.max(46.0, 312.0 - 266.0 * cardRoot.easeInOutCubic(cardRoot.collapseProgress))
            }
            return 312.0
        }
        height: 50

        property bool revealed: false
        property real revealProgress: revealed ? 1.0 : 0.0
        Behavior on revealProgress {
            NumberAnimation {
                duration: 320
                easing.type: Easing.OutCubic
            }
        }

        opacity: {
            if (CarbonCore.lockTransition.reducedMotion) return (cardRoot.revealed ? 1.0 : 0.0)
            if (CarbonCore.lockTransition.phase === "unlocking" || CarbonCore.lockTransition.phase === "post_unlock") {
                if (CarbonCore.lockTransition.u < 520.0) return cardRoot.revealProgress
                return Math.max(0.0, (1.0 - (CarbonCore.lockTransition.u - 520.0) / 500.0) * cardRoot.revealProgress)
            }
            return cardRoot.revealProgress
        }
        scale: 0.92 + 0.08 * cardRoot.revealProgress
        visible: opacity > 0.005

        transform: [
            Translate {
                x: cardRoot.xOffset
                y: {
                    if (CarbonCore.lockTransition.reducedMotion) return 0.0
                    if (cardRoot.revealProgress < 0.999) {
                        return 10.0 * (1.0 - cardRoot.easeOutBack(cardRoot.revealProgress))
                    }
                    if ((CarbonCore.lockTransition.phase === "unlocking" || CarbonCore.lockTransition.phase === "post_unlock") && cardRoot.collapseProgress > 0.001) {
                        return -6.0 * cardRoot.collapseProgress
                    }
                    return 0.0
                }
            }
        ]

        readonly property real innerContentOpacity: {
            if (CarbonCore.lockTransition.reducedMotion) return (cardRoot.revealed ? 1.0 : 0.0)
            if (CarbonCore.lockTransition.phase === "unlocking" || CarbonCore.lockTransition.phase === "post_unlock") {
                if (CarbonCore.lockTransition.u >= 520.0) return Math.max(0.0, (1.0 - (CarbonCore.lockTransition.u - 520.0) / 200.0) * cardRoot.revealProgress)
                return cardRoot.revealProgress
            }
            return cardRoot.revealProgress
        }

        onRevealedChanged: {
            if (revealed) {
                keyPressPulse.restart()
            }
        }

        focus: true
        onActiveFocusChanged: {
            if (!activeFocus) forceActiveFocus()
        }

        Component.onCompleted: {
            forceActiveFocus()
        }

        function restartIdleTimer(ms) {
            idleHideTimer.interval = ms !== undefined ? ms : 3000
            idleHideTimer.restart()
        }

        function submitPassword() {
            if (buffer.length > 0 && !isAuthenticating) {
                isAuthenticating = true
                isError = false
                submitKickAnim.restart()
                passwd.start()
            }
        }

        /* ── Auto-Hide Idle Timer (Hides back after user stops typing) ────────── */
        Timer {
            id: idleHideTimer
            interval: 3000
            repeat: false
            onTriggered: {
                if (!cardRoot.isAuthenticating) {
                    cardRoot.revealed = false
                    cardRoot.buffer = ""
                }
            }
        }

        Keys.onPressed: (event) => {
            if (isAuthenticating || isSuccess) return

            if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return) {
                idleHideTimer.stop()
                if (buffer.length > 0) {
                    submitPassword()
                } else {
                    cardRoot.restartIdleTimer(800)
                }
                event.accepted = true
            } else if (event.key === Qt.Key_Backspace) {
                cardRoot.revealed = true
                cardRoot.restartIdleTimer(3000)
                if (event.modifiers & Qt.ControlModifier) {
                    buffer = ""
                } else {
                    buffer = buffer.slice(0, -1)
                }
                isError = false
                lockTiltAnim.restart()
                keyPressPulse.restart()
                if (cardRoot.logoComponent && typeof cardRoot.logoComponent.bump === "function") {
                    cardRoot.logoComponent.bump()
                }
                event.accepted = true
            } else if (event.key === Qt.Key_Escape) {
                idleHideTimer.stop()
                buffer = ""
                cardRoot.revealed = false
                isError = false
                event.accepted = true
            } else if (event.text && event.text.length > 0) {
                const code = event.text.charCodeAt(0)
                if (code >= 32 && code !== 127) {
                    cardRoot.revealed = true
                    cardRoot.restartIdleTimer(3000)
                    buffer += event.text
                    isError = false
                    lockTiltAnim.restart()
                    keyPressPulse.restart()
                    if (cardRoot.logoComponent && typeof cardRoot.logoComponent.bump === "function") {
                        cardRoot.logoComponent.bump()
                    }
                }
                event.accepted = true
            } else {
                cardRoot.revealed = true
                cardRoot.restartIdleTimer(3000)
            }
        }

        /* ── Continuous Fluid Wave Rhythm for Password Shapes ────────────────── */
        FrameAnimation {
            id: waveTimer
            running: cardRoot.buffer.length > 0 && cardRoot.visible
            property real phase: 0
            onTriggered: phase += frameTime * 5.0
        }

        /* ── Keypress Border Glow Flash ──────────────────────────────────────── */
        SequentialAnimation {
            id: keyPressPulse
            NumberAnimation { target: borderGlow; property: "opacity"; to: 0.85; duration: 60; easing.type: Easing.OutQuad }
            NumberAnimation { target: borderGlow; property: "opacity"; to: 0.0; duration: 250; easing.type: Easing.OutQuad }
        }

        /* ── Lock Glyph Reactive Tilt ────────────────────────────────────────── */
        SequentialAnimation {
            id: lockTiltAnim
            NumberAnimation { target: lockIcon; property: "rotation"; to: -14; duration: 50; easing.type: Easing.OutQuad }
            NumberAnimation { target: lockIcon; property: "rotation"; to: 10; duration: 60; easing.type: Easing.InOutQuad }
            NumberAnimation { target: lockIcon; property: "rotation"; to: 0; duration: 65; easing.type: Easing.OutBack }
        }

        /* ── Submit Arrow Kick Animation ─────────────────────────────────────── */
        SequentialAnimation {
            id: submitKickAnim
            NumberAnimation { target: arrowText; property: "x"; from: 0; to: 7; duration: 80; easing.type: Easing.OutQuad }
            NumberAnimation { target: arrowText; property: "x"; to: 0; duration: 140; easing.type: Easing.OutBack }
        }

        /* ── Shake Animation on Authentication Error (520ms) ─────────────────── */
        SequentialAnimation {
            id: shakeAnim

            PropertyAnimation { target: cardRoot; property: "xOffset"; from: 0; to: -12; duration: 60; easing.type: Easing.OutQuad }
            PropertyAnimation { target: cardRoot; property: "xOffset"; to: 10; duration: 100; easing.type: Easing.InOutQuad }
            PropertyAnimation { target: cardRoot; property: "xOffset"; to: -8; duration: 100; easing.type: Easing.InOutQuad }
            PropertyAnimation { target: cardRoot; property: "xOffset"; to: 5; duration: 100; easing.type: Easing.InOutQuad }
            PropertyAnimation { target: cardRoot; property: "xOffset"; to: 0; duration: 160; easing.type: Easing.OutCubic }
        }

        Timer {
            id: errorTimer
            interval: 650
            onTriggered: cardRoot.isError = false
        }

        /* ── PAM Authentication Context ──────────────────────────────────────── */
        PamContext {
            id: passwd
            config: "hyprlock"
            user: Quickshell.env("USER")

            onResponseRequiredChanged: {
                if (responseRequired) {
                    respond(cardRoot.buffer)
                    cardRoot.buffer = ""
                }
            }

            onCompleted: (res) => {
                cardRoot.isAuthenticating = false
                if (res === PamResult.Success) {
                    cardRoot.isSuccess = true
                    if (cardRoot.logoComponent && typeof cardRoot.logoComponent.triggerExit === "function") {
                        cardRoot.logoComponent.triggerExit()
                    }
                    cardRoot.unlocked()
                } else {
                    cardRoot.isError = true
                    cardRoot.buffer = ""
                    if (cardRoot.logoComponent && typeof cardRoot.logoComponent.wrong === "function") {
                        cardRoot.logoComponent.wrong()
                    }
                    shakeAnim.restart()
                    errorTimer.restart()
                    cardRoot.restartIdleTimer(1400)
                }
            }
        }

        Connections {
            target: CarbonCore.lockTransition
            function onPhaseChanged() {
                if (CarbonCore.lockTransition.phase === "idle" || CarbonCore.lockTransition.phase === "locking") {
                    cardRoot.revealed = false
                    cardRoot.buffer = ""
                    cardRoot.isSuccess = false
                    cardRoot.isError = false
                    cardRoot.isAuthenticating = false
                }
            }
        }

        /* ── Card Body ───────────────────────────────────────────────────────── */
        Rectangle {
            id: cardBg
            anchors.fill: parent
            anchors.horizontalCenterOffset: cardRoot.xOffset
            radius: 26
            clip: true

            color: Qt.rgba(0.08, 0.08, 0.12, 0.88)

            border.width: 1.5
            border.color: {
                if (cardRoot.isSuccess) return CarbonCore.theme.ok ? CarbonCore.theme.ok : "#a6e3a1"
                if (cardRoot.isError) return "#f2705f"
                if (cardRoot.buffer.length > 0) return CarbonCore.theme.accent ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.75) : Qt.rgba(0, 0.94, 1, 0.75)
                return Qt.rgba(1, 1, 1, 0.15)
            }

            Behavior on border.color {
                ColorAnimation { duration: 150 }
            }

            // Animated border glow ring on keystrokes
            Rectangle {
                id: borderGlow
                anchors.fill: parent
                radius: 26
                color: "transparent"
                border.width: 2.0
                border.color: CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
                opacity: 0.0
            }

            // Inner row layout: Lock Icon + Animated Shapes + Submit Arrow
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: cardRoot.width < 100 ? (cardRoot.width - 20) / 2 : 16
                anchors.rightMargin: cardRoot.width < 100 ? 0 : 10
                spacing: 12

                // Lock Icon with reactive rotation & success scale
                Item {
                    width: 20
                    height: 20
                    Layout.alignment: Qt.AlignVCenter

                    Text {
                        id: lockIcon
                        anchors.centerIn: parent
                        text: cardRoot.isSuccess ? "check" : (cardRoot.isError ? "error" : "lock")
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 18
                        scale: cardRoot.isSuccess ? 1.15 : 1.0
                        color: {
                            if (cardRoot.isSuccess) return "#f4f6f5"
                            if (cardRoot.isError) return "#f2705f"
                            return CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
                        }

                        Behavior on scale {
                            NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.56 }
                        }
                    }
                }

                // Input / Placeholder / Unique Geometric Shapes Area
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    opacity: cardRoot.innerContentOpacity
                    visible: cardRoot.innerContentOpacity > 0.001

                    // Placeholder / Status Text
                    Text {
                        id: placeholderText
                        anchors.centerIn: parent
                        visible: cardRoot.buffer.length === 0
                        text: {
                            if (cardRoot.isSuccess) return "Unlocked"
                            if (cardRoot.isError) return "Incorrect password"
                            if (cardRoot.isAuthenticating) return "Authenticating..."
                            return "Enter your password"
                        }
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(13)
                        font.italic: !cardRoot.isError && !cardRoot.isSuccess
                        color: {
                            if (cardRoot.isSuccess) return CarbonCore.theme.ok ? CarbonCore.theme.ok : "#a6e3a1"
                            if (cardRoot.isError) return "#f2705f"
                            return Qt.rgba(1, 1, 1, 0.40)
                        }
                    }

                    // Fluid Animated Unique Geometric Shapes
                    Row {
                        anchors.centerIn: parent
                        spacing: 7
                        visible: cardRoot.buffer.length > 0 && !cardRoot.isError

                        Repeater {
                            model: Math.min(cardRoot.buffer.length, 16)

                            Item {
                                id: shapeWrapper
                                required property int index
                                width: 15
                                height: 15
                                y: Math.sin(waveTimer.phase + index * 0.70) * 2.4

                                MaterialShape {
                                    id: m3Shape
                                    anchors.centerIn: parent
                                    implicitSize: 13
                                    shape: cardRoot.shapePalette[shapeWrapper.index % cardRoot.shapePalette.length]
                                    color: CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"

                                    Component.onCompleted: {
                                        entryAnim.restart()
                                    }

                                    ParallelAnimation {
                                        id: entryAnim
                                        NumberAnimation {
                                            target: m3Shape
                                            property: "scale"
                                            from: 0.1
                                            to: 1.0
                                            duration: 200
                                            easing.type: Easing.OutBack
                                            easing.overshoot: 1.5
                                        }
                                        NumberAnimation {
                                            target: m3Shape
                                            property: "rotation"
                                            from: -30
                                            to: 0
                                            duration: 220
                                            easing.type: Easing.OutBack
                                        }
                                        ColorAnimation {
                                            target: m3Shape
                                            property: "color"
                                            from: "#FFFFFF"
                                            to: CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
                                            duration: 240
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Right Submit Arrow Button with interactive glow pulse & check mark morph
                Rectangle {
                    id: submitBtn
                    width: 34
                    height: 34
                    radius: 17
                    opacity: cardRoot.innerContentOpacity
                    visible: cardRoot.innerContentOpacity > 0.001 || cardRoot.isSuccess
                    Layout.alignment: Qt.AlignVCenter

                    color: {
                        if (cardRoot.isSuccess) return "#f4f6f5"
                        if (cardRoot.buffer.length > 0 && !cardRoot.isAuthenticating) return CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
                        return Qt.rgba(1, 1, 1, 0.08)
                    }

                    scale: {
                        if (cardRoot.isSuccess) return 1.15
                        if (cardRoot.buffer.length > 0 && !cardRoot.isAuthenticating) return submitMouse.containsMouse ? 1.12 : 1.04
                        return 1.0
                    }

                    Behavior on scale {
                        NumberAnimation { duration: 450; easing.type: Easing.OutBack; easing.overshoot: 1.56 }
                    }

                    Behavior on color {
                        ColorAnimation { duration: 150 }
                    }

                    // Glowing pulse halo behind active submit button
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width + 6
                        height: parent.height + 6
                        radius: width / 2
                        color: CarbonCore.theme.accent ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.35) : Qt.rgba(0, 0.94, 1, 0.35)
                        visible: !cardRoot.isSuccess && cardRoot.buffer.length > 0 && !cardRoot.isAuthenticating
                    }

                    Item {
                        id: arrowContainer
                        anchors.centerIn: parent
                        width: arrowText.implicitWidth
                        height: arrowText.implicitHeight

                        Text {
                            id: arrowText
                            anchors.centerIn: parent
                            text: cardRoot.isSuccess ? "check" : (cardRoot.isAuthenticating ? "progress_activity" : "arrow_forward")
                            font.family: CarbonCore.theme.fontIcon
                            font.pixelSize: 16
                            font.bold: true
                            color: cardRoot.isSuccess ? "#0d1013" : ((cardRoot.buffer.length > 0 && !cardRoot.isAuthenticating) ? "#121216" : Qt.rgba(1, 1, 1, 0.4))
                            scale: cardRoot.isSuccess ? 1.1 : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: 300; easing.type: Easing.OutBack }
                            }
                        }
                    }

                    MouseArea {
                        id: submitMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: !cardRoot.isSuccess && !cardRoot.isAuthenticating
                        onClicked: {
                            cardRoot.submitPassword()
                            cardRoot.forceActiveFocus()
                        }
                    }
                }
            }
        }
    }
    // === modules/lock/CarbonLogoMark.qml ===
    /**
     * CarbonLogoMark.qml
     *
     * Vector implementation of the animated Carbon brand mark:
     * - High-precision GPU curve rendering with subpixel antialiasing
     * - Central luminous nucleus with soft radial glow and dual-ring breathing halo
     * - Rotating dual-spiral orbit with 54s base cycle
     * - Outward drawing intro sequence for spirals & staggered tail pieces
     * - 8s breathing/shimmer/drift cycle for tail segments with local centroid scaling
     * - Periodic coral expanding ping rings and luminous glows on lobes
     * - Interactive typing bump reaction (scale pulse, center ring, rotation speedup)
     * - Wrong-password reaction (coral glow pulse, 10x rotation boost)
     * - Fluid exit dissolve sequence on unlock
     */
    component CarbonLogoMark: Item {
        id: logoRoot

        implicitWidth: 200
        implicitHeight: 200

        property string phase: CarbonCore.lockTransition.phase
        property real t: CarbonCore.lockTransition.t
        property real u: CarbonCore.lockTransition.u
        property bool isExiting: false

        // Timing helper: easing
        function easeOutCubic(p) {
            var x = Math.max(0.0, Math.min(1.0, p))
            return 1.0 - Math.pow(1.0 - x, 3.0)
        }

        function easeInOutCubic(p) {
            var x = Math.max(0.0, Math.min(1.0, p))
            return x < 0.5 ? 4.0 * x * x * x : 1.0 - Math.pow(-2.0 * x + 2.0, 3.0) / 2.0
        }

        function easeOutBack(p) {
            var c1 = 1.70158
            var c3 = c1 + 1.0
            var x = Math.max(0.0, Math.min(1.0, p))
            return 1.0 + c3 * Math.pow(x - 1.0, 3.0) + c1 * Math.pow(x - 1.0, 2.0)
        }

        /* ── Continuous Animation Driver ─────────────────────────────────────── */
        property real runningTime: 0.0
        property real orbitRotation: 0.0
        property real currentOrbitRate: 1.0
        property real targetOrbitRate: 1.0
        property real bumpScale: 1.0
        property real coralGlowOpacity: 0.0

        FrameAnimation {
            id: logoDriver
            running: logoRoot.visible && logoRoot.opacity > 0.001
            onTriggered: {
                var dt = frameTime * 1000.0
                logoRoot.runningTime += dt

                // Smooth orbit rate easing
                logoRoot.currentOrbitRate += (logoRoot.targetOrbitRate - logoRoot.currentOrbitRate) * Math.min(1.0, frameTime * 7.0)

                // Orbit rotation: 360 deg in 54000ms = 0.006667 deg/ms * rate
                var degStep = (360.0 / 54000.0) * dt * logoRoot.currentOrbitRate
                logoRoot.orbitRotation = (logoRoot.orbitRotation + degStep) % 360.0
            }
        }

        /* ── Interactive Trigger Functions ───────────────────────────────────── */
        function bump() {
            if (CarbonCore.lockTransition.reducedMotion) return
            bumpAnim.restart()
            kringAnim.restart()
            logoRoot.targetOrbitRate = 7.0
            relaxTimer.restart()
        }

        function wrong() {
            if (CarbonCore.lockTransition.reducedMotion) return
            wrongGlowAnim.restart()
            logoRoot.targetOrbitRate = 10.0
            relaxTimer.interval = 520
            relaxTimer.restart()
        }

        function triggerExit() {
            logoRoot.isExiting = true
        }

        function reset() {
            logoRoot.isExiting = false
            logoRoot.targetOrbitRate = 1.0
            logoRoot.currentOrbitRate = 1.0
            logoRoot.bumpScale = 1.0
            logoRoot.coralGlowOpacity = 0.0
        }

        Connections {
            target: CarbonCore.lockTransition
            function onPhaseChanged() {
                if (CarbonCore.lockTransition.phase === "idle") {
                    logoRoot.reset()
                }
            }
        }

        Timer {
            id: relaxTimer
            interval: 700
            repeat: false
            onTriggered: {
                logoRoot.targetOrbitRate = 1.0
            }
        }

        SequentialAnimation {
            id: bumpAnim
            NumberAnimation {
                target: logoRoot
                property: "bumpScale"
                from: 1.0; to: 1.04
                duration: 160
                easing.type: Easing.OutBack
                easing.overshoot: 1.56
            }
            NumberAnimation {
                target: logoRoot
                property: "bumpScale"
                from: 1.04; to: 1.0
                duration: 160
                easing.type: Easing.OutCubic
            }
        }

        SequentialAnimation {
            id: wrongGlowAnim
            NumberAnimation {
                target: logoRoot
                property: "coralGlowOpacity"
                from: 0.0; to: 0.90
                duration: 250
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: logoRoot
                property: "coralGlowOpacity"
                from: 0.90; to: 0.0
                duration: 650
                easing.type: Easing.OutCubic
            }
        }

        /* ── Intro & Exit State Progression ──────────────────────────────────── */
        // Lock-in: logo appears at t = 180ms. Logo intro clock (ms from appearance, accelerated 1.45x):
        readonly property real introMs: {
            if (phase === "locked") return 5000.0
            if (phase === "locking") return Math.max(0.0, (t - 180.0) * 1.45)
            return 0.0
        }

        // Unlock-out: logo exit starts at u = 160ms. Exit clock (ms from start):
        readonly property real exitMs: {
            if (phase === "unlocking" || phase === "post_unlock") return Math.max(0.0, u - 160.0)
            if (logoRoot.isExiting) return 500.0
            return 0.0
        }
        readonly property bool exiting: ((phase === "unlocking" || phase === "post_unlock") && u >= 160.0) || logoRoot.isExiting

        /* ── Breathing Rhythm for Core and Halo (4.2s alternating) ───────────── */
        readonly property real breathePhase: (logoRoot.runningTime % 4200.0) / 4200.0
        readonly property real breatheScale: 1.0 + 0.045 * Math.sin(breathePhase * 2.0 * Math.PI)
        readonly property real breatheHaloScale: 1.0 + 0.060 * Math.sin((breathePhase + 0.25) * 2.0 * Math.PI)
        readonly property real breatheHaloOpacity: 0.55 + 0.45 * Math.cos(breathePhase * 2.0 * Math.PI)

        // Master Scale Transform
        scale: logoRoot.bumpScale

        /* ── A. Coral Glow behind logo (Wrong password reaction) ─────────────── */
        Rectangle {
            id: eglow
            anchors.centerIn: parent
            width: 250
            height: 250
            radius: 125
            color: "transparent"
            border.color: "#f2705f"
            border.width: 40
            opacity: logoRoot.coralGlowOpacity * 0.45
            visible: opacity > 0.005
            antialiasing: true
            smooth: true
        }

        /* ── B. Center White Shock Ring on Keypress (kring) ──────────────────── */
        Rectangle {
            id: kring
            anchors.centerIn: parent
            width: 70
            height: 70
            radius: 35
            color: "transparent"
            border.color: Qt.rgba(1, 1, 1, 0.70)
            border.width: 1.5
            property real kringScale: 0.6
            property real kringAlpha: 0.0
            scale: kringScale
            opacity: kringAlpha
            antialiasing: true
            smooth: true

            ParallelAnimation {
                id: kringAnim
                NumberAnimation {
                    target: kring
                    property: "kringScale"
                    from: 0.6; to: 2.6
                    duration: 900
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: kring
                    property: "kringAlpha"
                    from: 0.55; to: 0.0
                    duration: 900
                    easing.type: Easing.OutCubic
                }
            }
        }

        /* ── C. Outer Halo ───────────────────────────────────────────────────── */
        Item {
            id: haloGroup
            anchors.centerIn: parent
            width: 64
            height: 64

            readonly property real haloIntroP: Math.max(0.0, Math.min(1.0, (logoRoot.introMs - 155.0) / 620.0))
            readonly property real haloIntroScale: 1.55 - 0.55 * logoRoot.easeOutCubic(haloIntroP)
            readonly property real haloExitP: Math.max(0.0, Math.min(1.0, (logoRoot.exitMs - 350.0) / 500.0))

            scale: logoRoot.exiting ? Math.max(0.0, 1.0 - haloExitP) : (logoRoot.introMs < 155.0 ? 0.0 : haloIntroScale * logoRoot.breatheHaloScale)
            opacity: logoRoot.exiting ? Math.max(0.0, 1.0 - haloExitP) : (logoRoot.introMs < 155.0 ? 0.0 : Math.min(1.0, haloIntroP * 1.5) * logoRoot.breatheHaloOpacity)

            // Filled disk r=32
            Rectangle {
                anchors.centerIn: parent
                width: 64
                height: 64
                radius: 32
                color: "#f4f6f5"
                opacity: 0.07
                antialiasing: true
                smooth: true
            }

            // Thin stroke ring r=29, stroke 3
            Rectangle {
                anchors.centerIn: parent
                width: 58
                height: 58
                radius: 29
                color: "transparent"
                border.color: "#f4f6f5"
                border.width: 3
                opacity: 0.26
                antialiasing: true
                smooth: true
            }
        }

        /* ── D. Central Nucleus ──────────────────────────────────────────────── */
        // Soft radial emissive glow
        Rectangle {
            anchors.centerIn: nucleusCore
            width: 52
            height: 52
            radius: 26
            color: Qt.rgba(0.96, 0.96, 0.96, 0.22)
            scale: nucleusCore.scale
            opacity: nucleusCore.opacity
            antialiasing: true
            smooth: true
        }

        Rectangle {
            id: nucleusCore
            anchors.centerIn: parent
            width: 40
            height: 40
            radius: 20
            color: "#f4f6f5"
            antialiasing: true
            smooth: true

            readonly property real nucPopP: Math.max(0.0, Math.min(1.0, logoRoot.introMs / 589.0))
            readonly property real nucExitP: Math.max(0.0, Math.min(1.0, (logoRoot.exitMs - 1140.0) / 420.0))

            scale: {
                if (logoRoot.exiting) {
                    if (logoRoot.exitMs < 1140.0) return 1.0
                    return Math.max(0.0, 1.0 - logoRoot.easeOutCubic(nucExitP))
                }
                if (logoRoot.introMs < 10.0) return 0.0
                return (0.35 + 0.65 * logoRoot.easeOutBack(nucPopP)) * logoRoot.breatheScale
            }
            opacity: {
                if (logoRoot.exiting) {
                    if (logoRoot.exitMs < 1140.0) return 1.0
                    return Math.max(0.0, 1.0 - logoRoot.easeOutCubic(nucExitP))
                }
                return logoRoot.introMs < 10.0 ? 0.0 : Math.min(1.0, nucPopP * 1.8)
            }
        }

        /* ── E. Rotating Orbit Group (Spirals, Tails, Coral Lobes) ───────────── */
        Item {
            id: orbitGroup
            anchors.centerIn: parent
            width: 200
            height: 200
            rotation: logoRoot.orbitRotation
            transformOrigin: Item.Center

            /* ── 1. Spiral 2 Body (Faint Twin) ── */
            Shape {
                anchors.fill: parent
                antialiasing: true
                smooth: true
                preferredRendererType: Shape.GeometryRenderer

                readonly property real s2DrawP: Math.max(0.0, Math.min(1.0, (logoRoot.introMs - 155.0) / 837.0))
                readonly property real s2ExitP: Math.max(0.0, Math.min(1.0, logoRoot.exitMs / 750.0))

                readonly property real drawFraction: {
                    if (logoRoot.exiting) return Math.max(0.0, 1.0 - logoRoot.easeInOutCubic(s2ExitP))
                    if (logoRoot.introMs < 155.0) return 0.0
                    return logoRoot.easeInOutCubic(s2DrawP)
                }

                opacity: drawFraction > 0.01 ? 0.42 : 0.0

                ShapePath {
                    strokeColor: "#f4f6f5"
                    strokeWidth: 5.4
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    dashPattern: parent.drawFraction < 0.999 ? [175, 175] : []
                    dashOffset: 175.0 * (1.0 - parent.drawFraction)

                    PathSvg {
                        path: "M100.0 138.0 L98.1 138.2 L96.2 138.3 L94.2 138.3 L92.3 138.2 L90.3 138.0 L88.4 137.7 L86.4 137.3 L84.5 136.8 L82.6 136.2 L80.7 135.5 L78.8 134.7 L76.9 133.8 L75.1 132.8 L73.3 131.8 L71.6 130.6 L69.9 129.3 L68.3 128.0 L66.8 126.5 L65.3 125.0 L63.9 123.3 L62.5 121.6 L61.2 119.9 L60.0 118.0 L59.0 116.1 L57.9 114.1 L57.0 112.1 L56.2 110.0 L55.5 107.8 L54.9 105.6 L54.4 103.4 L54.0 101.1 L53.8 98.8 L53.6 96.5 L53.6 94.2 L53.7 91.8 L53.9 89.5 L54.2 87.1 L54.6 84.8 L55.2 82.4 L55.9 80.1 L56.7 77.8 L57.6 75.5 L58.6 73.3 L59.8 71.1 L61.1 69.0 L62.5 66.9 L64.0 64.8 L65.6 62.9 L67.3 61.0 L69.1 59.2 L71.0 57.5 L73.0 55.9 L75.1 54.3 L77.3 52.9 L79.6 51.6 L81.9 50.3 L84.3 49.2 L86.8 48.3 L89.4 47.4 L92.0 46.6 L94.6 46.0 L97.3 45.6 L100.0 45.2 L102.7 45.0 L105.5 44.9 L108.3 45.0 L111.1 45.2 L113.9 45.5 L116.6 46.0 L119.4 46.7"
                    }
                }
            }

            /* ── 2. Spiral 1 Body (Strong Master) ── */
            Shape {
                anchors.fill: parent
                antialiasing: true
                smooth: true
                preferredRendererType: Shape.GeometryRenderer

                readonly property real s1DrawP: Math.max(0.0, Math.min(1.0, (logoRoot.introMs - 435.0) / 837.0))
                readonly property real s1ExitP: Math.max(0.0, Math.min(1.0, logoRoot.exitMs / 750.0))

                readonly property real drawFraction: {
                    if (logoRoot.exiting) return Math.max(0.0, 1.0 - logoRoot.easeInOutCubic(s1ExitP))
                    if (logoRoot.introMs < 435.0) return 0.0
                    return logoRoot.easeInOutCubic(s1DrawP)
                }

                opacity: drawFraction > 0.01 ? 1.0 : 0.0

                ShapePath {
                    strokeColor: "#f4f6f5"
                    strokeWidth: 6.4
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    dashPattern: parent.drawFraction < 0.999 ? [175, 175] : []
                    dashOffset: 175.0 * (1.0 - parent.drawFraction)

                    PathSvg {
                        path: "M100.0 62.0 L101.9 61.8 L103.8 61.7 L105.8 61.7 L107.7 61.8 L109.7 62.0 L111.6 62.3 L113.6 62.7 L115.5 63.2 L117.4 63.8 L119.3 64.5 L121.2 65.3 L123.1 66.2 L124.9 67.2 L126.7 68.2 L128.4 69.4 L130.1 70.7 L131.7 72.0 L133.2 73.5 L134.7 75.0 L136.1 76.7 L137.5 78.4 L138.8 80.1 L140.0 82.0 L141.0 83.9 L142.1 85.9 L143.0 87.9 L143.8 90.0 L144.5 92.2 L145.1 94.4 L145.6 96.6 L146.0 98.9 L146.2 101.2 L146.4 103.5 L146.4 105.8 L146.3 108.2 L146.1 110.5 L145.8 112.9 L145.4 115.2 L144.8 117.6 L144.1 119.9 L143.3 122.2 L142.4 124.5 L141.4 126.7 L140.2 128.9 L138.9 131.0 L137.5 133.1 L136.0 135.2 L134.4 137.1 L132.7 139.0 L130.9 140.8 L129.0 142.5 L127.0 144.1 L124.9 145.7 L122.7 147.1 L120.4 148.4 L118.1 149.7 L115.7 150.8 L113.2 151.7 L110.6 152.6 L108.0 153.4 L105.4 154.0 L102.7 154.4 L100.0 154.8 L97.3 155.0 L94.5 155.1 L91.7 155.0 L88.9 154.8 L86.1 154.5 L83.4 154.0 L80.6 153.3"
                    }
                }
            }

            /* ── 3. Tail Pieces Component Generator ── */
            function computeTailPieceState(delayMs, cycleMs, idx, dx, dy, targetOp) {
                // A. Intro State (fade & scale from 0.55 over 372ms)
                if (logoRoot.introMs < delayMs) return { op: 0.0, sc: 0.55, tx: 0.0, ty: 0.0 }
                var introProgress = Math.max(0.0, Math.min(1.0, (logoRoot.introMs - delayMs) / 372.0))
                var introScale = 0.55 + 0.45 * logoRoot.easeOutBack(introProgress)
                var baseOp = targetOp * introProgress

                // B. Exit State on Unlock (drift 3*dx, fade and shrink over 650ms, staggered 28ms)
                if (logoRoot.exiting) {
                    var exitStart = idx * 28.0
                    if (logoRoot.exitMs < exitStart) return { op: baseOp, sc: 1.0, tx: 0.0, ty: 0.0 }
                    var ep = Math.max(0.0, Math.min(1.0, (logoRoot.exitMs - exitStart) / 650.0))
                    return {
                        op: Math.max(0.0, baseOp * (1.0 - ep)),
                        sc: Math.max(0.5, 1.0 - 0.5 * ep),
                        tx: dx * 3.0 * ep,
                        ty: dy * 3.0 * ep
                    }
                }

                // C. Idle 8-second repeating cycle
                if (introProgress < 0.999) return { op: baseOp, sc: introScale, tx: 0.0, ty: 0.0 }

                var cycleTime = (logoRoot.runningTime + cycleMs) % 8000.0
                var p = cycleTime / 8000.0
                var opMult = 1.0
                var txVal = 0.0
                var tyVal = 0.0
                var scVal = 1.0

                if (p < 0.22) {
                    opMult = 1.0 - 0.40 * (p / 0.22)
                } else if (p < 0.40) {
                    opMult = 0.60 + 0.40 * ((p - 0.22) / 0.18)
                } else if (p < 0.52) {
                    opMult = 1.0
                } else if (p < 0.72) {
                    var driftP = (p - 0.52) / 0.20
                    opMult = Math.max(0.0, 1.0 - driftP)
                    txVal = dx * driftP
                    tyVal = dy * driftP
                    scVal = 1.0 - 0.45 * driftP
                } else if (p < 0.76) {
                    opMult = 0.0
                    scVal = 0.55
                } else if (p < 0.92) {
                    var reformP = (p - 0.76) / 0.16
                    opMult = reformP
                    scVal = 0.55 + 0.45 * reformP
                } else {
                    opMult = 1.0
                }

                return {
                    op: targetOp * opMult,
                    sc: scVal,
                    tx: txVal,
                    ty: tyVal
                }
            }

            /* ── Spiral 2 Tail Pieces (7 Path Segments + 3 Dots) ── */
            Repeater {
                model: [
                    { d: "M130.7 50.9 L133.8 52.5 L136.9 54.4 L139.8 56.5 L142.7 58.8 L145.4 61.2 L147.9 63.9 L150.3 66.7 L152.6 69.6", sw: 4.9, op: 0.39, dx: 7.2, dy: -6.9, cx: 141.6, cy: 60.2, delay: 710, cycle: 1610, idx: 0 },
                    { d: "M158.4 79.9 L159.5 82.5 L160.5 85.1 L161.4 87.8 L162.1 90.6 L162.7 93.3 L163.2 96.2 L163.6 99.0 L163.8 101.9", sw: 4.4, op: 0.35, dx: 9.9, dy: -1.5, cx: 161.1, cy: 90.9, delay: 780, cycle: 1750, idx: 1 },
                    { d: "M163.2 115.5 L162.8 117.7 L162.4 119.9 L161.9 122.0 L161.3 124.1 L160.6 126.2 L159.9 128.3 L159.1 130.4 L158.2 132.5", sw: 4.0, op: 0.32, dx: 9.3, dy: 3.7, cx: 160.7, cy: 124.0, delay: 850, cycle: 1890, idx: 2 },
                    { d: "M150.1 145.9 L149.1 147.2 L148.0 148.5 L146.9 149.8 L145.7 151.0 L144.6 152.3 L143.3 153.5 L142.1 154.6 L140.8 155.8", sw: 3.5, op: 0.29, dx: 6.7, dy: 7.4, cx: 145.4, cy: 150.8, delay: 920, cycle: 2030, idx: 3 },
                    { d: "M125.9 165.7 L124.8 166.2 L123.6 166.8 L122.4 167.3 L121.2 167.8 L120.0 168.3 L118.7 168.7 L117.5 169.1 L116.3 169.6", sw: 3.1, op: 0.26, dx: 3.0, dy: 9.5, cx: 121.1, cy: 167.6, delay: 990, cycle: 2170, idx: 4 },
                    { d: "M96.2 173.0 L95.2 173.0 L94.2 173.0 L93.3 173.0 L92.3 173.0 L91.3 172.9 L90.3 172.9 L89.3 172.8 L88.3 172.8", sw: 2.6, op: 0.23, dx: -1.1, dy: 9.9, cx: 92.2, cy: 172.9, delay: 1050, cycle: 2300, idx: 5 },
                    { d: "M65.9 167.3 L65.2 167.0 L64.5 166.7 L63.8 166.4 L63.1 166.1 L62.4 165.8 L61.7 165.5 L61.0 165.1 L60.3 164.8", sw: 2.2, op: 0.20, dx: -4.9, dy: 8.7, cx: 63.1, cy: 166.0, delay: 1120, cycle: 2440, idx: 6 }
                ]

                delegate: Item {
                    id: s2PieceItem
                    anchors.fill: parent
                    readonly property var st: orbitGroup.computeTailPieceState(modelData.delay, modelData.cycle, modelData.idx, modelData.dx, modelData.dy, modelData.op)
                    transform: [
                        Translate { x: s2PieceItem.st.tx; y: s2PieceItem.st.ty },
                        Scale { origin.x: modelData.cx; origin.y: modelData.cy; xScale: s2PieceItem.st.sc; yScale: s2PieceItem.st.sc }
                    ]
                    opacity: s2PieceItem.st.op

                    Shape {
                        anchors.fill: parent
                        antialiasing: true
                        smooth: true
                        preferredRendererType: Shape.GeometryRenderer
                        ShapePath {
                            strokeColor: "#f4f6f5"
                            strokeWidth: modelData.sw
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathSvg { path: modelData.d }
                        }
                    }
                }
            }

            Repeater {
                model: [
                    { cx: 39.4, cy: 149.1, r: 1.3, op: 0.17, dx: -8.0, dy: 6.1, delay: 1190, cycle: 2580, idx: 7 },
                    { cx: 22.0, cy: 119.7, r: 1.3, op: 0.13, dx: -9.7, dy: 2.2, delay: 1260, cycle: 2720, idx: 8 },
                    { cx: 18.6, cy: 82.8, r: 1.3, op: 0.10, dx: -9.8, dy: -2.2, delay: 1330, cycle: 2860, idx: 9 }
                ]

                delegate: Item {
                    id: s2DotItem
                    anchors.fill: parent
                    readonly property var st: orbitGroup.computeTailPieceState(modelData.delay, modelData.cycle, modelData.idx, modelData.dx, modelData.dy, modelData.op)
                    transform: [
                        Translate { x: s2DotItem.st.tx; y: s2DotItem.st.ty },
                        Scale { origin.x: modelData.cx; origin.y: modelData.cy; xScale: s2DotItem.st.sc; yScale: s2DotItem.st.sc }
                    ]
                    opacity: s2DotItem.st.op

                    Rectangle {
                        x: modelData.cx - modelData.r
                        y: modelData.cy - modelData.r
                        width: modelData.r * 2
                        height: width
                        radius: modelData.r
                        color: "#f4f6f5"
                        antialiasing: true
                        smooth: true
                    }
                }
            }

            /* ── Spiral 1 Tail Pieces (7 Path Segments + 3 Dots) ── */
            Repeater {
                model: [
                    { d: "M69.3 149.1 L65.7 147.2 L62.2 145.0 L58.9 142.5 L55.8 139.8 L52.8 136.9 L50.0 133.7 L47.4 130.4 L45.1 126.8", sw: 5.8, op: 0.92, dx: -7.4, dy: 6.7, cx: 57.2, cy: 138.0, delay: 990, cycle: 1890, idx: 0 },
                    { d: "M40.3 117.1 L39.2 114.1 L38.3 111.0 L37.5 107.8 L36.9 104.6 L36.4 101.3 L36.2 98.0 L36.0 94.7 L36.1 91.4", sw: 5.3, op: 0.85, dx: -10.0, dy: 0.7, cx: 38.2, cy: 104.2, delay: 1060, cycle: 2030, idx: 1 },
                    { d: "M37.9 79.0 L38.5 76.6 L39.3 74.1 L40.1 71.7 L41.0 69.4 L42.0 67.0 L43.2 64.7 L44.4 62.5 L45.7 60.2", sw: 4.9, op: 0.77, dx: -8.9, dy: -4.6, cx: 41.8, cy: 69.6, delay: 1130, cycle: 2170, idx: 2 },
                    { d: "M54.4 48.8 L55.8 47.4 L57.2 46.1 L58.6 44.7 L60.1 43.5 L61.6 42.2 L63.2 41.0 L64.8 39.9 L66.4 38.7", sw: 4.4, op: 0.70, dx: -5.8, dy: -8.2, cx: 60.4, cy: 43.8, delay: 1200, cycle: 2310, idx: 3 },
                    { d: "M81.1 31.4 L82.5 30.9 L83.9 30.4 L85.3 29.9 L86.8 29.5 L88.2 29.2 L89.7 28.8 L91.2 28.5 L92.7 28.2", sw: 4.0, op: 0.62, dx: -1.8, dy: -9.8, cx: 86.9, cy: 29.8, delay: 1260, cycle: 2440, idx: 4 },
                    { d: "M111.3 27.2 L112.4 27.3 L113.6 27.4 L114.7 27.5 L115.9 27.7 L117.0 27.9 L118.1 28.0 L119.3 28.2 L120.4 28.5", sw: 3.5, op: 0.55, dx: 2.1, dy: -9.8, cx: 115.8, cy: 27.8, delay: 1330, cycle: 2580, idx: 5 },
                    { d: "M140.3 35.5 L141.1 36.0 L141.9 36.4 L142.6 36.8 L143.4 37.2 L144.1 37.7 L144.9 38.1 L145.6 38.6 L146.4 39.1", sw: 3.1, op: 0.47, dx: 5.7, dy: -8.2, cx: 143.4, cy: 37.3, delay: 1400, cycle: 2720, idx: 6 }
                ]

                delegate: Item {
                    id: s1PieceItem
                    anchors.fill: parent
                    readonly property var st: orbitGroup.computeTailPieceState(modelData.delay, modelData.cycle, modelData.idx, modelData.dx, modelData.dy, modelData.op)
                    transform: [
                        Translate { x: s1PieceItem.st.tx; y: s1PieceItem.st.ty },
                        Scale { origin.x: modelData.cx; origin.y: modelData.cy; xScale: s1PieceItem.st.sc; yScale: s1PieceItem.st.sc }
                    ]
                    opacity: s1PieceItem.st.op

                    Shape {
                        anchors.fill: parent
                        antialiasing: true
                        smooth: true
                        preferredRendererType: Shape.GeometryRenderer
                        ShapePath {
                            strokeColor: "#f4f6f5"
                            strokeWidth: modelData.sw
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathSvg { path: modelData.d }
                        }
                    }
                }
            }

            Repeater {
                model: [
                    { cx: 164.2, cy: 55.0, r: 1.3, op: 0.40, dx: 8.4, dy: -5.5, delay: 1470, cycle: 2860, idx: 7 },
                    { cx: 179.1, cy: 83.7, r: 1.3, op: 0.32, dx: 9.8, dy: -1.8, delay: 1540, cycle: 3000, idx: 8 },
                    { cx: 181.2, cy: 118.3, r: 1.3, op: 0.25, dx: 9.7, dy: 2.4, delay: 1610, cycle: 3140, idx: 9 }
                ]

                delegate: Item {
                    id: s1DotItem
                    anchors.fill: parent
                    readonly property var st: orbitGroup.computeTailPieceState(modelData.delay, modelData.cycle, modelData.idx, modelData.dx, modelData.dy, modelData.op)
                    transform: [
                        Translate { x: s1DotItem.st.tx; y: s1DotItem.st.ty },
                        Scale { origin.x: modelData.cx; origin.y: modelData.cy; xScale: s1DotItem.st.sc; yScale: s1DotItem.st.sc }
                    ]
                    opacity: s1DotItem.st.op

                    Rectangle {
                        x: modelData.cx - modelData.r
                        y: modelData.cy - modelData.r
                        width: modelData.r * 2
                        height: width
                        radius: modelData.r
                        color: "#f4f6f5"
                        antialiasing: true
                        smooth: true
                    }
                }
            }

            /* ── 4. Coral Lobes, Outer Rings & Expanding Ping Rings ──────────────── */
            function computeLobeState(popDelay, ringDelay, pingOffset, lx, ly) {
                // Intro: pop at popDelay (465ms spring), ring follows at ringDelay (434ms)
                var popProgress = Math.max(0.0, Math.min(1.0, (logoRoot.introMs - popDelay) / 465.0))
                var popScale = logoRoot.introMs < popDelay ? 0.0 : logoRoot.easeOutBack(popProgress)
                var ringProgress = Math.max(0.0, Math.min(1.0, (logoRoot.introMs - ringDelay) / 434.0))

                // Exit: falls into nucleus (translate lx, ly, scale 0.25 over 700ms)
                if (logoRoot.exiting) {
                    var exitP = Math.max(0.0, Math.min(1.0, (logoRoot.exitMs - 80.0) / 700.0))
                    return {
                        scale: Math.max(0.0, 1.0 - 0.75 * exitP),
                        opacity: Math.max(0.0, 1.0 - exitP),
                        ringOpacity: Math.max(0.0, 0.38 * (1.0 - exitP * 1.5)),
                        tx: lx * exitP,
                        ty: ly * exitP,
                        pingScale: 1.0,
                        pingOpacity: 0.0
                    }
                }

                // Idle expanding ping ring every 4600ms
                var pingCycle = (logoRoot.runningTime + pingOffset) % 4600.0
                var pingFraction = pingCycle / 4600.0
                var pScale = 1.0
                var pAlpha = 0.0

                if (popProgress >= 0.99) {
                    if (pingFraction < 0.38) {
                        var pf = pingFraction / 0.38
                        pScale = 1.0 + 1.3 * pf // 1.0 -> 2.3
                        pAlpha = 0.85 * (1.0 - pf)
                    }
                }

                return {
                    scale: popScale,
                    opacity: popScale > 0.01 ? 1.0 : 0.0,
                    ringOpacity: 0.38 * ringProgress,
                    tx: 0.0,
                    ty: 0.0,
                    pingScale: pScale,
                    pingOpacity: pAlpha
                }
            }

            // Lobe 1 (cx: 178.9, cy: 128.7)
            Item {
                id: lobe1Item
                x: 178.9
                y: 128.7
                readonly property var lst: orbitGroup.computeLobeState(980.0, 1035.0, 2110.0, -78.9, -28.7)

                transform: [
                    Translate { x: lobe1Item.lst.tx; y: lobe1Item.lst.ty },
                    Scale { xScale: lobe1Item.lst.scale; yScale: lobe1Item.lst.scale }
                ]
                opacity: lobe1Item.lst.opacity

                // Expanding Ping Ring
                Rectangle {
                    anchors.centerIn: parent
                    width: 15
                    height: 15
                    radius: 7.5
                    color: "transparent"
                    border.color: "#f2705f"
                    border.width: 2.0
                    scale: lobe1Item.lst.pingScale
                    opacity: lobe1Item.lst.pingOpacity
                    antialiasing: true
                    smooth: true
                }

                // Ambient Static Ring r=13 (diameter 26)
                Rectangle {
                    anchors.centerIn: parent
                    width: 26
                    height: 26
                    radius: 13
                    color: "transparent"
                    border.color: "#f2705f"
                    border.width: 2.0
                    opacity: lobe1Item.lst.ringOpacity
                    antialiasing: true
                    smooth: true
                }

                // Luminous soft coral glow from SVG drop-shadow
                Rectangle {
                    anchors.centerIn: parent
                    width: 21
                    height: 21
                    radius: 10.5
                    color: Qt.rgba(0.95, 0.44, 0.37, 0.35)
                    antialiasing: true
                    smooth: true
                }

                // Core Filled Lobe r=7.5 (diameter 15)
                Rectangle {
                    anchors.centerIn: parent
                    width: 15
                    height: 15
                    radius: 7.5
                    color: "#f2705f"
                    antialiasing: true
                    smooth: true
                }
            }

            // Lobe 2 (cx: 21.1, cy: 71.3)
            Item {
                id: lobe2Item
                x: 21.1
                y: 71.3
                readonly property var lst: orbitGroup.computeLobeState(1097.0, 1153.0, 4410.0, 78.9, 28.7)

                transform: [
                    Translate { x: lobe2Item.lst.tx; y: lobe2Item.lst.ty },
                    Scale { xScale: lobe2Item.lst.scale; yScale: lobe2Item.lst.scale }
                ]
                opacity: lobe2Item.lst.opacity

                // Expanding Ping Ring
                Rectangle {
                    anchors.centerIn: parent
                    width: 15
                    height: 15
                    radius: 7.5
                    color: "transparent"
                    border.color: "#f2705f"
                    border.width: 2.0
                    scale: lobe2Item.lst.pingScale
                    opacity: lobe2Item.lst.pingOpacity
                    antialiasing: true
                    smooth: true
                }

                // Ambient Static Ring r=13 (diameter 26)
                Rectangle {
                    anchors.centerIn: parent
                    width: 26
                    height: 26
                    radius: 13
                    color: "transparent"
                    border.color: "#f2705f"
                    border.width: 2.0
                    opacity: lobe2Item.lst.ringOpacity
                    antialiasing: true
                    smooth: true
                }

                // Luminous soft coral glow from SVG drop-shadow
                Rectangle {
                    anchors.centerIn: parent
                    width: 21
                    height: 21
                    radius: 10.5
                    color: Qt.rgba(0.95, 0.44, 0.37, 0.35)
                    antialiasing: true
                    smooth: true
                }

                // Core Filled Lobe r=7.5 (diameter 15)
                Rectangle {
                    anchors.centerIn: parent
                    width: 15
                    height: 15
                    radius: 7.5
                    color: "#f2705f"
                    antialiasing: true
                    smooth: true
                }
            }
        }
    }
}
