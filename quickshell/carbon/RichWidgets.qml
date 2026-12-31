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


    // === components/Cairo.qml ===
    /**
     * Cairo.qml:
     * High-performance Hybrid Kinetic Lyric Engine for Carbon Shell.
     * Powered by the Rust cairo-engine backend (dual LRCLIB/Netease waterfall),
     * native hardware MPRIS clock sync with pre-fire calibration, buttery fluid
     * vertical scrolling, and depth-of-field 3D blur aesthetics.
     */
    component Cairo: Item {
        id: root

        property bool isSynced: false

        // Negative values trigger the animation early (e.g., -250 means trigger 250ms before the actual timestamp)
        property int syncOffsetMs: -250

        // Native MPRIS Player Resolution
        readonly property var playersList: (Mpris.players && Mpris.players.values !== undefined) ? Mpris.players.values : (Mpris.players || [])
        readonly property var primaryPlayer: (playersList && playersList.length > 0) ? playersList[0] : null

        // Native MPRIS Clock Binding in milliseconds (Hardware-accurate, zero timer drift)
        property int currentAudioMs: {
            if (!primaryPlayer || primaryPlayer.position === undefined) return 0
            var pos = primaryPlayer.position
            if (pos > 100000) return Math.floor(pos / 1000)
            if (pos > 5000) return Math.floor(pos)
            return Math.floor(pos * 1000)
        }

        // ── 1. The Rust Engine Pipe ─────────────────────────────────────────────
        ListModel {
            id: cairoModel
        }

        Process {
            id: cairoEngineProc
            command: [
                "sh", "-c",
                "if command -v cairo-engine >/dev/null 2>&1; then exec cairo-engine; elif [ -x \"$HOME/.local/bin/cairo-engine\" ]; then exec \"$HOME/.local/bin/cairo-engine\"; elif [ -x \"$HOME/.cargo/bin/cairo-engine\" ]; then exec \"$HOME/.cargo/bin/cairo-engine\"; else exec cairo-engine; fi"
            ]
            running: true

            stdout: SplitParser {
                splitMarker: "\n"
                onRead: function(line) {
                    var raw = (line || "").trim()
                    if (!raw) return
                    try {
                        var msg = JSON.parse(raw)
                        if (!msg) return
                        root.isSynced = Boolean(msg.synced)
                        cairoModel.clear()
                        if (Array.isArray(msg.lines)) {
                            for (var i = 0; i < msg.lines.length; i++) {
                                var item = msg.lines[i]
                                cairoModel.append({
                                    time: Number(item.time) || 0,
                                    text: String(item.text || "")
                                })
                            }
                        }
                        lyricList.updateIndexFromClock()
                    } catch (e) {
                        console.warn("[Cairo.qml] Error parsing cairo-engine JSON output:", e)
                    }
                }
            }

            stderr: SplitParser {
                splitMarker: "\n"
                onRead: function(errLine) {
                    console.warn("[cairo-engine stderr]", errLine)
                }
            }
        }

        // ── 2. The Fluid ListView: Buttery Physics & Hardware Sync ──────────────
        ListView {
            id: lyricList
            anchors.fill: parent
            clip: true
            model: cairoModel
            spacing: CarbonCore.theme.px(16)
            interactive: true
            boundsBehavior: Flickable.StopAtBounds

            // Buttery "up and down" scrolling: lock active item to vertical center
            preferredHighlightBegin: height / 2 - CarbonCore.theme.px(30)
            preferredHighlightEnd: height / 2 + CarbonCore.theme.px(30)
            highlightRangeMode: root.isSynced ? ListView.StrictlyEnforceRange : ListView.NoHighlightRange
            highlightMoveDuration: 200 // Dropped from 450ms so the vertical scroll keeps pace

            // Dynamically update currentIndex based on hardware clock + pre-fire calibration
            property int currentAudioMs: root.currentAudioMs
            onCurrentAudioMsChanged: updateIndexFromClock()
            onCountChanged: updateIndexFromClock()

            function updateIndexFromClock() {
                if (!root.isSynced || count === 0) return
                // Apply the offset to "look ahead" slightly to eliminate DBus & ramp-up latency
                let adjustedTime = root.currentAudioMs - root.syncOffsetMs
                var target = -1
                for (let i = count - 1; i >= 0; i--) {
                    var item = model.get(i)
                    if (item && adjustedTime >= item.time) {
                        target = i
                        break
                    }
                }
                if (target >= 0) {
                    if (currentIndex !== target) currentIndex = target
                } else {
                    if (currentIndex !== 0) currentIndex = 0
                }
            }

            Connections {
                target: root
                function onIsSyncedChanged() {
                    if (root.isSynced) {
                        lyricList.updateIndexFromClock()
                    }
                }
                function onSyncOffsetMsChanged() {
                    if (root.isSynced) {
                        lyricList.updateIndexFromClock()
                    }
                }
            }

            delegate: Item {
                id: lineDelegate
                required property int index
                required property var model

                width: lyricList.width
                height: lyricText.implicitHeight + CarbonCore.theme.px(28)
                property bool isActive: ListView.isCurrentItem && root.isSynced && ((root.currentAudioMs - root.syncOffsetMs) >= model.time)

                property real blurAmount: isActive ? 0.0 : (root.isSynced ? CarbonCore.theme.px(4.0) : 0.0)
                property real textScale: isActive ? 1.0 : (root.isSynced ? 0.85 : 1.0)

                // The Highlight Pill Background
                Rectangle {
                    id: highlightPill
                    anchors.centerIn: lyricText
                    readonly property real textWidth: Math.min(lyricText.implicitWidth, lineDelegate.width - CarbonCore.theme.px(48))
                    width: lineDelegate.isActive ? (textWidth + CarbonCore.theme.px(40)) : textWidth
                    height: lyricText.implicitHeight + CarbonCore.theme.px(20)
                    radius: CarbonCore.theme.tokens.rounding.medium
                    color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15) // Subtle Matugen glow instead of solid block
                    border.width: CarbonCore.theme.px(1)
                    border.color: lineDelegate.isActive ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40) : "transparent"
                    opacity: lineDelegate.isActive ? 1.0 : 0.0
                    scale: lineDelegate.isActive ? 1.0 : 0.9

                    Behavior on width {
                        NumberAnimation {
                            duration: 150 // Dropped from 400ms for rapid-fire vocals
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.2
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 100
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: 150
                            easing.type: Easing.OutBack
                        }
                    }
                }

                // The Lyric Text
                Text {
                    id: lyricText
                    anchors.centerIn: parent
                    text: lineDelegate.model.text
                    font.family: CarbonCore.theme.font
                    font.pixelSize: lineDelegate.isActive ? CarbonCore.theme.fontPx(38) : (root.isSynced ? CarbonCore.theme.fontPx(26) : CarbonCore.theme.fontPx(24))
                    font.weight: lineDelegate.isActive ? Font.Bold : Font.Medium
                    color: lineDelegate.isActive
                           ? (CarbonCore.theme.m3onPrimaryContainer || CarbonCore.theme.accentContrast || CarbonCore.theme.fg)
                           : (root.isSynced ? Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.40) : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.85))
                    scale: lineDelegate.textScale
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    width: Math.min(implicitWidth, lineDelegate.width - CarbonCore.theme.px(48))

                    Behavior on font.pixelSize {
                        NumberAnimation {
                            duration: 150
                            easing.type: Easing.OutBack
                        }
                    }
                    Behavior on color {
                        ColorAnimation {
                            duration: 100
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: 150
                            easing.type: Easing.OutCubic
                        }
                    }

                    // Apply Blur to the text if inactive (3D depth-of-field)
                    layer.enabled: root.isSynced && !lineDelegate.isActive
                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blur: Math.min(1.0, lineDelegate.blurAmount / 32.0)
                        blurMax: 16
                    }
                }
            }

            // Empty State Placeholder (when no track or lyrics loaded)
            Rectangle {
                anchors.centerIn: parent
                width: CarbonCore.theme.px(240)
                height: CarbonCore.theme.px(80)
                radius: CarbonCore.theme.tokens.rounding.medium
                color: Qt.rgba(CarbonCore.theme.m3surfaceContainerLowest.r, CarbonCore.theme.m3surfaceContainerLowest.g, CarbonCore.theme.m3surfaceContainerLowest.b, 0.40)
                border.color: CarbonCore.theme.outline
                border.width: CarbonCore.theme.px(1)
                visible: cairoModel.count === 0

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: CarbonCore.theme.px(6)
                    Text {
                        text: "󰎈"
                        font.family: CarbonCore.theme.fontMono
                        font.pixelSize: CarbonCore.theme.fontPx(22)
                        color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.50)
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Text {
                        text: "Waiting for playback..."
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(12)
                        color: CarbonCore.theme.fgDim
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }
        }
    }
    // === components/MiniCairo.qml ===
    /**
     * MiniCairo.qml:
     * Compact, ultra-low-overhead Kinetic Lyric Engine for Carbon // Center Notch Dropdown.
     *
     * Implements:
     *   - Unified Second-Based Timeline (matching MPRIS and LRCLIB native second units).
     *   - 60fps Interpolated Audio Clock (active ONLY when pavilion is open & media is playing).
     *   - Kinetic 3-Slot Vertical Barrel (Previous Word, Active Word, Next Incoming Word).
     *   - Signature Cairo Translucent Glass Tape Highlight with Matugen primary aura.
     *   - Automatic word-level LRC fallback: splits standard line-level lyrics into rhythm chunks.
     *   - 0.0% CPU usage when dashboard is closed.
     */
    component MiniCairo: Item {
        id: root

        property bool active: true

        readonly property bool hasTrack: CarbonCore.lyricsService.hasTrack
        readonly property bool isPlaying: CarbonCore.lyricsService.isPlaying
        readonly property real currentPosition: CarbonCore.lyricsService.currentPosition

        readonly property var rawLines: (CarbonCore.cairoLyricsService.lines && CarbonCore.cairoLyricsService.lines.length > 0)
                                        ? CarbonCore.cairoLyricsService.lines
                                        : CarbonCore.lyricsService.lines
        readonly property bool isUntimed: hasTrack && rawLines && rawLines.length > 0 && Boolean(rawLines[0] && rawLines[0].untimed === true)
        readonly property bool hasTimedLyrics: hasTrack && rawLines && rawLines.length > 0 && !isUntimed
        readonly property bool hasLyrics: hasTimedLyrics

        property var tokens: []
        property int currentTokenIndex: -1

        // ── 1. 60 FPS Interpolated Wall-Clock Audio Engine (Seconds Based) ────────
        property double lastUpdateMs: Date.now()
        property real basePosSec: 0

        onCurrentPositionChanged: {
            root.lastUpdateMs = Date.now()
            root.basePosSec = root.currentPosition
            root.updateWithPosition(root.basePosSec)
        }

        onIsPlayingChanged: {
            root.lastUpdateMs = Date.now()
            root.basePosSec = root.currentPosition
            root.updateWithPosition(root.basePosSec)
        }

        onActiveChanged: {
            if (root.active) {
                root.lastUpdateMs = Date.now()
                root.basePosSec = root.currentPosition
                root.updateWithPosition(root.basePosSec)
            }
        }

        Timer {
            id: liveClockTimer
            interval: 16
            repeat: true
            running: root.active && root.isPlaying && root.hasLyrics
            onTriggered: {
                if (root.isPlaying) {
                    var elapsedSec = (Date.now() - root.lastUpdateMs) / 1000.0
                    var estPos = root.basePosSec + elapsedSec
                    root.updateWithPosition(estPos)
                }
            }
        }

        // ── 2. Word Tokenizer (Word-level LRC or Procedural Rhythm Chunks) ────────
        onRawLinesChanged: rebuildTokens()
        onHasTrackChanged: rebuildTokens()

        function rebuildTokens() {
            var srcLines = root.rawLines || []
            if (srcLines.length === 0 || !root.hasTrack) {
                root.tokens = []
                root.currentTokenIndex = -1
                return
            }

            var result = []
            for (var l = 0; l < srcLines.length; l++) {
                var line = srcLines[l]
                var lineStart = Number(line.time) || 0.0
                var nextLineStart = (l + 1 < srcLines.length && srcLines[l + 1].time !== undefined)
                                    ? Number(srcLines[l + 1].time)
                                    : (lineStart + 4.0)
                var lineDuration = Math.max(0.8, nextLineStart - lineStart)

                if (line.words && Array.isArray(line.words) && line.words.length > 0) {
                    for (var w = 0; w < line.words.length; w++) {
                        var wd = line.words[w]
                        var wStart = (wd.time !== undefined) ? Number(wd.time) : lineStart
                        var wDur = (wd.dur !== undefined)
                                   ? Number(wd.dur)
                                   : (wd.duration ? (Number(wd.duration) / 1000.0) : 0.32)
                        var wEnd = (w + 1 < line.words.length && line.words[w + 1].time !== undefined)
                                   ? Number(line.words[w + 1].time)
                                   : (wStart + Math.max(0.10, wDur))
                        result.push({
                            text: (wd.text || "").trim(),
                            start: wStart,
                            end: Math.max(wStart + 0.08, wEnd)
                        })
                    }
                } else {
                    var txt = (line.text || "").trim()
                    if (txt.length === 0) continue
                    var words = txt.split(/\s+/).filter(function(x) { return x.length > 0 })
                    if (words.length === 0) continue

                    var chunks = []
                    var idx = 0
                    while (idx < words.length) {
                        if (idx + 1 < words.length && (words[idx].length + words[idx + 1].length) < 13) {
                            chunks.push(words[idx] + " " + words[idx + 1])
                            idx += 2
                        } else {
                            chunks.push(words[idx])
                            idx += 1
                        }
                    }

                    var activeWindow = Math.min(lineDuration * 0.90, chunks.length * 0.48)
                    var chunkDuration = activeWindow / chunks.length
                    for (var c = 0; c < chunks.length; c++) {
                        var cStart = lineStart + (c * chunkDuration)
                        var cEnd = cStart + chunkDuration
                        result.push({
                            text: chunks[c],
                            start: cStart,
                            end: cEnd
                        })
                    }
                }
            }

            root.tokens = result
            root.lastUpdateMs = Date.now()
            root.basePosSec = root.currentPosition
            root.updateWithPosition(root.basePosSec)
        }

        function updateWithPosition(pos) {
            var toks = root.tokens
            if (!toks || toks.length === 0) {
                root.currentTokenIndex = -1
                return
            }

            // Calibrated 0.12s visual lookahead for responsive lead
            var p = pos + 0.12

            if (p < toks[0].start) {
                root.currentTokenIndex = -1
                return
            }

            var cur = root.currentTokenIndex
            if (cur >= 0 && cur < toks.length) {
                if (p >= toks[cur].start && p < toks[cur].end) {
                    return
                }
            }

            var found = -1
            for (var i = 0; i < toks.length; i++) {
                if (p >= toks[i].start && p < toks[i].end) {
                    found = i
                    break
                }
                if (p < toks[i].start) {
                    found = Math.max(0, i - 1)
                    break
                }
            }
            if (found === -1 && toks.length > 0) {
                if (p >= toks[toks.length - 1].end) {
                    found = toks.length - 1
                } else {
                    found = 0
                }
            }
            if (root.currentTokenIndex !== found) {
                root.currentTokenIndex = found
            }
        }

        Component.onCompleted: {
            rebuildTokens()
            root.lastUpdateMs = Date.now()
            root.basePosSec = root.currentPosition
            root.updateWithPosition(root.basePosSec)
        }

        // ── 3. Empty State (Strictly preserves user's favorite notice) ───────────
        Item {
            anchors.fill: parent
            visible: !root.hasLyrics

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 6

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "music_note"
                    font.family: CarbonCore.theme.fontIcon
                    font.pixelSize: 18
                    color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40)
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.hasTrack ? "uh oh we got no lyrics for this !" : "STANDBY // NO MEDIA"
                    font.family: CarbonCore.theme.fontFamily
                    font.pixelSize: CarbonCore.theme.fontPx(10.5)
                    font.weight: Font.Medium
                    color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.45)
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }

        // ── 4. Mini Cairo 3-Slot Kinetic Barrel ────────────────────────────────────
        Item {
            id: kineticBarrel
            anchors.fill: parent
            clip: true
            visible: root.hasLyrics

            readonly property real centerY: height / 2
            readonly property var toks: root.tokens
            readonly property int idx: root.currentTokenIndex

            readonly property string prevText: (idx > 0 && idx - 1 < toks.length) ? toks[idx - 1].text : ""
            readonly property string curText: (idx >= 0 && idx < toks.length) ? toks[idx].text : (toks.length > 0 ? "♪ ♪ ♪" : "")
            readonly property string nextText: (idx === -1 && toks.length > 0)
                                               ? toks[0].text
                                               : ((idx + 1 < toks.length) ? toks[idx + 1].text : "")

            // Slot 0: Previous Word (Receding upward, Stage 1)
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                y: kineticBarrel.centerY - 34 - height / 2
                width: prevTxt.implicitWidth
                height: prevTxt.implicitHeight
                opacity: kineticBarrel.prevText.length > 0 ? 0.35 : 0.0
                scale: 0.88

                Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }

                Text {
                    id: prevTxt
                    anchors.centerIn: parent
                    text: kineticBarrel.prevText
                    font.family: CarbonCore.theme.fontFamily
                    font.pixelSize: CarbonCore.theme.fontPx(11)
                    font.weight: Font.Medium
                    color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.60)
                }
            }

            // Slot 1: Active Word (Stage 0 with Cairo Glass Tape Highlight)
            Item {
                id: activeWordSlot
                anchors.horizontalCenter: parent.horizontalCenter
                y: kineticBarrel.centerY - height / 2
                width: Math.max(80, curTxt.implicitWidth + 28)
                height: curTxt.implicitHeight + 10
                opacity: kineticBarrel.curText.length > 0 ? (kineticBarrel.idx === -1 ? 0.45 : 1.0) : 0.0

                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }

                // Cairo Signature Translucent Glass Tape Block
                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.22)
                    border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.65)
                    border.width: 1
                    z: -1
                    visible: kineticBarrel.idx >= 0

                    // Subtle ambient glow border
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -1
                        radius: 7
                        color: "transparent"
                        border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20)
                        border.width: 1
                    }
                }

                // Word Text
                Text {
                    id: curTxt
                    anchors.centerIn: parent
                    text: kineticBarrel.curText
                    font.family: CarbonCore.theme.fontFamily
                    font.pixelSize: CarbonCore.theme.fontPx(15)
                    font.weight: Font.ExtraBold
                    font.letterSpacing: -0.4
                    color: CarbonCore.theme.fg

                    Behavior on text {
                        SequentialAnimation {
                            NumberAnimation { target: curTxt; property: "scale"; to: 0.94; duration: 40; easing.type: Easing.OutQuad }
                            NumberAnimation { target: curTxt; property: "scale"; to: 1.0; duration: 90; easing.type: Easing.OutBack }
                        }
                    }
                }
            }

            // Slot 2: Next Incoming Word (Stage -1)
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                y: kineticBarrel.centerY + 34 - height / 2
                width: nextTxt.implicitWidth
                height: nextTxt.implicitHeight
                opacity: kineticBarrel.nextText.length > 0 ? 0.45 : 0.0
                scale: 0.90

                Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }

                Text {
                    id: nextTxt
                    anchors.centerIn: parent
                    text: kineticBarrel.nextText
                    font.family: CarbonCore.theme.fontFamily
                    font.pixelSize: CarbonCore.theme.fontPx(11)
                    font.weight: Font.Medium
                    color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.70)
                }
            }
        }
    }
    // === components/WavySeekBar.qml ===
    /**
     * WavySeekBar: Modern OneUI / Android 13/14 style seek bar featuring:
     *  - Animated organic fluid ripples with multiple waves (natural wavelength).
     *  - Rich theme-sensitive fill with seamless progress bar integration (no harsh stroke borders).
     *  - Thicker hardware-accelerated progress track (pill-shaped).
     *  - Interactive drag-to-seek and click-to-seek with smooth feedback.
     *  - Dynamic theme-sensitive colors adapting to Theme.accent / Theme.accentLit.
     */
    component WavySeekBar: Item {
        id: root

        property real currentPosition: CarbonCore.lyricsService.currentPosition
        property real totalLength: CarbonCore.lyricsService.totalLength
        property bool isPlaying: CarbonCore.lyricsService.isPlaying
        property color accentColor: CarbonCore.theme.accent
        property color accentLitColor: CarbonCore.theme.accentLit
        property bool showTimeLabels: true
        property int timeLabelSize: 8
        property real barHeight: 8
        property real waveHeight: 16
        property bool isDragging: false
        property real dragProgress: 0.0

        readonly property real progress: totalLength > 0 ? Math.max(0, Math.min(1.0, currentPosition / totalLength)) : 0.0
        readonly property real displayProgress: isDragging ? dragProgress : progress

        signal seekRequested(real fraction)

        implicitWidth: 200
        implicitHeight: waveHeight + barHeight + (showTimeLabels ? 16 : 0) + 4

        // Smooth transition between playing amplitude and resting amplitude
        property real playEnergy: root.isPlaying ? 1.0 : 0.22
        Behavior on playEnergy {
            NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
        }

        onPlayEnergyChanged: waveCanvas.requestPaint()
        onDisplayProgressChanged: waveCanvas.requestPaint()
        onAccentColorChanged: waveCanvas.requestPaint()
        onAccentLitColorChanged: waveCanvas.requestPaint()

        function formatTime(sec) {
            if (!sec || isNaN(sec) || sec < 0) return "00:00"
            let s = Math.floor(sec)
            let m = Math.floor(s / 60)
            let rem = s % 60
            return (m < 10 ? "0" : "") + m + ":" + (rem < 10 ? "0" : "") + rem
        }

        /* ── 1. Animated Organic Wave Visualizer (Rich Filled, Seamless) ─── */
        Canvas {
            id: waveCanvas
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: root.waveHeight + 2

            renderTarget: Canvas.Image
            renderStrategy: Canvas.Immediate
            opacity: (root.isPlaying || root.isDragging) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }

            readonly property bool isWindowVisible: Window.window ? (Window.window.visible && Window.window.opacity > 0.01) : true
            readonly property bool shouldAnimate: (root.isPlaying || root.isDragging) && root.visible && isWindowVisible && width > 0 && height > 0

            onPaint: {
                var ctx = waveCanvas.getContext("2d")
                ctx.clearRect(0, 0, width, height)
                if (width <= 4 || height <= 4) return

                var w = width
                var baseY = height
                var energy = root.playEnergy
                if (energy <= 0.03) return

                var now = waveCanvas.wavePhase
                var step = 3

                /* Background softer wave (layered fluid depth) */
                var maxAmpBg = (root.waveHeight - 2) * energy * 0.65
                ctx.beginPath()
                ctx.moveTo(0, baseY)
                for (var x = 0; x <= w; x += step) {
                    var normX = x / w
                    var envBg = Math.pow(Math.max(0, Math.sin(Math.PI * normX)), 0.62)
                    // 3 to 4 ripples across width
                    var phaseBg1 = normX * Math.PI * 6.0 + now * 1.15
                    var phaseBg2 = normX * Math.PI * 3.8 - now * 0.75
                    var hWaveBg = Math.sin(phaseBg1) * 0.58 + Math.cos(phaseBg2) * 0.42
                    var yBg = baseY - (envBg * maxAmpBg * Math.max(0.04, 0.5 + 0.5 * hWaveBg))
                    ctx.lineTo(x, yBg)
                }
                ctx.lineTo(w, baseY)
                ctx.closePath()

                var gradBg = ctx.createLinearGradient(0, baseY - maxAmpBg, 0, baseY)
                gradBg.addColorStop(0, Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.55 * energy + 0.05))
                gradBg.addColorStop(1, Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.42 * energy + 0.05))
                ctx.fillStyle = gradBg
                ctx.fill()

                /* Foreground primary wave (rich, filled, natural multi-ripples) */
                var maxAmpFg = (root.waveHeight - 1) * energy * 0.95
                var pts = []
                for (var px = 0; px <= w; px += step) {
                    var nx = px / w
                    // Bell envelope tapering cleanly at track boundaries
                    var envFg = Math.pow(Math.max(0, Math.sin(Math.PI * nx)), 0.65)
                    // Shorter wavelength -> multiple natural fluid ripples
                    var p1 = nx * Math.PI * 6.8 + now * 1.45
                    var p2 = nx * Math.PI * 4.2 - now * 0.85
                    var p3 = nx * Math.PI * 10.5 + now * 2.1
                    var hFg = Math.sin(p1) * 0.52 + Math.cos(p2) * 0.36 + Math.sin(p3) * 0.12
                    var yFg = baseY - (envFg * maxAmpFg * Math.max(0.06, 0.5 + 0.5 * hFg))
                    pts.push({ x: px, y: yFg })
                }

                // Fill body under wave seamlessly connecting down to progress baseline
                ctx.beginPath()
                ctx.moveTo(0, baseY)
                for (var i = 0; i < pts.length; i++) {
                    ctx.lineTo(pts[i].x, pts[i].y)
                }
                ctx.lineTo(w, baseY)
                ctx.closePath()

                // Rich theme-sensitive fill gradient (no harsh border outline)
                var gradFg = ctx.createLinearGradient(0, baseY - maxAmpFg, 0, baseY)
                gradFg.addColorStop(0, Qt.rgba(root.accentLitColor.r, root.accentLitColor.g, root.accentLitColor.b, 0.72 * energy + 0.08))
                gradFg.addColorStop(1, Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.88 * energy + 0.10))
                ctx.fillStyle = gradFg
                ctx.fill()
            }

            property real wavePhase: 0.0
            FrameAnimation {
                running: waveCanvas.shouldAnimate
                onTriggered: {
                    waveCanvas.wavePhase += frameTime * 3.33
                    waveCanvas.requestPaint()
                }
            }
        }

        /* ── 2. Thicker Horizontal Progress Baseline Track ───────────────── */
        Item {
            id: trackContainer
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: waveCanvas.bottom
            anchors.topMargin: -1 // Seamless 1px connection with wave canvas
            height: root.barHeight

            // Background unfilled bar (thick rounded pill)
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.16)
            }

            // Filled progress track (thick rounded pill, theme sensitive)
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Math.max(0, Math.min(parent.width, parent.width * root.displayProgress))
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: root.accentColor }
                    GradientStop { position: 1.0; color: root.accentLitColor }
                }
            }

            // Scrubber Knob (tactile, glows on hover/scrub)
            Rectangle {
                id: knob
                width: (root.isDragging || scrubArea.containsMouse) ? (root.barHeight + 6) : (root.barHeight + 3)
                height: width
                radius: width / 2
                x: Math.max(0, Math.min(trackContainer.width - width, trackContainer.width * root.displayProgress - width / 2))
                anchors.verticalCenter: parent.verticalCenter
                color: "#ffffff"

                Behavior on width { NumberAnimation { duration: 120 } }

                // Outer soft glow
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width + 6
                    height: width
                    radius: width / 2
                    color: Qt.rgba(root.accentLitColor.r, root.accentLitColor.g, root.accentLitColor.b, 0.35)
                    z: -1
                }
            }
        }

        /* ── Interactive Mouse Scrubbing Area ────────────────────────────── */
        MouseArea {
            id: scrubArea
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: trackContainer.bottom
            anchors.bottomMargin: -6
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            function updateFraction(mx) {
                var frac = Math.max(0.0, Math.min(1.0, mx / width))
                root.dragProgress = frac
                root.isDragging = true
            }

            onPressed: (mouse) => updateFraction(mouse.x)
            onPositionChanged: (mouse) => {
                if (pressed) updateFraction(mouse.x)
            }
            onReleased: (mouse) => {
                var frac = Math.max(0.0, Math.min(1.0, mouse.x / width))
                root.dragProgress = frac
                root.isDragging = false
                root.seekRequested(frac)
                if (CarbonCore.lyricsService.seekFraction) {
                    CarbonCore.lyricsService.seekFraction(frac)
                } else if (CarbonCore.lyricsService.totalLength > 0) {
                    var targetSec = frac * CarbonCore.lyricsService.totalLength
                    try {
                        if (CarbonCore.lyricsService.activePlayer) CarbonCore.lyricsService.activePlayer.position = targetSec
                    } catch(e) {}
                    Quickshell.execDetached(["playerctl", "position", String(Math.floor(targetSec))])
                    if (CarbonCore.lyricsService.activePlayer && CarbonCore.lyricsService.activePlayer.positionSupported) {
                        CarbonCore.lyricsService.activePlayer.positionChanged()
                    }
                }
            }
        }

        /* ── 3. Live Time Labels Row (Under Progress Bar) ─────────────────── */
        RowLayout {
            visible: root.showTimeLabels
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: trackContainer.bottom
            anchors.topMargin: 5

            Text {
                text: root.formatTime(root.isDragging ? (root.dragProgress * root.totalLength) : root.currentPosition)
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: root.timeLabelSize
                font.weight: Font.Medium
                color: root.isDragging ? root.accentLitColor : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.70)
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.formatTime(root.totalLength)
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: root.timeLabelSize
                font.weight: Font.Medium
                color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.50)
            }
        }
    }
    // === components/RazorWireSlider.qml ===
    component RazorWireSlider: Item {
        id: root

        property string label: ""
        property real from: 0
        property real to: 100
        property real value: 0
        property real internalValue: (value !== 0 ? value : from)
        onValueChanged: {
            if (!mouseArea.pressed) {
                internalValue = value
            }
        }
        Component.onCompleted: {
            if (root.value !== undefined && !isNaN(root.value)) {
                root.internalValue = root.value
            }
        }
        property real stepSize: 1
        property string unit: ""
        property int decimals: 0
        property bool useGradientTrack: false
        property color gradientStart: "#E6F4F1"
        property color gradientEnd: "#F5A623"

        signal moved(real val)

        implicitWidth: 300
        implicitHeight: Math.max(48, Math.round(48 * (CarbonCore.theme && CarbonCore.theme.fontScale !== undefined ? CarbonCore.theme.fontScale : 1.0)))

        ColumnLayout {
            anchors.fill: parent
            spacing: 6

            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: root.label
                    font.family: CarbonCore.theme.font
                    font.pixelSize: CarbonCore.theme.fontPx(12)
                    font.weight: Font.Medium
                    color: Qt.rgba(1, 1, 1, 0.85)
                    Layout.alignment: Qt.AlignLeft
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: root.internalValue.toFixed(root.decimals) + (root.unit.length > 0 ? (" " + root.unit) : "")
                    font.family: CarbonCore.theme.fontMono
                    font.pixelSize: CarbonCore.theme.fontPx(11)
                    font.weight: Font.DemiBold
                    color: CarbonCore.theme.primary
                    Layout.alignment: Qt.AlignRight
                }
            }

            // Track and Diamond Handle
            Item {
                id: trackContainer
                Layout.fillWidth: true
                Layout.preferredHeight: 18

                readonly property real normVal: Math.max(0.0, Math.min(1.0, (root.internalValue - root.from) / (root.to - root.from || 1)))
                readonly property real handleX: normVal * (trackContainer.width - 12)

                // Inactive track (1px solid hairline or linear gradient)
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 1
                    color: root.useGradientTrack ? "transparent" : Qt.rgba(1, 1, 1, 0.12)
                    gradient: root.useGradientTrack ? trackGrad : null

                    Gradient {
                        id: trackGrad
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: root.gradientStart }
                        GradientStop { position: 1.0; color: root.gradientEnd }
                    }
                }

                // Active track (1px glowing Theme.primary line)
                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: trackContainer.handleX + 6
                    height: 1
                    color: CarbonCore.theme.primary
                }

                // Diamond Handle (10x10 rotated 45 deg, hollow with 1.5px border)
                Rectangle {
                    x: trackContainer.handleX
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10
                    height: 10
                    rotation: 45
                    radius: 2
                    color: CarbonCore.theme.surface
                    border.color: CarbonCore.theme.primary
                    border.width: 1.5

                    scale: mouseArea.containsPress ? 1.3 : (mouseArea.containsMouse ? 1.15 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    // Subtle center dot or glow if dragged
                    Rectangle {
                        anchors.centerIn: parent
                        width: 3
                        height: 3
                        radius: 1.5
                        color: CarbonCore.theme.primary
                        visible: mouseArea.containsPress
                    }
                }

                MouseArea {
                    id: mouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    function updateVal(mouseX) {
                        var boundedX = Math.max(0, Math.min(trackContainer.width - 12, mouseX - 6))
                        var ratio = boundedX / Math.max(1, trackContainer.width - 12)
                        var raw = root.from + ratio * (root.to - root.from)
                        if (root.stepSize > 0) {
                            raw = Math.round(raw / root.stepSize) * root.stepSize
                        }
                        var clamped = Math.max(root.from, Math.min(root.to, raw))
                        if (root.decimals >= 0) {
                            clamped = parseFloat(clamped.toFixed(root.decimals))
                        }
                        root.internalValue = clamped
                        root.moved(clamped)
                    }

                    onPositionChanged: function(mouse) {
                        if (pressed) {
                            updateVal(mouse.x)
                        }
                    }

                    onPressed: function(mouse) {
                        updateVal(mouse.x)
                    }
                }
            }
        }
    }
    // === components/VolSlider.qml ===
    /**
     * Carbon volume/level slider in clean, sleek linear style:
     *   · smooth linear track with rounded capsule pill fill,
     *   · elegant draggable knob marking the current value,
     *   · responsive mouse drag and wheel interaction.
     */
    component VolSlider: Item {
        id: root

        property real value: 0
        property real minValue: 0
        property real maxValue: 1
        property color fill: "#EDFF33"
        property color track: "#40FFFFFF"
        property color knob: "#F6F4F4"
        property bool interactive: true
        property bool active: true
        property real handleWidth: 8
        property real handleHeight: 14

        signal changed(real value)

        readonly property bool isPressed: area.pressed
        property real dragValue: 0
        readonly property real effectiveValue: isPressed ? dragValue : value

        /* Live-bound: recomputes as `effectiveValue` moves without breaking bindings. */
        property real ratio: Math.max(0, Math.min(1.0, (root.effectiveValue - root.minValue) / Math.max(0.0001, root.maxValue - root.minValue)))

        implicitHeight: 22
        implicitWidth: 160

        function setFromMouse(mx) {
            var w = Math.max(1, root.width)
            var r = Math.max(0, Math.min(1, mx / w))
            var v = root.minValue + r * (root.maxValue - root.minValue)
            root.dragValue = v
            root.changed(v)
        }

        /* Track background */
        Rectangle {
            id: bgTrack
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 6
            radius: 3
            color: Qt.rgba(root.track.r, root.track.g, root.track.b, Math.max(0.22, root.track.a))
        }

        /* Filled active progress bar */
        Rectangle {
            id: fillBar
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            height: 6
            radius: 3
            width: Math.max(0, Math.min(parent.width, parent.width * root.ratio))
            color: root.fill
            Behavior on width {
                enabled: !root.isPressed
                NumberAnimation { duration: 80; easing.type: Easing.OutCubic }
            }
        }

        /* Drag knob handle */
        Rectangle {
            id: knob
            width: root.handleWidth
            height: root.handleHeight
            radius: root.handleWidth / 2
            anchors.verticalCenter: parent.verticalCenter
            color: root.knob
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.25)
            x: Math.max(0, Math.min(parent.width - width, root.ratio * (parent.width - width)))
            scale: area.pressed ? 1.2 : (area.containsMouse ? 1.1 : 1.0)
            Behavior on scale { NumberAnimation { duration: 100 } }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            enabled: root.interactive
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: (m) => root.setFromMouse(m.x)
            onPositionChanged: (m) => { if (area.pressed) root.setFromMouse(m.x) }
            onWheel: (w) => {
                if (w.angleDelta.y > 0)
                    root.setFromMouse(Math.min(root.width, root.width * (root.ratio + 0.05)))
                else
                    root.setFromMouse(Math.max(0, root.width * (root.ratio - 0.05)))
            }
        }
    }
    // === modules/CarbonCalendar.qml ===
    /**
     * CarbonCalendar: Modern, sleek, modular calendar UI for Carbon Shell & Nucleus Hub.
     *
     * Designed for full customizability:
     * Tweak the customization properties below to easily change colors,
     * sizing, rounding, fonts, and layout!
     */
    component CarbonCalendar: Item {
        id: root

        // =========================================================================
        //  CUSTOMIZATION SETTINGS - Tweak these to style your calendar!
        // =========================================================================

        // Sizing & Geometry
        property int cardWidth: 410
        property int cardHeight: 540
        property real cardRadius: 22
        property real dayRadius: 10
        property int dayCellSize: 40

        // Palette & Colors (defaults automatically sync with your system theme)
        property color cardBg: Qt.rgba(19/255, 19/255, 24/255, 0.95)
        property color cardBorderColor: Qt.alpha(CarbonCore.theme.fg, 0.12)
        property real cardBorderWidth: 1.0

        property color accentColor: CarbonCore.theme.accent
        property color accentLitColor: CarbonCore.theme.accentLit
        property color textColor: CarbonCore.theme.fg
        property color textDimColor: CarbonCore.theme.fgDim
        property color textFaintColor: CarbonCore.theme.fgFaint

        property color todayBg: CarbonCore.theme.accent
        property color todayFg: CarbonCore.theme.isDark ? "#111116" : "#ffffff"

        property color selectedBg: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.22)
        property color selectedBorder: CarbonCore.theme.accent

        property color hoverBg: Qt.alpha(CarbonCore.theme.fg, 0.08)

        // Typography
        property string titleFontFamily: "Valley Sans"
        property string bodyFontFamily: "Valley Sans"
        property string iconFontFamily: CarbonCore.theme.fontIcon

        // =========================================================================
        //  STATE & SIGNALS
        // =========================================================================
        property bool open: false
        signal closeRequested()

        readonly property var now: new Date()
        property int currentYear: now.getFullYear()
        property int currentMonth: now.getMonth() // 0-indexed (0 = Jan)
        property int selectedDay: now.getDate()
        property int selectedMonth: now.getMonth()
        property int selectedYear: now.getFullYear()

        property var monthEvents: ({}) // Loaded from carbon-calendar.py

        // Event editing state
        property bool isEditingEvent: false
        property string editingEventId: ""
        property string editingTitle: ""
        property string editingTime: ""
        property string editingDesc: ""

        readonly property var monthNames: [
            "January", "February", "March", "April", "May", "June",
            "July", "August", "September", "October", "November", "December"
        ]
        readonly property var weekdayShortNames: ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]

        // Days model for the 6x7 grid
        ListModel { id: daysModel }

        readonly property string calScript: {
            const home = Quickshell.env("HOME") || ""
            const carbonDir = Quickshell.env("CARBON_CONFIG_DIR") || (home + "/.config/carbon")
            return carbonDir + "/scripts/carbon-calendar.py"
        }

        Component.onCompleted: {
            rebuildGrid()
            fetchEvents()
        }

        onCurrentMonthChanged: {
            rebuildGrid()
            fetchEvents()
        }

        onCurrentYearChanged: {
            rebuildGrid()
            fetchEvents()
        }

        onOpenChanged: {
            if (open) {
                isEditingEvent = false
                editingEventId = ""
                calendarCard.forceActiveFocus()
                fetchEvents()
            }
        }

        // =========================================================================
        //  GRID & CALENDAR LOGIC
        // =========================================================================
        function rebuildGrid() {
            daysModel.clear()
            const firstDay = new Date(root.currentYear, root.currentMonth, 1)
            // Monday = 0, Sunday = 6
            const startOffset = (firstDay.getDay() + 6) % 7
            const daysInCurrent = new Date(root.currentYear, root.currentMonth + 1, 0).getDate()
            const daysInPrev = new Date(root.currentYear, root.currentMonth, 0).getDate()

            const todayObj = new Date()

            for (let i = 0; i < 42; i++) {
                let dayNum
                let monthOffset = 0 // -1 = prev, 0 = curr, 1 = next
                let isCurrentMonth = true

                if (i < startOffset) {
                    dayNum = daysInPrev - startOffset + i + 1
                    monthOffset = -1
                    isCurrentMonth = false
                } else if (i >= startOffset + daysInCurrent) {
                    dayNum = i - startOffset - daysInCurrent + 1
                    monthOffset = 1
                    isCurrentMonth = false
                } else {
                    dayNum = i - startOffset + 1
                    monthOffset = 0
                    isCurrentMonth = true
                }

                let cellYear = root.currentYear
                let cellMonth = root.currentMonth + monthOffset
                if (cellMonth < 0) { cellMonth = 11; cellYear-- }
                if (cellMonth > 11) { cellMonth = 0; cellYear++ }

                const isToday = (dayNum === todayObj.getDate() && cellMonth === todayObj.getMonth() && cellYear === todayObj.getFullYear())
                const isSelected = (dayNum === root.selectedDay && cellMonth === root.selectedMonth && cellYear === root.selectedYear)

                const dateKey = cellYear + "-" + String(cellMonth + 1).padStart(2, "0") + "-" + String(dayNum).padStart(2, "0")

                daysModel.append({
                    day: dayNum,
                    month: cellMonth,
                    year: cellYear,
                    isCurrentMonth: isCurrentMonth,
                    isToday: isToday,
                    dateKey: dateKey
                })
            }
        }

        function prevMonth() {
            if (root.currentMonth === 0) {
                root.currentMonth = 11
                root.currentYear--
            } else {
                root.currentMonth--
            }
        }

        function nextMonth() {
            if (root.currentMonth === 11) {
                root.currentMonth = 0
                root.currentYear++
            } else {
                root.currentMonth++
            }
        }

        function jumpToToday() {
            const d = new Date()
            root.selectedDay = d.getDate()
            root.selectedMonth = d.getMonth()
            root.selectedYear = d.getFullYear()
            root.currentMonth = d.getMonth()
            root.currentYear = d.getFullYear()
            rebuildGrid()
        }

        // =========================================================================
        //  EVENT PROCESSORS (LOAD, ADD, EDIT, DELETE)
        // =========================================================================
        Process {
            id: eventProc
            command: ["python3", root.calScript, "--get-month", String(root.currentYear), String(root.currentMonth + 1)]
            stdout: StdioCollector {
                id: eventCollector
                waitForEnd: true
            }
            onExited: {
                try {
                    const text = String(eventCollector.text).trim()
                    if (text.length > 2) {
                        root.monthEvents = JSON.parse(text)
                    } else {
                        root.monthEvents = ({})
                    }
                } catch (err) {
                    root.monthEvents = ({})
                }
            }
        }

        Process {
            id: addProc
            stdout: StdioCollector { waitForEnd: true }
            onExited: {
                fetchEvents()
                root.isEditingEvent = false
                root.editingEventId = ""
            }
        }

        Process {
            id: editProc
            stdout: StdioCollector { waitForEnd: true }
            onExited: {
                fetchEvents()
                root.isEditingEvent = false
                root.editingEventId = ""
            }
        }

        Process {
            id: deleteProc
            stdout: StdioCollector { waitForEnd: true }
            onExited: {
                fetchEvents()
            }
        }

        function fetchEvents() {
            if (!eventProc.running) {
                eventProc.command = ["python3", root.calScript, "--get-month", String(root.currentYear), String(root.currentMonth + 1)]
                eventProc.running = true
            }
        }

        function getSelectedDateKey() {
            return root.selectedYear + "-" + String(root.selectedMonth + 1).padStart(2, "0") + "-" + String(root.selectedDay).padStart(2, "0")
        }

        function getSelectedEvents() {
            const key = getSelectedDateKey()
            if (root.monthEvents && root.monthEvents[key] && Array.isArray(root.monthEvents[key])) {
                return root.monthEvents[key]
            }
            return []
        }

        function formatSelectedBanner() {
            const d = new Date(root.selectedYear, root.selectedMonth, root.selectedDay)
            const weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
            return weekdays[d.getDay()] + ", " + root.monthNames[root.selectedMonth] + " " + root.selectedDay + ", " + root.selectedYear
        }

        function startAddEvent() {
            root.editingEventId = ""
            root.editingTitle = ""
            root.editingTime = ""
            root.editingDesc = ""
            root.isEditingEvent = true
            titleInput.text = ""
            timeInput.text = ""
            titleInput.forceActiveFocus()
        }

        function startEditEvent(ev) {
            if (!ev || !ev.is_user) return
            root.editingEventId = ev.id || ""
            root.editingTitle = ev.title || ""
            root.editingTime = (ev.time && ev.time !== "All day") ? ev.time : ""
            root.editingDesc = ev.desc || ""
            root.isEditingEvent = true
            titleInput.text = root.editingTitle
            timeInput.text = root.editingTime
            titleInput.forceActiveFocus()
        }

        function cancelEditing() {
            root.isEditingEvent = false
            root.editingEventId = ""
            calendarCard.forceActiveFocus()
        }

        function saveEvent() {
            const title = titleInput.text.trim()
            if (!title) return
            const timeVal = timeInput.text.trim() || "All day"
            const dateKey = getSelectedDateKey()

            if (root.editingEventId) {
                // Edit existing user event
                if (!editProc.running) {
                    editProc.command = ["python3", root.calScript, "--edit", root.editingEventId, "--title", title, "--time", timeVal]
                    editProc.running = true
                }
            } else {
                // Add new user event
                if (!addProc.running) {
                    addProc.command = ["python3", root.calScript, "--add", dateKey, title, "--time", timeVal]
                    addProc.running = true
                }
            }
        }

        function deleteEvent(evId) {
            if (!evId) return
            if (!deleteProc.running) {
                deleteProc.command = ["python3", root.calScript, "--delete", evId]
                deleteProc.running = true
            }
        }

        // =========================================================================
        //  UI LAYOUT
        // =========================================================================
        anchors.fill: parent
        visible: root.open || (backdropRect.opacity > 0.01)
        enabled: root.open

        // Dismiss backdrop
        Rectangle {
            id: backdropRect
            anchors.fill: parent
            color: "#90000000"
            opacity: root.open ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                enabled: root.open
                onClicked: {
                    if (root.isEditingEvent) {
                        root.cancelEditing()
                    } else {
                        root.closeRequested()
                    }
                }
            }
        }

        // Main Calendar Card
        Rectangle {
            id: calendarCard
            anchors.centerIn: parent
            width: root.cardWidth
            height: root.cardHeight
            radius: root.cardRadius
            color: root.cardBg
            border.color: root.cardBorderColor
            border.width: root.cardBorderWidth
            clip: true

            // Entrance animation: Aesthetic OutBack scale + upward lift glide
            scale: root.open ? 1.0 : 0.88
            opacity: root.open ? 1.0 : 0.0
            transform: Translate {
                y: root.open ? 0 : 26
                Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            }
            Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.16 } }
            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

            // Keyboard focus
            focus: root.open
            Keys.onEscapePressed: {
                if (root.isEditingEvent) {
                    root.cancelEditing()
                } else {
                    root.closeRequested()
                }
            }
            Keys.onLeftPressed: {
                if (!root.isEditingEvent) root.prevMonth()
            }
            Keys.onRightPressed: {
                if (!root.isEditingEvent) root.nextMonth()
            }

            // Card Drop Shadow Glow
            Rectangle {
                anchors.fill: parent
                anchors.margins: -1
                radius: root.cardRadius + 1
                color: "transparent"
                border.color: Qt.alpha(root.accentColor, 0.22)
                border.width: 1
                z: -1
            }

            // Prevent click propagation to backdrop
            MouseArea {
                anchors.fill: parent
                enabled: root.open
                onClicked: {}
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                // ── 1. HEADER (Title, Month Nav & Close) ──
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // Month & Year title
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: root.monthNames[root.currentMonth]
                            font.family: root.titleFontFamily
                            font.pixelSize: 20
                            font.bold: true
                            color: root.textColor
                        }

                        Text {
                            text: String(root.currentYear)
                            font.family: root.bodyFontFamily
                            font.pixelSize: 12
                            color: root.accentColor
                            font.weight: Font.DemiBold
                        }
                    }

                    // "Today" Button
                    Rectangle {
                        height: 28
                        width: todayTxt.implicitWidth + 16
                        radius: 14
                        color: todayBtnMouse.containsMouse ? Qt.alpha(root.accentColor, 0.20) : Qt.alpha(CarbonCore.theme.fg, 0.06)
                        border.color: Qt.alpha(root.accentColor, 0.35)
                        border.width: 1

                        Text {
                            id: todayTxt
                            anchors.centerIn: parent
                            text: "Today"
                            font.family: root.bodyFontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: todayBtnMouse.containsMouse ? root.accentLitColor : root.textColor
                        }

                        MouseArea {
                            id: todayBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.jumpToToday()
                        }
                    }

                    // Previous Month Arrow
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        color: prevMouse.containsMouse ? root.hoverBg : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "chevron_left"
                            font.family: root.iconFontFamily
                            font.pixelSize: 18
                            color: prevMouse.containsMouse ? root.accentLitColor : root.textDimColor
                        }

                        MouseArea {
                            id: prevMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.prevMonth()
                        }
                    }

                    // Next Month Arrow
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        color: nextMouse.containsMouse ? root.hoverBg : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "chevron_right"
                            font.family: root.iconFontFamily
                            font.pixelSize: 18
                            color: nextMouse.containsMouse ? root.accentLitColor : root.textDimColor
                        }

                        MouseArea {
                            id: nextMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.nextMonth()
                        }
                    }

                    // Close Button
                    Rectangle {
                        width: 28
                        height: 28
                        radius: 14
                        color: closeMouse.containsMouse ? Qt.alpha("#ff5555", 0.18) : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "close"
                            font.family: root.iconFontFamily
                            font.pixelSize: 16
                            color: closeMouse.containsMouse ? "#ff6b6b" : root.textDimColor
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.closeRequested()
                        }
                    }
                }

                // ── 2. WEEKDAY LABELS ──
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Repeater {
                        model: root.weekdayShortNames
                        delegate: Item {
                            Layout.fillWidth: true
                            height: 18

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                font.family: root.bodyFontFamily
                                font.pixelSize: 10
                                font.bold: true
                                color: (index >= 5) ? root.accentColor : root.textFaintColor
                            }
                        }
                    }
                }

                // ── 3. 42-DAY MONTH GRID ──
                Grid {
                    id: monthGrid
                    Layout.fillWidth: true
                    columns: 7
                    rowSpacing: 3
                    columnSpacing: 4

                    readonly property real cellWidth: (monthGrid.width - (6 * columnSpacing)) / 7
                    readonly property real cellHeight: 33

                    Repeater {
                        model: daysModel
                        delegate: Item {
                            width: monthGrid.cellWidth
                            height: monthGrid.cellHeight

                            readonly property bool isSelectedDay: (model.day === root.selectedDay && model.month === root.selectedMonth && model.year === root.selectedYear)
                            readonly property bool hasEvents: Boolean(root.monthEvents && root.monthEvents[model.dateKey] && root.monthEvents[model.dateKey].length > 0)

                            Rectangle {
                                id: dayCellBg
                                anchors.centerIn: parent
                                width: Math.min(parent.width, parent.height + 4)
                                height: parent.height
                                radius: root.dayRadius

                                // Background color logic
                                color: {
                                    if (model.isToday) return root.todayBg
                                    if (isSelectedDay) return root.selectedBg
                                    if (dayMouse.containsMouse) return root.hoverBg
                                    return "transparent"
                                }

                                border.color: {
                                    if (isSelectedDay && !model.isToday) return root.selectedBorder
                                    if (model.isToday) return root.accentLitColor
                                    return "transparent"
                                }
                                border.width: (isSelectedDay || model.isToday) ? 1.5 : 0

                                scale: dayMouse.pressed ? 0.92 : (dayMouse.containsMouse ? 1.06 : 1.0)
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 120 } }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 1

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: String(model.day)
                                        font.family: root.bodyFontFamily
                                        font.pixelSize: model.isToday ? 12 : 11
                                        font.bold: model.isToday || isSelectedDay
                                        color: {
                                            if (model.isToday) return root.todayFg
                                            if (!model.isCurrentMonth) return root.textFaintColor
                                            if (isSelectedDay) return root.accentLitColor
                                            return root.textColor
                                        }
                                    }

                                    // Event indicator dot
                                    Rectangle {
                                        Layout.alignment: Qt.AlignHCenter
                                        width: 4
                                        height: 4
                                        radius: 2
                                        visible: hasEvents
                                        color: model.isToday ? root.todayFg : root.accentColor
                                    }
                                }

                                MouseArea {
                                    id: dayMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.selectedDay = model.day
                                        root.selectedMonth = model.month
                                        root.selectedYear = model.year
                                        if (model.month !== root.currentMonth) {
                                            root.currentMonth = model.month
                                            root.currentYear = model.year
                                        }
                                        if (root.isEditingEvent) {
                                            root.cancelEditing()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Divider
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Qt.alpha(CarbonCore.theme.fg, 0.08)
                }

                // ── 4. SELECTED DATE DETAILS & EVENTS SECTION ──
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6

                    // Section Header: Date label on left, "+ Add" button on right
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: "event"
                            font.family: root.iconFontFamily
                            font.pixelSize: 14
                            color: root.accentColor
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.formatSelectedBanner()
                            font.family: root.bodyFontFamily
                            font.pixelSize: 11
                            font.bold: true
                            color: root.textColor
                            elide: Text.ElideRight
                        }

                        // "+ Add" event button (visible when not editing)
                        Rectangle {
                            visible: !root.isEditingEvent
                            height: 24
                            width: addBtnRow.implicitWidth + 14
                            radius: 12
                            color: addBtnMouse.containsMouse ? Qt.alpha(root.accentColor, 0.22) : Qt.alpha(CarbonCore.theme.fg, 0.06)
                            border.color: Qt.alpha(root.accentColor, 0.40)
                            border.width: 1

                            RowLayout {
                                id: addBtnRow
                                anchors.centerIn: parent
                                spacing: 3

                                Text {
                                    text: "add"
                                    font.family: root.iconFontFamily
                                    font.pixelSize: 13
                                    color: root.accentLitColor
                                }

                                Text {
                                    text: "Add"
                                    font.family: root.bodyFontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: root.textColor
                                }
                            }

                            MouseArea {
                                id: addBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.startAddEvent()
                            }
                        }
                    }

                    // ── Inline Event Editor (Add / Edit) ──
                    Rectangle {
                        visible: root.isEditingEvent
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 12
                        color: Qt.alpha(CarbonCore.theme.fg, 0.04)
                        border.color: Qt.alpha(root.accentColor, 0.35)
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            Text {
                                text: root.editingEventId ? "Edit Event" : "New Event"
                                font.family: root.bodyFontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: root.accentLitColor
                            }

                            // Title Input
                            Rectangle {
                                Layout.fillWidth: true
                                height: 30
                                radius: 8
                                color: Qt.alpha(CarbonCore.theme.fg, 0.06)
                                border.color: titleInput.activeFocus ? root.accentColor : Qt.alpha(CarbonCore.theme.fg, 0.12)
                                border.width: 1

                                TextInput {
                                    id: titleInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: root.bodyFontFamily
                                    font.pixelSize: 11
                                    color: root.textColor
                                    selectByMouse: true
                                    Keys.onReturnPressed: root.saveEvent()
                                    Keys.onEscapePressed: root.cancelEditing()

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Event title..."
                                        font.family: root.bodyFontFamily
                                        font.pixelSize: 11
                                        color: root.textFaintColor
                                        visible: !titleInput.text && !titleInput.activeFocus
                                    }
                                }
                            }

                            // Time Input
                            Rectangle {
                                Layout.fillWidth: true
                                height: 28
                                radius: 8
                                color: Qt.alpha(CarbonCore.theme.fg, 0.06)
                                border.color: timeInput.activeFocus ? root.accentColor : Qt.alpha(CarbonCore.theme.fg, 0.12)
                                border.width: 1

                                TextInput {
                                    id: timeInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: root.bodyFontFamily
                                    font.pixelSize: 11
                                    color: root.textColor
                                    selectByMouse: true
                                    Keys.onReturnPressed: root.saveEvent()
                                    Keys.onEscapePressed: root.cancelEditing()

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Time (e.g. 15:00 or All day)..."
                                        font.family: root.bodyFontFamily
                                        font.pixelSize: 11
                                        color: root.textFaintColor
                                        visible: !timeInput.text && !timeInput.activeFocus
                                    }
                                }
                            }

                            // Action Buttons: Save & Cancel
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Item { Layout.fillWidth: true }

                                // Cancel Button
                                Rectangle {
                                    height: 26
                                    width: cancelTxt.implicitWidth + 16
                                    radius: 13
                                    color: cancelMouse.containsMouse ? Qt.alpha(CarbonCore.theme.fg, 0.12) : Qt.alpha(CarbonCore.theme.fg, 0.06)

                                    Text {
                                        id: cancelTxt
                                        anchors.centerIn: parent
                                        text: "Cancel"
                                        font.family: root.bodyFontFamily
                                        font.pixelSize: 10
                                        color: root.textColor
                                    }

                                    MouseArea {
                                        id: cancelMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.cancelEditing()
                                    }
                                }

                                // Save Button
                                Rectangle {
                                    height: 26
                                    width: saveTxt.implicitWidth + 18
                                    radius: 13
                                    color: root.accentColor
                                    opacity: saveMouse.containsMouse ? 0.85 : 1.0

                                    Text {
                                        id: saveTxt
                                        anchors.centerIn: parent
                                        text: "Save"
                                        font.family: root.bodyFontFamily
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.todayFg
                                    }

                                    MouseArea {
                                        id: saveMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.saveEvent()
                                    }
                                }
                            }
                        }
                    }

                    // ── Events List (Visible when NOT editing) ──
                    ListView {
                        id: eventsList
                        visible: !root.isEditingEvent
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: root.getSelectedEvents()

                        delegate: Rectangle {
                            width: eventsList.width
                            height: 32
                            radius: 8
                            color: Qt.alpha(CarbonCore.theme.fg, 0.04)
                            border.color: Qt.alpha(CarbonCore.theme.fg, 0.07)
                            border.width: 1

                            readonly property bool isUserEvent: Boolean(modelData.is_user === true)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 6

                                Text {
                                    text: modelData.icon || "📌"
                                    font.pixelSize: 12
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.title || "Event"
                                    font.family: root.bodyFontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    color: root.textColor
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: modelData.time || ""
                                    font.family: root.bodyFontFamily
                                    font.pixelSize: 10
                                    color: root.accentColor
                                    visible: (modelData.time && modelData.time !== "All day")
                                }

                                // Read-only indicator for festivals / holidays
                                Rectangle {
                                    visible: !isUserEvent
                                    height: 18
                                    width: festTagTxt.implicitWidth + 10
                                    radius: 9
                                    color: Qt.alpha(root.accentColor, 0.12)

                                    Text {
                                        id: festTagTxt
                                        anchors.centerIn: parent
                                        text: modelData.category ? (modelData.category.charAt(0).toUpperCase() + modelData.category.slice(1)) : "Holiday"
                                        font.family: root.bodyFontFamily
                                        font.pixelSize: 9
                                        color: root.accentLitColor
                                    }
                                }

                                // Edit Button (ONLY for user events)
                                Rectangle {
                                    visible: isUserEvent
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: editMouse.containsMouse ? Qt.alpha(root.accentColor, 0.22) : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "edit"
                                        font.family: root.iconFontFamily
                                        font.pixelSize: 13
                                        color: editMouse.containsMouse ? root.accentLitColor : root.textDimColor
                                    }

                                    MouseArea {
                                        id: editMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.startEditEvent(modelData)
                                    }
                                }

                                // Delete Button (ONLY for user events)
                                Rectangle {
                                    visible: isUserEvent
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: delMouse.containsMouse ? Qt.alpha("#ff5555", 0.20) : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "delete"
                                        font.family: root.iconFontFamily
                                        font.pixelSize: 13
                                        color: delMouse.containsMouse ? "#ff6b6b" : root.textDimColor
                                    }

                                    MouseArea {
                                        id: delMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.deleteEvent(modelData.id)
                                    }
                                }
                            }
                        }

                        // Empty state if no events
                        Text {
                            anchors.centerIn: parent
                            text: "No festivals or events scheduled"
                            font.family: root.bodyFontFamily
                            font.pixelSize: 11
                            color: root.textFaintColor
                            visible: eventsList.count === 0
                        }
                    }
                }
            }
        }
    }
    // === components/TacticalChronometer.qml ===
    /**
     * TacticalChronometer:
     * Variation 02: Quad Compass Rose Harmonic Rosette Clock.
     * Features:
     *   - 4-Petal Cardinal Rosette orbit with zero-touch text clearance
     *   - Dual counter-rotating stars (Primary Amber Supernova & Secondary Photon Star)
     *   - Smooth multi-segment fading comet ribbons
     *   - Pure floating typography (zero static rails or enclosing circles)
     *   - Live seconds micro-pill and letter-spaced date
     *   - 100% dynamic Matugen Theme tokens
     */
    component TacticalChronometer: Item {
        id: root

        implicitWidth: 320
        implicitHeight: 236

        property var currentDate: new Date()
        property string clockFormat: "12"
        property bool showDate: true

        property int hoursRaw: currentDate.getHours()
        property int minutesRaw: currentDate.getMinutes()
        property int secondsRaw: currentDate.getSeconds()

        property string hourStr: {
            let h = root.hoursRaw
            if (root.clockFormat !== "24") {
                h = h % 12 || 12
            }
            return (h < 10 ? "0" : "") + h
        }

        property string minStr: {
            let m = root.minutesRaw
            return (m < 10 ? "0" : "") + m
        }

        property string secStr: {
            let s = root.secondsRaw
            return (s < 10 ? "0" : "") + s
        }

        property string dateStr: {
            let d = root.currentDate
            let days = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
            let months = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
            return days[d.getDay()] + " " + d.getDate() + " " + months[d.getMonth()]
        }

        readonly property bool isActuallyVisible: root.visible && root.opacity > 0.01 && (!Window.window || Window.window.visible)
        Timer {
            interval: 1000
            repeat: true
            running: root.isActuallyVisible
            triggeredOnStart: true
            onTriggered: {
                root.currentDate = new Date()
            }
        }

        // Dial geometry constants
        readonly property real centerX: width / 2
        readonly property real centerY: height / 2

        // ── Superellipse Keep-Out Boundary ─────────────────────────────────────────
        // Guarantees stars and trails never touch or overlap the typography
        function getTextClearanceRadius(theta) {
            var w = 76.0
            var h = 40.0
            var n = 3.2
            var cosA = Math.abs(Math.cos(theta))
            var sinA = Math.abs(Math.sin(theta))
            var t1 = Math.pow(cosA / w, n)
            var t2 = Math.pow(sinA / h, n)
            return Math.pow(t1 + t2, -1.0 / n)
        }

        // ── 60 FPS Kinetic Rosette Engine ─────────────────────────────────────────
        property real animTime: 0.0
        property real p1X: root.centerX
        property real p1Y: root.centerY
        property real p2X: root.centerX
        property real p2Y: root.centerY

        property real beaconPulse: 0.0
        SequentialAnimation on beaconPulse {
            loops: Animation.Infinite
            running: root.isActuallyVisible
            NumberAnimation { from: 0.0; to: 1.0; duration: 1400; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1.0; to: 0.0; duration: 1400; easing.type: Easing.InOutSine }
        }

        // Trail buffers (longer buffer for sweeping graceful petal ribbons)
        property var trail1: []
        property var trail2: []
        readonly property int maxTrail: 46

        function updateOrbits(dt) {
            root.animTime += dt

            var t = root.animTime
            var speed = 1.15
            var cx = root.centerX
            var cy = root.centerY

            // Star 1 (Clockwise, Primary Supernova)
            var th1 = t * speed
            var rClear1 = root.getTextClearanceRadius(th1)
            var lobe1 = (1.0 + Math.cos(4.0 * th1)) * 0.5
            var r1 = rClear1 + 5.0 + lobe1 * 24.0
            root.p1X = cx + r1 * Math.cos(th1)
            root.p1Y = cy + r1 * Math.sin(th1)

            // Star 2 (Counter-Clockwise, Secondary Photon Star)
            var th2 = -t * speed + Math.PI * 0.5
            var rClear2 = root.getTextClearanceRadius(th2)
            var lobe2 = (1.0 + Math.cos(4.0 * th2)) * 0.5
            var r2 = rClear2 + 5.0 + lobe2 * 24.0
            root.p2X = cx + r2 * Math.cos(th2)
            root.p2Y = cy + r2 * Math.sin(th2)

            // Update trail 1
            var t1 = root.trail1
            t1.push({ x: root.p1X, y: root.p1Y })
            if (t1.length > root.maxTrail) t1.shift()
            root.trail1 = t1

            // Update trail 2
            var t2 = root.trail2
            t2.push({ x: root.p2X, y: root.p2Y })
            if (t2.length > root.maxTrail) t2.shift()
            root.trail2 = t2
        }

        FrameAnimation {
            id: frameAnim
            running: root.visible
            onTriggered: {
                root.updateOrbits(frameTime)
                rosetteCanvas.requestPaint()
            }
        }

        /* ── Canvas Layer: Dual Smooth Fading Rosette Comet Ribbons ────────────── */
        Canvas {
            id: rosetteCanvas
            anchors.fill: parent
            renderTarget: Canvas.FramebufferObject
            renderStrategy: Canvas.Threaded
            antialiasing: true

            onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)

                // Draw Trail 1 (Primary Amber Gold Flame)
                var t1 = root.trail1
                var len1 = t1.length
                if (len1 > 1) {
                    for (var i = 1; i < len1; i++) {
                        var progress1 = i / len1
                        var alpha1 = progress1 * 0.72
                        ctx.beginPath()
                        ctx.moveTo(t1[i - 1].x, t1[i - 1].y)
                        ctx.lineTo(t1[i].x, t1[i].y)
                        ctx.strokeStyle = Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, alpha1)
                        ctx.lineWidth = progress1 * 4.2
                        ctx.lineCap = "round"
                        ctx.stroke()
                    }
                }

                // Draw Trail 2 (Secondary Photon Star Ribbon)
                var t2 = root.trail2
                var len2 = t2.length
                if (len2 > 1) {
                    for (var j = 1; j < len2; j++) {
                        var progress2 = j / len2
                        var alpha2 = progress2 * 0.58
                        ctx.beginPath()
                        ctx.moveTo(t2[j - 1].x, t2[j - 1].y)
                        ctx.lineTo(t2[j].x, t2[j].y)
                        ctx.strokeStyle = Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, alpha2)
                        ctx.lineWidth = progress2 * 2.8
                        ctx.lineCap = "round"
                        ctx.stroke()
                    }
                }
            }
        }

        /* ── Star 1: Primary Amber Supernova Orb ───────────────────────────────── */
        Item {
            id: star1Node
            x: root.p1X - width / 2
            y: root.p1Y - height / 2
            width: 16
            height: 16

            // Pulsing Soft Glow Halo
            Rectangle {
                anchors.centerIn: parent
                width: 22 + root.beaconPulse * 6
                height: width
                radius: width / 2
                color: CarbonCore.theme.primary
                opacity: 0.35 - root.beaconPulse * 0.18
            }

            // Outer Accent Ring
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Qt.rgba(CarbonCore.theme.bg.r, CarbonCore.theme.bg.g, CarbonCore.theme.bg.b, 0.88)
                border.color: CarbonCore.theme.primary
                border.width: 1.5

                // Inner Solid Glowing Orb Core
                Rectangle {
                    anchors.centerIn: parent
                    width: 6
                    height: 6
                    radius: 3
                    color: CarbonCore.theme.primary
                }
            }
        }

        /* ── Star 2: Secondary Photon Star ─────────────────────────────────────── */
        Item {
            id: star2Node
            x: root.p2X - width / 2
            y: root.p2Y - height / 2
            width: 12
            height: 12

            // Outer Soft Halo
            Rectangle {
                anchors.centerIn: parent
                width: 16
                height: 16
                radius: 8
                color: CarbonCore.theme.fg
                opacity: 0.22
            }

            // Outer Ring
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Qt.rgba(CarbonCore.theme.bg.r, CarbonCore.theme.bg.g, CarbonCore.theme.bg.b, 0.90)
                border.color: CarbonCore.theme.fg
                border.width: 1.2

                // Inner Crisp Photon Core
                Rectangle {
                    anchors.centerIn: parent
                    width: 4
                    height: 4
                    radius: 2
                    color: CarbonCore.theme.fg
                }
            }
        }

        /* ── Center Digital Time & Date (Pure Minimalist Floating Typography) ──── */
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 4
            z: 10

            // Big Bold Digital Time (Optically and mathematically dead-centered)
            Item {
                id: timeReadoutItem
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 140
                implicitHeight: timeColon.implicitHeight

                Text {
                    id: timeColon
                    anchors.centerIn: parent
                    text: ":"
                    font.family: CarbonCore.theme.fontFamily
                    font.pixelSize: CarbonCore.theme.fontPx(38)
                    font.weight: Font.Light
                    color: CarbonCore.theme.primary
                    opacity: 0.7 + root.beaconPulse * 0.3
                }

                Text {
                    id: hourText
                    anchors.right: timeColon.left
                    anchors.rightMargin: 1
                    anchors.verticalCenter: timeColon.verticalCenter
                    text: root.hourStr
                    font.family: CarbonCore.theme.fontFamily
                    font.pixelSize: CarbonCore.theme.fontPx(38)
                    font.weight: Font.Black
                    color: CarbonCore.theme.fg
                }

                Text {
                    id: minText
                    anchors.left: timeColon.right
                    anchors.leftMargin: 1
                    anchors.verticalCenter: timeColon.verticalCenter
                    text: root.minStr
                    font.family: CarbonCore.theme.fontFamily
                    font.pixelSize: CarbonCore.theme.fontPx(38)
                    font.weight: Font.Black
                    color: CarbonCore.theme.fg
                }

                /* Click to toggle 12h / 24h format */
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.clockFormat = (root.clockFormat === "24" ? "12" : "24")
                    }
                }
            }

            // Symmetrically Balanced Date & Seconds (Optically and mathematically dead-centered)
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6
                visible: root.showDate

                // Left Balancer: Year
                Text {
                    text: root.currentDate.getFullYear()
                    font.family: CarbonCore.theme.fontFamily
                    font.pixelSize: CarbonCore.theme.fontPx(8.5)
                    font.weight: Font.Bold
                    font.letterSpacing: 0.8
                    color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.40)
                }

                Rectangle {
                    width: 3
                    height: 3
                    radius: 1.5
                    color: CarbonCore.theme.primary
                    opacity: 0.50
                }

                // Center: Date (THU 29 OCT) - Dead-centered directly under colon
                Text {
                    text: root.dateStr
                    font.family: CarbonCore.theme.fontFamily
                    font.pixelSize: CarbonCore.theme.fontPx(9.5)
                    font.weight: Font.Bold
                    font.letterSpacing: 1.4
                    color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.75)
                }

                Rectangle {
                    width: 3
                    height: 3
                    radius: 1.5
                    color: CarbonCore.theme.primary
                    opacity: 0.50
                }

                // Right Balancer: Seconds
                Text {
                    text: root.secStr + "s"
                    font.family: CarbonCore.theme.fontFamily
                    font.pixelSize: CarbonCore.theme.fontPx(8.5)
                    font.weight: Font.Bold
                    font.letterSpacing: 0.8
                    color: CarbonCore.theme.primary
                }
            }

            // Ambient Vibe Engine Line (GreetingEngine)
            Item {
                id: vibeWrapper
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 12
                implicitWidth: vibeText.implicitWidth + 24
                implicitHeight: vibeText.implicitHeight + 8

                property real textOpacity: 1.0

                SequentialAnimation {
                    id: shuffleCrossFade
                    NumberAnimation {
                        target: vibeWrapper
                        property: "textOpacity"
                        to: 0.0
                        duration: 80
                        easing.type: Easing.OutQuad
                    }
                    ScriptAction {
                        script: CarbonCore.greetingEngine.shuffle()
                    }
                    NumberAnimation {
                        target: vibeWrapper
                        property: "textOpacity"
                        to: 1.0
                        duration: 80
                        easing.type: Easing.InQuad
                    }
                }

                Text {
                    id: vibeText
                    anchors.centerIn: parent
                    text: CarbonCore.greetingEngine.currentLine
                    font.family: CarbonCore.theme.fontFamily
                    font.pixelSize: CarbonCore.theme.fontPx(11)
                    font.weight: Font.Medium
                    color: Qt.rgba(1, 1, 1, vibeMouse.containsMouse ? 0.88 : 0.55)
                    opacity: vibeWrapper.textOpacity

                    Behavior on color {
                        ColorAnimation { duration: 150 }
                    }
                }

                MouseArea {
                    id: vibeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!shuffleCrossFade.running) {
                            shuffleCrossFade.start()
                        }
                    }
                }
            }
        }
    }
    // === components/TacticalPomodoro.qml ===
    /**
     * TacticalPomodoro:
     * Hybrid Focus Sprint Matrix + Interactive Tasklist (Fusion of Concepts 3 & 4).
     * Features:
     *   - Miniature Orbital Compass Ring with traveling photon star (matches clock geometry)
     *   - Live Pomodoro sprint countdown (25m Focus / 5m Break) with Start/Pause/Reset/+5m controls
     *   - Bento Glass Hero card with active objective and progress bar
     *   - Interactive Queued Directives list (click any task to focus it, checkbox to complete)
     *   - Daily streak and sprint completion pips
     *   - 100% dynamic bindings to Matugen Theme tokens
     */
    component TacticalPomodoro: Item {
        id: root

        implicitWidth: 260
        implicitHeight: 210

        // ── Live Synced Focus State (carbon-pomodoro.json + carbon-todos.json) ──
        readonly property string _pomoCfgDir: Quickshell.env("CARBON_CONFIG_DIR") || ((Quickshell.env("HOME") || "") + "/.config/carbon")
        property string currentMode: "focus"
        property int focusDuration: 25 * 60
        property int breakDuration: 5 * 60
        property int secondsLeft: focusDuration
        property int overtimeSec: 0
        property real targetEndEpoch: 0
        property bool isRunning: false
        property bool isFlowOvertime: false
        property string activeIntentText: "General Focus"
        property string activeIntentTag: "#Work"
        property int streakDays: 0
        property int completedSprints: 0
        property int goalSprints: 8

        function launchFocusApp(arg) {
            var cmd = [(Quickshell.env("HOME") || "") + "/.config/carbon/scripts/carbon-pomodoro"]
            if (arg) cmd.push(arg)
            Quickshell.execDetached(cmd)
        }

        function syncWallClock() {
            if (!root.isRunning || root.targetEndEpoch <= 0) return
            var diff = Math.round(root.targetEndEpoch - (Date.now() / 1000.0))
            if (diff >= 0) {
                root.secondsLeft = diff
                root.overtimeSec = 0
                root.isFlowOvertime = false
            } else {
                root.secondsLeft = 0
                root.overtimeSec = -diff
                root.isFlowOvertime = true
            }
            ringCanvas.requestPaint()
        }

        function loadPomoState() {
            try {
                var txt = pomoStateFile.text().trim()
                if (!txt) return
                var d = JSON.parse(txt)
                root.isRunning = Boolean(d.running)
                root.currentMode = (d.phase === "short_break" || d.phase === "long_break") ? "break" : "focus"
                root.focusDuration = parseInt(d.workSec || 1500) || 1500
                root.breakDuration = parseInt(d.breakSec || 300) || 300
                root.completedSprints = parseInt(d.todaySessions || 0) || 0
                root.goalSprints = Math.max(1, parseInt(d.targetSessions || 8) || 8)
                root.streakDays = parseInt(d.streakDays || 0) || 0
                root.activeIntentText = String(d.activeTask || "General Focus")
                root.activeIntentTag = "#" + String(d.activeTag || "Work")
                root.targetEndEpoch = Number(d.targetEndEpoch || 0)
                if (root.isRunning && root.targetEndEpoch > 0) {
                    root.syncWallClock()
                } else {
                    root.secondsLeft = Math.max(0, parseInt(d.remaining !== undefined ? d.remaining : root.focusDuration))
                    root.overtimeSec = parseInt(d.overtimeSec || 0) || 0
                    root.isFlowOvertime = Boolean(d.flowOvertime)
                    ringCanvas.requestPaint()
                }
            } catch (e) {}
        }

        function loadTodos() {
            try {
                var txt = pomoTodosFile.text().trim()
                if (!txt) { root.taskList = []; return }
                var arr = JSON.parse(txt)
                var out = []
                for (var i = 0; i < Math.min(4, arr.length); i++) {
                    var t = arr[i]
                    out.push({
                        id: t.id,
                        text: String(t.text || ""),
                        tag: "#" + String(t.tag || "Work"),
                        completed: Boolean(t.done),
                        active: String(t.text || "") === root.activeIntentText
                    })
                }
                root.taskList = out
            } catch (e) {}
        }

        FileView {
            id: pomoStateFile
            path: root._pomoCfgDir + "/carbon-pomodoro.json"
            watchChanges: true; blockLoading: true; printErrors: false
            onLoaded: root.loadPomoState()
            onFileChanged: { reload(); root.loadPomoState() }
        }
        FileView {
            id: pomoTodosFile
            path: root._pomoCfgDir + "/carbon-todos.json"
            watchChanges: true; blockLoading: true; printErrors: false
            onLoaded: root.loadTodos()
            onFileChanged: { reload(); root.loadTodos() }
        }
        onVisibleChanged: { if (visible) { pomoStateFile.reload(); loadPomoState(); pomoTodosFile.reload(); loadTodos() } }

        readonly property string timeDisplayStr: {
            var secs = root.isFlowOvertime ? root.overtimeSec : root.secondsLeft
            var m = Math.floor(secs / 60)
            var s = secs % 60
            return (root.isFlowOvertime ? "+" : "") + (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
        }

        readonly property real progress: {
            if (root.isFlowOvertime) return 1.0
            var total = root.currentMode === "focus" ? root.focusDuration : root.breakDuration
            if (total <= 0) return 0.0
            return Math.max(0.0, Math.min(1.0, (total - root.secondsLeft) / total))
        }

        Timer {
            id: countdownTimer
            interval: 1000
            repeat: true
            running: root.visible && root.isRunning
            onTriggered: root.syncWallClock()
        }

        property var taskList: []

        function setActiveTask(index) {
            var list = []
            for (var i = 0; i < root.taskList.length; i++) {
                var item = root.taskList[i]
                list.push({
                    text: item.text,
                    tag: item.tag,
                    completed: item.completed,
                    active: (i === index)
                })
            }
            root.taskList = list
        }

        function toggleTaskComplete(index) {
            var list = []
            for (var i = 0; i < root.taskList.length; i++) {
                var item = root.taskList[i]
                if (i === index) {
                    list.push({
                        text: item.text,
                        tag: item.tag,
                        completed: !item.completed,
                        active: item.active
                    })
                } else {
                    list.push(item)
                }
            }
            root.taskList = list
        }

        readonly property string activeTaskText: root.activeIntentText

        readonly property string activeTaskTag: root.activeIntentTag

        // ── Layout Structure ──────────────────────────────────────────────────────
        ColumnLayout {
            anchors.fill: parent
            spacing: 7

            /* ── Header: Telemetry & Mode Selector ───────────────────────────────── */
            RowLayout {
                Layout.fillWidth: true

                RowLayout {
                    spacing: 5
                    Rectangle {
                        width: 5
                        height: 5
                        radius: 2.5
                        color: root.isRunning ? CarbonCore.theme.primary : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.40)
                        opacity: root.isRunning ? 0.9 : 0.5
                    }

                    Text {
                        text: "FOCUS DIRECTIVES"
                        font.family: CarbonCore.theme.fontFamily
                        font.pixelSize: CarbonCore.theme.fontPx(8.5)
                        font.weight: Font.Bold
                        font.letterSpacing: 1.4
                        color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.70)
                    }
                }

                Item { Layout.fillWidth: true }

                // Mode Pill Button: [ 25M FOCUS ] or [ 05M BREAK ]
                Rectangle {
                    implicitWidth: modeText.implicitWidth + 12
                    implicitHeight: 18
                    radius: 4
                    color: root.currentMode === "focus" 
                        ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.16)
                        : Qt.rgba(0.2, 0.8, 0.5, 0.16)
                    border.color: root.currentMode === "focus"
                        ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.35)
                        : Qt.rgba(0.2, 0.8, 0.5, 0.4)
                    border.width: 1

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.isRunning = false
                            if (root.currentMode === "focus") {
                                root.currentMode = "break"
                                root.secondsLeft = root.breakDuration
                            } else {
                                root.currentMode = "focus"
                                root.secondsLeft = root.focusDuration
                            }
                            ringCanvas.requestPaint()
                        }
                    }

                    Text {
                        id: modeText
                        anchors.centerIn: parent
                        text: root.currentMode === "focus" ? "25M FOCUS" : "05M BREAK"
                        font.family: CarbonCore.theme.fontFamily
                        font.pixelSize: CarbonCore.theme.fontPx(8)
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                        color: root.currentMode === "focus" ? CarbonCore.theme.primary : "#50fa7b"
                    }
                }
            }

            /* ── Bento Orbital Hero Card (Focus Sprint Matrix) ──────────────────── */
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 74
                radius: 10
                color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.08)
                border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, root.isRunning ? 0.38 : 0.20)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 9

                    // 1. Miniature Orbital Compass Ring
                    Item {
                        id: ringContainer
                        width: 48
                        height: 48
                        Layout.alignment: Qt.AlignVCenter

                        Canvas {
                            id: ringCanvas
                            anchors.fill: parent
                            renderTarget: Canvas.FramebufferObject
                            renderStrategy: Canvas.Threaded
                            antialiasing: true

                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                var cx = width / 2
                                var cy = height / 2
                                var r = 19

                                // Base Track
                                ctx.beginPath()
                                ctx.arc(cx, cy, r, 0, Math.PI * 2)
                                ctx.strokeStyle = Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.12)
                                ctx.lineWidth = 2.2
                                ctx.stroke()

                                // Active Progress Arc
                                var startAngle = -Math.PI / 2
                                var sweep = root.progress * (Math.PI * 2)
                                var endAngle = startAngle + sweep

                                if (sweep > 0.01) {
                                    ctx.beginPath()
                                    ctx.arc(cx, cy, r, startAngle, endAngle)
                                    ctx.strokeStyle = root.currentMode === "focus" ? CarbonCore.theme.primary : Qt.rgba(0.2, 0.8, 0.5, 0.9)
                                    ctx.lineWidth = 2.8
                                    ctx.lineCap = "round"
                                    ctx.stroke()

                                    // Photon Star on Tip
                                    var px = cx + r * Math.cos(endAngle)
                                    var py = cy + r * Math.sin(endAngle)
                                    ctx.beginPath()
                                    ctx.arc(px, py, 2.6, 0, Math.PI * 2)
                                    ctx.fillStyle = "#ffffff"
                                    ctx.fill()
                                }
                            }
                        }

                        // Inside Ring: Minutes Remaining
                        Text {
                            anchors.centerIn: parent
                            text: Math.ceil(root.secondsLeft / 60) + "m"
                            font.family: CarbonCore.theme.fontFamily
                            font.pixelSize: CarbonCore.theme.fontPx(10)
                            font.weight: Font.Black
                            color: CarbonCore.theme.fg
                        }
                    }

                    // 2. Active Directive & Action Controls
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                text: "[ TARGET OP ]"
                                font.family: CarbonCore.theme.fontFamily
                                font.pixelSize: CarbonCore.theme.fontPx(7.5)
                                font.weight: Font.Bold
                                font.letterSpacing: 0.8
                                color: CarbonCore.theme.primary
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: root.timeDisplayStr
                                font.family: CarbonCore.theme.fontFamily
                                font.pixelSize: CarbonCore.theme.fontPx(12)
                                font.weight: Font.Black
                                color: root.isRunning ? CarbonCore.theme.primary : CarbonCore.theme.fg
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.activeTaskText
                            font.family: CarbonCore.theme.fontFamily
                            font.pixelSize: CarbonCore.theme.fontPx(11)
                            font.weight: Font.Bold
                            color: CarbonCore.theme.fg
                            elide: Text.ElideRight
                        }

                        // Quick Action Buttons Bar
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5

                            // Play / Pause Button
                            Rectangle {
                                implicitWidth: 54
                                implicitHeight: 18
                                radius: 4
                                color: root.isRunning 
                                    ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25)
                                    : CarbonCore.theme.primary

                                Text {
                                    anchors.centerIn: parent
                                    text: root.isRunning ? "PAUSE" : "START"
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: CarbonCore.theme.fontPx(8)
                                    font.weight: Font.Black
                                    color: root.isRunning ? CarbonCore.theme.primary : CarbonCore.theme.bg
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.launchFocusApp("--toggle")
                                }
                            }

                            // +5m Button
                            Rectangle {
                                implicitWidth: 32
                                implicitHeight: 18
                                radius: 4
                                color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.08)
                                border.color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.15)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "+5m"
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: CarbonCore.theme.fontPx(8)
                                    font.weight: Font.Bold
                                    color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.80)
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.launchFocusApp("--add5")
                                }
                            }

                            // Reset Button
                            Rectangle {
                                implicitWidth: 22
                                implicitHeight: 18
                                radius: 4
                                color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.08)
                                border.color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.15)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "↗"
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                    font.weight: Font.Bold
                                    color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.70)
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.launchFocusApp("")
                                }
                            }
                        }
                    }
                }
            }

            /* ── Directives Backlog (Tasks List) ────────────────────────────────── */
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 4

                Repeater {
                    model: root.taskList

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: 6
                        color: modelData.active 
                            ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.10)
                            : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.03)
                        border.color: modelData.active
                            ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.28)
                            : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.08)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 7
                            spacing: 7

                            // Checkbox (Click to toggle complete)
                            Rectangle {
                                width: 14
                                height: 14
                                radius: 3
                                color: modelData.completed ? CarbonCore.theme.primary : "transparent"
                                border.color: modelData.completed ? CarbonCore.theme.primary : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.35)
                                border.width: 1.2

                                Text {
                                    anchors.centerIn: parent
                                    visible: modelData.completed
                                    text: "✓"
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                    font.weight: Font.Black
                                    color: CarbonCore.theme.bg
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleTaskComplete(index)
                                }
                            }

                            // Task Title (Click to promote to active sprint)
                            Text {
                                Layout.fillWidth: true
                                text: modelData.text
                                font.family: CarbonCore.theme.fontFamily
                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                font.weight: modelData.active ? Font.Bold : Font.Medium
                                font.strikeout: modelData.completed
                                color: modelData.completed 
                                    ? Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.35)
                                    : (modelData.active ? CarbonCore.theme.fg : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.80))
                                elide: Text.ElideRight

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setActiveTask(index)
                                }
                            }

                            // Tag Pill
                            Rectangle {
                                implicitWidth: tagTxt.implicitWidth + 8
                                implicitHeight: 15
                                radius: 3
                                color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.12)

                                Text {
                                    id: tagTxt
                                    anchors.centerIn: parent
                                    text: modelData.tag
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: CarbonCore.theme.fontPx(7.5)
                                    font.weight: Font.Bold
                                    color: CarbonCore.theme.primary
                                }
                            }
                        }
                    }
                }
            }

            /* ── Footer: Completed Sprints & Streak ──────────────────────────────── */
            RowLayout {
                Layout.fillWidth: true

                RowLayout {
                    spacing: 3
                    Text {
                        text: "SPRINTS:"
                        font.family: CarbonCore.theme.fontFamily
                        font.pixelSize: CarbonCore.theme.fontPx(7.5)
                        font.weight: Font.Bold
                        color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.45)
                    }

                    Repeater {
                        model: root.goalSprints
                        Rectangle {
                            width: 5
                            height: 5
                            radius: 2.5
                            color: index < root.completedSprints 
                                ? CarbonCore.theme.primary 
                                : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.15)
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                RowLayout {
                    spacing: 3
                    Text {
                        text: "🔥"
                        font.pixelSize: CarbonCore.theme.fontPx(9)
                    }
                    Text {
                        text: root.streakDays + "-DAY STREAK"
                        font.family: CarbonCore.theme.fontFamily
                        font.pixelSize: CarbonCore.theme.fontPx(7.5)
                        font.weight: Font.Bold
                        color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.60)
                    }
                }
            }
        }
    }
    // === modules/lock/UnifiedCarbonAtom.qml ===
    /**
     * UnifiedCarbonAtom:
     * The single source of truth for the Carbon Bohr atom across both
     * LockTransitionOverlay (desktop overlay) and LockSurface (session lock).
     *
     * Geometry & Visual Specs:
     *   - Orbits: Inner K-shell r = 24px (2 electrons), Outer L-shell r = 38px (4 electrons)
     *   - Seal Ring: r = 50px (strokeWidth: 1.8)
     *   - Central Glyph: "C" in Theme.accent / #00F0FF (bold, pixelSize: Theme.fontPx(32))
     *   - Flash Disc: expanding white core (r up to 40px)
     *   - Pulse Rings: shockwaves expanding outward at key transition stamps
     *   - Rotation: continuous rotation driven by continuous time (0.0004 rad/ms)
     */
    component UnifiedCarbonAtom: Item {
        id: atomRoot

        implicitWidth: 120
        implicitHeight: 120

        // Drives: reads from LockTransition singleton
        readonly property string phase: CarbonCore.lockTransition.phase
        readonly property real t: CarbonCore.lockTransition.t
        readonly property real u: CarbonCore.lockTransition.u

        function easeInCubic(p) {
            return Math.pow(Math.max(0.0, Math.min(1.0, p)), 3.0)
        }

        function easeOutCubic(p) {
            var x = Math.max(0.0, Math.min(1.0, p))
            return 1.0 - Math.pow(1.0 - x, 3.0)
        }

        function easeInOutCubic(p) {
            var x = Math.max(0.0, Math.min(1.0, p))
            return x < 0.5 ? 4.0 * x * x * x : 1.0 - Math.pow(-2.0 * x + 2.0, 3.0) / 2.0
        }

        // Continuous rotation time tracker
        property real continuousTime: 0.0
        FrameAnimation {
            running: atomRoot.visible && (atomRoot.opacity > 0.001)
            onTriggered: {
                atomRoot.continuousTime += 16.67
            }
        }

        /* ── A. Flash Disc (at t = 380-720ms to 40px, or u = 850-1200ms to 34px) ── */
        Rectangle {
            anchors.centerIn: parent
            readonly property real flashP: {
                if (atomRoot.phase === "locking") return Math.max(0.0, Math.min(1.0, (atomRoot.t - 380.0) / 340.0))
                if (atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") {
                    return Math.max(0.0, Math.min(1.0, (atomRoot.u - 850.0) / 350.0))
                }
                return 0.0
            }
            width: (atomRoot.phase === "locking" ? 44.0 : 34.0) * atomRoot.easeOutCubic(flashP)
            height: width
            radius: width / 2
            color: "#FFFFFF"
            opacity: (atomRoot.phase === "locking" ? 0.80 : 0.60) * (1.0 - flashP)
            visible: (atomRoot.phase === "locking" && atomRoot.t >= 380.0 && atomRoot.t <= 720.0) ||
                     ((atomRoot.phase === "post_unlock" || atomRoot.phase === "unlocking") && atomRoot.u >= 850.0 && atomRoot.u <= 1200.0)
        }

        /* ── B. Orbital Guides (Faint rings r=24 and r=38) ── */
        Item {
            anchors.centerIn: parent
            width: 1
            height: 1
            visible: (atomRoot.phase === "locking" && atomRoot.t >= 440.0) ||
                     (atomRoot.phase === "locked") ||
                     ((atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") && atomRoot.u <= 950.0)

            readonly property real guideAlpha: {
                if (atomRoot.phase === "locking") {
                    var p = Math.max(0.0, Math.min(1.0, (atomRoot.t - 440.0) / 450.0))
                    return atomRoot.easeOutCubic(p) * 0.15
                }
                if (atomRoot.phase === "locked") return 0.15
                if (atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") {
                    var p2 = Math.max(0.0, Math.min(1.0, (atomRoot.u - 600.0) / 350.0))
                    return (1.0 - atomRoot.easeInCubic(p2)) * 0.15
                }
                return 0.0
            }

            // Inner orbit guide r=24
            Rectangle {
                anchors.centerIn: parent
                width: 48
                height: 48
                radius: 24
                color: "transparent"
                border.color: "#FFFFFF"
                border.width: 1.0
                opacity: parent.guideAlpha
            }

            // Outer orbit guide r=38
            Rectangle {
                anchors.centerIn: parent
                width: 76
                height: 76
                radius: 38
                color: "transparent"
                border.color: "#FFFFFF"
                border.width: 1.0
                opacity: parent.guideAlpha
            }
        }

        /* ── C. Central "C" Glyph ── */
        Text {
            id: atomLetter
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 1
            text: "C"
            font.family: CarbonCore.theme.font
            font.pixelSize: CarbonCore.theme.fontPx(24)
            font.bold: true
            color: "#FFFFFF"

            readonly property real cPopP: Math.max(0.0, Math.min(1.0, (atomRoot.t - 420.0) / 360.0))
            readonly property real cFadeP: Math.max(0.0, Math.min(1.0, (atomRoot.u - 650.0) / 300.0))

            scale: {
                if (atomRoot.phase === "locking") {
                    if (atomRoot.t < 420.0) return 0.0
                    return 1.5 - 0.5 * atomRoot.easeOutCubic(cPopP)
                } else if (atomRoot.phase === "locked") {
                    return 1.0
                } else if (atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") {
                    if (atomRoot.u < 650.0) return 1.0
                    return 1.0 - 0.4 * atomRoot.easeInCubic(cFadeP) // 1.0 -> 0.6
                }
                return 0.0
            }

            opacity: {
                if (atomRoot.phase === "locking") {
                    if (atomRoot.t < 420.0) return 0.0
                    return atomRoot.easeOutCubic(cPopP)
                } else if (atomRoot.phase === "locked") {
                    return 1.0
                } else if (atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") {
                    if (atomRoot.u < 650.0) return 1.0
                    return Math.max(0.0, 1.0 - atomRoot.easeInCubic(cFadeP))
                }
                return 0.0
            }
        }

        /* ── D. Seal Ring (r = 50px, stroke: 1.8px) ── */
        Item {
            id: sealRingGroup
            anchors.centerIn: parent
            width: 100
            height: 100
            visible: (atomRoot.phase === "locking" && atomRoot.t >= 440.0) ||
                     (atomRoot.phase === "locked") ||
                     ((atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") && atomRoot.u <= 750.0)

            readonly property real sweepP: {
                if (atomRoot.phase === "locking") {
                    var p = Math.max(0.0, Math.min(1.0, (atomRoot.t - 440.0) / 450.0))
                    return atomRoot.easeOutCubic(p)
                }
                if (atomRoot.phase === "locked") return 1.0
                if (atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") {
                    var up = Math.max(0.0, Math.min(1.0, (atomRoot.u - 400.0) / 350.0))
                    return 1.0 - atomRoot.easeOutCubic(up)
                }
                return 0.0
            }

            readonly property real ringOpacity: {
                if (atomRoot.phase === "locking") {
                    return atomRoot.t < 890.0 ? 1.0 : (1.0 - 0.78 * Math.min(1.0, (atomRoot.t - 890.0) / 300.0))
                }
                if (atomRoot.phase === "locked") return 0.22
                if (atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") {
                    return (sweepP > 0.01 && sweepP < 0.99) ? 1.0 : 0.22
                }
                return 0.22
            }

            Shape {
                anchors.fill: parent
                layer.enabled: true
                ShapePath {
                    strokeColor: CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
                    strokeWidth: 1.8
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    startX: 50
                    startY: 0

                    PathAngleArc {
                        centerX: 50
                        centerY: 50
                        radiusX: 50
                        radiusY: 50
                        startAngle: -90
                        sweepAngle: 360 * sealRingGroup.sweepP
                    }
                }
                opacity: sealRingGroup.ringOpacity
            }

            // Pulse Ring on Lock finish (at t = 890ms: radius 50 -> 74, alpha 0.5 -> 0, 450ms)
            Rectangle {
                anchors.centerIn: parent
                readonly property real pulseP: Math.max(0.0, Math.min(1.0, (atomRoot.t - 890.0) / 450.0))
                width: (50.0 + 24.0 * pulseP) * 2
                height: width
                radius: width / 2
                color: "transparent"
                border.color: CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
                border.width: 1.6
                opacity: 0.50 * (1.0 - pulseP)
                visible: atomRoot.phase === "locking" && atomRoot.t >= 890.0 && atomRoot.t <= 1340.0
            }

            // Pulse Ring on Unlock start (at u = 300ms: radius 30 -> 64, alpha 0.5 -> 0, 350ms)
            Rectangle {
                anchors.centerIn: parent
                readonly property real unlockPulseP: Math.max(0.0, Math.min(1.0, (atomRoot.u - 300.0) / 350.0))
                width: (30.0 + 34.0 * unlockPulseP) * 2
                height: width
                radius: width / 2
                color: "transparent"
                border.color: CarbonCore.theme.accent ? CarbonCore.theme.accent : "#00F0FF"
                border.width: 1.6
                opacity: 0.50 * (1.0 - unlockPulseP)
                visible: (atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") && atomRoot.u >= 300.0 && atomRoot.u <= 650.0
            }
        }

        /* ── E. 6 Electrons Burst & Orbits (inner r=24, outer r=38, rotation 0.0004 rad/ms) ── */
        Item {
            id: electronsGroup
            anchors.centerIn: parent
            width: 1
            height: 1
            visible: (atomRoot.phase === "locking" && atomRoot.t >= 440.0) ||
                     (atomRoot.phase === "locked") ||
                     ((atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") && atomRoot.u <= 950.0)

            readonly property real burstP: Math.max(0.0, Math.min(1.0, (atomRoot.t - 440.0) / 450.0))
            readonly property real drainP: Math.max(0.0, Math.min(1.0, (atomRoot.u - 550.0) / 350.0))

            readonly property real orbitScale: {
                if (atomRoot.phase === "locking") return atomRoot.easeOutCubic(burstP)
                if (atomRoot.phase === "locked") return 1.0
                if (atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") {
                    return 1.0 - atomRoot.easeInCubic(drainP)
                }
                return 1.0
            }
            readonly property real swirlOffset: {
                if (atomRoot.phase === "locking") return 2.0 * (1.0 - burstP)
                if (atomRoot.phase === "locked") return 0.0
                if (atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") {
                    return -2.0 * atomRoot.easeInCubic(drainP)
                }
                return 0.0
            }
            readonly property real electronAlpha: {
                if (atomRoot.phase === "locking") return burstP
                if (atomRoot.phase === "locked") return 1.0
                if (atomRoot.phase === "unlocking" || atomRoot.phase === "post_unlock") {
                    return 1.0 - drainP
                }
                return 1.0
            }

            readonly property real ang: atomRoot.continuousTime * 0.0004
            readonly property real innerRot: swirlOffset + ang
            readonly property real outerRot: -swirlOffset - ang * 0.70

            // 2 Inner electrons (radius 24)
            Repeater {
                model: [0, Math.PI]
                Rectangle {
                    required property real modelData
                    readonly property real angle: modelData + electronsGroup.innerRot
                    readonly property real r: 24.0 * electronsGroup.orbitScale
                    x: Math.cos(angle) * r - 3
                    y: Math.sin(angle) * r - 3
                    width: 6
                    height: 6
                    radius: 3
                    color: "#FFFFFF"
                    opacity: electronsGroup.electronAlpha
                }
            }

            // 4 Outer electrons (radius 38)
            Repeater {
                model: [0, Math.PI / 2, Math.PI, 3 * Math.PI / 2]
                Rectangle {
                    required property real modelData
                    readonly property real angle: modelData + electronsGroup.outerRot
                    readonly property real r: 38.0 * electronsGroup.orbitScale
                    x: Math.cos(angle) * r - 3.5
                    y: Math.sin(angle) * r - 3.5
                    width: 7
                    height: 7
                    radius: 3.5
                    color: "#FFFFFF"
                    opacity: electronsGroup.electronAlpha
                }
            }
        }
    }
}
