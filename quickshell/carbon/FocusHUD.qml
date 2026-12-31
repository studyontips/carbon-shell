import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

/**
 * FocusHUD (Hyper-Tunnel):
 * Tactical focus environment & distraction-blocking drawer synced seamlessly
 * with Carbon Focus (carbon-pomodoro.py / focus_history.db / carbon-todos.json).
 */
PanelWindow {
    id: focusHud

    WlrLayershell.namespace: "carbon-focus-bar"
    WlrLayershell.layer: WlrLayer.Top
    aboveWindows: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    property var modelData: null
    screen: modelData
    property bool open: visible
    signal closeRequested()

    anchors {
        left: true
        top: true
        bottom: true
    }

    implicitWidth: 356

    property bool isRevealed: true
    property bool isPinned: false
    property bool backdropEnabled: true
    property bool dimInactiveEnabled: true
    property bool freezeAppsEnabled: false
    property bool _dimApplied: false
    property bool _appsFrozen: false

    // Keyboard focus when drawer is visible and text input could be used
    WlrLayershell.keyboardFocus: (visible && (isRevealed || isPinned)) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Only capture mouse on full panel when revealed/pinned, else thin 14px left-edge zone
    mask: Region {
        item: (focusHud.isRevealed || focusHud.isPinned) ? hudPanel : leftEdgeTrigger
    }

    // ── Synced Carbon Focus State (carbon-pomodoro.json + carbon-todos.json) ──
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string configDir: Quickshell.env("CARBON_CONFIG_DIR") || (homeDir + "/.config/carbon")
    readonly property string focusScript: configDir + "/scripts/carbon-pomodoro"
    readonly property string rainAudioPath: configDir + "/assets/rain.mp3"

    property string mode: "pomodoro"
    property string phase: "work"
    property bool isRunning: false
    property bool isFlowOvertime: false
    property bool softEndEnabled: false
    property bool lockIn: false
    property bool autoDnd: true
    property bool dndActiveByFocus: false
    property int workSec: 1500
    property int breakSec: 300
    property int longBreakSec: 900
    property int secondsLeft: 1500
    property int overtimeSec: 0
    property real targetEndEpoch: 0
    property int todaySessions: 0
    property int targetSessions: 8
    property int todayFocusSeconds: 0
    property int streakDays: 0
    property int flowBreakRatio: 5
    property string activeTask: "General Focus"
    property string activeTag: "Work"
    property var tagList: [
        { name: "Work", color: "#7aa2f7" },
        { name: "Code", color: "#7dcfff" },
        { name: "Study", color: "#bb9af7" },
        { name: "Writing", color: "#9ece6a" },
        { name: "Design", color: "#f7768e" },
        { name: "Deep", color: "#e0af68" }
    ]
    property var todoList: []
    property var heldNotifs: []
    property real digestSinceSec: 0
    property bool digestExpanded: false
    property bool editingTask: false
    property string activeAudioType: "none"   // "none" | "rain" | "brown" | "pink"

    readonly property bool isBreak: phase === "short_break" || phase === "long_break"
    readonly property color activeTagColor: {
        for (var i = 0; i < tagList.length; i++) {
            if (tagList[i].name === activeTag) return tagList[i].color
        }
        return CarbonCore.theme.primary || "#a4d397"
    }
    readonly property color stateAccentColor: {
        if (isFlowOvertime) return "#e0af68"
        if (isBreak) return "#9ece6a"
        return activeTagColor
    }
    readonly property real progressFraction: {
        if (isBreak) {
            var d = phase === "long_break" ? Math.max(1, longBreakSec) : Math.max(1, breakSec)
            return Math.max(0.0, Math.min(1.0, secondsLeft / d))
        }
        if (isFlowOvertime) return 1.0
        if (mode !== "pomodoro") return ((secondsLeft % 3600) / 3600.0)
        return Math.max(0.0, Math.min(1.0, secondsLeft / Math.max(1, workSec)))
    }
    readonly property string formattedTime: {
        var val = isFlowOvertime ? overtimeSec : secondsLeft
        var sec = Math.max(0, Math.round(val))
        var h = Math.floor(sec / 3600)
        var m = Math.floor((sec % 3600) / 60)
        var s = sec % 60
        var mm = m < 10 ? "0" + m : "" + m
        var ss = s < 10 ? "0" + s : "" + s
        var prefix = isFlowOvertime ? "+" : ""
        return h > 0 ? (prefix + h + ":" + mm + ":" + ss) : (prefix + mm + ":" + ss)
    }
    readonly property string focusDurationHuman: {
        var sec = Math.max(0, todayFocusSeconds)
        if (sec === 0) return "0m"
        var h = Math.floor(sec / 3600)
        var m = Math.floor((sec % 3600) / 60)
        return h > 0 ? (h + "h " + (m < 10 ? "0" + m : m) + "m") : (m + "m")
    }
    readonly property string earnedFlowBreakText: {
        var elapsed = workSec + overtimeSec
        if (mode === "flow") elapsed = secondsLeft
        var ratio = Math.max(2, flowBreakRatio)
        var brk = Math.max(60, Math.round((elapsed / ratio) / 30) * 30)
        var m = Math.round(brk / 60)
        return m + "m break"
    }

    function runFocusCli(args) {
        var cmd = [focusScript, "--hud"].concat(args)
        Quickshell.execDetached(cmd)
    }

    function openFullApp() {
        Quickshell.execDetached([focusScript])
    }

    function syncWallClock() {
        if (!isRunning || targetEndEpoch <= 0) return
        var nowSec = Date.now() / 1000.0
        var diff = Math.round(targetEndEpoch - nowSec)
        if (diff > 0) {
            secondsLeft = diff
            overtimeSec = 0
            isFlowOvertime = false
        } else if (!isBreak && softEndEnabled) {
            secondsLeft = 0
            overtimeSec = Math.max(0, -diff)
            isFlowOvertime = true
        } else if (diff <= 0) {
            secondsLeft = 0
        }
    }

    function loadPomodoroState() {
        try {
            var txt = pomoFileView.text().trim()
            if (!txt) return
            var d = JSON.parse(txt)
            mode = String(d.mode || "pomodoro")
            phase = String(d.phase || "work")
            isRunning = Boolean(d.running)
            softEndEnabled = Boolean(d.softEndEnabled)
            lockIn = Boolean(d.lockIn)
            autoDnd = d.autoDnd !== undefined ? Boolean(d.autoDnd) : true
            dndActiveByFocus = Boolean(d.dndActiveByFocus)
            workSec = Math.max(60, parseInt(d.workSec || 1500) || 1500)
            breakSec = Math.max(60, parseInt(d.breakSec || 300) || 300)
            longBreakSec = Math.max(60, parseInt(d.longBreakSec || 900) || 900)
            todaySessions = parseInt(d.todaySessions || 0) || 0
            targetSessions = Math.max(1, parseInt(d.targetSessions || 8) || 8)
            todayFocusSeconds = parseInt(d.todayFocusSeconds || 0) || 0
            streakDays = parseInt(d.streakDays || 0) || 0
            flowBreakRatio = Math.max(2, parseInt(d.flowBreakRatio || 5) || 5)
            activeTask = String(d.activeTask || "General Focus")
            activeTag = String(d.activeTag || "Work")
            targetEndEpoch = Number(d.targetEndEpoch || 0)
            if (Array.isArray(d.tags) && d.tags.length > 0) {
                tagList = d.tags
            }
            if (d.activeSession && d.activeSession.focus_start_digest_ts) {
                digestSinceSec = Number(d.activeSession.focus_start_digest_ts)
            }
            if (isRunning && targetEndEpoch > 0) {
                syncWallClock()
            } else {
                secondsLeft = Math.max(0, parseInt(d.remaining !== undefined ? d.remaining : workSec))
                overtimeSec = parseInt(d.overtimeSec || 0) || 0
                isFlowOvertime = Boolean(d.flowOvertime)
            }
            syncEnvironmentEffects()
            loadHeldDigest()
        } catch (e) {}
    }

    function loadTodos() {
        try {
            var txt = todosFileView.text().trim()
            if (!txt) { todoList = []; return }
            var arr = JSON.parse(txt)
            todoList = Array.isArray(arr) ? arr : []
        } catch (e) {}
    }

    function loadHeldDigest() {
        try {
            var txt = digestFileView.text().trim()
            if (!txt) { heldNotifs = []; return }
            var lines = txt.split("\n")
            var out = []
            var cutoffMs = digestSinceSec > 0 ? Math.floor(digestSinceSec * 1000) : 0
            for (var i = lines.length - 1; i >= 0; i--) {
                var ln = lines[i].trim()
                if (!ln) continue
                try {
                    var o = JSON.parse(ln)
                    if (cutoffMs === 0 || Number(o.ts || 0) >= cutoffMs) {
                        out.push(o)
                    }
                } catch (err) {}
                if (out.length >= 20) break
            }
            heldNotifs = out
        } catch (e) {
            heldNotifs = []
        }
    }

    FileView {
        id: pomoFileView
        path: focusHud.configDir + "/carbon-pomodoro.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: focusHud.loadPomodoroState()
        onFileChanged: { reload(); focusHud.loadPomodoroState() }
    }

    FileView {
        id: todosFileView
        path: focusHud.configDir + "/carbon-todos.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: focusHud.loadTodos()
        onFileChanged: { reload(); focusHud.loadTodos() }
    }

    FileView {
        id: digestFileView
        path: focusHud.configDir + "/carbon-notif-digest.jsonl"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: focusHud.loadHeldDigest()
        onFileChanged: { reload(); focusHud.loadHeldDigest() }
    }

    // Wall-clock 1 Hz tick gated strictly when running & drawer/beacon visible
    Timer {
        id: hudTickTimer
        interval: 1000
        repeat: true
        running: focusHud.visible && focusHud.isRunning && (focusHud.isRevealed || focusHud.isPinned)
        onTriggered: focusHud.syncWallClock()
    }

    // Acoustic Ambient Soundscape (Zero extra daemon bloat)
    Process {
        id: noiseProcess
        running: false
    }

    function toggleAudio(kind) {
        if (activeAudioType === kind) {
            stopAudio()
            return
        }
        noiseProcess.running = false
        activeAudioType = kind
        if (kind === "rain") {
            noiseProcess.command = ["mpv", "--loop=inf", "--no-video", "--volume=65", focusHud.rainAudioPath]
        } else if (kind === "brown") {
            noiseProcess.command = ["gst-launch-1.0", "-q", "audiotestsrc", "wave=10", "volume=0.14", "!", "autoaudiosink"]
        } else if (kind === "pink") {
            noiseProcess.command = ["gst-launch-1.0", "-q", "audiotestsrc", "wave=6", "volume=0.09", "!", "autoaudiosink"]
        } else {
            activeAudioType = "none"
            return
        }
        noiseProcess.running = true
    }

    function stopAudio() {
        noiseProcess.running = false
        activeAudioType = "none"
    }

    // ── Desktop Environment Controls (Dim Inactive + Optional Distraction App Freeze) ──
    function syncEnvironmentEffects() {
        if (!focusHud.visible) {
            restoreEnvironment()
            return
        }
        var shouldDim = focusHud.dimInactiveEnabled && !focusHud.isBreak
        if (shouldDim && !focusHud._dimApplied) {
            focusHud._dimApplied = true
            Quickshell.execDetached(["hyprctl", "repl", "hl.config({ decoration = { dim_inactive = true, dim_strength = 0.80 } })"])
        } else if (!shouldDim && focusHud._dimApplied) {
            focusHud._dimApplied = false
            Quickshell.execDetached(["hyprctl", "repl", "hl.config({ decoration = { dim_inactive = false, dim_strength = 0.20 } })"])
        }

        var shouldFreeze = focusHud.freezeAppsEnabled && focusHud.isRunning && !focusHud.isBreak
        if (shouldFreeze && !focusHud._appsFrozen) {
            focusHud._appsFrozen = true
            Quickshell.execDetached(["sh", "-c", "killall -STOP discord vesktop steam telegram-desktop 2>/dev/null || true"])
        } else if (!shouldFreeze && focusHud._appsFrozen) {
            focusHud._appsFrozen = false
            Quickshell.execDetached(["sh", "-c", "killall -CONT discord vesktop steam telegram-desktop 2>/dev/null || true"])
        }
    }

    function cleanupBeforeHide() {
        restoreEnvironment()
        stopAudio()
    }

    function restoreEnvironment() {
        if (focusHud._dimApplied) {
            focusHud._dimApplied = false
            Quickshell.execDetached(["hyprctl", "repl", "hl.config({ decoration = { dim_inactive = false, dim_strength = 0.20 } })"])
        }
        if (focusHud._appsFrozen) {
            focusHud._appsFrozen = false
            Quickshell.execDetached(["sh", "-c", "killall -CONT discord vesktop steam telegram-desktop 2>/dev/null || true"])
        }
    }

    onVisibleChanged: {
        CarbonCore.globalState.isFocusActive = visible
        if (visible) {
            focusHud.isRevealed = true
            leaveTimer.stop()
            syncWallClock()
            syncEnvironmentEffects()
        } else {
            focusHud.isRevealed = false
            cleanupBeforeHide()
        }
    }

    onDimInactiveEnabledChanged: syncEnvironmentEffects()
    onFreezeAppsEnabledChanged: syncEnvironmentEffects()

    Component.onCompleted: {
        loadPomodoroState()
        loadTodos()
        loadHeldDigest()
    }

    Component.onDestruction: {
        cleanupBeforeHide()
    }

    // ── Left Screen Edge Beacon + Hover Catch Zone ──
    Item {
        id: leftEdgeTrigger
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 14

        // Glowing 4px status beacon strip visible when retracted
        Rectangle {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 4
            height: Math.max(48, Math.round(parent.height * 0.28 * Math.max(0.15, focusHud.progressFraction)))
            radius: 2
            visible: !(focusHud.isRevealed || focusHud.isPinned)
            color: focusHud.isRunning ? focusHud.stateAccentColor : Qt.rgba(1, 1, 1, 0.35)
            opacity: focusHud.isRunning ? 0.92 : 0.65
        }

        HoverHandler {
            id: edgeHover
            onHoveredChanged: {
                if (edgeHover.hovered) {
                    leaveTimer.stop()
                    focusHud.isRevealed = true
                }
            }
        }
    }

    Timer {
        id: leaveTimer
        interval: 400
        repeat: false
        onTriggered: {
            if (!panelHover.hovered && !edgeHover.hovered && !focusHud.isPinned && !taskIntentInput.activeFocus && !newTodoInput.activeFocus && !focusMinInput.activeFocus && !breakMinInput.activeFocus) {
                focusHud.isRevealed = false
            }
        }
    }

    // ── Hyper-Tunnel Drawer Panel ──
    Rectangle {
        id: hudPanel
        width: 356
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        x: (focusHud.isRevealed || focusHud.isPinned) ? 0 : -width

        Behavior on x {
            NumberAnimation {
                duration: 210
                easing.type: Easing.OutCubic
            }
        }

        color: Qt.rgba(12/255, 14/255, 16/255, 0.95)
        border.color: Qt.rgba(255/255, 255/255, 255/255, 0.10)
        border.width: 1

        HoverHandler {
            id: panelHover
            onHoveredChanged: {
                if (!panelHover.hovered && !edgeHover.hovered && !focusHud.isPinned && !taskIntentInput.activeFocus && !newTodoInput.activeFocus && !focusMinInput.activeFocus && !breakMinInput.activeFocus) {
                    leaveTimer.restart()
                } else {
                    leaveTimer.stop()
                }
            }
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 18
            contentHeight: panelCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: panelCol
                width: parent.width
                spacing: 12

                // 1. Header Row: Title, DND badge, Pin, Open App, Exit
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        width: 8; height: 8; radius: 4
                        color: focusHud.isRunning ? focusHud.stateAccentColor : "#6b7280"
                    }

                    Text {
                        text: "HYPER-TUNNEL"
                        color: "#ffffff"
                        font.family: CarbonCore.theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 1.4
                    }

                    Rectangle {
                        height: 18; radius: 9
                        width: dndLbl.implicitWidth + 12
                        color: (focusHud.dndActiveByFocus || CarbonCore.notificationService.dnd) ? Qt.rgba(158/255, 206/255, 106/255, 0.18) : Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: (focusHud.dndActiveByFocus || CarbonCore.notificationService.dnd) ? Qt.rgba(158/255, 206/255, 106/255, 0.50) : Qt.rgba(1, 1, 1, 0.12)
                        Text {
                            id: dndLbl
                            anchors.centerIn: parent
                            text: focusHud.dndActiveByFocus ? "DND SHIELD" : (CarbonCore.notificationService.dnd ? "DND ON" : "DND OFF")
                            color: (focusHud.dndActiveByFocus || CarbonCore.notificationService.dnd) ? "#9ece6a" : "#8b949e"
                            font.family: CarbonCore.theme.fontFamily
                            font.pixelSize: 8
                            font.bold: true
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Pin drawer button
                    Rectangle {
                        width: 26; height: 26; radius: 6
                        color: focusHud.isPinned ? focusHud.stateAccentColor : (pinHov.hovered ? Qt.rgba(1,1,1,0.14) : Qt.rgba(1,1,1,0.06))
                        Text {
                            anchors.centerIn: parent
                            text: "PIN"
                            color: focusHud.isPinned ? "#0b0d10" : "#d0d7de"
                            font.pixelSize: 8; font.bold: true; font.family: CarbonCore.theme.fontFamily
                        }
                        HoverHandler { id: pinHov }
                        TapHandler { onTapped: focusHud.isPinned = !focusHud.isPinned }
                    }

                    // Open full Carbon Focus app button
                    Rectangle {
                        width: 26; height: 26; radius: 6
                        color: appHov.hovered ? Qt.rgba(1,1,1,0.14) : Qt.rgba(1,1,1,0.06)
                        Text {
                            anchors.centerIn: parent
                            text: "⤢"
                            color: "#d0d7de"
                            font.pixelSize: 12; font.bold: true
                        }
                        HoverHandler { id: appHov }
                        TapHandler { onTapped: focusHud.openFullApp() }
                    }

                    // Exit Hyper-Tunnel button
                    Rectangle {
                        width: 26; height: 26; radius: 6
                        color: closeHov.hovered ? Qt.rgba(247/255, 118/255, 142/255, 0.25) : Qt.rgba(1,1,1,0.06)
                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            color: closeHov.hovered ? "#f7768e" : "#8b949e"
                            font.pixelSize: 11; font.bold: true
                        }
                        HoverHandler { id: closeHov }
                        TapHandler { onTapped: focusHud.closeRequested() }
                    }
                }

                // 2. Countdown Card + Progress Track
                Rectangle {
                    Layout.fillWidth: true
                    radius: 12
                    color: Qt.rgba(255/255, 255/255, 255/255, 0.04)
                    border.width: 1
                    border.color: Qt.rgba(255/255, 255/255, 255/255, 0.09)
                    implicitHeight: timerCardCol.implicitHeight + 24

                    ColumnLayout {
                        id: timerCardCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: {
                                    if (focusHud.isFlowOvertime) return "FLOW OVERTIME"
                                    if (focusHud.phase === "short_break") return "SHORT BREAK"
                                    if (focusHud.phase === "long_break") return "LONG BREAK"
                                    if (focusHud.mode === "flow") return "DEEP FLOW"
                                    if (focusHud.mode === "stopwatch") return "STOPWATCH"
                                    return focusHud.lockIn && focusHud.isRunning ? "LOCKED FOCUS" : "FOCUS BLOCK"
                                }
                                color: focusHud.stateAccentColor
                                font.family: CarbonCore.theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                                font.letterSpacing: 1.1
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "Today " + focusHud.todaySessions + "/" + focusHud.targetSessions + " · " + focusHud.focusDurationHuman + " · 🔥" + focusHud.streakDays + "d"
                                color: "#9aa4b2"
                                font.family: CarbonCore.theme.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: focusHud.formattedTime
                            color: focusHud.isFlowOvertime ? "#e0af68" : "#ffffff"
                            font.family: CarbonCore.theme.fontMono
                            font.pixelSize: 48
                            font.bold: true
                        }

                        // Thin precision progress bar
                        Rectangle {
                            Layout.fillWidth: true
                            height: 4; radius: 2
                            color: Qt.rgba(1, 1, 1, 0.08)
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: Math.max(0, Math.round(parent.width * focusHud.progressFraction))
                                radius: 2
                                color: focusHud.stateAccentColor
                            }
                        }

                        // Flow earned break hint when in flow/overtime
                        Text {
                            visible: focusHud.isFlowOvertime || (focusHud.mode === "flow" && focusHud.isRunning && !focusHud.isBreak)
                            Layout.alignment: Qt.AlignHCenter
                            text: "Proportional reward: " + focusHud.earnedFlowBreakText
                            color: "#e0af68"
                            font.family: CarbonCore.theme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                        }

                        // Primary action buttons
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Rectangle {
                                id: mainActionBtn
                                Layout.fillWidth: true
                                height: 34; radius: 8
                                readonly property bool lockedBlock: focusHud.lockIn && focusHud.isRunning && !focusHud.isBreak
                                color: lockedBlock
                                    ? Qt.rgba(247/255, 118/255, 142/255, 0.16)
                                    : (focusHud.isRunning ? focusHud.stateAccentColor : (actHov.hovered ? Qt.rgba(1,1,1,0.18) : Qt.rgba(1,1,1,0.09)))
                                border.width: 1
                                border.color: lockedBlock ? "#f7768e" : focusHud.stateAccentColor

                                Text {
                                    anchors.centerIn: parent
                                    text: mainActionBtn.lockedBlock
                                        ? "LOCKED IN"
                                        : (focusHud.isRunning ? "PAUSE" : (focusHud.isBreak ? "START BREAK" : "START FOCUS"))
                                    color: mainActionBtn.lockedBlock
                                        ? "#f7768e"
                                        : (focusHud.isRunning ? "#0b0d10" : "#ffffff")
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.letterSpacing: 0.7
                                }
                                HoverHandler { id: actHov }
                                TapHandler {
                                    onTapped: {
                                        if (mainActionBtn.lockedBlock) {
                                            focusHud.openFullApp()
                                        } else {
                                            focusHud.runFocusCli(["--toggle"])
                                        }
                                    }
                                }
                            }

                            // Finish Flow / Overtime button
                            Rectangle {
                                visible: focusHud.isFlowOvertime || (focusHud.isRunning && !focusHud.isBreak && (focusHud.mode === "flow" || focusHud.mode === "stopwatch"))
                                height: 34; radius: 8
                                Layout.preferredWidth: 74
                                color: finHov.hovered ? "#b5e085" : "#9ece6a"
                                Text {
                                    anchors.centerIn: parent
                                    text: "FINISH"
                                    color: "#0b0d10"
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: 10; font.bold: true
                                }
                                HoverHandler { id: finHov }
                                TapHandler { onTapped: focusHud.runFocusCli(["--finish"]) }
                            }

                            Rectangle {
                                visible: focusHud.mode === "pomodoro" || focusHud.isBreak
                                height: 34; radius: 8
                                Layout.preferredWidth: 44
                                color: add5Hov.hovered ? Qt.rgba(1,1,1,0.16) : Qt.rgba(1,1,1,0.07)
                                border.width: 1; border.color: Qt.rgba(1,1,1,0.12)
                                Text {
                                    anchors.centerIn: parent
                                    text: "+5m"
                                    color: "#e6edf3"
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: 10; font.bold: true
                                }
                                HoverHandler { id: add5Hov }
                                TapHandler { onTapped: focusHud.runFocusCli(["--add5"]) }
                            }

                            Rectangle {
                                height: 34; radius: 8
                                Layout.preferredWidth: 44
                                opacity: (focusHud.lockIn && focusHud.isRunning && !focusHud.isBreak) ? 0.45 : 1.0
                                color: skipHov.hovered ? Qt.rgba(1,1,1,0.16) : Qt.rgba(1,1,1,0.07)
                                border.width: 1; border.color: Qt.rgba(1,1,1,0.12)
                                Text {
                                    anchors.centerIn: parent
                                    text: focusHud.isBreak ? "NEXT" : "SKIP"
                                    color: "#9aa4b2"
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: 9; font.bold: true
                                }
                                HoverHandler { id: skipHov }
                                TapHandler {
                                    onTapped: {
                                        if (!(focusHud.lockIn && focusHud.isRunning && !focusHud.isBreak)) {
                                            focusHud.runFocusCli(["--skip"])
                                        }
                                    }
                                }
                            }
                        }

                        // Preset + Lock/Flow Quick Toggles
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Repeater {
                                model: [
                                    { lbl: "25/5", w: 25, b: 5, l: 15 },
                                    { lbl: "50/10", w: 50, b: 10, l: 20 },
                                    { lbl: "90/20", w: 90, b: 20, l: 30 }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    height: 22; radius: 6
                                    Layout.fillWidth: true
                                    readonly property bool isCur: focusHud.mode === "pomodoro" && focusHud.workSec === modelData.w * 60 && focusHud.breakSec === modelData.b * 60
                                    color: isCur ? Qt.rgba(1,1,1,0.15) : Qt.rgba(1,1,1,0.05)
                                    border.width: 1
                                    border.color: isCur ? focusHud.stateAccentColor : Qt.rgba(1,1,1,0.10)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.lbl
                                        color: isCur ? "#ffffff" : "#9aa4b2"
                                        font.pixelSize: 9; font.bold: true; font.family: CarbonCore.theme.fontFamily
                                    }
                                    TapHandler { onTapped: focusHud.runFocusCli(["--preset", "" + modelData.w, "" + modelData.b, "" + modelData.l]) }
                                }
                            }

                            Rectangle {
                                height: 22; radius: 6
                                Layout.fillWidth: true
                                color: focusHud.softEndEnabled ? Qt.rgba(224/255, 175/255, 104/255, 0.22) : Qt.rgba(1,1,1,0.05)
                                border.width: 1
                                border.color: focusHud.softEndEnabled ? "#e0af68" : Qt.rgba(1,1,1,0.10)
                                Text {
                                    anchors.centerIn: parent
                                    text: "FLOW+"
                                    color: focusHud.softEndEnabled ? "#e0af68" : "#9aa4b2"
                                    font.pixelSize: 9; font.bold: true; font.family: CarbonCore.theme.fontFamily
                                }
                                TapHandler { onTapped: focusHud.runFocusCli(["--toggle-flow"]) }
                            }

                            Rectangle {
                                height: 22; radius: 6
                                Layout.fillWidth: true
                                color: focusHud.lockIn ? Qt.rgba(247/255, 118/255, 142/255, 0.22) : Qt.rgba(1,1,1,0.05)
                                border.width: 1
                                border.color: focusHud.lockIn ? "#f7768e" : Qt.rgba(1,1,1,0.10)
                                Text {
                                    anchors.centerIn: parent
                                    text: "LOCK"
                                    color: focusHud.lockIn ? "#f7768e" : "#9aa4b2"
                                    font.pixelSize: 9; font.bold: true; font.family: CarbonCore.theme.fontFamily
                                }
                                TapHandler { onTapped: focusHud.runFocusCli(["--toggle-lock"]) }
                            }

                            Rectangle {
                                height: 22; radius: 6
                                Layout.preferredWidth: 34
                                opacity: (focusHud.lockIn && focusHud.isRunning && !focusHud.isBreak) ? 0.40 : 1.0
                                color: Qt.rgba(1,1,1,0.05)
                                border.width: 1
                                border.color: Qt.rgba(1,1,1,0.10)
                                Text {
                                    anchors.centerIn: parent
                                    text: "RST"
                                    color: "#9aa4b2"
                                    font.pixelSize: 9; font.bold: true; font.family: CarbonCore.theme.fontFamily
                                }
                                TapHandler {
                                    onTapped: {
                                        if (!(focusHud.lockIn && focusHud.isRunning && !focusHud.isBreak)) {
                                            focusHud.runFocusCli(["--reset"])
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 3. Active Intention + Tag Pills Card
                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.09)
                    implicitHeight: intentCol.implicitHeight + 18

                    ColumnLayout {
                        id: intentCol
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: "INTENTION"
                                color: "#8b949e"
                                font.pixelSize: 8; font.bold: true; font.letterSpacing: 1.0
                                font.family: CarbonCore.theme.fontFamily
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                visible: focusHud.editingTask
                                text: "Enter to save"
                                color: "#8b949e"
                                font.pixelSize: 8
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 30; radius: 7
                            color: Qt.rgba(0, 0, 0, 0.35)
                            border.width: 1
                            border.color: taskIntentInput.activeFocus ? focusHud.stateAccentColor : Qt.rgba(1,1,1,0.12)

                            TextInput {
                                id: taskIntentInput
                                anchors.fill: parent
                                anchors.leftMargin: 9; anchors.rightMargin: 9
                                verticalAlignment: TextInput.AlignVCenter
                                color: "#ffffff"
                                font.family: CarbonCore.theme.fontFamily
                                font.pixelSize: 12; font.bold: true
                                selectByMouse: true
                                text: focusHud.activeTask
                                onActiveFocusChanged: focusHud.editingTask = activeFocus
                                onAccepted: {
                                    var cleanTxt = text.trim() || "General Focus"
                                    focusHud.activeTask = cleanTxt
                                    focusHud.runFocusCli(["--set-task", cleanTxt])
                                    focus = false
                                }
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 5
                            Repeater {
                                model: focusHud.tagList
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isSel: modelData.name === focusHud.activeTag
                                    height: 22; radius: 11
                                    width: tgRow.implicitWidth + 14
                                    color: isSel ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.04)
                                    border.width: 1
                                    border.color: isSel ? (modelData.color || focusHud.stateAccentColor) : Qt.rgba(1, 1, 1, 0.10)

                                    Row {
                                        id: tgRow
                                        anchors.centerIn: parent
                                        spacing: 4
                                        Rectangle {
                                            width: 6; height: 6; radius: 3
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: modelData.color || "#7aa2f7"
                                        }
                                        Text {
                                            text: modelData.name
                                            color: isSel ? "#ffffff" : "#9aa4b2"
                                            font.family: CarbonCore.theme.fontFamily
                                            font.pixelSize: 10; font.bold: isSel
                                        }
                                    }
                                    TapHandler {
                                        onTapped: focusHud.runFocusCli(["--set-tag", modelData.name])
                                    }
                                }
                            }
                        }
                    }
                }

                // 4. Held Notification Digest Banner (shown when suppressed notifications arrived)
                Rectangle {
                    visible: focusHud.heldNotifs.length > 0
                    Layout.fillWidth: true
                    radius: 10
                    color: Qt.rgba(122/255, 162/255, 247/255, 0.10)
                    border.width: 1; border.color: Qt.rgba(122/255, 162/255, 247/255, 0.35)
                    implicitHeight: digCol.implicitHeight + 16

                    ColumnLayout {
                        id: digCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 5

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "🔕 " + focusHud.heldNotifs.length + " muted notification" + (focusHud.heldNotifs.length === 1 ? "" : "s")
                                color: "#a9c1f7"
                                font.family: CarbonCore.theme.fontFamily
                                font.pixelSize: 11; font.bold: true
                                Layout.fillWidth: true
                            }
                            Text {
                                text: focusHud.digestExpanded ? "Hide" : "Inspect"
                                color: "#ffffff"
                                font.pixelSize: 10; font.bold: true
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: focusHud.digestExpanded = !focusHud.digestExpanded
                                }
                            }
                            Text {
                                text: "Clear"
                                color: "#8b949e"
                                font.pixelSize: 10; font.bold: true
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        focusHud.heldNotifs = []
                                        focusHud.runFocusCli(["--clear-digest"])
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            visible: focusHud.digestExpanded
                            Layout.fillWidth: true
                            spacing: 3
                            Repeater {
                                model: focusHud.heldNotifs.slice(0, 6)
                                delegate: Text {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: "• [" + (modelData.app || "App") + "] " + (modelData.summary || "")
                                    color: "#c9d1d9"
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }
                }

                // 5. Synced Checklist (carbon-todos.json)
                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.09)
                    implicitHeight: tdCol.implicitHeight + 18

                    ColumnLayout {
                        id: tdCol
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 6

                        Text {
                            text: "FOCUS QUEUE (SYNCED)"
                            color: "#8b949e"
                            font.pixelSize: 8; font.bold: true; font.letterSpacing: 1.0
                            font.family: CarbonCore.theme.fontFamily
                        }

                        // Quick Add Task Input
                        Rectangle {
                            Layout.fillWidth: true
                            height: 28; radius: 6
                            color: Qt.rgba(0, 0, 0, 0.30)
                            border.width: 1
                            border.color: newTodoInput.activeFocus ? focusHud.stateAccentColor : Qt.rgba(1,1,1,0.10)

                            TextInput {
                                id: newTodoInput
                                anchors.fill: parent
                                anchors.leftMargin: 8; anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                color: "#ffffff"
                                font.family: CarbonCore.theme.fontFamily
                                font.pixelSize: 11
                                selectByMouse: true
                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Add task + Enter…"
                                    color: "#6b7280"
                                    visible: !parent.text && !parent.activeFocus
                                    font.family: parent.font.family; font.pixelSize: 11
                                }
                                onAccepted: {
                                    var t = text.trim()
                                    if (t.length > 0) {
                                        focusHud.runFocusCli(["--todo-add", t])
                                        text = ""
                                    }
                                    focus = false
                                }
                            }
                        }

                        Text {
                            visible: focusHud.todoList.length === 0
                            text: "No queued tasks"
                            color: "#6b7280"
                            font.pixelSize: 10
                            font.family: CarbonCore.theme.fontFamily
                        }

                        Repeater {
                            model: focusHud.todoList.slice(0, 6)
                            delegate: RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 7

                                Rectangle {
                                    width: 15; height: 15; radius: 4
                                    color: modelData.done ? focusHud.stateAccentColor : "transparent"
                                    border.width: 1
                                    border.color: modelData.done ? focusHud.stateAccentColor : "#6b7280"
                                    Text {
                                        anchors.centerIn: parent
                                        visible: Boolean(modelData.done)
                                        text: "✓"
                                        color: "#0b0d10"
                                        font.pixelSize: 9; font.bold: true
                                    }
                                    TapHandler {
                                        onTapped: focusHud.runFocusCli(["--todo-toggle", String(modelData.id)])
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: String(modelData.text || "")
                                    color: modelData.done ? "#6b7280" : (String(modelData.text || "") === focusHud.activeTask ? "#ffffff" : "#c9d1d9")
                                    font.strikeout: Boolean(modelData.done)
                                    font.bold: String(modelData.text || "") === focusHud.activeTask
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: 11
                                    TapHandler {
                                        onTapped: {
                                            focusHud.runFocusCli(["--set-task", String(modelData.text || "General Focus"), "--set-tag", String(modelData.tag || "Work")])
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 6. Hyper-Tunnel Environment Controls & Acoustic Soundscape
                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.09)
                    implicitHeight: envCol.implicitHeight + 18

                    ColumnLayout {
                        id: envCol
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 7

                        Text {
                            text: "TUNNEL ENVIRONMENT & AUDIO"
                            color: "#8b949e"
                            font.pixelSize: 8; font.bold: true; font.letterSpacing: 1.0
                            font.family: CarbonCore.theme.fontFamily
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5

                            Repeater {
                                model: [
                                    { key: "backdrop", lbl: "Grid", propName: "backdropEnabled" },
                                    { key: "dim", lbl: "Dim Others", propName: "dimInactiveEnabled" },
                                    { key: "freeze", lbl: "Freeze Apps", propName: "freezeAppsEnabled" },
                                    { key: "dnd", lbl: "Auto DND", propName: "autoDnd" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    height: 26; radius: 6
                                    Layout.fillWidth: true
                                    readonly property bool isOn: {
                                        if (modelData.key === "backdrop") return focusHud.backdropEnabled
                                        if (modelData.key === "dim") return focusHud.dimInactiveEnabled
                                        if (modelData.key === "freeze") return focusHud.freezeAppsEnabled
                                        return focusHud.autoDnd
                                    }
                                    color: isOn ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.04)
                                    border.width: 1
                                    border.color: isOn ? focusHud.stateAccentColor : Qt.rgba(1, 1, 1, 0.10)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.lbl
                                        color: isOn ? "#ffffff" : "#8b949e"
                                        font.family: CarbonCore.theme.fontFamily
                                        font.pixelSize: 9; font.bold: true
                                    }
                                    TapHandler {
                                        onTapped: {
                                            if (modelData.key === "backdrop") focusHud.backdropEnabled = !focusHud.backdropEnabled
                                            else if (modelData.key === "dim") focusHud.dimInactiveEnabled = !focusHud.dimInactiveEnabled
                                            else if (modelData.key === "freeze") focusHud.freezeAppsEnabled = !focusHud.freezeAppsEnabled
                                            else focusHud.runFocusCli(["--toggle-dnd"])
                                        }
                                    }
                                }
                            }
                        }

                        // Soundscapes row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            Repeater {
                                model: [
                                    { id: "rain", lbl: "Rain" },
                                    { id: "brown", lbl: "Brown Noise" },
                                    { id: "pink", lbl: "Pink Noise" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    height: 28; radius: 6
                                    Layout.fillWidth: true
                                    readonly property bool isSel: focusHud.activeAudioType === modelData.id
                                    color: isSel ? "#ffffff" : Qt.rgba(1, 1, 1, 0.05)
                                    border.width: 1
                                    border.color: isSel ? "#ffffff" : Qt.rgba(1, 1, 1, 0.10)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.lbl
                                        color: isSel ? "#0b0d10" : "#d0d7de"
                                        font.family: CarbonCore.theme.fontFamily
                                        font.pixelSize: 10; font.bold: true
                                    }
                                    TapHandler { onTapped: focusHud.toggleAudio(modelData.id) }
                                }
                            }
                        }

                        // Quick Custom Duration Input (minutes)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                Layout.fillWidth: true; height: 28; radius: 6
                                color: Qt.rgba(0, 0, 0, 0.30)
                                border.width: 1; border.color: focusMinInput.activeFocus ? focusHud.stateAccentColor : Qt.rgba(1,1,1,0.10)
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    Text { text: "Focus (m)"; color: "#8b949e"; font.pixelSize: 9; font.family: CarbonCore.theme.fontFamily }
                                    TextInput {
                                        id: focusMinInput
                                        Layout.fillWidth: true
                                        horizontalAlignment: TextInput.AlignRight
                                        color: "#ffffff"; font.pixelSize: 11; font.bold: true
                                        font.family: CarbonCore.theme.fontMono
                                        text: "" + Math.round(focusHud.workSec / 60)
                                        validator: IntValidator { bottom: 1; top: 180 }
                                        onAccepted: {
                                            var w = parseInt(text, 10) || 25
                                            var b = parseInt(breakMinInput.text, 10) || 5
                                            focusHud.runFocusCli(["--preset", "" + w, "" + b])
                                            focus = false
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 28; radius: 6
                                color: Qt.rgba(0, 0, 0, 0.30)
                                border.width: 1; border.color: breakMinInput.activeFocus ? focusHud.stateAccentColor : Qt.rgba(1,1,1,0.10)
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    Text { text: "Break (m)"; color: "#8b949e"; font.pixelSize: 9; font.family: CarbonCore.theme.fontFamily }
                                    TextInput {
                                        id: breakMinInput
                                        Layout.fillWidth: true
                                        horizontalAlignment: TextInput.AlignRight
                                        color: "#ffffff"; font.pixelSize: 11; font.bold: true
                                        font.family: CarbonCore.theme.fontMono
                                        text: "" + Math.round(focusHud.breakSec / 60)
                                        validator: IntValidator { bottom: 1; top: 60 }
                                        onAccepted: {
                                            var w = parseInt(focusMinInput.text, 10) || 25
                                            var b = parseInt(text, 10) || 5
                                            focusHud.runFocusCli(["--preset", "" + w, "" + b])
                                            focus = false
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
