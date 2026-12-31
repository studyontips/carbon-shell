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
 * CairoStage.qml:
 * Carbon // Cairo Kinetic Lyric Standby & Lock Screen Engine
 *
 * Implements:
 *   - 100% Pitch-Black Stage (#000000) with CairoBorderGlow steady perimeter spotlight.
 *   - 5 Persistent Word Delegates in a True Upward-Gliding 3D Barrel.
 *   - Strictly Single-Word Highlighting: single shared Rectangle highlight block
 *     that glides dynamically to whichever word in Stage 0 is currently active.
 *   - Zero highlight on Stage 1 (middle) and Stage 2 (top).
 *   - 60fps Interpolated Audio Clock with live [ and ] hotkeys for fine-tuning sync offset.
 *   - Instant single-Enter unlock with radial iris reveal.
 */
Item {
    id: root
    anchors.fill: parent

    focus: true

    onVisibleChanged: {
        if (visible && lyricEngine) {
            lyricEngine.syncBaseTimeFromMpris()
        }
    }

    // Center coordinates on screen
    readonly property real cx: root.width / 2
    readonly property real cy: root.height / 2

    // ── Palette Tokens (100% Native Matugen System Theme) ──────────────────
    readonly property color vibrantPrimary: CarbonCore.theme.m3primary || CarbonCore.theme.accent || Qt.rgba(0.46, 0.82, 0.98, 1.0)
    readonly property color highlightColor: root.vibrantPrimary

    // Matugen Dynamic Font Colors
    readonly property color highlightedTextColor: CarbonCore.theme.m3onPrimaryContainer || CarbonCore.theme.fg || Qt.color("#ffffff")
    readonly property color inactiveTextColor: CarbonCore.theme.fgDim || CarbonCore.theme.m3onSurfaceVariant || Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.65)
    readonly property color bronzeColor: root.inactiveTextColor

    // High-precision effective audio position from 60fps clock
    readonly property real effectivePositionMs: lyricEngine.effectivePositionMs

    // ── 1. Pure Pitch-Black Stage (0% Shaders / 0% Chrome) ────────────────
    Rectangle {
        id: pitchBlackBg
        anchors.fill: parent
        color: "#000000"
        border.width: 0
        z: 0
        opacity: root.enterProgress * (1.0 - root.exitProgress)
    }

    // ── 1a. ReactBits Pure 3D Radial Z-Depth Starfield Background ───────
    Canvas {
        id: spaceShowerCanvas
        anchors.fill: parent
        z: 1
        opacity: 0.90 * root.enterProgress * Math.max(0.0, 1.0 - Math.pow(root.exitProgress, 1.6))

        property color accentColor: highlightColor // Bound to live Matugen primary color
        // Optional speed boost when fast syllables fire, with smooth decay back to chill cruise speed:
        property real warpSpeed: 0.0065
        property var stars: []

        function spawnStar(randomDepth) {
            // Spawn in a ring outside the dead-center 6% so stars never pop directly inside the Stage 0 text:
            var angle = Math.random() * Math.PI * 2;
            var radius = 0.06 + Math.random() * 0.44;
            return {
                x: Math.cos(angle) * radius,
                y: Math.sin(angle) * radius,
                z: randomDepth ? (0.12 + Math.random() * 0.88) : 1.0,
                pz: 1.0,
                size: 0.65 + Math.random() * 1.15,
                isAccent: Math.random() < 0.28 // 28% of stars carry a soft Matugen accent tint
            };
        }

        function initWarpStars() {
            var arr = [];
            for (var i = 0; i < 95; i++) {
                var st = spawnStar(true);
                st.pz = st.z;
                arr.push(st);
            }
            stars = arr;
        }

        Component.onCompleted: initWarpStars()

        Timer {
            interval: 16
            running: spaceShowerCanvas.visible
            repeat: true
            onTriggered: {
                var sList = spaceShowerCanvas.stars;
                var spd = spaceShowerCanvas.warpSpeed;
                for (var i = 0; i < sList.length; i++) {
                    var st = sList[i];
                    st.pz = st.z;
                    st.z -= spd;

                    if (st.z <= 0.04) {
                        var fresh = spaceShowerCanvas.spawnStar(false);
                        sList[i] = fresh;
                    }
                }
                spaceShowerCanvas.requestPaint();
            }
        }

        onPaint: {
            var ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            var cx = width * 0.5;
            var cy = height * 0.5;
            var ar = Math.round(accentColor.r * 255);
            var ag = Math.round(accentColor.g * 255);
            var ab = Math.round(accentColor.b * 255);

            for (var i = 0; i < stars.length; i++) {
                var st = stars[i];

                // 3D perspective projection from center (cx, cy)
                var sx = cx + (st.x / st.z) * width;
                var sy = cy + (st.y / st.z) * height;

                // Recycle immediately if projected outside screen bounds
                if (sx < -20 || sx > width + 20 || sy < -20 || sy > height + 20) {
                    stars[i] = spawnStar(false);
                    continue;
                }

                // Previous depth position for the subtle radial motion tail
                var tailZ = Math.min(1.0, st.z + warpSpeed * 2.8);
                var px = cx + (st.x / tailZ) * width;
                var py = cy + (st.y / tailZ) * height;

                // Smooth fade-in from deep space (z=1.0 -> alpha=0) to foreground (z=0.1 -> alpha=0.85)
                var depthProgress = Math.max(0.0, Math.min(1.0, 1.0 - st.z));
                var alpha = Math.pow(depthProgress, 1.5) * 0.82;
                var radius = st.size * (0.45 + depthProgress * 1.45);

                var colorRgb = st.isAccent ? (ar + "," + ag + "," + ab) : "255,255,255";

                // Subtle radial warp streak line behind each star
                ctx.strokeStyle = "rgba(" + colorRgb + "," + (alpha * 0.52).toFixed(3) + ")";
                ctx.lineWidth = Math.max(0.6, radius * 0.75);
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.moveTo(px, py);
                ctx.lineTo(sx, sy);
                ctx.stroke();

                // Crisp star head
                ctx.fillStyle = "rgba(255,255,255," + Math.min(0.95, alpha * 1.15).toFixed(3) + ")";
                ctx.beginPath();
                ctx.arc(sx, sy, radius * 0.7, 0, Math.PI * 2);
                ctx.fill();
            }
        }
    }

    // ── 2. Cairo Lyric Engine ─────────────────────────────────────────────
    CairoLyricEngine {
        id: lyricEngine
        onBeatTriggered: (beatData) => root.handleBeatTriggered(beatData)
        onClearRequested: root.handleClearRequested()
        onAllWordsChanged: root.syncInitialCluster()
        onCurrentWordIndexChanged: {
            if (!root.hasActiveWords && lyricEngine.currentWordIndex >= 0) {
                root.syncInitialCluster()
            }
        }
    }

    // ── 3. Smooth Cinematic Enter & Exit Animation Controller ───────────
    property real enterProgress: 0.0
    property real exitProgress: 0.0
    property real irisRadius: 0.0
    property bool unlocking: false

    signal unlocked()

    // Smooth Entrance Sequence
    ParallelAnimation {
        id: enterAnim
        running: true

        NumberAnimation {
            target: root
            property: "enterProgress"
            from: 0.0
            to: 1.0
            duration: 440
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: spaceShowerCanvas
            property: "warpSpeed"
            from: 0.024
            to: 0.0065
            duration: 650
            easing.type: Easing.OutQuad
        }
    }

    // Smooth Exit (Unlock) Sequence
    ParallelAnimation {
        id: exitAnim

        NumberAnimation {
            target: root
            property: "exitProgress"
            from: 0.0
            to: 1.0
            duration: 420
            easing.type: Easing.InOutCubic
        }

        NumberAnimation {
            target: root
            property: "irisRadius"
            from: 0.0
            to: Math.max(root.width, root.height) * 1.35
            duration: 420
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: spaceShowerCanvas
            property: "warpSpeed"
            from: 0.0065
            to: 0.048
            duration: 420
            easing.type: Easing.InQuad
        }

        onFinished: {
            root.unlocked()
            CarbonCore.lockState.finishUnlock()
        }
    }

    function triggerUnlock() {
        if (root.unlocking) return
        root.unlocking = true
        exitAnim.restart()
    }

    Connections {
        target: CarbonCore.lockState
        function onRequestUnlock() {
            root.triggerUnlock()
        }
    }

    property bool readyToUnlock: false
    Timer {
        interval: 220
        running: true
        repeat: false
        onTriggered: root.readyToUnlock = true
    }

    // Sync Offset Toast
    property string offsetToastText: ""
    property bool offsetToastVisible: false
    Timer {
        id: toastTimer
        interval: 1400
        onTriggered: root.offsetToastVisible = false
    }
    function showOffsetToast(val) {
        root.offsetToastText = "SYNC: " + (val > 0 ? "+" : "") + val + " ms"
        root.offsetToastVisible = true
        toastTimer.restart()
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_BracketLeft) {
            event.accepted = true
            lyricEngine.syncOffsetMs -= 50
            root.showOffsetToast(lyricEngine.syncOffsetMs)
        } else if (event.key === Qt.Key_BracketRight) {
            event.accepted = true
            lyricEngine.syncOffsetMs += 50
            root.showOffsetToast(lyricEngine.syncOffsetMs)
        } else if (root.readyToUnlock && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space || event.key === Qt.Key_Escape)) {
            event.accepted = true
            root.triggerUnlock()
        }
    }

    MouseArea {
        anchors.fill: parent
        z: 40
        onClicked: {
            root.forceActiveFocus()
        }
    }

    Component.onCompleted: {
        root.forceActiveFocus()
        if (lyricEngine) {
            lyricEngine.syncBaseTimeFromMpris()
        }
        root.syncInitialCluster()
    }

    // ── 4. Reusable 3-Slot Barrel Word Delegate Component ────────────────

    // ── 5. Delegate Pool Management ──────────────────────────────────────
    Item {
        id: stageContainer
        anchors.fill: parent
        z: 2
        visible: (lyricEngine.hasLyrics || root.hasActiveWords) && opacity > 0.005
        opacity: root.enterProgress * Math.max(0.0, 1.0 - root.exitProgress * 2.2)
        scale: (0.94 + 0.06 * root.enterProgress) * (1.0 + root.exitProgress * 0.12)
        transformOrigin: Item.Center
        y: (1.0 - root.enterProgress) * 18

        CairoWordDelegate { root: root; lyricEngine: lyricEngine; id: d0 }
        CairoWordDelegate { root: root; lyricEngine: lyricEngine; id: d1 }
        CairoWordDelegate { root: root; lyricEngine: lyricEngine; id: d2 }
        CairoWordDelegate { root: root; lyricEngine: lyricEngine; id: d3 }
        CairoWordDelegate { root: root; lyricEngine: lyricEngine; id: d4 }
    }

    readonly property var delegates: [d0, d1, d2, d3, d4]
    property int poolPointer: 0

    readonly property bool hasActiveWords: {
        for (var i = 0; i < delegates.length; i++) {
            if (delegates[i].stage >= 0 && delegates[i].stage <= 2) return true
        }
        return false
    }

    function pushNewWord(beat) {
        handleBeatTriggered(beat)
    }

    function handleBeatTriggered(beat) {
        if (!beat) return

        // 1. Strictly shift active delegates by +1 exactly once per token change:
        // Stage 2 -> Stage 3 (exiting top)
        // Stage 1 -> Stage 2 (top row)
        // Stage 0 / -1 -> Stage 1 (middle row)
        // Stage 3 -> Stage 4 (idle pool)
        for (var i = 0; i < delegates.length; i++) {
            var d = delegates[i]
            if (d.stage === 2) {
                d.setStage(3)
            } else if (d.stage === 1) {
                d.setStage(2)
            } else if (d.stage === 0 || d.stage === -1) {
                d.setStage(1)
            } else if (d.stage === 3) {
                d.setStage(4)
            }
        }

        // 2. Pick next delegate from pool
        var nextD = delegates[poolPointer]
        poolPointer = (poolPointer + 1) % delegates.length

        // 3. Set content and spawn smoothly into Stage 0
        nextD.chunkText = beat.text
        nextD.glyphInput = beat.glyph || null
        nextD.glyphMotif = (beat.glyph && beat.glyph.motif) ? beat.glyph.motif : (typeof beat.glyph === "string" ? beat.glyph : "")
        nextD.currentDuration = beat.duration || 1.0
        nextD.chunkStartTime = beat.time || 0.0
        nextD.chunkStartMs = beat.startMs || Math.round(beat.time * 1000)
        nextD.chunkEndMs = beat.endMs || Math.round((beat.time + beat.duration) * 1000)
        nextD.vocalEndMs = beat.vocalEndMs || nextD.chunkEndMs
        nextD.rowWords = beat.rowWords || [{ text: beat.text, startMs: nextD.chunkStartMs, endMs: nextD.vocalEndMs }]

        nextD.spawnAtStage0()
    }

    function handleClearRequested() {
        if (!lyricEngine || !lyricEngine.hasLyrics || !lyricEngine.hasTrack) {
            for (var i = 0; i < delegates.length; i++) {
                var d = delegates[i]
                if (d.stage >= 0 && d.stage <= 2) {
                    d.setStage(3)
                }
            }
        }
    }

    function syncInitialCluster() {
        if (!lyricEngine || !lyricEngine.allWords || lyricEngine.allWords.length === 0) return
        var idx = lyricEngine.currentWordIndex
        if (idx < 0 || idx >= lyricEngine.allWords.length) return

        for (var i = 0; i < delegates.length; i++) {
            delegates[i].setStage(4)
        }

        if (idx >= 2) {
            var w2 = lyricEngine.allWords[idx - 2]
            d2.chunkText = w2.text
            d2.glyphInput = w2.glyph || null
            d2.glyphMotif = (w2.glyph && w2.glyph.motif) ? w2.glyph.motif : (typeof w2.glyph === "string" ? w2.glyph : "")
            d2.currentDuration = w2.duration || 1.0
            d2.chunkStartTime = w2.time || 0.0
            d2.chunkStartMs = w2.startMs || Math.round(w2.time * 1000)
            d2.chunkEndMs = w2.endMs || Math.round((w2.time + w2.duration) * 1000)
            d2.vocalEndMs = w2.vocalEndMs || d2.chunkEndMs
            d2.rowWords = w2.rowWords || [{ text: w2.text, startMs: d2.chunkStartMs, endMs: d2.vocalEndMs }]
            d2.setStage(2)
        }
        if (idx >= 1) {
            var w1 = lyricEngine.allWords[idx - 1]
            d1.chunkText = w1.text
            d1.glyphInput = w1.glyph || null
            d1.glyphMotif = (w1.glyph && w1.glyph.motif) ? w1.glyph.motif : (typeof w1.glyph === "string" ? w1.glyph : "")
            d1.currentDuration = w1.duration || 1.0
            d1.chunkStartTime = w1.time || 0.0
            d1.chunkStartMs = w1.startMs || Math.round(w1.time * 1000)
            d1.chunkEndMs = w1.endMs || Math.round((w1.time + w1.duration) * 1000)
            d1.vocalEndMs = w1.vocalEndMs || d1.chunkEndMs
            d1.rowWords = w1.rowWords || [{ text: w1.text, startMs: d1.chunkStartMs, endMs: d1.vocalEndMs }]
            d1.setStage(1)
        }
        var w0 = lyricEngine.allWords[idx]
        d0.chunkText = w0.text
        d0.glyphInput = w0.glyph || null
        d0.glyphMotif = (w0.glyph && w0.glyph.motif) ? w0.glyph.motif : (typeof w0.glyph === "string" ? w0.glyph : "")
        d0.currentDuration = w0.duration || 1.0
        d0.chunkStartTime = w0.time || 0.0
        d0.chunkStartMs = w0.startMs || Math.round(w0.time * 1000)
        d0.chunkEndMs = w0.endMs || Math.round((w0.time + w0.duration) * 1000)
        d0.vocalEndMs = w0.vocalEndMs || d0.chunkEndMs
        d0.rowWords = w0.rowWords || [{ text: w0.text, startMs: d0.chunkStartMs, endMs: d0.vocalEndMs }]
        d0.setStage(0)

        poolPointer = 3
    }


    // ── 6. Standby Fallback (Zero Chrome when no lyrics active) ───────────
    Item {
        id: standbyFallback
        anchors.centerIn: parent
        z: 1
        visible: !root.hasActiveWords && opacity > 0.005
        opacity: root.hasActiveWords ? 0.0 : (0.88 * root.enterProgress * Math.max(0.0, 1.0 - root.exitProgress * 2.2))
        scale: (0.94 + 0.06 * root.enterProgress) * (1.0 + root.exitProgress * 0.12)
        transformOrigin: Item.Center
        y: (1.0 - root.enterProgress) * 18

        Behavior on opacity { NumberAnimation { duration: 250 } }

        Column {
            anchors.centerIn: parent
            spacing: 14

            CairoGlyph {
                glyphInput: "DHUN_VINYL"
                activeInStage0: true
                glyphColor: root.vibrantPrimary
                anchors.horizontalCenter: parent.horizontalCenter
                width: 72
                height: 72
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: lyricEngine.hasTrack ? (CarbonCore.lyricsService.trackTitle || "STANDBY") : "STANDBY"
                font.family: "Plus Jakarta Sans, Manrope, sans-serif"
                font.weight: Font.ExtraBold
                font.letterSpacing: 4.0
                font.pixelSize: 22
                color: root.vibrantPrimary
                opacity: 0.88
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: lyricEngine.hasTrack ? (CarbonCore.lyricsService.trackArtist || "") : ""
                font.family: "Plus Jakarta Sans, Manrope, sans-serif"
                font.weight: Font.DemiBold
                font.letterSpacing: 2.0
                font.pixelSize: 14
                color: root.inactiveTextColor
                opacity: 0.70
                visible: text.length > 0
            }
        }
    }

    // ── 7. Native GPU Hardware-Accelerated Iris Shockwave Ring ───────────
    Rectangle {
        id: exitApertureRing
        anchors.centerIn: parent
        width: root.irisRadius * 2
        height: width
        radius: width / 2
        color: "transparent"
        border.width: Math.max(0, (1.0 - root.exitProgress) * 4)
        border.color: root.highlightColor
        opacity: Math.sin(Math.min(1.0, root.exitProgress * 1.35) * Math.PI) * 0.85
        visible: root.unlocking && opacity > 0.01
        z: 15
    }

    // ── 8. Sync Offset OSD Toast ──────────────────────────────────────────
    Rectangle {
        id: offsetToastBox
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 36
        width: offsetToastLabel.contentWidth + 32
        height: 38
        radius: 8
        color: "#181a20"
        border.width: 1
        border.color: root.vibrantPrimary
        opacity: root.offsetToastVisible ? 0.94 : 0.0
        visible: opacity > 0.01
        z: 100

        Behavior on opacity { NumberAnimation { duration: 150 } }

        Text {
            id: offsetToastLabel
            anchors.centerIn: parent
            text: root.offsetToastText
            font.family: "Plus Jakarta Sans, Manrope, sans-serif"
            font.weight: Font.Bold
            font.pixelSize: 14
            color: root.vibrantPrimary
        }
    }


    component CairoWordDelegate: Item {
    property var root: null; property var lyricEngine: null
        id: delegateRoot
        width: root.width
        height: 140
        x: (root.width - width) / 2

        property int stage: 4 // -1: pre-entry, 0: active bottom, 1: middle, 2: top, 3: exiting, 4: idle
        property string chunkText: ""
        property var glyphInput: null
        property var glyphMotif: null
        property real currentDuration: 1.0
        property real chunkStartTime: 0.0
        property real chunkStartMs: 0
        property real chunkEndMs: 0
        property real vocalEndMs: 0
        property var rowWords: []
        clip: false


        // Spatial animated properties
        property real stageY: root.cy + 210
        property real stageOpacity: 0.0
        property real stageScaleX: 0.88
        property real stageScaleY: 0.50
        property real stageRotX: 8.0

        property bool enableAnim: true

        y: stageY - height / 2
        opacity: stageOpacity
        visible: stageOpacity > 0.005

        // Transitions: 240ms Easing.OutQuint across all barrel coordinates
        Behavior on stageY {
            enabled: delegateRoot.enableAnim && delegateRoot.stage >= 0
            NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
        }
        Behavior on stageScaleX {
            enabled: delegateRoot.enableAnim && delegateRoot.stage >= 0
            NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
        }
        Behavior on stageScaleY {
            enabled: delegateRoot.enableAnim && delegateRoot.stage >= 0
            NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
        }
        Behavior on stageRotX {
            enabled: delegateRoot.enableAnim && delegateRoot.stage >= 0
            NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
        }
        Behavior on stageOpacity {
            enabled: delegateRoot.enableAnim && delegateRoot.stage >= 0
            NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
        }

        transform: [
            Scale {
                origin.x: delegateRoot.width / 2
                origin.y: delegateRoot.height / 2
                xScale: delegateRoot.stageScaleX
                yScale: delegateRoot.stageScaleY
            },
            Rotation {
                origin.x: delegateRoot.width / 2
                origin.y: delegateRoot.height / 2
                axis { x: 1; y: 0; z: 0 }
                angle: delegateRoot.stageRotX
            }
        ]

        function calcFontSize(txt) {
            var len = (txt || "").length
            if (len > 12) return 86
            if (len > 8) return 102
            return 118
        }

        function spawnAtStage0() {
            enableAnim = false
            stageOpacity = 0.0
            stageY = root.cy + 210
            stageScaleX = 0.88
            stageScaleY = 0.50
            stageRotX = 8.0
            z = 30
            stage = 0
            enableAnim = true
            stageY = root.cy + 105
            stageOpacity = 1.0
            stageScaleX = 1.0
            stageScaleY = 1.0
            stageRotX = 0.0
        }

        function setStage(newStage) {
            stage = newStage
            if (newStage === -1) {
                // Stage -1 (Pre-Entry Spawn: 0ms teleport without downward animation)
                enableAnim = false
                stageOpacity = 0.0
                stageY = root.cy + 210
                stageScaleX = 0.88
                stageScaleY = 0.50
                stageRotX = 8.0
                z = 1
                enableAnim = true
            } else if (newStage === 0) {
                // Stage 0 (Bottom Active Spoken Row: glides up from +210 to +105)
                stageY = root.cy + 105
                stageOpacity = 1.0
                stageScaleX = 1.0
                stageScaleY = 1.0
                stageRotX = 0.0
                z = 30
            } else if (newStage === 1) {
                // Stage 1 (Middle Row — Just Passed)
                stageY = root.cy - 35
                stageOpacity = 0.85
                stageScaleX = 0.82
                stageScaleY = 0.68
                stageRotX = 20.0
                z = 20
            } else if (newStage === 2) {
                // Stage 2 (Top Row — Receding Barrel Edge)
                stageY = root.cy - 135
                stageOpacity = 0.42
                stageScaleX = 0.66
                stageScaleY = 0.44
                stageRotX = 38.0
                z = 10
            } else if (newStage === 3) {
                // Stage 3 (Exiting Top — Crushing Flat)
                stageY = root.cy - 195
                stageOpacity = 0.0
                stageScaleX = 0.54
                stageScaleY = 0.12
                stageRotX = 58.0
                z = 1
            } else {
                // Stage 4 (Idle Pool Dormant)
                enableAnim = false
                stageOpacity = 0.0
                stageY = root.cy + 400
                z = 0
            }
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 24
            clip: false

            // 3-Layer Animated Kinetic Vector Glyph with CurveRenderer
            // Strictly visible only on Stage 0 (hidden on Stage 1 and Stage 2)
            CairoGlyph {
                id: glyphItem
                z: 50
                stage: delegateRoot.stage
                activeInStage0: delegateRoot.stage === 0
                glyphInput: delegateRoot.glyphInput ? delegateRoot.glyphInput : delegateRoot.glyphMotif
                glyphColor: root.vibrantPrimary
                anchors.verticalCenter: parent.verticalCenter
                width: 88
                height: 88
                opacity: (delegateRoot.stage === 0 && hasValidGlyph) ? 1.0 : 0.0
                visible: opacity > 0.01 && hasValidGlyph

                Behavior on opacity {
                    NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                }
            }

            // Word Box: holds the 0.45 translucent glass tape highlight behind the word text
            Item {
                id: wordBox
                anchors.verticalCenter: parent.verticalCenter
                width: wordText.implicitWidth + 52
                height: Math.max(80, wordText.implicitHeight)

                // Translucent Glass Tape highlight block
                Rectangle {
                    id: activeWordHighlight
                    z: -1
                    anchors.centerIn: parent
                    width: wordText.implicitWidth + 52
                    height: wordText.implicitHeight + 14
                    radius: 10
                    color: Qt.rgba(root.vibrantPrimary.r, root.vibrantPrimary.g, root.vibrantPrimary.b, 0.45)
                    border.width: 1.5
                    border.color: Qt.rgba(root.vibrantPrimary.r, root.vibrantPrimary.g, root.vibrantPrimary.b, 0.82)
                    opacity: (delegateRoot.stage === 0) ? 1.0 : 0.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        NumberAnimation { duration: 140; easing.type: Easing.OutQuad }
                    }
                }

                Text {
                    id: wordText
                    anchors.centerIn: parent
                    text: delegateRoot.chunkText
                    font.family: "Plus Jakarta Sans, Manrope, sans-serif"
                    font.weight: Font.ExtraBold
                    font.letterSpacing: -2.8
                    font.pixelSize: delegateRoot.calcFontSize(delegateRoot.chunkText)
                    color: (delegateRoot.stage === 0)
                           ? root.highlightedTextColor
                           : root.inactiveTextColor

                    Behavior on color {
                        ColorAnimation { duration: 90; easing.type: Easing.OutQuad }
                    }
                }
            }
        }
    }
    // === modules/lock/CairoLyricEngine.qml ===
    /**
     * CairoLyricEngine:
     * High-Precision 60fps Kinetic Lyric Timeline Engine for Carbon // Cairo.
     *
     * Implements:
     *   - 60fps interpolated audio clock with MPRIS D-Bus drift-nudging & seek snapping.
     *   - Live keyboard sync offset (default -120ms lead compensation).
     *   - Enhanced word-level LRC parser (<mm:ss.xx> or [mm:ss.xx]).
     *   - Syllable-clamped vocal window cadence (fixes slow-motion instrumental stretching).
     *   - Holds final word calmly in Stage 0 across instrumental gaps.
     *   - Structured 1-to-2 word rows with per-word startMs/endMs tokens for single-word highlighting.
     */
    component CairoLyricEngine: Item {
        id: root

        readonly property bool isPlaying: CarbonCore.lyricsService.isPlaying
        readonly property bool hasTrack: CarbonCore.lyricsService.hasTrack
        readonly property real currentPosition: CarbonCore.lyricsService.currentPosition

        // ── 1. Live Wall-Clock + MPRIS Sync Engine ──────────────────────────────
        property double songEpochMs: 0
        property real livePositionMs: 0
        property real lastRawMprisPosMs: -1
        property int syncOffsetMs: 0 // Neutral 0ms sync
        readonly property int visualLeadMs: CarbonCore.cairoLyricsService.hasRichWords ? 120 : 100 // Calibrated 120ms lead compensation for audio driver latency & snappy on-beat delivery

        readonly property real effectivePositionMs: Math.max(0, root.livePositionMs + root.visualLeadMs - root.syncOffsetMs)
        readonly property real effectivePositionSec: root.effectivePositionMs / 1000.0

        function syncBaseTimeFromMpris() {
            var mprisSec = CarbonCore.lyricsService.currentPosition
            var posMs = (mprisSec && !isNaN(mprisSec) && mprisSec >= 0) ? (mprisSec * 1000.0) : 0
            root.songEpochMs = Date.now() - posMs
            root.lastRawMprisPosMs = posMs
            root.livePositionMs = posMs
            root.updateSync()
        }

        function resetPlaybackClock() {
            root.syncBaseTimeFromMpris()
        }

        Connections {
            target: CarbonCore.lyricsService
            function onCurrentPositionChanged() {
                var mprisMs = CarbonCore.lyricsService.currentPosition * 1000.0
                if (mprisMs >= 0) {
                    var diff = Math.abs(root.livePositionMs - mprisMs)
                    // If clock drifts more than 160ms or epoch not set, smoothly snap to media player
                    if (diff > 160 || root.songEpochMs <= 0) {
                        root.songEpochMs = Date.now() - mprisMs
                        root.livePositionMs = mprisMs
                        root.updateSync()
                    }
                }
            }
            function onIsPlayingChanged() {
                root.syncBaseTimeFromMpris()
            }
        }

        // 16ms Live Playback Timer (60 FPS): Pure Date.now() wall-clock stopwatch.
        // NEVER queries activePlayer.position over D-Bus inside this loop to prevent freezing!
        Timer {
            id: playbackTimer
            interval: 16
            repeat: true
            running: true
            onTriggered: {
                var activePlayer = CarbonCore.lyricsService.activePlayer
                var isPlaying = root.isPlaying || !activePlayer || activePlayer.playbackState === MprisPlaybackState.Playing || activePlayer.isPlaying !== false
                if (root.songEpochMs > 0 && isPlaying) {
                    root.livePositionMs = Math.max(0, Date.now() - root.songEpochMs)
                }
                root.updateSync()
            }
        }

        // ── 2. Lyric Data & Timeline Storage ───────────────────────────────────
        property var allWords: []
        readonly property bool hasLyrics: allWords.length > 0 && hasTrack

        property var row0Word: null
        property var row1Word: null
        property var row2Word: null
        property int clusterSize: 0

        property int currentWordIndex: -1
        property int currentTokenIndex: -1
        property real lastTokenStepTimeMs: 0
        property var activeBeat: null

        signal beatTriggered(var beatData)
        signal clearRequested()

        function sanitizeLineTokens(tokens) {
            if (!tokens || tokens.length === 0) return [];

            // 1. Deduplicate consecutive identical ad-lib echoes within < 350ms
            var deduped = [];
            for (var i = 0; i < tokens.length; i++) {
                var cur = tokens[i];
                if (deduped.length > 0) {
                    var prev = deduped[deduped.length - 1];
                    var cleanCur = (cur.word || "").trim().toLowerCase();
                    var cleanPrev = (prev.word || "").trim().toLowerCase();
                    if (cleanCur.length > 0 && cleanCur === cleanPrev && (cur.startMs - prev.endMs) < 350) {
                        prev.endMs = Math.max(prev.endMs, cur.endMs);
                        prev.vocalEndMs = Math.max(prev.vocalEndMs || prev.endMs, cur.vocalEndMs || cur.endMs);
                        continue;
                    }
                }
                deduped.push(cur);
            }

            // 2. Enforce minimum 60ms duration per token and shift subsequent tokens on same line
            for (var k = 0; k < deduped.length; k++) {
                var tok = deduped[k];
                tok.endMs = Math.max(tok.startMs + 60, tok.endMs);
                tok.vocalEndMs = Math.max(tok.startMs + 60, tok.vocalEndMs || tok.endMs);
                if (k + 1 < deduped.length) {
                    var nextTok = deduped[k + 1];
                    if (nextTok.startMs < tok.startMs + 60) {
                        var shiftMs = (tok.startMs + 60) - nextTok.startMs;
                        nextTok.startMs += shiftMs;
                        nextTok.endMs += shiftMs;
                        if (nextTok.vocalEndMs) nextTok.vocalEndMs += shiftMs;
                    }
                }
            }

            return deduped;
        }

        function tokenizeLineToSingleWords(lineText, lineStartMs, nextLineStartMs) {
            var rawTokens = lineText.trim().split(/\s+/).filter(function(w) { return w.length > 0; });
            if (rawTokens.length === 0) return [];

            var rawGapMs = Math.max(350, nextLineStartMs - lineStartMs);
            // Spread the words across 92% of the line gap (up to 460ms per word) for a relaxed, natural pace
            var activeWindowMs = Math.min(rawGapMs * 0.92, rawTokens.length * 460);

            var weights = [];
            var totalWeight = 0;
            for (var i = 0; i < rawTokens.length; i++) {
                var token = rawTokens[i];
                var cleanLen = token.replace(/[^a-zA-Z0-9\u0900-\u097F]/g, "").length;
                var w = Math.max(1.0, Math.pow(cleanLen, 0.5));
                if (/[,;\-\u2014\?\!]$|\.\.$/.test(token)) {
                    w *= 2.2; // Hold 2.2x longer on comma/breath pauses
                }
                weights.push(w);
                totalWeight += w;
            }

            var result = [];
            var cursorMs = lineStartMs;
            for (var j = 0; j < rawTokens.length; j++) {
                var durMs = (weights[j] / totalWeight) * activeWindowMs;
                var isLast = (j === rawTokens.length - 1);
                result.push({
                    word: rawTokens[j],
                    startMs: Math.round(cursorMs),
                    endMs: isLast ? Math.round(nextLineStartMs) : Math.round(cursorMs + durMs),
                    vocalEndMs: isLast ? Math.round(nextLineStartMs) : Math.round(cursorMs + durMs)
                });
                cursorMs += durMs;
            }
            return root.sanitizeLineTokens(result);
        }

        readonly property var leadGlueWords: new Set([
            // English Pronouns, Prepositions, Auxiliaries & Contractions
            "i", "im", "i'm", "ive", "i've", "id", "i'd", "ill", "i'll",
            "you", "youre", "you're", "youve", "you've", "youd", "you'd", "your",
            "he", "hes", "he's", "his", "she", "shes", "she's", "her",
            "we", "were", "we're", "weve", "we've", "we'll", "our",
            "they", "theyre", "they're", "their", "them", "it", "its", "it's",
            "my", "me", "mine", "us", "who", "what", "whats", "what's", "that", "thats", "that's", "this", "these", "those",
            "in", "on", "at", "to", "for", "with", "from", "by", "of", "out", "up", "down", "into", "over", "under", "through",
            "a", "an", "the", "some", "all", "no", "not", "noo", "nah", "oh", "ooh", "ah", "yeah", "yea", "yo", "hey", "ay", "ayy",
            "is", "are", "was", "were", "be", "been", "am", "do", "dont", "don't", "does", "did", "didnt", "didn't",
            "can", "cant", "can't", "could", "will", "wont", "won't", "would", "should", "may", "might", "must",
            "got", "get", "gonna", "gon", "wanna", "wana", "gotta", "lemme", "gimme", "outta", "kinda", "sorta", "tryna",
            "so", "if", "or", "and", "but", "cuz", "cause", "'cause", "cos", "just", "only", "even", "still", "too", "very", "real",
            "when", "where", "why", "how", "now", "then", "here", "there", "every", "each", "another",

            // Hinglish & Punjabi Pronouns, Connectors & Starters
            "tu", "tera", "tere", "teri", "tujhe", "tujhko", "tuhada", "tuhadi", "tenu", "tainu", "tusi",
            "mai", "main", "mera", "mere", "meri", "mujhe", "mujhko", "menu", "mainu", "asi", "assi", "sada", "sade", "sadi", "apna", "apne", "apni",
            "wo", "woh", "o", "oh", "ohda", "ohde", "ohdi", "ohnu", "us", "uska", "uske", "uski", "un", "unka", "unke",
            "ye", "yeh", "eh", "is", "iska", "iske", "iski", "in", "inka",
            "kaun", "kon", "kya", "ki", "kyu", "kyun", "kive", "kiven", "kithe", "kado", "kadon", "koi", "kuch", "kuj", "kujh", "sab", "saare", "sare",
            "ek", "ik", "ikk", "do", "har", "ikalla", "kalla", "kalli",
            "jo", "jiska", "jiske", "jehda", "jehdi", "jehde", "jido", "jadon", "jad", "je", "agar", "par", "lekin", "magar", "phir", "fir", "fer",
            "na", "nahi", "nhi", "nai", "naa", "mat", "bina", "bin", "baaj", "baajo",
            "bhi", "vi", "ve", "ni", "oe", "oye", "haan", "han", "ji", "bas", "hun", "ab", "abhi", "ajj", "aaj", "kal", "roz",
            "थोड़ा", "मेरा", "तेरा", "मैं", "तू", "हम", "वो", "ये", "क्या", "क्यों", "ना", "नहीं", "एक", "हर", "जो", "अब"
        ])

        readonly property var trailGlueWords: new Set([
            // Short trailing auxiliaries, postpositions & particles that sound natural glued to the word before them
            "is", "it", "in", "on", "up", "out", "off", "me", "you", "us", "em", "'em", "now", "too", "so", "no",
            "hai", "hain", "ho", "hoon", "hu", "tha", "the", "thi", "ga", "ge", "gi",
            "si", "siga", "sigi", "ne", "nu", "te", "to", "ton", "ch", "vich", "ich", "de", "da", "di", "ke", "ka", "ki", "ko", "se", "me", "mein", "pe", "par",
            "na", "ni", "vi", "bhi", "hi", "toh", "ta", "tan", "ja", "jaa", "le", "la", "de", "kar", "kr", "reh", "raha", "rahi", "rahe", "gaya", "gayi", "gaye",
            "है", "हैं", "हो", "था", "थी", "थे", "से", "को", "में", "पर", "के", "का", "की", "भी", "ही", "ना", "तो", "जा", "ले"
        ])

        function mixSingleAndDoubleWords(wordTokens) {
            var LEAD_GLUE_WORDS = root.leadGlueWords;
            var TRAIL_GLUE_WORDS = root.trailGlueWords;
            var mixed = [];
            var i = 0;
            while (i < wordTokens.length) {
                var curr = wordTokens[i];
                var next = (i + 1 < wordTokens.length) ? wordTokens[i + 1] : null;

                if (!next) {
                    mixed.push(curr);
                    break;
                }

                var cleanCurr = (curr.word || "").toLowerCase().replace(/[^a-z0-9'\u0900-\u097F]/g, "");
                var cleanNext = (next.word || "").toLowerCase().replace(/[^a-z0-9'\u0900-\u097F]/g, "");

                var hasPausePunct = /[,;\-\u2014\?\!]$|\.\.$/.test((curr.word || "").trim());
                var timeGapBetweenWords = next.startMs - curr.endMs;
                var combinedLen = cleanCurr.replace(/'/g, "").length + cleanNext.replace(/'/g, "").length;

                var isLeadGlue = LEAD_GLUE_WORDS.has(cleanCurr);
                var isTrailGlue = TRAIL_GLUE_WORDS.has(cleanNext);
                // Rhythm variety hash so even two short 4-letter non-glue words occasionally pair up (~45% of the time):
                var firstChar = (cleanCurr && cleanCurr.length > 0) ? cleanCurr.charCodeAt(0) : 0;
                var rhythmMix = (combinedLen <= 8) && (((firstChar * 37 + i * 19) % 100) < 45);

                // Pair them if there's no comma pause, no long vocal silence (>220ms) between them, and combined length fits cleanly:
                var maxAllowedChars = (isLeadGlue || isTrailGlue) ? 11 : 8;
                var shouldPair = !hasPausePunct && (timeGapBetweenWords <= 220) && (combinedLen <= maxAllowedChars) && (isLeadGlue || isTrailGlue || rhythmMix);

                if (shouldPair) {
                    mixed.push({
                        word: curr.word.trim() + " " + next.word.trim(),
                        startMs: curr.startMs,
                        endMs: next.endMs,
                        vocalEndMs: next.vocalEndMs || next.endMs
                    });
                    i += 2;
                } else {
                    mixed.push(curr);
                    i += 1;
                }
            }
            return mixed;
        }

        function processLyrics() {
            var rawLines = (CarbonCore.cairoLyricsService.lines && CarbonCore.cairoLyricsService.lines.length > 0)
                            ? CarbonCore.cairoLyricsService.lines
                            : (CarbonCore.lyricsService.lines || [])
            if (!rawLines || rawLines.length === 0) {
                root.allWords = []
                root.row0Word = null
                root.row1Word = null
                root.row2Word = null
                root.clusterSize = 0
                root.currentWordIndex = -1
                root.activeBeat = null
                root.clearRequested()
                return
            }

            var wordsList = []

            for (var i = 0; i < rawLines.length; i++) {
                var cur = rawLines[i]
                var lineStartMs = (cur.time > 10000) ? Math.round(cur.time) : Math.round(cur.time * 1000)
                var nextTime = (i + 1 < rawLines.length) ? rawLines[i + 1].time : 0
                var nextLineStartMs = (nextTime > 0)
                    ? ((nextTime > 10000) ? Math.round(nextTime) : Math.round(nextTime * 1000))
                    : (lineStartMs + 6000)

                // A. Check for rich word-level timestamps (enhanced LRC)
                if (cur.words && cur.words.length > 0) {
                    var rawWordTokens = []
                    for (var w = 0; w < cur.words.length; w++) {
                        var cw = cur.words[w]
                        var wTime = cw.time
                        var wStart = (wTime > 10000) ? Math.round(wTime) : Math.round(wTime * 1000)
                        var isLastWord = (w === cur.words.length - 1)
                        var nextWTime = !isLastWord ? cur.words[w + 1].time : 0
                        var nextWStart = !isLastWord
                            ? ((nextWTime > 10000) ? Math.round(nextWTime) : Math.round(nextWTime * 1000))
                            : nextLineStartMs
                        var wDurMs = (cw.dur !== undefined && cw.dur > 0)
                            ? ((cw.dur > 100) ? Math.round(cw.dur) : Math.round(cw.dur * 1000))
                            : Math.max(120, nextWStart - wStart)
                        var vocalEnd = wStart + wDurMs

                        rawWordTokens.push({
                            word: cw.text,
                            startMs: wStart,
                            endMs: nextWStart,
                            vocalEndMs: vocalEnd
                        })
                    }

                    var cleanTokensA = root.sanitizeLineTokens(rawWordTokens)
                    var mixedTokensA = root.sanitizeLineTokens(root.mixSingleAndDoubleWords(cleanTokensA))
                    for (var ma = 0; ma < mixedTokensA.length; ma++) {
                        var mItemA = mixedTokensA[ma]
                        var vEndA = mItemA.vocalEndMs || mItemA.endMs
                        wordsList.push({
                            id: i + "_" + ma,
                            text: mItemA.word,
                            glyph: CarbonCore.glyphMap.lookupGlyph(mItemA.word) || (function(txt) {
                                var p = txt.trim().split(/\s+/)
                                for (var k = 0; k < p.length; k++) {
                                    var g = CarbonCore.glyphMap.lookupGlyph(p[k])
                                    if (g) return g
                                }
                                return ""
                            })(mItemA.word),
                            time: mItemA.startMs / 1000.0,
                            startMs: mItemA.startMs,
                            endMs: mItemA.endMs,
                            vocalEndMs: vEndA,
                            duration: (mItemA.endMs - mItemA.startMs) / 1000.0,
                            lineIndex: i,
                            chunkIndex: ma,
                            rowWords: [{ text: mItemA.word, startMs: mItemA.startMs, endMs: vEndA }]
                        })
                    }
                } else {
                    // B. Pure 1-to-2 Word Architecture (Standard .lrc Lines)
                    var singleWords = root.tokenizeLineToSingleWords(cur.text, lineStartMs, nextLineStartMs)
                    if (singleWords.length === 0) continue

                    var mixedTokensB = root.sanitizeLineTokens(root.mixSingleAndDoubleWords(singleWords))
                    for (var mb = 0; mb < mixedTokensB.length; mb++) {
                        var mItemB = mixedTokensB[mb]
                        var vEndB = mItemB.vocalEndMs || mItemB.endMs
                        wordsList.push({
                            id: i + "_" + mb,
                            text: mItemB.word,
                            glyph: CarbonCore.glyphMap.lookupGlyph(mItemB.word) || (function(txt) {
                                var p = txt.trim().split(/\s+/)
                                for (var k = 0; k < p.length; k++) {
                                    var g = CarbonCore.glyphMap.lookupGlyph(p[k])
                                    if (g) return g
                                }
                                return ""
                            })(mItemB.word),
                            time: mItemB.startMs / 1000.0,
                            startMs: mItemB.startMs,
                            endMs: mItemB.endMs,
                            vocalEndMs: vEndB,
                            duration: (mItemB.endMs - mItemB.startMs) / 1000.0,
                            lineIndex: i,
                            chunkIndex: mb,
                            rowWords: [{ text: mItemB.word, startMs: mItemB.startMs, endMs: vEndB }]
                        })
                    }
                }
            }

            root.allWords = wordsList.sort(function(a, b) { return a.startMs - b.startMs })

            // Mandatory Rhythm Fallback (Every 2nd/3rd row MUST display a glyph):
            var ROTATING_FALLBACKS = [
                "JAAN_SPARKLE", "NOOR_COMET", "NASHA_PORTAL", "ISHQ_HEART"
            ]
            var fallbackIdx = 0
            var wordsSinceLastGlyph = 0

            for (var b = 0; b < root.allWords.length; b++) {
                var item = root.allWords[b]
                var hasG = item.glyph && ((typeof item.glyph === "object" && item.glyph.corePath) || (typeof item.glyph === "string" && item.glyph.length > 0))
                if (hasG) {
                    wordsSinceLastGlyph = 0
                } else {
                    wordsSinceLastGlyph++
                    if (wordsSinceLastGlyph >= 2) {
                        var fMotif = ROTATING_FALLBACKS[fallbackIdx % ROTATING_FALLBACKS.length]
                        fallbackIdx++
                        item.glyph = CarbonCore.glyphMap.getGlyphObject(fMotif) || fMotif
                        wordsSinceLastGlyph = 0
                    }
                }
            }

            root.updateSync()
        }

        Connections {
            target: CarbonCore.cairoLyricsService
            function onLinesChanged() {
                root.processLyrics()
            }
        }

        Connections {
            target: CarbonCore.lyricsService
            function onLinesChanged() {
                if (!CarbonCore.cairoLyricsService.lines || CarbonCore.cairoLyricsService.lines.length === 0) {
                    root.processLyrics()
                }
            }
            function onTrackTitleChanged() {
                root.syncBaseTimeFromMpris()
                root.processLyrics()
            }
        }

        // ── 3. Update Sync & Beat Triggering ───────────────────────────────────
        function updateSync() {
            if (!root.allWords || root.allWords.length === 0) {
                root.row0Word = null
                root.row1Word = null
                root.row2Word = null
                root.clusterSize = 0
                root.currentTokenIndex = -1
                root.currentWordIndex = -1
                root.activeBeat = null
                root.clearRequested()
                return
            }

            var livePosMs = root.livePositionMs
            var effectivePos = root.effectivePositionMs

            if (effectivePos < root.allWords[0].startMs) {
                // Before the song's first lyric: hold calmly, never wipe the stage
                return
            }

            var targetIndex = -1
            for (var i = 0; i < root.allWords.length; i++) {
                if (root.allWords[i].startMs <= effectivePos) {
                    targetIndex = i
                } else {
                    break
                }
            }

            if (targetIndex < 0) {
                return
            }

            if (targetIndex !== root.currentTokenIndex) {
                var nextStep = targetIndex

                root.lastTokenStepTimeMs = Date.now()
                root.currentTokenIndex = nextStep
                root.currentWordIndex = nextStep

                var newWord = root.allWords[nextStep]
                root.activeBeat = newWord

                var isNewPhrase = false
                if (nextStep === 0) {
                    isNewPhrase = true
                } else if (root.row2Word) {
                    var gap = newWord.startMs - root.row2Word.endMs
                    if (gap > 2000 || (newWord.lineIndex !== root.row2Word.lineIndex && gap > 1200)) {
                        isNewPhrase = true
                    }
                }

                if (isNewPhrase || root.clusterSize === 0) {
                    root.row0Word = null
                    root.row1Word = null
                    root.row2Word = newWord
                    root.clusterSize = 1
                } else if (root.clusterSize === 1) {
                    root.row0Word = null
                    root.row1Word = root.row2Word
                    root.row2Word = newWord
                    root.clusterSize = 2
                } else {
                    root.row0Word = root.row1Word
                    root.row1Word = root.row2Word
                    root.row2Word = newWord
                    root.clusterSize = 3
                }

                root.beatTriggered(newWord)
            }
        }

        Component.onCompleted: {
            root.resetPlaybackClock()
            root.processLyrics()
        }
    }
    // === modules/lock/CairoBorderGlow.qml ===
    /**
     * CairoBorderGlow.qml:
     * ReactBits Border Glow (https://reactbits.dev/components/border-glow)
     * Adapted for Cairo Standby / Lockscreen:
     * - Always visible on the screen border at all times (continuous perimeter sweep, zero hover dependency).
     * - Multi-tier chromatic mesh glow using Google Material 3 tokens (primary, secondary, tertiary).
     * - Intense white-hot travelling spotlight core + soft chromatic dispersion halo.
     * - Layered inward occluders ensuring smooth falloff and pure OLED #000000 stage center.
     * - Completely decoupled from lyrics (no beat blinks or flash triggers).
     */
    component CairoBorderGlow: Item {
        id: root
        anchors.fill: parent

        readonly property color primaryColor: CarbonCore.theme.m3primary || CarbonCore.theme.accent || "#a1c9fd"
        readonly property color secondaryColor: CarbonCore.theme.m3secondary || CarbonCore.theme.accentLit || CarbonCore.theme.accent || "#d7bde4"
        readonly property color tertiaryColor: CarbonCore.theme.m3tertiary || CarbonCore.theme.accent || "#bbc7db"

        // Continuous 8000ms perimeter traveling loop
        property real sweepProgress: 0.0
        NumberAnimation on sweepProgress {
            from: 0.0
            to: 1.0
            duration: 8000
            loops: Animation.Infinite
            easing.type: Easing.Linear
        }

        readonly property real m: 8
        readonly property real w: Math.max(100, root.width - 2 * m)
        readonly property real h: Math.max(100, root.height - 2 * m)
        readonly property real perimeter: 2 * (w + h)

        readonly property real spotX: {
            var d = root.sweepProgress * root.perimeter
            if (d <= w) return m + d
            if (d <= w + h) return m + w
            if (d <= 2 * w + h) return m + w - (d - (w + h))
            return m
        }

        readonly property real spotY: {
            var d = root.sweepProgress * root.perimeter
            if (d <= w) return m
            if (d <= w + h) return m + (d - w)
            if (d <= 2 * w + h) return m + h
            return m + h - (d - (2 * w + h))
        }

        // 1. Traveling ReactBits Mesh Glow Spotlights at (spotX, spotY)
        Item {
            x: root.spotX
            y: root.spotY
            width: 1
            height: 1

            // Broad outer chromatic mesh halo (500px wide)
            Shape {
                anchors.centerIn: parent
                width: 500
                height: 500
                preferredRendererType: Shape.GeometryRenderer

                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillGradient: RadialGradient {
                        centerX: 250; centerY: 250; centerRadius: 250
                        focalX: 250; focalY: 250; focalRadius: 0
                        GradientStop { position: 0.00; color: Qt.rgba(root.primaryColor.r, root.primaryColor.g, root.primaryColor.b, 0.94) }
                        GradientStop { position: 0.22; color: Qt.rgba(root.secondaryColor.r, root.secondaryColor.g, root.secondaryColor.b, 0.70) }
                        GradientStop { position: 0.50; color: Qt.rgba(root.primaryColor.r, root.primaryColor.g, root.primaryColor.b, 0.35) }
                        GradientStop { position: 0.80; color: Qt.rgba(root.tertiaryColor.r, root.tertiaryColor.g, root.tertiaryColor.b, 0.10) }
                        GradientStop { position: 1.00; color: "transparent" }
                    }
                    startX: 0; startY: 0
                    PathLine { x: 500; y: 0 }
                    PathLine { x: 500; y: 500 }
                    PathLine { x: 0; y: 500 }
                    PathLine { x: 0; y: 0 }
                }
            }

            // Core intense white-hot beam (160px wide)
            Shape {
                anchors.centerIn: parent
                width: 160
                height: 160
                preferredRendererType: Shape.GeometryRenderer

                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillGradient: RadialGradient {
                        centerX: 80; centerY: 80; centerRadius: 80
                        focalX: 80; focalY: 80; focalRadius: 0
                        GradientStop { position: 0.00; color: "#ffffff" }
                        GradientStop { position: 0.35; color: "#f5ffffff" }
                        GradientStop { position: 0.65; color: Qt.rgba(root.primaryColor.r, root.primaryColor.g, root.primaryColor.b, 0.75) }
                        GradientStop { position: 1.00; color: "transparent" }
                    }
                    startX: 0; startY: 0
                    PathLine { x: 160; y: 0 }
                    PathLine { x: 160; y: 160 }
                    PathLine { x: 0; y: 160 }
                    PathLine { x: 0; y: 0 }
                }
            }
        }

        // 2. Soft Inward Occluders: Blends the glow smoothly into the pure OLED black center
        // Outer falloff ring
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.m + 8
            radius: 14
            color: "transparent"
            border.width: 10
            border.color: "#000000"
            opacity: 0.45
        }

        // Middle falloff ring
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.m + 16
            radius: 12
            color: "transparent"
            border.width: 12
            border.color: "#000000"
            opacity: 0.80
        }

        // Inner solid black canvas
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.m + 26
            radius: 10
            color: "#000000"
        }

        // 3. Crisp Rounded Outer Border Stroke (Always clearly visible around the screen)
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.m
            radius: 16
            color: "transparent"
            border.width: 2.0
            border.color: root.primaryColor
            opacity: 0.65
        }

        // Ambient soft inner border
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.m + 1
            radius: 15
            color: "transparent"
            border.width: 4
            border.color: root.primaryColor
            opacity: 0.30
        }
    }
    // === modules/lock/CairoGlyph.qml ===
    /**
     * CairoGlyph.qml:
     * 3-Layer Animated Kinetic Vector Glyph Assembly for Carbon // Cairo.
     * Evaluates 24x24 PathSvg geometry mathematically across native bounds.
     * Seamlessly accepts both 3-layer kinetic objects and string keys / SVG paths.
     *
     * Layers:
     *   - Soft Radial Ambient Glow
     *   - Layer A: Translucent Rotating/Breathing Halo (Counter-Motion)
     *   - Layer B: Sculpted Hero Core (100% Opacity, Bright Accent)
     *   - Layer C: Active Micro-Motion Satellites (92% Specular White-Tinted Accent)
     */
    component CairoGlyph: Item {
        id: glyphRoot
        width: 88
        height: 88

        // Accept whatever property name CairoStage.qml uses (glyphInput, glyphData, glyphPath, pathData, iconPath, motif):
        property var glyphInput: null
        property string glyphPath: ""
        property string iconPath: ""
        property string motif: ""
        property var glyphData: null

        // Bound from parent delegate in CairoStage.qml or standalone:
        property int stage: -1
        property bool activeInStage0: stage === 0

        property color glyphColor: CarbonCore.theme.m3primary || CarbonCore.theme.accent || "#ff7b3a"
        property color accentColor: glyphColor // Bound to live Matugen primary

        // Gracefully resolve 3-layer definition object from explicit input, motif lookup, or fallback:
        readonly property var resolved: {
            var raw = glyphInput ? glyphInput : (glyphData ? glyphData : (motif !== "" ? motif : (glyphPath !== "" ? glyphPath : iconPath)));
            if (!raw) return { corePath: "", haloPath: "", satPath: "", animType: "pulse" };
            if (typeof raw === "string") {
                // If passed raw SVG path ("M12..."):
                if (raw.indexOf("M") === 0) {
                    return { corePath: raw, haloPath: raw, satPath: "", animType: "pulse" };
                }
                // If passed a string key (e.g. "ISHQ_HEART", "suit", "billo"):
                var obj = CarbonCore.glyphMap.getGlyphObject(raw) || CarbonCore.glyphMap.lookupGlyph(raw);
                if (obj) {
                    return {
                        corePath: obj.corePath || "",
                        haloPath: obj.haloPath || obj.corePath || "",
                        satPath:  obj.satPath  || "",
                        animType: obj.animType || "pulse"
                    };
                }
                return { corePath: "", haloPath: "", satPath: "", animType: "pulse" };
            }
            if (typeof raw === "object") {
                return {
                    corePath: raw.corePath || raw.path || "",
                    haloPath: raw.haloPath || raw.corePath || "",
                    satPath:  raw.satPath  || "",
                    animType: raw.animType || "pulse"
                };
            }
            return { corePath: "", haloPath: "", satPath: "", animType: "pulse" };
        }

        readonly property var activeGlyphData: resolved
        readonly property bool hasValidGlyph: (resolved.corePath || "").length > 0

        opacity: activeInStage0 && hasValidGlyph ? 1.0 : 0.0
        visible: opacity > 0.01 && hasValidGlyph
        Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }

        // Elastic Entry Spring Pop when word lands in Stage 0:
        scale: activeInStage0 ? 1.0 : 0.32
        rotation: activeInStage0 ? 0 : -15
        Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.85 } }
        Behavior on rotation { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

        // Continuous 60fps internal phase driver (0.0 -> 2*PI) while visible:
        property real phase: 0.0
        NumberAnimation on phase {
            from: 0
            to: Math.PI * 2
            duration: 2400
            loops: Animation.Infinite
            running: glyphRoot.visible
        }

        // Soft radial ambient glow behind the 3 layers:
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.78
            height: parent.height * 0.78
            radius: width / 2
            color: Qt.rgba(glyphRoot.accentColor.r, glyphRoot.accentColor.g, glyphRoot.accentColor.b, 0.16)
            scale: 1.0 + 0.08 * Math.sin(glyphRoot.phase)
        }

        // LAYER A: Back Ambient Halo / Secondary Wave (28-30% Opacity, Counter-Motion)
        Shape {
            id: haloLayer
            width: 24
            height: 24
            anchors.centerIn: parent
            preferredRendererType: Shape.GeometryRenderer
            opacity: 0.30
            visible: (glyphRoot.resolved.haloPath || "").length > 0
            rotation: glyphRoot.resolved.animType === "spin" ? -(glyphRoot.phase * 180 / Math.PI)
                    : (glyphRoot.resolved.animType === "sway" ? Math.sin(glyphRoot.phase) * 9 : 0)
            scale: (glyphRoot.width / 24.0) * (1.0 + 0.06 * Math.cos(glyphRoot.phase))
            transformOrigin: Item.Center

            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillColor: glyphRoot.accentColor
                fillRule: ShapePath.OddEvenFill
                PathSvg { path: glyphRoot.resolved.haloPath || "" }
            }
        }

        // LAYER B: Sculpted Hero Core (100% Opacity, Bright Lighter Accent)
        Shape {
            id: coreLayer
            width: 24
            height: 24
            anchors.centerIn: parent
            preferredRendererType: Shape.GeometryRenderer
            rotation: glyphRoot.resolved.animType === "spin" ? (glyphRoot.phase * 180 / Math.PI) : 0
            scale: (glyphRoot.width / 24.0) * (glyphRoot.resolved.animType === "pulse" ? (1.0 + 0.08 * Math.abs(Math.sin(glyphRoot.phase * 1.5))) : 1.0)
            transformOrigin: Item.Center

            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillColor: Qt.lighter(glyphRoot.accentColor, 1.28)
                fillRule: ShapePath.OddEvenFill
                PathSvg { path: glyphRoot.resolved.corePath || "" }
            }
        }

        // LAYER C: Active Micro-Motion Satellites (92% Specular White-Tinted Accent)
        Shape {
            id: satelliteLayer
            width: 24
            height: 24
            anchors.centerIn: parent
            preferredRendererType: Shape.GeometryRenderer
            opacity: 0.92
            visible: (glyphRoot.resolved.satPath || "").length > 0
            scale: glyphRoot.width / 24.0
            transformOrigin: Item.Center

            // Dynamic micro-motion offsets by animType:
            transform: Translate {
                x: glyphRoot.resolved.animType === "scan" ? Math.sin(glyphRoot.phase) * 9.0
                 : (glyphRoot.resolved.animType === "orbit" ? Math.cos(glyphRoot.phase) * 5.0 : 0)
                y: glyphRoot.resolved.animType === "float" ? -Math.abs(Math.sin(glyphRoot.phase)) * 10.0
                 : (glyphRoot.resolved.animType === "orbit" ? Math.sin(glyphRoot.phase) * 5.0 : 0)
            }

            ShapePath {
                strokeWidth: -1
                strokeColor: "transparent"
                fillColor: Qt.lighter(glyphRoot.accentColor, 1.65)
                fillRule: ShapePath.OddEvenFill
                PathSvg { path: glyphRoot.resolved.satPath || "" }
            }
        }
    }
}
