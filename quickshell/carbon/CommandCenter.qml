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
 * CommandCenter:
 * Sleek, modern bottom-up Notch Command Center for Carbon Shell.
 *
 * Sits anchored to the bottom with organic Material Design 3 / Caelestia styling:
 *   - Row 1: Obsidian Notes Tile (Left) + Events / Schedule Tile (Right)
 *   - Row 2: Recent Apps Tile (Compact Dock with icons only, dynamic length) + Clipboard History Tile (Right)
 *
 * Uses Theme.font ("Plus Jakarta Sans") and Theme.fontIcon ("Material Symbols Rounded")
 * to match Carbon Shell perfectly.
 */
PanelWindow {
    id: commandCenterWindow

    property bool isOpen: false
    property bool animatingOut: false
    signal closeRequested()
    signal animationFinished()

    property string barEdge: "top"
    property string barMode: "notch"
    readonly property bool isTopBarUp: barEdge !== "bottom"

    WlrLayershell.namespace: "carbon-command-center"
    WlrLayershell.layer: WlrLayer.Overlay
    aboveWindows: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    FileView {
        id: barPosWatcher
        path: (Quickshell.env("HOME") || "") + "/.config/carbon/carbon-bar-position.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: commandCenterWindow.updateBarPos(barPosWatcher.text())
        onFileChanged: {
            reload()
            commandCenterWindow.updateBarPos(barPosWatcher.text())
        }
    }

    function updateBarPos(txt) {
        if (!txt) return
        try {
            var d = JSON.parse(txt)
            if (d.mainBarEdge) commandCenterWindow.barEdge = d.mainBarEdge
            else if (d.edge) commandCenterWindow.barEdge = d.edge
        } catch(e) {}
    }

    FileView {
        id: barModeWatcher
        path: (Quickshell.env("HOME") || "") + "/.config/carbon/carbon-bar-mode.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: commandCenterWindow.updateBarMode(barModeWatcher.text())
        onFileChanged: {
            reload()
            commandCenterWindow.updateBarMode(barModeWatcher.text())
        }
    }

    function updateBarMode(txt) {
        if (!txt) return
        try {
            var d = JSON.parse(txt)
            if (d.mode) commandCenterWindow.barMode = d.mode
            if (d.mainBarEdge) commandCenterWindow.barEdge = d.mainBarEdge
        } catch(e) {}
    }

    // Only visible when open or during slide-out animation to completely prevent blocking clicks/scrolls
    visible: isOpen || animatingOut
    WlrLayershell.keyboardFocus: (isOpen && !animatingOut) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onIsOpenChanged: {
        if (!isOpen) {
            animatingOut = true
            closeAnimTimer.restart()
        } else {
            animatingOut = false
            closeAnimTimer.stop()
            commandCenterWindow.refreshWeather()
            commandCenterWindow.currentChannel = "overview"
            calSyncProc.running = true
            centerKeyHandler.forceActiveFocus()
            if (currentChannel === "telemetry") {
                streamAnim.restart()
            }
        }
    }

    Timer {
        id: closeAnimTimer
        interval: 320
        onTriggered: {
            commandCenterWindow.animatingOut = false
            commandCenterWindow.animationFinished()
        }
    }

    // System Clock for aesthetic time display
    SystemClock {
        id: sysClock
        precision: SystemClock.Seconds
    }
    property bool use24h: false

    // Weather state
    property string weatherTemp: "22°C"
    property string weatherDesc: "Clear Sky"
    property string weatherCity: "Patna"

    FileView {
        id: weatherCacheWatcher
        path: "/tmp/carbon-weather-cache.json"
        watchChanges: true
        printErrors: false
        onFileChanged: weatherCacheWatcher.reload()
        onLoaded: {
            try {
                const raw = weatherCacheWatcher.text().trim()
                if (raw) {
                    const d = JSON.parse(raw)
                    if (d.temp) commandCenterWindow.weatherTemp = d.temp
                    if (d.description) commandCenterWindow.weatherDesc = d.description
                    if (d.city) commandCenterWindow.weatherCity = d.city
                }
            } catch (e) {}
        }
    }

    Process {
        id: weatherFetcherProc
        command: [
            "sh", "-c",
            "if [ -f \"$HOME/.local/share/quickshell/carbon/scripts/carbon-weather.py\" ]; then python3 \"$HOME/.local/share/quickshell/carbon/scripts/carbon-weather.py\"; elif [ -f \"$HOME/carbon-shell/hypr/scripts/carbon-weather.py\" ]; then python3 \"$HOME/carbon-shell/hypr/scripts/carbon-weather.py\"; elif [ -f \"$HOME/.config/hypr/scripts/carbon-weather.py\" ]; then python3 \"$HOME/.config/hypr/scripts/carbon-weather.py\"; fi"
        ]
        running: false
        stdout: StdioCollector {
            waitForEnd: true
            onTextChanged: {
                if (text && text.trim().length > 0) {
                    try {
                        var d = JSON.parse(text.trim())
                        if (d) {
                            if (d.temp) commandCenterWindow.weatherTemp = d.temp
                            if (d.condition) commandCenterWindow.weatherDesc = d.condition
                            else if (d.description) commandCenterWindow.weatherDesc = d.description
                            if (d.city) {
                                var c = d.city.split(",")[0].trim()
                                commandCenterWindow.weatherCity = c
                            }
                        }
                    } catch (e) {}
                }
            }
        }
    }

    function refreshWeather() {
        if (!weatherFetcherProc.running) {
            weatherFetcherProc.running = true
        }
        weatherCacheWatcher.reload()
    }

    function resolveWeatherIcon(desc) {
        if (!desc) return "wb_sunny"
        var d = desc.toLowerCase()
        if (d.indexOf("rain") !== -1 || d.indexOf("drizzle") !== -1) return "rainy"
        if (d.indexOf("thunder") !== -1 || d.indexOf("storm") !== -1) return "thunderstorm"
        if (d.indexOf("snow") !== -1 || d.indexOf("ice") !== -1) return "ac_unit"
        if (d.indexOf("fog") !== -1 || d.indexOf("haze") !== -1 || d.indexOf("mist") !== -1 || d.indexOf("smoke") !== -1) return "foggy"
        if (d.indexOf("partly") !== -1 || d.indexOf("scattered") !== -1) return "partly_cloudy_day"
        if (d.indexOf("cloud") !== -1 || d.indexOf("overcast") !== -1) return "cloud"
        if (d.indexOf("clear") !== -1 || d.indexOf("sun") !== -1) return "wb_sunny"
        return "wb_sunny"
    }

    // Data models populated by carbon-radar-engine
    property string currentChannel: "overview" // "overview" | "github" | "telemetry"
    property var vaultItems: []
    property var clipboardItems: []
    property var appsItems: []
    property var agendaItems: []
    property var githubPayload: ({
        authenticated: false,
        username: "",
        total_contributions: 0,
        contributions: [],
        pull_requests: [],
        repositories: [],
        workspace: {
            repo_name: "",
            branch: "",
            dirty: false,
            ahead: 0,
            behind: 0,
            last_commit: "",
            sync_status: ""
        },
        feedback: ""
    })
    property var telemetryPayload: ({
        cpu_usage: 0.0,
        cpu_cores: [],
        cpu_temp: 0.0,
        ram_used_bytes: 0,
        ram_total_bytes: 0,
        swap_used_bytes: 0,
        swap_total_bytes: 0,
        net_rx_bps: 0,
        net_tx_bps: 0,
        kernel_version: "Linux",
        uptime_seconds: 0,
        uptime_formatted: "--"
    })

    property string telemetrySubMode: "cpu" // "cpu" | "ram"
    property var cpuHistory: [14, 16, 15, 20, 18, 14, 15, 22, 19, 14, 16, 25, 20, 16, 14, 18, 15, 22, 19, 14, 15, 17, 14, 15, 16, 18, 15, 16]
    property var ramHistory: [74, 74, 75, 75, 76, 76, 76, 77, 77, 77, 78, 78, 78, 77, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78, 78]

    property real streamPhase: 0.0
    property real lastTelemetryTickTime: 0
    property real telemetryTickInterval: 2000

    NumberAnimation {
        id: streamAnim
        target: commandCenterWindow
        property: "streamPhase"
        from: 0.0
        to: 1.0
        duration: commandCenterWindow.telemetryTickInterval
        easing.type: Easing.Linear
        running: commandCenterWindow.isOpen && commandCenterWindow.currentChannel === "telemetry"
    }


    function nextChannel() {
        if (currentChannel === "overview") {
            currentChannel = "github"
            githubUplinkView.contentY = 0
        } else if (currentChannel === "github") {
            currentChannel = "telemetry"
        } else {
            currentChannel = "overview"
        }
    }

    function prevChannel() {
        if (currentChannel === "telemetry") {
            currentChannel = "github"
            githubUplinkView.contentY = 0
        } else if (currentChannel === "github") {
            currentChannel = "overview"
        } else {
            currentChannel = "telemetry"
        }
    }

    function toggleTelemetrySubMode() {
        telemetrySubMode = (telemetrySubMode === "cpu" ? "ram" : "cpu")
    }

    property real lastTelemetryScrollTime: 0
    function handleTelemetryScroll(delta) {
        var now = Date.now()
        if (now - lastTelemetryScrollTime < 220) return
        lastTelemetryScrollTime = now
        toggleTelemetrySubMode()
    }

    function pushTelemetryHistory(cpu, ram) {
        var now = Date.now()
        if (lastTelemetryTickTime > 0) {
            var diff = now - lastTelemetryTickTime
            if (diff >= 500 && diff <= 5000) {
                telemetryTickInterval = diff
            }
        }
        lastTelemetryTickTime = now

        var newCpu = cpuHistory.slice()
        newCpu.push(cpu)
        while (newCpu.length > 28) newCpu.shift()
        cpuHistory = newCpu

        var newRam = ramHistory.slice()
        newRam.push(ram)
        while (newRam.length > 28) newRam.shift()
        ramHistory = newRam

        streamPhase = 0.0
        if (commandCenterWindow.isOpen && commandCenterWindow.currentChannel === "telemetry") {
            streamAnim.stop()
            streamAnim.duration = telemetryTickInterval
            streamAnim.start()
        }
    }

    function formatBytesSpeed(bytes) {
        if (!bytes || bytes <= 0) return "0.0 B/s"
        if (bytes >= 1073741824) return (bytes / 1073741824).toFixed(1) + " GB/s"
        if (bytes >= 1048576) return (bytes / 1048576).toFixed(1) + " MB/s"
        if (bytes >= 1024) return (bytes / 1024).toFixed(1) + " KB/s"
        return bytes + " B/s"
    }
    readonly property var filteredAgenda: {
        if (!agendaItems || !Array.isArray(agendaItems)) return []
        var now = new Date()
        var today = Qt.formatDate(now, "yyyy-MM-dd")
        var curYearMonth = Qt.formatDate(now, "yyyy-MM")
        var curMonthName = Qt.formatDate(now, "MMM")
        return agendaItems.filter(function(item) {
            if (!item) return false
            if (item.raw_date) {
                return item.raw_date >= today && item.raw_date.indexOf(curYearMonth) === 0
            }
            if (item.date) {
                return item.date.indexOf(curMonthName) === 0
            }
            return false
        })
    }
    function getFilteredAgenda() {
        return filteredAgenda
    }

    property bool engineConnected: false
    property string feedbackMessage: ""

    onCurrentChannelChanged: {
        if (currentChannel === "github") {
            githubUplinkView.contentY = 0
            if (repoInput) repoInput.forceActiveFocus()
        } else if (currentChannel === "telemetry" && isOpen) {
            streamAnim.restart()
        }
    }

    Timer {
        id: feedbackClearTimer
        interval: 2000
        onTriggered: commandCenterWindow.feedbackMessage = ""
    }

    function scrollGithubBottom() {
        githubUplinkView.contentY = Math.max(0, githubUplinkView.contentHeight - githubUplinkView.height)
    }

    function scrollGithubTop() {
        githubUplinkView.contentY = 0
    }

    function showFeedback(msg) {
        if (!msg || msg.indexOf("Opening URL") !== -1) return
        commandCenterWindow.feedbackMessage = msg
        feedbackClearTimer.restart()
    }

    // ── Engine Subprocess Pipe ──
    Process {
        id: radarEngineProc
        command: [
            "sh", "-c",
            "if command -v carbon-radar-engine >/dev/null 2>&1; then exec carbon-radar-engine; elif [ -x \"$HOME/.local/bin/carbon-radar-engine\" ]; then exec \"$HOME/.local/bin/carbon-radar-engine\"; elif [ -x \"$HOME/carbon-shell/apps/carbon-radar/target/release/carbon-radar-engine\" ]; then exec \"$HOME/carbon-shell/apps/carbon-radar/target/release/carbon-radar-engine\"; else exec carbon-radar-engine; fi"
        ]
        running: commandCenterWindow.isOpen || commandCenterWindow.animatingOut
        stdinEnabled: true

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: function(line) {
                var raw = (line || "").trim()
                if (!raw) return
                try {
                    var payload = JSON.parse(raw)
                    if (!payload) return
                    if (payload.vault !== undefined) commandCenterWindow.vaultItems = payload.vault
                    if (payload.clipboard !== undefined) commandCenterWindow.clipboardItems = payload.clipboard
                    if (payload.apps !== undefined) commandCenterWindow.appsItems = payload.apps
                    if (payload.agenda !== undefined) commandCenterWindow.agendaItems = payload.agenda
                    if (payload.github !== undefined) {
                        commandCenterWindow.githubPayload = payload.github
                        if (payload.github.feedback) {
                            commandCenterWindow.showFeedback(payload.github.feedback)
                        }
                    }
                    if (payload.telemetry !== undefined) {
                        commandCenterWindow.telemetryPayload = payload.telemetry
                        var cpu = payload.telemetry.cpu_usage || 0
                        var ram = (payload.telemetry.ram_total_bytes > 0) 
                            ? ((payload.telemetry.ram_used_bytes / payload.telemetry.ram_total_bytes) * 100) 
                            : 0
                        commandCenterWindow.pushTelemetryHistory(cpu, ram)
                    }
                    commandCenterWindow.engineConnected = true
                } catch(e) {}
            }
        }
    }

    // ── Live Calendar Agenda Synchronization ──
    FileView {
        id: agendaFileWatcher
        path: Quickshell.env("HOME") + "/.config/carbon/agenda.json"
        watchChanges: true
        blockLoading: false
        printErrors: false
        onFileChanged: {
            reload()
            try {
                var parsed = JSON.parse(text())
                if (Array.isArray(parsed) && parsed.length > 0) {
                    commandCenterWindow.agendaItems = parsed
                }
            } catch(e) {}
        }
        onLoaded: {
            try {
                var parsed = JSON.parse(text())
                if (Array.isArray(parsed) && parsed.length > 0) {
                    commandCenterWindow.agendaItems = parsed
                }
            } catch(e) {}
        }
    }

    Process {
        id: calSyncProc
        command: [
            "sh", "-c",
            "if [ -f \"$HOME/.config/hypr/scripts/carbon-calendar.py\" ]; then python3 \"$HOME/.config/hypr/scripts/carbon-calendar.py\" --agenda; elif [ -f \"$HOME/carbon-shell/hypr/scripts/carbon-calendar.py\" ]; then python3 \"$HOME/carbon-shell/hypr/scripts/carbon-calendar.py\" --agenda; fi"
        ]
        running: false
    }


    // Shell runner process for one-off actions
    Process {
        id: actionRunner
    }

    function execCommand(cmd) {
        actionRunner.command = ["sh", "-c", cmd]
        actionRunner.running = true
    }

    function openUrl(url) {
        if (!url) return
        commandCenterWindow.feedbackMessage = ""
        if (radarEngineProc.running) {
            radarEngineProc.write("OPEN_URL " + url + "\n")
        } else {
            execCommand("xdg-open " + JSON.stringify(url) + " 2>/dev/null || true")
        }
    }

    function pushLocalWorkspace() {
        if (radarEngineProc.running) {
            radarEngineProc.write("PUSH_LOCAL\n")
        } else {
            var ws = (commandCenterWindow.githubPayload && commandCenterWindow.githubPayload.workspace && commandCenterWindow.githubPayload.workspace.repo_name) ? (CarbonCore.theme.home + "/" + commandCenterWindow.githubPayload.workspace.repo_name) : (CarbonCore.theme.home + "/carbon-shell")
            execCommand("git -C \"" + ws + "\" push 2>/dev/null || true")
        }
        showFeedback("Syncing local workspace...")
    }

    function mergePullRequest(repo, prNumber) {
        if (!repo || !prNumber) return
        if (radarEngineProc.running) {
            radarEngineProc.write("MERGE_PR " + repo + " " + prNumber + "\n")
        }
        if (commandCenterWindow.githubPayload && commandCenterWindow.githubPayload.pull_requests) {
            var updatedPrs = []
            for (var i = 0; i < commandCenterWindow.githubPayload.pull_requests.length; i++) {
                var p = commandCenterWindow.githubPayload.pull_requests[i]
                if (p.number !== prNumber) updatedPrs.push(p)
            }
            commandCenterWindow.githubPayload.pull_requests = updatedPrs
        }
        showFeedback("Merging PR #" + prNumber + "...")
    }

    function searchRepositories(query) {
        if (radarEngineProc.running) {
            radarEngineProc.write("SEARCH_REPOS " + (query || "") + "\n")
        }
    }

    function openNote(notePath) {
        if (!notePath) return
        execCommand("xdg-open " + JSON.stringify(notePath) + " 2>/dev/null || true")
        showFeedback("Opening note")
    }

    function copyClipboard(clipId) {
        if (!clipId) return
        execCommand("echo -n " + JSON.stringify(clipId) + " | cliphist decode | wl-copy 2>/dev/null || true")
        showFeedback("Copied to clipboard")
    }

    function focusApp(appClass) {
        if (!appClass) return
        var c = appClass.replace(/"/g, '\\"')
        var cmd = 'if hyprctl dispatch focuswindow "class:' + c + '" 2>/dev/null; then exit 0; fi; ' +
                  'res=$(hyprctl repl \'for _, w in ipairs(hl.get_windows()) do if string.find(string.lower(w.class), string.lower("' + c + '"), 1, true) then hl.dispatch(hl.dsp.focus{ window = w }) return "ok" end end; return "not_found"\' 2>/dev/null); ' +
                  'if [ "$res" != "ok" ]; then gtk-launch ' + c + ' 2>/dev/null || hyprctl dispatch exec ' + c + ' 2>/dev/null || true; fi'
        execCommand(cmd)
        showFeedback("Focused: " + appClass)
    }

    function triggerManualRefresh() {
        if (radarEngineProc.running) {
            radarEngineProc.write("refresh\n")
        }
        commandCenterWindow.refreshWeather()
    }

    function resolveAppIcon(cls) {
        if (!cls) return ""
        var raw = cls.trim()
        var c = raw.toLowerCase()

        // 1. Obsidian special handling
        if (c.indexOf("obsidian") !== -1) {
            var o = Quickshell.iconPath("obsidian", "") || Quickshell.iconPath("md.obsidian.Obsidian", "")
            if (o) return o
            return "file://" + CarbonCore.theme.home + "/.local/share/icons/hicolor/scalable/apps/obsidian.svg"
        }

        // 2. Direct well-known application mappings
        if (c === "antigravity") {
            return Quickshell.iconPath("antigravity", "")
        }
        if (c === "cz.viceverse.serein" || c === "serein") {
            return Quickshell.iconPath("serein", "")
        }

        // 3. Resolve using DesktopEntries if available
        if (typeof DesktopEntries !== "undefined" && DesktopEntries && DesktopEntries.applications) {
            var apps = DesktopEntries.applications.values || []
            var parts = c.split(".")
            var lastSegment = parts[parts.length - 1]

            // By startupWmClass
            for (var i = 0; i < apps.length; i++) {
                var a = apps[i]
                if (a && a.startupWmClass && a.startupWmClass.toLowerCase() === c) {
                    if (a.icon) {
                        if (a.icon.startsWith("/")) return "file://" + a.icon
                        return Quickshell.iconPath(a.icon.toLowerCase(), "")
                    }
                }
            }

            // By app ID
            for (var i = 0; i < apps.length; i++) {
                var a = apps[i]
                var aid = (a && a.id ? a.id : "").toLowerCase()
                if (aid === c || aid === c + ".desktop" || aid === lastSegment || aid === lastSegment + ".desktop") {
                    if (a.icon) {
                        if (a.icon.startsWith("/")) return "file://" + a.icon
                        return Quickshell.iconPath(a.icon.toLowerCase(), "")
                    }
                }
            }
        }

        // 4. Reverse DNS stripping (e.g. org.mozilla.firefox -> firefox)
        var parts = c.split(".")
        var last = parts[parts.length - 1]
        if (last && last.length > 0 && last !== c) {
            return Quickshell.iconPath(last, "")
        }

        // 5. Default lowercase
        return Quickshell.iconPath(c, "application-x-executable")
    }

    Item {
        id: container
        anchors.fill: parent
        width: commandCenterWindow.width
        height: commandCenterWindow.height

        // Full-surface keyboard handler for immediate arrow and escape keys
        Item {
            id: centerKeyHandler
            anchors.fill: parent
            focus: commandCenterWindow.isOpen
            Keys.enabled: commandCenterWindow.isOpen
            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) {
                    commandCenterWindow.closeRequested()
                    event.accepted = true
                } else if (event.key === Qt.Key_Right) {
                    commandCenterWindow.nextChannel()
                    event.accepted = true
                } else if (event.key === Qt.Key_Left) {
                    commandCenterWindow.prevChannel()
                    event.accepted = true
                } else if (event.key === Qt.Key_Down) {
                    if (commandCenterWindow.currentChannel === "github") {
                        commandCenterWindow.scrollGithubBottom()
                        event.accepted = true
                    }
                } else if (event.key === Qt.Key_Up) {
                    if (commandCenterWindow.currentChannel === "github") {
                        commandCenterWindow.scrollGithubTop()
                        event.accepted = true
                    }
                }
            }
        }

        // Transparent dismiss surface (zero screen dimming, matching notch center panel)
        MouseArea {
            anchors.fill: parent
            enabled: commandCenterWindow.isOpen
            onClicked: commandCenterWindow.closeRequested()
        }

        // ── Main Compact Floating Card ──
        Rectangle {
            id: mainPanel
            focus: true
            Keys.onEscapePressed: function(event) {
                commandCenterWindow.closeRequested()
                if (event) event.accepted = true
            }
            Keys.onRightPressed: function(event) {
                commandCenterWindow.nextChannel()
                if (event) event.accepted = true
            }
            Keys.onLeftPressed: function(event) {
                commandCenterWindow.prevChannel()
                if (event) event.accepted = true
            }
            Keys.onDownPressed: function(event) {
                if (commandCenterWindow.currentChannel === "github") {
                    commandCenterWindow.scrollGithubBottom()
                    if (event) event.accepted = true
                }
            }
            Keys.onUpPressed: function(event) {
                if (commandCenterWindow.currentChannel === "github") {
                    commandCenterWindow.scrollGithubTop()
                    if (event) event.accepted = true
                }
            }
            width: Math.min(CarbonCore.theme.px(640), container.width - CarbonCore.theme.px(32))
            height: CarbonCore.theme.px(360)
            x: Math.round((container.width - width) / 2)

            // THE DYNAMIC POSITIONING ENGINE
            y: {
                if (!commandCenterWindow.isOpen || commandCenterWindow.animatingOut) {
                    // Off-screen positions: completely clear screen boundaries (extra 40px buffer)
                    return commandCenterWindow.isTopBarUp ? (container.height + 40) : (-height - 40);
                } else {
                    // On-screen resting positions (floating 20px from edge)
                    return commandCenterWindow.isTopBarUp ? (container.height - height - 20) : 20;
                }
            }

            opacity: 1.0

            Behavior on y {
                NumberAnimation {
                    duration: (commandCenterWindow.isOpen && !commandCenterWindow.animatingOut) ? 380 : 300
                    easing.type: (commandCenterWindow.isOpen && !commandCenterWindow.animatingOut) ? Easing.OutCubic : Easing.InCubic
                }
            }

            // Carbon Shell Modern Frosted Glass Aesthetic
            color: CarbonCore.theme.isDark ? Qt.rgba(0.06, 0.07, 0.09, 0.90) : Qt.rgba(CarbonCore.theme.bg.r, CarbonCore.theme.bg.g, CarbonCore.theme.bg.b, 0.90)
            border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.16)
            border.width: 1
            radius: CarbonCore.theme.px(16)
            clip: true

        // Absorb clicks inside card so they don't dismiss
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            onClicked: {}
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: CarbonCore.theme.px(14)
            anchors.rightMargin: CarbonCore.theme.px(14)
            anchors.topMargin: CarbonCore.theme.px(12)
            anchors.bottomMargin: CarbonCore.theme.px(14)
            spacing: CarbonCore.theme.px(8)

            // ── Minimal Sleek Header ──
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: CarbonCore.theme.px(24)
                Layout.maximumHeight: CarbonCore.theme.px(24)
                spacing: CarbonCore.theme.px(8)

                UiAtoms.CarbonLogoIcon {
                    width: CarbonCore.theme.px(18)
                    height: CarbonCore.theme.px(18)
                    Layout.alignment: Qt.AlignVCenter
                    color: commandCenterWindow.engineConnected ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                }

                // Channel Navigator (< Mode Title > + 3 Dots)
                RowLayout {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: CarbonCore.theme.px(6)

                    // Active Channel Title Text
                    Text {
                        id: channelTitleText
                        text: {
                            if (commandCenterWindow.currentChannel === "overview") return "View Point"
                            if (commandCenterWindow.currentChannel === "github") return "GitHub Uplink"
                            return "System Telemetry"
                        }
                        Layout.alignment: Qt.AlignVCenter
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(12.5)
                        font.weight: Font.DemiBold
                        color: tHover.hovered ? CarbonCore.theme.accent : CarbonCore.theme.fg

                        HoverHandler { id: tHover }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: commandCenterWindow.nextChannel()
                        }
                    }

                    // 3 Animated Channel Indicator Dots
                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: CarbonCore.theme.px(4)

                        // 1. View Point
                        Rectangle {
                            width: commandCenterWindow.currentChannel === "overview" ? CarbonCore.theme.px(12) : CarbonCore.theme.px(5)
                            height: CarbonCore.theme.px(5)
                            radius: CarbonCore.theme.px(2.5)
                            color: commandCenterWindow.currentChannel === "overview" ? CarbonCore.theme.accent : Qt.rgba(CarbonCore.theme.fgDim.r, CarbonCore.theme.fgDim.g, CarbonCore.theme.fgDim.b, 0.3)
                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 200 } }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: commandCenterWindow.currentChannel = "overview"
                            }
                        }

                        // 2. GitHub Uplink
                        Rectangle {
                            width: commandCenterWindow.currentChannel === "github" ? CarbonCore.theme.px(12) : CarbonCore.theme.px(5)
                            height: CarbonCore.theme.px(5)
                            radius: CarbonCore.theme.px(2.5)
                            color: commandCenterWindow.currentChannel === "github" ? CarbonCore.theme.accent : Qt.rgba(CarbonCore.theme.fgDim.r, CarbonCore.theme.fgDim.g, CarbonCore.theme.fgDim.b, 0.3)
                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 200 } }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    commandCenterWindow.currentChannel = "github"
                                    githubUplinkView.contentY = 0
                                }
                            }
                        }

                        // 3. System Telemetry
                        Rectangle {
                            width: commandCenterWindow.currentChannel === "telemetry" ? CarbonCore.theme.px(12) : CarbonCore.theme.px(5)
                            height: CarbonCore.theme.px(5)
                            radius: CarbonCore.theme.px(2.5)
                            color: commandCenterWindow.currentChannel === "telemetry" ? CarbonCore.theme.accent : Qt.rgba(CarbonCore.theme.fgDim.r, CarbonCore.theme.fgDim.g, CarbonCore.theme.fgDim.b, 0.3)
                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 200 } }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: commandCenterWindow.currentChannel = "telemetry"
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Action Feedback Badge
                Rectangle {
                    visible: commandCenterWindow.feedbackMessage !== ""
                    Layout.preferredHeight: CarbonCore.theme.px(20)
                    Layout.preferredWidth: fbText.implicitWidth + CarbonCore.theme.px(14)
                    radius: CarbonCore.theme.px(10)
                    color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.15)
                    border.color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.3)
                    border.width: 1

                    Text {
                        id: fbText
                        anchors.centerIn: parent
                        text: commandCenterWindow.feedbackMessage
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(10)
                        font.weight: Font.Medium
                        color: CarbonCore.theme.accent
                    }
                }

                // Refresh Button
                Rectangle {
                    width: CarbonCore.theme.px(24)
                    height: CarbonCore.theme.px(24)
                    radius: CarbonCore.theme.px(12)
                    color: rHover.hovered ? Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.08) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "refresh"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: CarbonCore.theme.fontPx(14)
                        color: rHover.hovered ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                    }

                    HoverHandler { id: rHover }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: commandCenterWindow.triggerManualRefresh()
                    }
                }

                // Close Button
                Rectangle {
                    width: CarbonCore.theme.px(24)
                    height: CarbonCore.theme.px(24)
                    radius: CarbonCore.theme.px(12)
                    color: cBtnHover.hovered ? Qt.rgba(CarbonCore.theme.error.r, CarbonCore.theme.error.g, CarbonCore.theme.error.b, 0.15) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "close"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: CarbonCore.theme.fontPx(14)
                        color: cBtnHover.hovered ? CarbonCore.theme.error : CarbonCore.theme.fgDim
                    }

                    HoverHandler { id: cBtnHover }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: commandCenterWindow.closeRequested()
                    }
                }
            }

            // ── Channel Content Viewport ──
            Item {
                id: channelViewport
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                // ── CHANNEL 1: OVERVIEW ──
                ColumnLayout {
                    id: overviewChannelView
                    width: parent.width
                    height: parent.height
                    x: commandCenterWindow.currentChannel === "overview" ? 0 : -channelViewport.width
                    opacity: commandCenterWindow.currentChannel === "overview" ? 1.0 : 0.0
                    visible: opacity > 0.01
                    spacing: CarbonCore.theme.px(8)

                    Behavior on x {
                        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: 200 }
                    }

                // ── ROW 1: Obsidian Notes (Left) + Events / Schedule (Right) ──
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: CarbonCore.theme.px(134)
                    Layout.maximumHeight: CarbonCore.theme.px(134)
                    spacing: CarbonCore.theme.px(8)

                // ══════════════════════════════════════════════════
                // TILE 1: OBSIDIAN NOTES
                // ══════════════════════════════════════════════════
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.035) : Qt.rgba(0, 0, 0, 0.03)
                    border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.12)
                    border.width: 1
                    radius: CarbonCore.theme.px(12)
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: CarbonCore.theme.px(10)
                        spacing: CarbonCore.theme.px(6)

                        // Tile Header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(6)

                            Image {
                                Layout.preferredWidth: CarbonCore.theme.px(16)
                                Layout.preferredHeight: CarbonCore.theme.px(16)
                                Layout.alignment: Qt.AlignVCenter
                                source: commandCenterWindow.resolveAppIcon("obsidian")
                                sourceSize: Qt.size(32, 32)
                                fillMode: Image.PreserveAspectFit
                            }

                            Text {
                                text: "Obsidian Notes"
                                Layout.alignment: Qt.AlignVCenter
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.weight: Font.DemiBold
                                color: CarbonCore.theme.fg
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                Layout.preferredHeight: CarbonCore.theme.px(16)
                                Layout.preferredWidth: vCountText.implicitWidth + CarbonCore.theme.px(10)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.06)

                                Text {
                                    id: vCountText
                                    anchors.centerIn: parent
                                    text: commandCenterWindow.vaultItems.length
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                    font.weight: Font.Bold
                                    color: CarbonCore.theme.fgDim
                                }
                            }
                        }

                        // Notes ListView
                        ListView {
                            id: vaultListView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: commandCenterWindow.vaultItems
                            spacing: CarbonCore.theme.px(2)

                            property bool scrollInitialized: false
                            Component.onCompleted: scrollInitialized = true
                            onContentYChanged: if (scrollInitialized) vaultScrollTimer.restart()

                            Timer {
                                id: vaultScrollTimer
                                interval: 700
                                running: false
                            }

                            ScrollBar.vertical: ScrollBar {
                                id: vaultScroll
                                policy: ScrollBar.AsNeeded
                                contentItem: Rectangle {
                                    implicitWidth: CarbonCore.theme.px(3)
                                    radius: CarbonCore.theme.px(2)
                                    color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.4)
                                    opacity: (vaultScroll.active || vaultScrollTimer.running) ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: 200 } }
                                }
                            }

                            delegate: Item {
                                width: vaultListView.width
                                height: CarbonCore.theme.px(28)

                                HoverHandler { id: noteHover }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: CarbonCore.theme.px(6)
                                    color: noteHover.hovered ? (CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06)) : "transparent"

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: CarbonCore.theme.px(6)
                                        anchors.rightMargin: CarbonCore.theme.px(6)
                                        spacing: CarbonCore.theme.px(8)

                                        Text {
                                            text: "draft"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: CarbonCore.theme.fontPx(13)
                                            color: noteHover.hovered ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            elide: Text.ElideRight
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: noteHover.hovered ? Font.Medium : Font.Normal
                                            color: noteHover.hovered ? CarbonCore.theme.accentLit : CarbonCore.theme.fg
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: commandCenterWindow.openNote(modelData.path)
                                    }
                                }
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════
                // TILE 2: EVENTS / SCHEDULE (Beside Obsidian Notes)
                // ══════════════════════════════════════════════════
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.035) : Qt.rgba(0, 0, 0, 0.03)
                    border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.12)
                    border.width: 1
                    radius: CarbonCore.theme.px(12)
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: CarbonCore.theme.px(10)
                        spacing: CarbonCore.theme.px(6)

                        // Tile Header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(6)

                            Text {
                                text: "calendar_today"
                                font.family: CarbonCore.theme.fontIcon
                                font.pixelSize: CarbonCore.theme.fontPx(14)
                                color: CarbonCore.theme.accent
                            }

                            Text {
                                text: "Events & Agenda"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.weight: Font.DemiBold
                                color: CarbonCore.theme.fg
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                Layout.preferredHeight: CarbonCore.theme.px(16)
                                Layout.preferredWidth: aCountText.implicitWidth + CarbonCore.theme.px(10)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.06)

                                Text {
                                    id: aCountText
                                    anchors.centerIn: parent
                                    text: commandCenterWindow.filteredAgenda.length
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                    font.weight: Font.Bold
                                    color: CarbonCore.theme.fgDim
                                }
                            }
                        }

                        // Agenda ListView
                        ListView {
                            id: agendaListView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: commandCenterWindow.filteredAgenda
                            spacing: CarbonCore.theme.px(2)

                            property bool scrollInitialized: false
                            Component.onCompleted: scrollInitialized = true
                            onContentYChanged: if (scrollInitialized) agendaScrollTimer.restart()

                            Timer {
                                id: agendaScrollTimer
                                interval: 700
                                running: false
                            }

                            ScrollBar.vertical: ScrollBar {
                                id: agendaScroll
                                policy: ScrollBar.AsNeeded
                                contentItem: Rectangle {
                                    implicitWidth: CarbonCore.theme.px(3)
                                    radius: CarbonCore.theme.px(2)
                                    color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.4)
                                    opacity: (agendaScroll.active || agendaScrollTimer.running) ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: 200 } }
                                }
                            }

                            delegate: Item {
                                width: agendaListView.width
                                height: CarbonCore.theme.px(28)

                                HoverHandler { id: aHover }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: CarbonCore.theme.px(6)
                                    color: aHover.hovered ? (CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06)) : "transparent"

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: CarbonCore.theme.px(6)
                                        anchors.rightMargin: CarbonCore.theme.px(6)
                                        spacing: CarbonCore.theme.px(8)

                                        // Date Pill
                                        Rectangle {
                                            Layout.preferredHeight: CarbonCore.theme.px(18)
                                            Layout.preferredWidth: dText.implicitWidth + CarbonCore.theme.px(10)
                                            radius: CarbonCore.theme.px(4)
                                            color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.18)
                                            border.color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.40)
                                            border.width: 1

                                            Text {
                                                id: dText
                                                anchors.centerIn: parent
                                                text: modelData.date
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                font.weight: Font.Bold
                                                color: CarbonCore.theme.accent
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: (modelData.icon ? (modelData.icon + " ") : "") + modelData.title
                                            elide: Text.ElideRight
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            color: aHover.hovered ? CarbonCore.theme.fg : CarbonCore.theme.fgDim
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── ROW 2: Recent Apps Tile (Left, Compact Landscape Dock) + Clipboard Tile (Right) ──
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: CarbonCore.theme.px(134)
                Layout.maximumHeight: CarbonCore.theme.px(134)
                spacing: CarbonCore.theme.px(8)

                // ══════════════════════════════════════════════════
                // TILE 3: RECENT APPS & AESTHETIC CLOCK + WEATHER
                // ══════════════════════════════════════════════════
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: CarbonCore.theme.px(6)

                        // ── Top: Dynamic Recent Apps Landscape Dock ──
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: CarbonCore.theme.px(40)
                            Layout.maximumHeight: CarbonCore.theme.px(40)

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                height: CarbonCore.theme.px(36)
                                // Length dynamically hugs active apps (up to 8 max)
                                width: Math.min(parent.width, Math.max(CarbonCore.theme.px(42), commandCenterWindow.appsItems.length * CarbonCore.theme.px(32) + (commandCenterWindow.appsItems.length > 0 ? (commandCenterWindow.appsItems.length - 1) * CarbonCore.theme.px(3) : 0) + CarbonCore.theme.px(10)))

                                color: CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.035) : Qt.rgba(0, 0, 0, 0.03)
                                border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.12)
                                border.width: 1
                                radius: CarbonCore.theme.px(10)

                                Row {
                                    anchors.centerIn: parent
                                    spacing: CarbonCore.theme.px(3)

                                    Repeater {
                                        model: commandCenterWindow.appsItems

                                        delegate: Item {
                                            width: CarbonCore.theme.px(28)
                                            height: CarbonCore.theme.px(28)

                                            HoverHandler { id: appHover }

                                            Rectangle {
                                                id: iconBg
                                                anchors.centerIn: parent
                                                width: CarbonCore.theme.px(26)
                                                height: CarbonCore.theme.px(26)
                                                radius: CarbonCore.theme.px(6)
                                                color: appHover.hovered ? (CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)) : "transparent"
                                                scale: appHover.hovered ? 1.15 : 1.0

                                                Behavior on scale {
                                                    NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                                                }
                                                Behavior on color {
                                                    ColorAnimation { duration: 120 }
                                                }

                                                Image {
                                                    id: appImg
                                                    anchors.centerIn: parent
                                                    width: CarbonCore.theme.px(18)
                                                    height: CarbonCore.theme.px(18)
                                                    source: commandCenterWindow.resolveAppIcon(modelData)
                                                    sourceSize: Qt.size(36, 36)
                                                    fillMode: Image.PreserveAspectFit
                                                    visible: status === Image.Ready
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: appImg.status !== Image.Ready
                                                    text: "apps"
                                                    font.family: CarbonCore.theme.fontIcon
                                                    font.pixelSize: CarbonCore.theme.fontPx(16)
                                                    color: appHover.hovered ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: commandCenterWindow.focusApp(modelData)
                                                }
                                            }

                                            // App Name Tooltip
                                            Rectangle {
                                                visible: appHover.hovered
                                                anchors.bottom: iconBg.top
                                                anchors.horizontalCenter: iconBg.horizontalCenter
                                                anchors.bottomMargin: CarbonCore.theme.px(4)
                                                width: appTipText.implicitWidth + CarbonCore.theme.px(10)
                                                height: CarbonCore.theme.px(18)
                                                radius: CarbonCore.theme.px(4)
                                                color: Qt.rgba(0, 0, 0, 0.88)
                                                border.color: Qt.rgba(1, 1, 1, 0.2)
                                                border.width: 1
                                                z: 100

                                                Text {
                                                    id: appTipText
                                                    anchors.centerIn: parent
                                                    text: {
                                                        var raw = modelData || ""
                                                        var parts = raw.split(".")
                                                        return parts[parts.length - 1]
                                                    }
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: CarbonCore.theme.fg
                                                }
                                            }
                                        }
                                    }
                                }

                                // Placeholder icon if no active apps detected
                                Text {
                                    anchors.centerIn: parent
                                    visible: commandCenterWindow.appsItems.length === 0
                                    text: "apps"
                                    font.family: CarbonCore.theme.fontIcon
                                    font.pixelSize: CarbonCore.theme.fontPx(16)
                                    color: CarbonCore.theme.fgDim
                                }
                            }
                        }

                        // ── Bottom: Aesthetic Floating Clock & Weather (Transparent, not in a tile) ──
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: CarbonCore.theme.px(4)
                                spacing: CarbonCore.theme.px(6)

                                // Clock Section (Left)
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    HoverHandler { id: clockHover }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            commandCenterWindow.use24h = !commandCenterWindow.use24h
                                            commandCenterWindow.showFeedback(commandCenterWindow.use24h ? "24-Hour Clock" : "12-Hour Clock")
                                        }
                                    }

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: CarbonCore.theme.px(2)

                                        RowLayout {
                                            Layout.alignment: Qt.AlignHCenter
                                            spacing: CarbonCore.theme.px(4)

                                            Text {
                                                text: Qt.formatDateTime(sysClock.date, commandCenterWindow.use24h ? "HH:mm" : "hh:mm")
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(22)
                                                font.weight: Font.Bold
                                                color: clockHover.hovered ? CarbonCore.theme.accent : CarbonCore.theme.fg
                                                Behavior on color { ColorAnimation { duration: 120 } }
                                            }

                                            Rectangle {
                                                visible: !commandCenterWindow.use24h
                                                Layout.preferredHeight: CarbonCore.theme.px(16)
                                                Layout.preferredWidth: amPmText.implicitWidth + CarbonCore.theme.px(8)
                                                Layout.alignment: Qt.AlignVCenter
                                                radius: CarbonCore.theme.px(4)
                                                color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.18)
                                                border.color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.40)
                                                border.width: 1

                                                Text {
                                                    id: amPmText
                                                    anchors.centerIn: parent
                                                    text: Qt.formatDateTime(sysClock.date, "AP")
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    font.weight: Font.Bold
                                                    color: CarbonCore.theme.accent
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: Qt.formatDateTime(sysClock.date, "dddd, MMM d")
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(10)
                                            font.weight: Font.Medium
                                            color: CarbonCore.theme.fgDim
                                        }
                                    }
                                }

                                // Subtle Hairline Divider
                                Rectangle {
                                    Layout.preferredWidth: 1
                                    Layout.preferredHeight: CarbonCore.theme.px(34)
                                    Layout.alignment: Qt.AlignVCenter
                                    color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.15)
                                }

                                // Weather Section (Right)
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    HoverHandler { id: weatherHover }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            commandCenterWindow.refreshWeather()
                                            commandCenterWindow.showFeedback("Refreshing Weather...")
                                        }
                                    }

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: CarbonCore.theme.px(2)

                                        RowLayout {
                                            Layout.alignment: Qt.AlignHCenter
                                            spacing: CarbonCore.theme.px(6)

                                            Text {
                                                text: commandCenterWindow.resolveWeatherIcon(commandCenterWindow.weatherDesc)
                                                font.family: CarbonCore.theme.fontIcon
                                                font.pixelSize: CarbonCore.theme.fontPx(20)
                                                color: CarbonCore.theme.accent
                                            }

                                            Text {
                                                text: commandCenterWindow.weatherTemp !== "" ? commandCenterWindow.weatherTemp : "--"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(18)
                                                font.weight: Font.Bold
                                                color: weatherHover.hovered ? CarbonCore.theme.accent : CarbonCore.theme.fg
                                                Behavior on color { ColorAnimation { duration: 120 } }
                                            }
                                        }

                                        RowLayout {
                                            Layout.alignment: Qt.AlignHCenter
                                            spacing: CarbonCore.theme.px(4)

                                            Text {
                                                text: commandCenterWindow.weatherDesc || "Clear Sky"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                                font.weight: Font.Medium
                                                color: CarbonCore.theme.fgDim
                                                elide: Text.ElideRight
                                                Layout.maximumWidth: CarbonCore.theme.px(70)
                                            }

                                            Text {
                                                text: "•"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                color: Qt.rgba(CarbonCore.theme.fgDim.r, CarbonCore.theme.fgDim.g, CarbonCore.theme.fgDim.b, 0.4)
                                                visible: commandCenterWindow.weatherCity !== ""
                                            }

                                            Text {
                                                text: commandCenterWindow.weatherCity
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                font.weight: Font.Normal
                                                color: CarbonCore.theme.fgDim
                                                elide: Text.ElideRight
                                                visible: commandCenterWindow.weatherCity !== ""
                                                Layout.maximumWidth: CarbonCore.theme.px(45)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ══════════════════════════════════════════════════
                // TILE 4: CLIPBOARD HISTORY (Beside Recent Apps)
                // ══════════════════════════════════════════════════
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.035) : Qt.rgba(0, 0, 0, 0.03)
                    border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.12)
                    border.width: 1
                    radius: CarbonCore.theme.px(12)
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: CarbonCore.theme.px(10)
                        spacing: CarbonCore.theme.px(6)

                        // Tile Header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(6)

                            Text {
                                text: "content_paste"
                                font.family: CarbonCore.theme.fontIcon
                                font.pixelSize: CarbonCore.theme.fontPx(14)
                                color: CarbonCore.theme.accent
                            }

                            Text {
                                text: "Clipboard Buffer"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.weight: Font.DemiBold
                                color: CarbonCore.theme.fg
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                Layout.preferredHeight: CarbonCore.theme.px(16)
                                Layout.preferredWidth: cCountText.implicitWidth + CarbonCore.theme.px(10)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.06)

                                Text {
                                    id: cCountText
                                    anchors.centerIn: parent
                                    text: commandCenterWindow.clipboardItems.length
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                    font.weight: Font.Bold
                                    color: CarbonCore.theme.fgDim
                                }
                            }
                        }

                        // Clipboard ListView
                        ListView {
                            id: clipListView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: commandCenterWindow.clipboardItems
                            spacing: CarbonCore.theme.px(2)

                            property bool scrollInitialized: false
                            Component.onCompleted: scrollInitialized = true
                            onContentYChanged: if (scrollInitialized) clipScrollTimer.restart()

                            Timer {
                                id: clipScrollTimer
                                interval: 700
                                running: false
                            }

                            ScrollBar.vertical: ScrollBar {
                                id: clipScroll
                                policy: ScrollBar.AsNeeded
                                contentItem: Rectangle {
                                    implicitWidth: CarbonCore.theme.px(3)
                                    radius: CarbonCore.theme.px(2)
                                    color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.4)
                                    opacity: (clipScroll.active || clipScrollTimer.running) ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: 200 } }
                                }
                            }

                            delegate: Item {
                                width: clipListView.width
                                height: CarbonCore.theme.px(28)

                                HoverHandler { id: clipHover }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: CarbonCore.theme.px(6)
                                    color: clipHover.hovered ? (CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06)) : "transparent"

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: CarbonCore.theme.px(6)
                                        anchors.rightMargin: CarbonCore.theme.px(6)
                                        spacing: CarbonCore.theme.px(8)

                                        Text {
                                            text: "content_copy"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: CarbonCore.theme.fontPx(13)
                                            color: clipHover.hovered ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.preview
                                            elide: Text.ElideRight
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            color: clipHover.hovered ? CarbonCore.theme.fg : CarbonCore.theme.fgDim
                                        }

                                        Text {
                                            visible: clipHover.hovered
                                            text: "Copy"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(9)
                                            font.weight: Font.Bold
                                            color: CarbonCore.theme.accent
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: commandCenterWindow.copyClipboard(modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        } // end overviewChannelView

            // ── CHANNEL 2: GITHUB UPLINK (Scrollable to fit 360px height) ──
            Flickable {
                id: githubUplinkView
                width: parent.width
                height: parent.height
                x: commandCenterWindow.currentChannel === "github" ? 0 : (commandCenterWindow.currentChannel === "overview" ? channelViewport.width : -channelViewport.width)
                opacity: commandCenterWindow.currentChannel === "github" ? 1.0 : 0.0
                visible: opacity > 0.01
                clip: true
                contentWidth: width
                contentHeight: githubScrollCol.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                Behavior on contentY {
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }

                WheelHandler {
                    target: githubUplinkView
                    orientation: Qt.Vertical
                    onWheel: function(event) {
                        var dy = event.angleDelta.y
                        var maxScroll = Math.max(0, githubUplinkView.contentHeight - githubUplinkView.height)
                        var newY = githubUplinkView.contentY - dy
                        githubUplinkView.contentY = Math.max(0, Math.min(maxScroll, newY))
                    }
                }

                ScrollBar.vertical: ScrollBar {
                    id: ghScroll
                    policy: ScrollBar.AsNeeded
                    contentItem: Rectangle {
                        implicitWidth: CarbonCore.theme.px(3)
                        radius: CarbonCore.theme.px(2)
                        color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.4)
                        opacity: ghScroll.active ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                    }
                }

                Behavior on x {
                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                }
                Behavior on opacity {
                    NumberAnimation { duration: 200 }
                }

                ColumnLayout {
                    id: githubScrollCol
                    width: githubUplinkView.width
                    implicitHeight: (githubSplitPanes ? githubSplitPanes.implicitHeight : githubUplinkView.height) + CarbonCore.theme.px(8) + (githubContribMatrix ? githubContribMatrix.implicitHeight : CarbonCore.theme.px(160))
                    spacing: CarbonCore.theme.px(8)

                    // 1. TOP: SPLIT PANES (Covers full visible panel height)
                    RowLayout {
                        id: githubSplitPanes
                        Layout.fillWidth: true
                        Layout.preferredHeight: githubUplinkView.height - CarbonCore.theme.px(6)
                        Layout.minimumHeight: githubUplinkView.height - CarbonCore.theme.px(6)
                        implicitHeight: githubUplinkView.height - CarbonCore.theme.px(6)
                        spacing: CarbonCore.theme.px(8)

                        // LEFT: REPOSITORIES TILE (40% width)
                        Rectangle {
                            Layout.preferredWidth: Math.round(githubUplinkView.width * 0.40)
                            Layout.fillHeight: true
                            color: Qt.rgba(1, 1, 1, 0.02)
                            border.color: Qt.rgba(1, 1, 1, 0.15)
                            border.width: 1
                            radius: CarbonCore.theme.px(12)
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: CarbonCore.theme.px(10)
                                spacing: CarbonCore.theme.px(8)

                                // Search Tile Header
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: CarbonCore.theme.px(6)

                                    Text {
                                        text: "book"
                                        font.family: CarbonCore.theme.fontIcon
                                        font.pixelSize: CarbonCore.theme.fontPx(14)
                                        color: CarbonCore.theme.accent
                                    }

                                    Text {
                                        text: "Repositories"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                        font.weight: Font.DemiBold
                                        color: CarbonCore.theme.fg
                                    }
                                }

                                // Search Input Field
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: CarbonCore.theme.px(28)
                                    color: Qt.rgba(1, 1, 1, 0.04)
                                    border.color: repoInput.activeFocus ? CarbonCore.theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                    border.width: 1
                                    radius: CarbonCore.theme.px(6)

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: CarbonCore.theme.px(8)
                                        anchors.rightMargin: CarbonCore.theme.px(8)
                                        spacing: CarbonCore.theme.px(6)

                                        Text {
                                            text: "filter_list"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: CarbonCore.theme.fontPx(12)
                                            color: CarbonCore.theme.fgDim
                                        }

                                        Timer {
                                            id: searchDebounceTimer
                                            interval: 350
                                            repeat: false
                                            onTriggered: {
                                                commandCenterWindow.searchRepositories(repoInput.text)
                                            }
                                        }

                                        TextField {
                                            id: repoInput
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            placeholderText: "Search repositories..."
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            color: CarbonCore.theme.fg
                                            placeholderTextColor: Qt.rgba(CarbonCore.theme.fgDim.r, CarbonCore.theme.fgDim.g, CarbonCore.theme.fgDim.b, 0.6)
                                            background: Item {}
                                            leftPadding: 0
                                            rightPadding: 0
                                            topPadding: 0
                                            bottomPadding: 0
                                            verticalAlignment: TextInput.AlignVCenter
                                            onTextChanged: {
                                                if (text.trim().length === 0) {
                                                    searchDebounceTimer.stop()
                                                    commandCenterWindow.searchRepositories("")
                                                } else {
                                                    searchDebounceTimer.restart()
                                                }
                                            }
                                            onAccepted: {
                                                searchDebounceTimer.stop()
                                                commandCenterWindow.searchRepositories(text)
                                            }
                                            Keys.onDownPressed: function(event) {
                                                commandCenterWindow.scrollGithubBottom()
                                                if (event) event.accepted = true
                                            }
                                            Keys.onUpPressed: function(event) {
                                                commandCenterWindow.scrollGithubTop()
                                                if (event) event.accepted = true
                                            }
                                            Keys.onLeftPressed: function(event) {
                                                if (cursorPosition === 0) {
                                                    commandCenterWindow.currentChannel = "overview"
                                                    escHandler.forceActiveFocus()
                                                    if (event) event.accepted = true
                                                } else {
                                                    if (event) event.accepted = false
                                                }
                                            }
                                            Keys.onEscapePressed: function(event) {
                                                if (text.length > 0) {
                                                    text = ""
                                                } else {
                                                    commandCenterWindow.closeRequested()
                                                }
                                                if (event) event.accepted = true
                                            }
                                        }

                                        Text {
                                            visible: repoInput.text.length > 0
                                            text: "close"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: CarbonCore.theme.fontPx(12)
                                            color: CarbonCore.theme.fgDim
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: repoInput.text = ""
                                            }
                                        }
                                    }
                                }

                                // Repositories List Container
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    ListView {
                                        id: reposList
                                        anchors.fill: parent
                                        clip: true
                                        spacing: CarbonCore.theme.px(4)
                                        interactive: true
                                        model: (commandCenterWindow.githubPayload && commandCenterWindow.githubPayload.repositories) ? commandCenterWindow.githubPayload.repositories : []

                                        delegate: Rectangle {
                                        width: reposList.width
                                        height: CarbonCore.theme.px(40)
                                        radius: CarbonCore.theme.px(6)
                                        color: repoHover.hovered ? Qt.rgba(1, 1, 1, 0.05) : "transparent"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: CarbonCore.theme.px(8)
                                            anchors.rightMargin: CarbonCore.theme.px(8)
                                            spacing: CarbonCore.theme.px(8)

                                            Text {
                                                text: "book"
                                                font.family: CarbonCore.theme.fontIcon
                                                font.pixelSize: CarbonCore.theme.fontPx(14)
                                                color: repoHover.hovered ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.name
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                                    font.weight: Font.DemiBold
                                                    color: repoHover.hovered ? CarbonCore.theme.fg : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.85)
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.owner + (modelData.language ? (" • " + modelData.language) : "")
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: CarbonCore.theme.fgDim
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            RowLayout {
                                                spacing: 2
                                                Text {
                                                    text: "star"
                                                    font.family: CarbonCore.theme.fontIcon
                                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                                    color: "#f5b86e"
                                                }
                                                Text {
                                                    text: modelData.stars
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: CarbonCore.theme.fgDim
                                                }
                                            }
                                        }

                                        HoverHandler { id: repoHover }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: commandCenterWindow.openUrl(modelData.url)
                                        }
                                    }
                                } // closes ListView

                                Text {
                                    visible: reposList.count === 0
                                    anchors.centerIn: parent
                                    text: "No repositories found"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                    color: CarbonCore.theme.fgDim
                                }
                            } // closes Item
                        } // closes ColumnLayout
                    } // closes Rectangle

                        // RIGHT: WORKSPACE & PR GATEKEEPER
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: CarbonCore.theme.px(8)

                            // TOP RIGHT: WORKSPACE NODE
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: CarbonCore.theme.px(108)
                                color: Qt.rgba(1, 1, 1, 0.02)
                                border.color: Qt.rgba(1, 1, 1, 0.15)
                                border.width: 1
                                radius: CarbonCore.theme.px(12)
                                clip: true

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: CarbonCore.theme.px(10)
                                    spacing: CarbonCore.theme.px(6)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: CarbonCore.theme.px(6)

                                        Text {
                                            text: "deployed_code"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: CarbonCore.theme.fontPx(14)
                                            color: CarbonCore.theme.accent
                                        }

                                        Text {
                                            text: "Workspace Node"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(12)
                                            font.weight: Font.DemiBold
                                            color: CarbonCore.theme.fg
                                        }

                                        Item { Layout.fillWidth: true }

                                        // Sync Button
                                        Rectangle {
                                            height: CarbonCore.theme.px(24)
                                            width: syncBtnText.implicitWidth + CarbonCore.theme.px(16)
                                            radius: CarbonCore.theme.px(6)
                                            color: syncHover.hovered ? CarbonCore.theme.accent : Qt.rgba(1, 1, 1, 0.05)
                                            border.color: syncHover.hovered ? CarbonCore.theme.accent : Qt.rgba(1, 1, 1, 0.18)
                                            border.width: 1

                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: CarbonCore.theme.px(4)

                                                Text {
                                                    text: "sync"
                                                    font.family: CarbonCore.theme.fontIcon
                                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                                    color: syncHover.hovered ? "#000000" : CarbonCore.theme.fg
                                                }

                                                Text {
                                                    id: syncBtnText
                                                    text: "SYNC LOCAL WORKSPACE"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    font.weight: Font.Bold
                                                    color: syncHover.hovered ? "#000000" : CarbonCore.theme.fg
                                                }
                                            }

                                            HoverHandler { id: syncHover }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: commandCenterWindow.pushLocalWorkspace()
                                            }
                                        }
                                    }

                                    // Workspace Status Information
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: CarbonCore.theme.px(10)

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            RowLayout {
                                                spacing: CarbonCore.theme.px(6)
                                                Text {
                                                    text: (commandCenterWindow.githubPayload && commandCenterWindow.githubPayload.workspace && commandCenterWindow.githubPayload.workspace.repo_name) ? commandCenterWindow.githubPayload.workspace.repo_name : "Workspace"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                                    font.weight: Font.DemiBold
                                                    color: CarbonCore.theme.fg
                                                }
                                                Rectangle {
                                                    height: CarbonCore.theme.px(14)
                                                    width: branchText.implicitWidth + CarbonCore.theme.px(8)
                                                    radius: CarbonCore.theme.px(3)
                                                    color: Qt.rgba(1, 1, 1, 0.08)
                                                    Text {
                                                        id: branchText
                                                        anchors.centerIn: parent
                                                        text: (commandCenterWindow.githubPayload && commandCenterWindow.githubPayload.workspace && commandCenterWindow.githubPayload.workspace.branch) ? commandCenterWindow.githubPayload.workspace.branch : "-"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                                        color: CarbonCore.theme.accent
                                                    }
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: (commandCenterWindow.githubPayload && commandCenterWindow.githubPayload.workspace) ? commandCenterWindow.githubPayload.workspace.last_commit : ""
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                color: CarbonCore.theme.fgDim
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: (commandCenterWindow.githubPayload && commandCenterWindow.githubPayload.workspace) ? commandCenterWindow.githubPayload.workspace.sync_status : ""
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                font.weight: Font.Medium
                                                color: {
                                                    if (!commandCenterWindow.githubPayload || !commandCenterWindow.githubPayload.workspace) return CarbonCore.theme.fgDim
                                                    if (commandCenterWindow.githubPayload.workspace.dirty) return "#f5b86e"
                                                    if (commandCenterWindow.githubPayload.workspace.ahead > 0) return CarbonCore.theme.accent
                                                    return "#8ee8a8"
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // BOTTOM RIGHT: PR GATEKEEPER
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                color: Qt.rgba(1, 1, 1, 0.02)
                                border.color: Qt.rgba(1, 1, 1, 0.15)
                                border.width: 1
                                radius: CarbonCore.theme.px(12)
                                clip: true

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: CarbonCore.theme.px(10)
                                    spacing: CarbonCore.theme.px(8)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: CarbonCore.theme.px(6)

                                        Text {
                                            text: "call_merge"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: CarbonCore.theme.fontPx(14)
                                            color: "#8ee8a8"
                                        }

                                        Text {
                                            text: "PR Gatekeeper"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(12)
                                            font.weight: Font.DemiBold
                                            color: CarbonCore.theme.fg
                                        }

                                        Text {
                                            text: "(" + ((commandCenterWindow.githubPayload && commandCenterWindow.githubPayload.pull_requests) ? commandCenterWindow.githubPayload.pull_requests.length : 0) + " incoming)"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(10)
                                            color: CarbonCore.theme.fgDim
                                        }
                                    }

                                    ListView {
                                        id: prsList
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        spacing: CarbonCore.theme.px(6)
                                        interactive: false
                                        model: (commandCenterWindow.githubPayload && commandCenterWindow.githubPayload.pull_requests) ? commandCenterWindow.githubPayload.pull_requests : []

                                        Text {
                                            visible: prsList.count === 0
                                            anchors.centerIn: parent
                                            text: "No open pull requests"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            color: CarbonCore.theme.fgDim
                                        }

                                        delegate: Rectangle {
                                            width: prsList.width
                                            height: CarbonCore.theme.px(42)
                                            radius: CarbonCore.theme.px(6)
                                            color: prHover.hovered ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(1, 1, 1, 0.015)
                                            border.color: Qt.rgba(1, 1, 1, 0.08)
                                            border.width: 1

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: CarbonCore.theme.px(8)
                                                anchors.rightMargin: CarbonCore.theme.px(8)
                                                spacing: CarbonCore.theme.px(8)

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1

                                                    RowLayout {
                                                        spacing: CarbonCore.theme.px(6)

                                                        Text {
                                                            text: "#" + modelData.number
                                                            font.family: CarbonCore.theme.font
                                                            font.pixelSize: CarbonCore.theme.fontPx(10)
                                                            font.weight: Font.Bold
                                                            color: "#8ee8a8"
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.title
                                                            font.family: CarbonCore.theme.font
                                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                                            font.weight: Font.DemiBold
                                                            color: CarbonCore.theme.fg
                                                            elide: Text.ElideRight
                                                        }
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modelData.repo + " by " + modelData.author + " • " + modelData.created_at
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                                        color: CarbonCore.theme.fgDim
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                // Merge Button
                                                Rectangle {
                                                    height: CarbonCore.theme.px(24)
                                                    width: mergeText.implicitWidth + CarbonCore.theme.px(14)
                                                    radius: CarbonCore.theme.px(4)
                                                    color: mergeHover.hovered ? "#8ee8a8" : Qt.rgba(0.557, 0.910, 0.659, 0.15)
                                                    border.color: "#8ee8a8"
                                                    border.width: 1

                                                    Text {
                                                        id: mergeText
                                                        anchors.centerIn: parent
                                                        text: "MERGE"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                                        font.weight: Font.Bold
                                                        color: mergeHover.hovered ? "#000000" : "#8ee8a8"
                                                    }

                                                    HoverHandler { id: mergeHover }
                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: commandCenterWindow.mergePullRequest(modelData.repo, modelData.number)
                                                    }
                                                }
                                            }

                                            HoverHandler { id: prHover }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: commandCenterWindow.openUrl(modelData.url)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 2. BOTTOM: FULL-WIDTH CONTRIBUTION MATRIX (Authentic GitHub Square Calendar)
                    Rectangle {
                        id: githubContribMatrix
                        Layout.fillWidth: true
                        Layout.preferredHeight: CarbonCore.theme.px(160)
                        implicitHeight: CarbonCore.theme.px(160)
                        color: Qt.rgba(1, 1, 1, 0.02)
                        border.color: Qt.rgba(1, 1, 1, 0.15)
                        border.width: 1
                        radius: CarbonCore.theme.px(10)
                        clip: false

                        property var hoveredDay: null
                        property real tooltipX: 0
                        property real tooltipY: 0

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: CarbonCore.theme.px(10)
                            spacing: CarbonCore.theme.px(6)

                            // Matrix Header & Legend
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: CarbonCore.theme.px(8)

                                Text {
                                    text: "commit"
                                    font.family: CarbonCore.theme.fontIcon
                                    font.pixelSize: CarbonCore.theme.fontPx(14)
                                    color: CarbonCore.theme.accent
                                }

                                Text {
                                    text: "Contribution Matrix"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(12)
                                    font.weight: Font.DemiBold
                                    color: CarbonCore.theme.fg
                                }

                                Text {
                                    text: {
                                        if (githubContribMatrix.hoveredDay && !githubContribMatrix.hoveredDay.is_future) {
                                            var c = githubContribMatrix.hoveredDay.count
                                            var d = githubContribMatrix.hoveredDay.date
                                            return "•  " + d + ": " + (c > 0 ? (c + (c === 1 ? " commit" : " commits")) : "No commits")
                                        }
                                        var total = (commandCenterWindow.githubPayload && commandCenterWindow.githubPayload.total_contributions !== undefined) ? commandCenterWindow.githubPayload.total_contributions : 0
                                        return "•  " + total + " contributions in last 36 weeks"
                                    }
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                    font.weight: githubContribMatrix.hoveredDay ? Font.Medium : Font.Normal
                                    color: githubContribMatrix.hoveredDay ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                                }

                                Item { Layout.fillWidth: true }

                                // Legend Dots
                                RowLayout {
                                    spacing: CarbonCore.theme.px(4)
                                    Layout.alignment: Qt.AlignVCenter

                                    Text {
                                        text: "Less"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                        color: CarbonCore.theme.fgDim
                                    }
                                    Rectangle { width: CarbonCore.theme.px(10); height: CarbonCore.theme.px(10); radius: CarbonCore.theme.px(2); color: Qt.rgba(1, 1, 1, 0.04); border.color: Qt.rgba(1, 1, 1, 0.1); border.width: 1 }
                                    Rectangle { width: CarbonCore.theme.px(10); height: CarbonCore.theme.px(10); radius: CarbonCore.theme.px(2); color: Qt.rgba(0.557, 0.910, 0.659, 0.28) }
                                    Rectangle { width: CarbonCore.theme.px(10); height: CarbonCore.theme.px(10); radius: CarbonCore.theme.px(2); color: Qt.rgba(0.557, 0.910, 0.659, 0.58) }
                                    Rectangle { width: CarbonCore.theme.px(10); height: CarbonCore.theme.px(10); radius: CarbonCore.theme.px(2); color: "#8ee8a8" }
                                    Rectangle { width: CarbonCore.theme.px(10); height: CarbonCore.theme.px(10); radius: CarbonCore.theme.px(2); color: "#39d353" }
                                    Text {
                                        text: "More"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                        color: CarbonCore.theme.fgDim
                                    }
                                }
                            }

                            // Calendar Grid Area
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Row {
                                    anchors.centerIn: parent
                                    spacing: CarbonCore.theme.px(5)

                                    // Day of Week Labels (Left Column)
                                    Column {
                                        spacing: CarbonCore.theme.px(3)
                                        // Offset for month header row
                                        Item { width: CarbonCore.theme.px(1); height: CarbonCore.theme.px(14) }
                                        // Sun
                                        Item { width: CarbonCore.theme.px(20); height: CarbonCore.theme.px(11) }
                                        // Mon
                                        Text {
                                            width: CarbonCore.theme.px(20); height: CarbonCore.theme.px(11)
                                            text: "Mon"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(8)
                                            color: CarbonCore.theme.fgDim
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                        // Tue
                                        Item { width: CarbonCore.theme.px(20); height: CarbonCore.theme.px(11) }
                                        // Wed
                                        Text {
                                            width: CarbonCore.theme.px(20); height: CarbonCore.theme.px(11)
                                            text: "Wed"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(8)
                                            color: CarbonCore.theme.fgDim
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                        // Thu
                                        Item { width: CarbonCore.theme.px(20); height: CarbonCore.theme.px(11) }
                                        // Fri
                                        Text {
                                            width: CarbonCore.theme.px(20); height: CarbonCore.theme.px(11)
                                            text: "Fri"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(8)
                                            color: CarbonCore.theme.fgDim
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                        // Sat
                                        Item { width: CarbonCore.theme.px(20); height: CarbonCore.theme.px(11) }
                                    }

                                    // Week Columns
                                    Row {
                                        spacing: CarbonCore.theme.px(3)

                                        Repeater {
                                            model: (commandCenterWindow.githubPayload && commandCenterWindow.githubPayload.weeks && commandCenterWindow.githubPayload.weeks.length > 0) ? commandCenterWindow.githubPayload.weeks : []

                                            Column {
                                                id: weekCol
                                                spacing: CarbonCore.theme.px(3)

                                                // Month label header
                                                Item {
                                                    width: CarbonCore.theme.px(11)
                                                    height: CarbonCore.theme.px(14)

                                                    Text {
                                                        visible: modelData.month_label && modelData.month_label.length > 0
                                                        text: modelData.month_label || ""
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(8)
                                                        font.weight: Font.Medium
                                                        color: CarbonCore.theme.fgDim
                                                        anchors.left: parent.left
                                                        anchors.bottom: parent.bottom
                                                    }
                                                }

                                                // 7 Days in Week (Sun to Sat)
                                                Repeater {
                                                    model: modelData.days || []

                                                    Rectangle {
                                                        id: dayCell
                                                        width: CarbonCore.theme.px(11)
                                                        height: CarbonCore.theme.px(11)
                                                        radius: CarbonCore.theme.px(2)
                                                        opacity: modelData.is_future ? 0.0 : 1.0

                                                        color: {
                                                            if (!modelData || modelData.is_future) return "transparent"
                                                            var lvl = modelData.level || 0
                                                            if (lvl === 4) return "#39d353"
                                                            if (lvl === 3) return "#8ee8a8"
                                                            if (lvl === 2) return Qt.rgba(0.557, 0.910, 0.659, 0.58)
                                                            if (lvl === 1) return Qt.rgba(0.557, 0.910, 0.659, 0.28)
                                                            return Qt.rgba(1, 1, 1, 0.04)
                                                        }
                                                        border.color: (cellHover.hovered && !modelData.is_future) ? CarbonCore.theme.accent : ((modelData && modelData.level > 0 && !modelData.is_future) ? "transparent" : Qt.rgba(1, 1, 1, 0.08))
                                                        border.width: (cellHover.hovered && !modelData.is_future) ? 1.5 : 1
                                                        scale: (cellHover.hovered && !modelData.is_future) ? 1.25 : 1.0
                                                        z: cellHover.hovered ? 50 : 1

                                                        Behavior on scale { NumberAnimation { duration: 120 } }
                                                        Behavior on border.color { ColorAnimation { duration: 100 } }

                                                        HoverHandler {
                                                            id: cellHover
                                                            enabled: !modelData.is_future
                                                            onHoveredChanged: {
                                                                if (hovered) {
                                                                    githubContribMatrix.hoveredDay = modelData
                                                                    var pt = dayCell.mapToItem(githubContribMatrix, dayCell.width / 2, 0)
                                                                    githubContribMatrix.tooltipX = pt.x
                                                                    githubContribMatrix.tooltipY = pt.y
                                                                } else if (githubContribMatrix.hoveredDay === modelData) {
                                                                    githubContribMatrix.hoveredDay = null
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

                        // Floating Tooltip above hovered square
                        Rectangle {
                            id: matrixTooltip
                            visible: githubContribMatrix.hoveredDay !== null && !githubContribMatrix.hoveredDay.is_future
                            x: Math.max(CarbonCore.theme.px(8), Math.min(githubContribMatrix.width - width - CarbonCore.theme.px(8), githubContribMatrix.tooltipX - width / 2))
                            y: Math.max(CarbonCore.theme.px(4), githubContribMatrix.tooltipY - height - CarbonCore.theme.px(5))
                            z: 200
                            width: matrixTipText.implicitWidth + CarbonCore.theme.px(12)
                            height: CarbonCore.theme.px(22)
                            radius: CarbonCore.theme.px(4)
                            color: Qt.rgba(0, 0, 0, 0.90)
                            border.color: Qt.rgba(1, 1, 1, 0.25)
                            border.width: 1

                            Text {
                                id: matrixTipText
                                anchors.centerIn: parent
                                text: {
                                    if (!githubContribMatrix.hoveredDay) return ""
                                    var c = githubContribMatrix.hoveredDay.count
                                    var d = githubContribMatrix.hoveredDay.date
                                    return (c > 0 ? (c + (c === 1 ? " commit" : " commits")) : "No commits") + " on " + d
                                }
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                font.weight: Font.Medium
                                color: CarbonCore.theme.fg
                            }
                        }
                    }
                }
        }
    }

            // ── CHANNEL 3: SYSTEM TELEMETRY (Hardware Performance) ──
            Item {
                id: systemTelemetryView
                width: parent.width
                height: parent.height
                x: commandCenterWindow.currentChannel === "telemetry" ? 0 : channelViewport.width
                opacity: commandCenterWindow.currentChannel === "telemetry" ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on x {
                    NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                }
                Behavior on opacity {
                    NumberAnimation { duration: 200 }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: CarbonCore.theme.px(4)
                    anchors.rightMargin: CarbonCore.theme.px(4)
                    anchors.topMargin: CarbonCore.theme.px(2)
                    anchors.bottomMargin: CarbonCore.theme.px(6)
                    spacing: CarbonCore.theme.px(10)

                    // ═════════════════════════════════════════════════════════
                    // LEFT TILE: COMBINED CPU / THERMALS & RAM / SWAP (SCROLLABLE)
                    // ═════════════════════════════════════════════════════════
                    Rectangle {
                        id: telemetryLeftTile
                        Layout.preferredWidth: CarbonCore.theme.px(204)
                        Layout.preferredHeight: CarbonCore.theme.px(276)
                        Layout.maximumHeight: CarbonCore.theme.px(276)
                        Layout.alignment: Qt.AlignTop
                        radius: CarbonCore.theme.px(10)
                        color: Qt.rgba(12/255, 14/255, 18/255, 0.65)
                        border.color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.22)
                        border.width: 1

                        // Top rim highlight
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: CarbonCore.theme.px(10)
                            anchors.rightMargin: CarbonCore.theme.px(10)
                            height: 1
                            color: Qt.rgba(255/255, 255/255, 255/255, 0.12)
                        }

                        // Mouse wheel / Touchpad scroll handler to toggle between CPU and RAM
                        WheelHandler {
                            id: leftTileWheel
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: (event) => {
                                commandCenterWindow.handleTelemetryScroll(event.angleDelta.y)
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: CarbonCore.theme.px(10)
                            spacing: CarbonCore.theme.px(6)

                            // ── Header Tabs: CPU vs RAM ──
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: CarbonCore.theme.px(4)

                                Text {
                                    text: commandCenterWindow.telemetrySubMode === "cpu" ? "speed" : "memory"
                                    font.family: CarbonCore.theme.fontIcon
                                    font.pixelSize: CarbonCore.theme.fontPx(14)
                                    color: CarbonCore.theme.accent
                                }

                                Text {
                                    text: commandCenterWindow.telemetrySubMode === "cpu" ? "PROCESSOR" : "MEMORY"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                    font.weight: Font.Bold
                                    color: CarbonCore.theme.fgDim
                                }

                                Item { Layout.fillWidth: true }

                                // Interactive Pill Toggle: CPU
                                Rectangle {
                                    Layout.preferredHeight: CarbonCore.theme.px(18)
                                    Layout.preferredWidth: cpuTabTxt.implicitWidth + CarbonCore.theme.px(10)
                                    radius: CarbonCore.theme.px(4)
                                    color: commandCenterWindow.telemetrySubMode === "cpu"
                                        ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.22)
                                        : (cHover.hovered ? Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.08) : "transparent")
                                    border.color: commandCenterWindow.telemetrySubMode === "cpu"
                                        ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.45)
                                        : Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.12)
                                    border.width: 1

                                    Text {
                                        id: cpuTabTxt
                                        anchors.centerIn: parent
                                        text: "CPU"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                        font.weight: Font.Bold
                                        color: commandCenterWindow.telemetrySubMode === "cpu" ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                                    }

                                    HoverHandler { id: cHover }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: commandCenterWindow.telemetrySubMode = "cpu"
                                    }
                                }

                                // Interactive Pill Toggle: RAM
                                Rectangle {
                                    Layout.preferredHeight: CarbonCore.theme.px(18)
                                    Layout.preferredWidth: ramTabTxt.implicitWidth + CarbonCore.theme.px(10)
                                    radius: CarbonCore.theme.px(4)
                                    color: commandCenterWindow.telemetrySubMode === "ram"
                                        ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.22)
                                        : (rmHover.hovered ? Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.08) : "transparent")
                                    border.color: commandCenterWindow.telemetrySubMode === "ram"
                                        ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.45)
                                        : Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.12)
                                    border.width: 1

                                    Text {
                                        id: ramTabTxt
                                        anchors.centerIn: parent
                                        text: "RAM"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                        font.weight: Font.Bold
                                        color: commandCenterWindow.telemetrySubMode === "ram" ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                                    }

                                    HoverHandler { id: rmHover }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: commandCenterWindow.telemetrySubMode = "ram"
                                    }
                                }
                            }

                            // ── Viewport Area: Cross-fade between CPU & RAM ──
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true

                                // ───────────── CPU & THERMALS SUB-VIEW ─────────────
                                Item {
                                    id: cpuSubView
                                    anchors.fill: parent
                                    opacity: commandCenterWindow.telemetrySubMode === "cpu" ? 1.0 : 0.0
                                    visible: opacity > 0.01

                                    Behavior on opacity {
                                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        spacing: CarbonCore.theme.px(5)

                                        // Primary Load % + Temp Badge
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: CarbonCore.theme.px(6)

                                            Text {
                                                text: (commandCenterWindow.telemetryPayload ? commandCenterWindow.telemetryPayload.cpu_usage.toFixed(1) : "0.0") + "%"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(25)
                                                font.weight: Font.Bold
                                                color: "white"
                                            }

                                            Item { Layout.fillWidth: true }

                                            // Temp Badge
                                            Rectangle {
                                                id: tempBadgeRect
                                                Layout.preferredHeight: CarbonCore.theme.px(22)
                                                Layout.preferredWidth: tempBadgeRow.implicitWidth + CarbonCore.theme.px(16)
                                                radius: CarbonCore.theme.px(4)
                                                property real t: commandCenterWindow.telemetryPayload ? commandCenterWindow.telemetryPayload.cpu_temp : 0.0
                                                color: t >= 85 ? Qt.rgba(1.0, 0.25, 0.25, 0.20) : (t >= 75 ? Qt.rgba(1.0, 0.7, 0.2, 0.20) : Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.18))
                                                border.color: t >= 85 ? Qt.rgba(1.0, 0.35, 0.35, 0.45) : (t >= 75 ? Qt.rgba(1.0, 0.7, 0.2, 0.45) : Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.40))
                                                border.width: 1

                                                RowLayout {
                                                    id: tempBadgeRow
                                                    anchors.centerIn: parent
                                                    spacing: CarbonCore.theme.px(3)

                                                    Text {
                                                        text: "device_thermostat"
                                                        font.family: CarbonCore.theme.fontIcon
                                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                                        color: tempBadgeRect.t >= 85 ? (CarbonCore.theme.err || "#f87171") : (tempBadgeRect.t >= 75 ? (CarbonCore.theme.warn || "#fbbf24") : CarbonCore.theme.accent)
                                                    }

                                                    Text {
                                                        id: cpuTempText
                                                        text: (commandCenterWindow.telemetryPayload && commandCenterWindow.telemetryPayload.cpu_temp > 0 ? commandCenterWindow.telemetryPayload.cpu_temp.toFixed(0) : "--") + "°C"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        font.bold: true
                                                        color: tempBadgeRect.t >= 85 ? (CarbonCore.theme.err || "#f87171") : (tempBadgeRect.t >= 75 ? (CarbonCore.theme.warn || "#fbbf24") : CarbonCore.theme.accent)
                                                    }
                                                }
                                            }
                                        }

                                        // Global CPU Progress Bar
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: CarbonCore.theme.px(5)
                                            radius: CarbonCore.theme.px(2.5)
                                            color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.10)

                                            Rectangle {
                                                height: parent.height
                                                radius: parent.radius
                                                width: parent.width * Math.min(1.0, Math.max(0.0, (commandCenterWindow.telemetryPayload ? commandCenterWindow.telemetryPayload.cpu_usage : 0.0) / 100.0))
                                                color: (commandCenterWindow.telemetryPayload && commandCenterWindow.telemetryPayload.cpu_usage >= 85) ? CarbonCore.theme.error : CarbonCore.theme.accent
                                                Behavior on width { NumberAnimation { duration: 180 } }
                                            }
                                        }

                                        // Luminous Divider
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 1
                                            color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.16)
                                        }

                                        // Logical Cores Row
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: CarbonCore.theme.px(6)

                                            Text {
                                                text: "developer_board"
                                                font.family: CarbonCore.theme.fontIcon
                                                font.pixelSize: CarbonCore.theme.fontPx(13)
                                                color: CarbonCore.theme.accent
                                            }

                                            Text {
                                                text: "LOGICAL CORES"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                font.weight: Font.DemiBold
                                                color: CarbonCore.theme.fgDim
                                            }

                                            Item { Layout.fillWidth: true }

                                            Text {
                                                text: (commandCenterWindow.telemetryPayload && commandCenterWindow.telemetryPayload.cpu_cores ? commandCenterWindow.telemetryPayload.cpu_cores.length : 0) + " Cores"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                font.weight: Font.Medium
                                                color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.85)
                                            }
                                        }

                                        // System Uptime Row
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: CarbonCore.theme.px(6)

                                            Text {
                                                text: "schedule"
                                                font.family: CarbonCore.theme.fontIcon
                                                font.pixelSize: CarbonCore.theme.fontPx(13)
                                                color: CarbonCore.theme.accent
                                            }

                                            Text {
                                                text: "UPTIME"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                font.weight: Font.DemiBold
                                                color: CarbonCore.theme.fgDim
                                            }

                                            Item { Layout.fillWidth: true }

                                            Text {
                                                text: commandCenterWindow.telemetryPayload ? commandCenterWindow.telemetryPayload.uptime_formatted : "--"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                font.weight: Font.Medium
                                                color: CarbonCore.theme.accent
                                            }
                                        }

                                        // Kernel Row
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: CarbonCore.theme.px(6)

                                            Text {
                                                text: "terminal"
                                                font.family: CarbonCore.theme.fontIcon
                                                font.pixelSize: CarbonCore.theme.fontPx(13)
                                                color: CarbonCore.theme.accent
                                            }

                                            Text {
                                                text: "KERNEL"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                font.weight: Font.DemiBold
                                                color: CarbonCore.theme.fgDim
                                            }

                                            Item { Layout.fillWidth: true }

                                            Text {
                                                text: commandCenterWindow.telemetryPayload ? commandCenterWindow.telemetryPayload.kernel_version : "Linux"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                font.weight: Font.Medium
                                                color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.85)
                                                elide: Text.ElideRight
                                                Layout.maximumWidth: CarbonCore.theme.px(100)
                                            }
                                        }

                                        Item { Layout.fillHeight: true }

                                        // Bottom Scroll Hint
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: CarbonCore.theme.px(20)
                                            radius: CarbonCore.theme.px(5)
                                            color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.04)
                                            border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.10)
                                            border.width: 1

                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: CarbonCore.theme.px(4)

                                                Text {
                                                    text: "swap_vert"
                                                    font.family: CarbonCore.theme.fontIcon
                                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                                    color: CarbonCore.theme.accent
                                                }

                                                Text {
                                                    text: "Scroll tile to switch to RAM"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                    font.weight: Font.Medium
                                                    color: CarbonCore.theme.fgDim
                                                }
                                            }
                                        }
                                    }
                                }

                                // ───────────── RAM & SWAP SUB-VIEW ─────────────
                                Item {
                                    id: ramSubView
                                    anchors.fill: parent
                                    opacity: commandCenterWindow.telemetrySubMode === "ram" ? 1.0 : 0.0
                                    visible: opacity > 0.01

                                    property real ramUsed: commandCenterWindow.telemetryPayload ? (commandCenterWindow.telemetryPayload.ram_used_bytes / 1073741824) : 0
                                    property real ramTotal: commandCenterWindow.telemetryPayload ? (commandCenterWindow.telemetryPayload.ram_total_bytes / 1073741824) : 0
                                    property real ramPct: ramTotal > 0 ? (ramUsed / ramTotal * 100) : 0
                                    property real ramFree: Math.max(0, ramTotal - ramUsed)

                                    property real swapUsed: commandCenterWindow.telemetryPayload ? (commandCenterWindow.telemetryPayload.swap_used_bytes / 1073741824) : 0
                                    property real swapTotal: commandCenterWindow.telemetryPayload ? (commandCenterWindow.telemetryPayload.swap_total_bytes / 1073741824) : 0
                                    property real swapPct: swapTotal > 0 ? (swapUsed / swapTotal * 100) : 0

                                    Behavior on opacity {
                                        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        spacing: CarbonCore.theme.px(5)

                                        // Primary Load % + Free Badge
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: CarbonCore.theme.px(6)

                                            Text {
                                                text: ramSubView.ramPct.toFixed(0) + "%"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(25)
                                                font.weight: Font.Bold
                                                color: "white"
                                            }

                                            Item { Layout.fillWidth: true }

                                            // Free Badge
                                            Rectangle {
                                                id: ramFreeBadgeRect
                                                Layout.preferredHeight: CarbonCore.theme.px(22)
                                                Layout.preferredWidth: ramFreeBadgeRow.implicitWidth + CarbonCore.theme.px(16)
                                                radius: CarbonCore.theme.px(4)
                                                color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.18)
                                                border.color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.40)
                                                border.width: 1

                                                RowLayout {
                                                    id: ramFreeBadgeRow
                                                    anchors.centerIn: parent
                                                    spacing: CarbonCore.theme.px(3)

                                                    Text {
                                                        text: "check_circle"
                                                        font.family: CarbonCore.theme.fontIcon
                                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                                        color: CarbonCore.theme.accent
                                                    }

                                                    Text {
                                                        id: ramFreeText
                                                        text: ramSubView.ramFree.toFixed(1) + " GB Free"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        font.bold: true
                                                        color: CarbonCore.theme.accent
                                                    }
                                                }
                                            }
                                        }

                                        // RAM Progress Bar
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: CarbonCore.theme.px(5)
                                            radius: CarbonCore.theme.px(2.5)
                                            color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.10)

                                            Rectangle {
                                                height: parent.height
                                                radius: parent.radius
                                                width: parent.width * Math.min(1.0, Math.max(0.0, ramSubView.ramPct / 100.0))
                                                color: (ramSubView.ramPct >= 90) ? CarbonCore.theme.error : CarbonCore.theme.accent
                                                Behavior on width { NumberAnimation { duration: 180 } }
                                            }
                                        }

                                        // Used / Total RAM Detail
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text {
                                                text: ramSubView.ramUsed.toFixed(2) + " / " + ramSubView.ramTotal.toFixed(2) + " GB"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                font.weight: Font.Medium
                                                color: CarbonCore.theme.fgDim
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: "RAM"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                font.weight: Font.Bold
                                                color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.50)
                                            }
                                        }

                                        // Luminous Divider
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 1
                                            color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.16)
                                        }

                                        // ── SWAP Section ──
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: CarbonCore.theme.px(4)

                                            RowLayout {
                                                Layout.fillWidth: true

                                                Text {
                                                    text: "SWAP ALLOCATION"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    font.weight: Font.DemiBold
                                                    color: CarbonCore.theme.fgDim
                                                }

                                                Item { Layout.fillWidth: true }

                                                Text {
                                                    text: ramSubView.swapPct.toFixed(0) + "%"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                                    font.bold: true
                                                    color: ramSubView.swapPct > 75 ? (CarbonCore.theme.warn || "#fbbf24") : CarbonCore.theme.accent
                                                }
                                            }

                                            // SWAP Bar
                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: CarbonCore.theme.px(5)
                                                radius: CarbonCore.theme.px(2.5)
                                                color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.10)

                                                Rectangle {
                                                    height: parent.height
                                                    radius: parent.radius
                                                    width: parent.width * Math.min(1.0, Math.max(0.0, ramSubView.swapPct / 100.0))
                                                    color: (ramSubView.swapPct >= 80) ? (CarbonCore.theme.warn || "#fbbf24") : Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.75)
                                                    Behavior on width { NumberAnimation { duration: 180 } }
                                                }
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: ramSubView.swapUsed.toFixed(2) + " / " + ramSubView.swapTotal.toFixed(2) + " GB"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: CarbonCore.theme.fgDim
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: Math.max(0, ramSubView.swapTotal - ramSubView.swapUsed).toFixed(1) + " GB free"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                    color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.50)
                                                }
                                            }
                                        }

                                        Item { Layout.fillHeight: true }

                                        // Bottom Scroll Hint
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: CarbonCore.theme.px(20)
                                            radius: CarbonCore.theme.px(5)
                                            color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.04)
                                            border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.10)
                                            border.width: 1

                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: CarbonCore.theme.px(4)

                                                Text {
                                                    text: "swap_vert"
                                                    font.family: CarbonCore.theme.fontIcon
                                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                                    color: CarbonCore.theme.accent
                                                }

                                                Text {
                                                    text: "Scroll tile to switch to CPU"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                    font.weight: Font.Medium
                                                    color: CarbonCore.theme.fgDim
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ═════════════════════════════════════════════════════════
                    // RIGHT TILE: EXPANSIVE SMOOTH ANIMATED TELEMETRY GRAPH
                    // ═════════════════════════════════════════════════════════
                    Rectangle {
                        id: telemetryRightTile
                        Layout.fillWidth: true
                        Layout.preferredHeight: CarbonCore.theme.px(276)
                        Layout.maximumHeight: CarbonCore.theme.px(276)
                        Layout.alignment: Qt.AlignTop
                        radius: CarbonCore.theme.px(10)
                        color: Qt.rgba(12/255, 14/255, 18/255, 0.65)
                        border.color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.22)
                        border.width: 1

                        // Top rim highlight
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: CarbonCore.theme.px(10)
                            anchors.rightMargin: CarbonCore.theme.px(10)
                            height: 1
                            color: Qt.rgba(255/255, 255/255, 255/255, 0.12)
                        }

                        // Allow scrolling on the graph tile to switch submodes as well
                        WheelHandler {
                            id: rightTileWheel
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: (event) => {
                                commandCenterWindow.handleTelemetryScroll(event.angleDelta.y)
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: CarbonCore.theme.px(10)
                            spacing: CarbonCore.theme.px(6)

                            // ── Header Row: Dynamic Title & Live Value Badge ──
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: CarbonCore.theme.px(6)

                                Text {
                                    text: commandCenterWindow.telemetrySubMode === "cpu" ? "show_chart" : "stacked_line_chart"
                                    font.family: CarbonCore.theme.fontIcon
                                    font.pixelSize: CarbonCore.theme.fontPx(15)
                                    color: CarbonCore.theme.accent
                                }

                                Text {
                                    text: commandCenterWindow.telemetrySubMode === "cpu" ? "CPU UTILIZATION HISTORY" : "MEMORY USAGE HISTORY"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                    font.weight: Font.DemiBold
                                    color: CarbonCore.theme.fg
                                }

                                Item { Layout.fillWidth: true }

                                // Live Pulsing Status Badge
                                Rectangle {
                                    Layout.preferredHeight: CarbonCore.theme.px(20)
                                    Layout.preferredWidth: liveStatusRow.implicitWidth + CarbonCore.theme.px(14)
                                    radius: CarbonCore.theme.px(10)
                                    color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.12)
                                    border.color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.28)
                                    border.width: 1

                                    RowLayout {
                                        id: liveStatusRow
                                        anchors.centerIn: parent
                                        spacing: CarbonCore.theme.px(5)

                                        Rectangle {
                                            width: CarbonCore.theme.px(5)
                                            height: CarbonCore.theme.px(5)
                                            radius: CarbonCore.theme.px(2.5)
                                            color: CarbonCore.theme.accent

                                            SequentialAnimation on opacity {
                                                loops: Animation.Infinite
                                                running: commandCenterWindow.currentChannel === "telemetry"
                                                NumberAnimation { to: 0.25; duration: 800; easing.type: Easing.InOutQuad }
                                                NumberAnimation { to: 1.0; duration: 800; easing.type: Easing.InOutQuad }
                                            }
                                        }

                                        Text {
                                            property real curCpu: commandCenterWindow.telemetryPayload ? commandCenterWindow.telemetryPayload.cpu_usage : 0.0
                                            property real curRam: (commandCenterWindow.telemetryPayload && commandCenterWindow.telemetryPayload.ram_total_bytes > 0)
                                                ? ((commandCenterWindow.telemetryPayload.ram_used_bytes / commandCenterWindow.telemetryPayload.ram_total_bytes) * 100)
                                                : 0.0
                                            text: commandCenterWindow.telemetrySubMode === "cpu" 
                                                ? ("LIVE: " + curCpu.toFixed(1) + "%") 
                                                : ("LIVE: " + curRam.toFixed(1) + "%")
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(9)
                                            font.bold: true
                                            color: CarbonCore.theme.accent
                                        }
                                    }
                                }

                                // Polling Interval Pill
                                Rectangle {
                                    Layout.preferredHeight: CarbonCore.theme.px(20)
                                    Layout.preferredWidth: pollText.implicitWidth + CarbonCore.theme.px(10)
                                    radius: CarbonCore.theme.px(4)
                                    color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.04)
                                    border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.10)
                                    border.width: 1

                                    Text {
                                        id: pollText
                                        anchors.centerIn: parent
                                        text: "2s TICK"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                        font.weight: Font.Medium
                                        color: CarbonCore.theme.fgDim
                                    }
                                }
                            }

                            // ── The Smooth Animated Canvas Area ──
                            Item {
                                id: canvasContainer
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                // Smooth morph factor between CPU (0.0) and RAM (1.0)
                                property real morphFactor: commandCenterWindow.telemetrySubMode === "ram" ? 1.0 : 0.0

                                Behavior on morphFactor {
                                    NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                                }

                                onMorphFactorChanged: graphCanvas.requestPaint()

                                Connections {
                                    target: commandCenterWindow
                                    function onCpuHistoryChanged() { graphCanvas.requestPaint() }
                                    function onRamHistoryChanged() { graphCanvas.requestPaint() }
                                    function onStreamPhaseChanged() { graphCanvas.requestPaint() }
                                }

                                Canvas {
                                    id: graphCanvas
                                    anchors.fill: parent
                                    antialiasing: true

                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    onAvailableChanged: { if (available) requestPaint() }

                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.reset()
                                        var w = width
                                        var h = height
                                        if (w <= 0 || h <= 0) return

                                        var leftPad = CarbonCore.theme.px(28)
                                        var rightPad = CarbonCore.theme.px(12)
                                        var topPad = CarbonCore.theme.px(10)
                                        var bottomPad = CarbonCore.theme.px(22)
                                        var plotW = Math.max(10, w - leftPad - rightPad)
                                        var plotH = Math.max(10, h - topPad - bottomPad)

                                        // 1. Draw horizontal grid lines & labels
                                        ctx.lineWidth = 1
                                        var gridSteps = [1.0, 0.75, 0.50, 0.25, 0.0]
                                        for (var g = 0; g < gridSteps.length; g++) {
                                            var step = gridSteps[g]
                                            var gy = topPad + plotH * (1.0 - step)

                                            // Grid Line
                                            ctx.strokeStyle = (step === 0.0)
                                                ? "rgba(255, 255, 255, 0.12)"
                                                : "rgba(255, 255, 255, 0.05)"
                                            ctx.beginPath()
                                            ctx.moveTo(leftPad, gy)
                                            ctx.lineTo(w - rightPad, gy)
                                            ctx.stroke()

                                            // Label
                                            ctx.fillStyle = "rgba(255, 255, 255, 0.32)"
                                            ctx.font = CarbonCore.theme.fontPx(7.5) + "px 'Plus Jakarta Sans', sans-serif"
                                            ctx.textAlign = "right"
                                            ctx.textBaseline = "middle"
                                            ctx.fillText(Math.round(step * 100) + "%", leftPad - CarbonCore.theme.px(4), gy)
                                        }

                                        // 2. Fetch history and interpolate with morphFactor and continuous streamPhase
                                        var cpuArr = commandCenterWindow.cpuHistory || []
                                        var ramArr = commandCenterWindow.ramHistory || []
                                        var count = Math.max(cpuArr.length, ramArr.length)
                                        if (count < 2) return

                                        var morph = canvasContainer.morphFactor
                                        var phase = commandCenterWindow.streamPhase || 0.0
                                        var denom = count - 2
                                        if (denom <= 0) denom = 1

                                        var points = []
                                        for (var i = 0; i < count; i++) {
                                            var cVal = i < cpuArr.length ? cpuArr[i] : 0
                                            var rVal = i < ramArr.length ? ramArr[i] : 0
                                            var val = (1.0 - morph) * cVal + morph * rVal
                                            val = Math.max(0, Math.min(100, val))

                                            var px = leftPad + ((i - phase) / denom) * plotW
                                            var py = topPad + plotH * (1.0 - (val / 100.0))
                                            points.push({ x: px, y: py, val: val })
                                        }

                                        // Compute dynamic active colors (CPU accent -> RAM vibrant accent)
                                        var cpuR = Math.round((CarbonCore.theme.accent.r || 0.3) * 255)
                                        var cpuG = Math.round((CarbonCore.theme.accent.g || 0.8) * 255)
                                        var cpuB = Math.round((CarbonCore.theme.accent.b || 0.9) * 255)

                                        var ramR = 56
                                        var ramG = 189
                                        var ramB = 248

                                        var curR = Math.round((1.0 - morph) * cpuR + morph * ramR)
                                        var curG = Math.round((1.0 - morph) * cpuG + morph * ramG)
                                        var curB = Math.round((1.0 - morph) * cpuB + morph * ramB)

                                        // 3. Draw spline & gradient clipped to plot area
                                        ctx.save()
                                        ctx.beginPath()
                                        ctx.rect(leftPad, topPad - CarbonCore.theme.px(4), plotW, plotH + CarbonCore.theme.px(8))
                                        ctx.clip()

                                        // 3a. Draw smooth Bézier curve spline path
                                        ctx.beginPath()
                                        ctx.moveTo(points[0].x, points[0].y)
                                        for (var j = 0; j < points.length - 1; j++) {
                                            var p0 = j > 0 ? points[j - 1] : points[j]
                                            var p1 = points[j]
                                            var p2 = points[j + 1]
                                            var p3 = j < points.length - 2 ? points[j + 2] : p2

                                            var cp1x = p1.x + (p2.x - p0.x) / 6
                                            var cp1y = p1.y + (p2.y - p0.y) / 6
                                            var cp2x = p2.x - (p3.x - p1.x) / 6
                                            var cp2y = p2.y - (p3.y - p1.y) / 6

                                            ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, p2.x, p2.y)
                                        }

                                        // 4. Fill gradient area under the curve
                                        ctx.lineTo(points[points.length - 1].x, topPad + plotH)
                                        ctx.lineTo(points[0].x, topPad + plotH)
                                        ctx.closePath()

                                        var grad = ctx.createLinearGradient(0, topPad, 0, topPad + plotH)
                                        grad.addColorStop(0.0, "rgba(" + curR + "," + curG + "," + curB + ", 0.32)")
                                        grad.addColorStop(0.65, "rgba(" + curR + "," + curG + "," + curB + ", 0.08)")
                                        grad.addColorStop(1.0, "rgba(" + curR + "," + curG + "," + curB + ", 0.00)")
                                        ctx.fillStyle = grad
                                        ctx.fill()

                                        // 5. Stroke glowing curve outline
                                        ctx.beginPath()
                                        ctx.moveTo(points[0].x, points[0].y)
                                        for (var k = 0; k < points.length - 1; k++) {
                                            var q0 = k > 0 ? points[k - 1] : points[k]
                                            var q1 = points[k]
                                            var q2 = points[k + 1]
                                            var q3 = k < points.length - 2 ? points[k + 2] : q2

                                            var c1x = q1.x + (q2.x - q0.x) / 6
                                            var c1y = q1.y + (q2.y - q0.y) / 6
                                            var c2x = q2.x - (q3.x - q1.x) / 6
                                            var c2y = q2.y - (q3.y - q1.y) / 6

                                            ctx.bezierCurveTo(c1x, c1y, c2x, c2y, q2.x, q2.y)
                                        }
                                        ctx.lineWidth = CarbonCore.theme.px(2)
                                        ctx.strokeStyle = "rgb(" + curR + "," + curG + "," + curB + ")"
                                        ctx.stroke()

                                        ctx.restore() // restore clipping

                                        // 6. Draw Glowing Endpoint Radar Pip at exact right edge of plot
                                        var pPrev = points[count - 2]
                                        var pNext = points[count - 1]
                                        var rightVal = (1.0 - phase) * pPrev.val + phase * pNext.val
                                        var pipY = topPad + plotH * (1.0 - (rightVal / 100.0))
                                        var pipX = leftPad + plotW

                                        // Halo
                                        ctx.beginPath()
                                        ctx.arc(pipX, pipY, CarbonCore.theme.px(5.5), 0, Math.PI * 2)
                                        ctx.fillStyle = "rgba(" + curR + "," + curG + "," + curB + ", 0.35)"
                                        ctx.fill()
                                        // Core
                                        ctx.beginPath()
                                        ctx.arc(pipX, pipY, CarbonCore.theme.px(2.8), 0, Math.PI * 2)
                                        ctx.fillStyle = "rgb(" + curR + "," + curG + "," + curB + ")"
                                        ctx.fill()
                                        // White center
                                        ctx.beginPath()
                                        ctx.arc(pipX, pipY, CarbonCore.theme.px(1.4), 0, Math.PI * 2)
                                        ctx.fillStyle = "#ffffff"
                                        ctx.fill()

                                        // 7. Time axis legend at the bottom
                                        ctx.fillStyle = "rgba(255, 255, 255, 0.35)"
                                        ctx.font = CarbonCore.theme.fontPx(7.5) + "px 'Plus Jakarta Sans', sans-serif"
                                        ctx.textBaseline = "bottom"
                                        ctx.textAlign = "left"
                                        ctx.fillText("-60s", leftPad, h - CarbonCore.theme.px(4))
                                        ctx.textAlign = "center"
                                        ctx.fillText("-30s", leftPad + plotW / 2, h - CarbonCore.theme.px(4))
                                        ctx.textAlign = "right"
                                        ctx.fillText("NOW", leftPad + plotW, h - CarbonCore.theme.px(4))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        } // closes ColumnLayout of mainPanel
        }
    }
}


