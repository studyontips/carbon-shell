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
 * NucleusHub — Barless sp3 Radial Desktop Environment
 *
 * Concepts:
 * 1. Resting state: tiny 14px nucleus dot at screen center with 2 faint concentric orbit rings
 *    and 6 carbon electrons (2 inner, 4 outer) rotating quietly.
 * 2. Opening: ripple ring expands from center, central nucleus grows to 38px circle displaying HH:mm,
 *    calendar ticks ring around it (today's tick elongated & accent colored), weekday & date caption below.
 * 3. Phase 2: 4 sp3 hybrid orbital teardrops (QtQuick Shapes ShapePath cubic bezier curves)
 *    blossom at angles -65°, 25°, 135°, 205° with uneven organic scales (1.0, 0.88, 1.05, 0.9).
 * 4. Phase 3: Focus & 4 round satellites per lobe (CONNECT, LAUNCH, SPACES, ALERTS).
 * 5. Phase 4: Wallpapers mode collapses lobes into nucleus, revealing 16 circular thumbnail orbs
 *    (6 inner ring, 10 outer ring) connected to Wallhaven.
 */
Item {
    id: root

    /* ── Signals ── */
    signal openLauncher()
    signal openWallpapers()
    signal openPower()
    signal requestLock()
    signal closingStarted()
    signal closeRequested()

    /* ── Properties & State ── */
    property bool hubOpen: false
    property bool isClosingHub: false
    property bool nucleusExpanded: false
    property string activeMode: "hub" // "hub" | "wallpapers" | "appsearch" | "wifi" | "bluetooth" | "battery" | "power" | "calendar"
    property string focusedLobe: ""    // "" | "connect" | "launch" | "spaces" | "alerts"
    property bool nightLightOn: false
    property bool justOpenedPower: false
    property bool notifPanelOpen: false

    readonly property var hubBattery: UPower.displayDevice
    readonly property real hubBatteryPct: hubBattery ? hubBattery.percentage : 1.0
    readonly property bool hubIsCharging: hubBattery ? (hubBattery.state === UPowerDeviceState.Charging) : false
    readonly property string batteryIconName: {
        if (root.hubIsCharging) return "battery_charging_full"
        if (root.hubBatteryPct >= 0.90) return "battery_full"
        if (root.hubBatteryPct >= 0.70) return "battery_6_bar"
        if (root.hubBatteryPct >= 0.50) return "battery_5_bar"
        if (root.hubBatteryPct >= 0.30) return "battery_3_bar"
        if (root.hubBatteryPct >= 0.15) return "battery_2_bar"
        return "battery_alert"
    }

    function toggleNotifPanel() {
        root.notifPanelOpen = !root.notifPanelOpen
        if (root.notifPanelOpen) {
            if (!root.hubOpen) root.open()
            root.focusedLobe = "alerts"
        }
    }

    function openNotificationPanel() {
        if (!root.hubOpen) root.open()
        root.focusedLobe = "alerts"
        root.notifPanelOpen = true
    }

    function clearNotifications() {
        if (notifPanel && notifPanel.clearCurrentTab) {
            notifPanel.clearCurrentTab()
        }
    }

    function setNotificationTab(tabIdx) {
        if (notifPanel) {
            notifPanel.currentTab = tabIdx
        }
    }

    readonly property string nightScript: {
        const home = Quickshell.env("HOME") || ""
        const carbonDir = Quickshell.env("CARBON_CONFIG_DIR") || (home + "/.config/carbon")
        return carbonDir + "/scripts/carbon-night.sh"
    }

    Process {
        id: nightProbe
        command: ["/usr/bin/sh", root.nightScript, "status"]
        stdout: StdioCollector {
            id: nightCollector
            waitForEnd: true
        }
        onExited: {
            var v = String(nightCollector.text).trim()
            root.nightLightOn = (v === "on")
        }
    }

    Timer {
        id: nightVerifyTimer
        interval: 350
        repeat: false
        onTriggered: root.checkNightLight()
    }

    // 60fps continuous phase accumulator for organic roaming orbits, waves, and quantum floats
    property real continuousPhase: 0.0
    Timer {
        id: nucleusContinuousPhaseTimer
        interval: 33
        running: (root.hubOpen || root.hubProgress > 0.01) && !root.isClosingHub
        repeat: true
        onTriggered: {
            root.continuousPhase += 0.044
            if (root.continuousPhase > 6283.1853) root.continuousPhase -= 6283.1853
        }
    }

    function checkNightLight() {
        if (!nightProbe.running) {
            nightProbe.command = ["/usr/bin/sh", root.nightScript, "status"]
            nightProbe.running = true
        }
    }

    function toggleNightLight() {
        root.nightLightOn = !root.nightLightOn
        Quickshell.execDetached(["/usr/bin/sh", root.nightScript, root.nightLightOn ? "on" : "off"])
        nightVerifyTimer.restart()
    }

    /* External IPC Triggers */
    function toggle() {
        if (root.hubOpen && !root.isClosingHub) {
            close()
        } else {
            open()
        }
    }

    Component.onCompleted: {
        root.randomizeOrbitalPositions()
        root.loadApps()
        root.checkNightLight()
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root.loadApps()
        }
    }

    onHubOpenChanged: {
        if (root.hubOpen) {
            if (root.weatherTemp === "--" && !weatherPoller.running) weatherPoller.running = true
            root.reloadBlankTileConfig()
            root.randomizeOrbitalPositions()
            root.checkNightLight()
        }
    }

    function open() {
        closeFinishTimer.stop()
        nucleusShrinkTimer.stop()
        root.isClosingHub = false
        root.randomizeOrbitalPositions()
        root.hubOpen = true
        root.nucleusExpanded = true
        root.activeMode = "hub"
        root.focusedLobe = ""
        root.notifPanelOpen = false
    }

    Timer {
        id: nucleusShrinkTimer
        interval: 400
        repeat: false
        onTriggered: {
            root.nucleusExpanded = false
            closeFinishTimer.restart()
        }
    }

    Timer {
        id: closeFinishTimer
        interval: 260
        repeat: false
        onTriggered: {
            root.isClosingHub = false
            root.hubOpen = false
            root.activeMode = "hub"
            if (connectivityPicker) connectivityPicker.resetPicker()
            root.closeRequested()
        }
    }

    function close() {
        if (!root.hubOpen || root.isClosingHub) return
        root.notifPanelOpen = false
        if (connectivityPicker) connectivityPicker.resetPicker()
        root.isClosingHub = true
        root.focusedLobe = ""
        root.activeMode = "hub"
        root.closingStarted()
        nucleusShrinkTimer.restart()
    }

    function focusLobe(name) {
        if (root.isClosingHub) return
        if (!root.hubOpen) root.open()
        root.activeMode = "hub"
        root.focusedLobe = (root.focusedLobe === name) ? "" : name
    }

    property var alertsRandomOffsets: [
        { dx: 0, dy: 0 },
        { dx: 0, dy: 0 },
        { dx: 0, dy: 0 },
        { dx: 0, dy: 0 }
    ]

    function randomizeAlertsSubLobes() {
        var offsets = []
        for (var i = 0; i < 4; i++) {
            var rX = (Math.random() - 0.5) * 4
            var rY = (Math.random() - 0.5) * 4
            offsets.push({ dx: rX, dy: rY })
        }
        root.alertsRandomOffsets = offsets
    }

    function resetAlertsSubLobes() {
        root.alertsRandomOffsets = [
            { dx: 0, dy: 0 },
            { dx: 0, dy: 0 },
            { dx: 0, dy: 0 },
            { dx: 0, dy: 0 }
        ]
    }

    onFocusedLobeChanged: {
        if (root.focusedLobe === "alerts") {
            root.randomizeAlertsSubLobes()
        } else {
            root.notifPanelOpen = false
            root.resetAlertsSubLobes()
        }
    }

    function captureSatellitePositions() {
        if (!lobeConnect || !connectivityPicker) return
        const lobeDeg = lobeConnect.rotation
        const lobeRad = lobeDeg * (Math.PI / 180.0)
        const cosLobe = Math.cos(lobeRad)
        const sinLobe = Math.sin(lobeRad)

        // Satellite 0 (WiFi, relDeg = -57)
        const rad0 = -57.0 * (Math.PI / 180.0)
        const lx0 = lobeConnect.orbitalRadius + 64.0 * Math.cos(rad0)
        const ly0 = 64.0 * Math.sin(rad0)
        connectivityPicker.capturedWifiX = lx0 * cosLobe - ly0 * sinLobe
        connectivityPicker.capturedWifiY = lx0 * sinLobe + ly0 * cosLobe

        // Satellite 1 (Bluetooth, relDeg = -19)
        const rad1 = -19.0 * (Math.PI / 180.0)
        const lx1 = lobeConnect.orbitalRadius + 64.0 * Math.cos(rad1)
        const ly1 = 64.0 * Math.sin(rad1)
        connectivityPicker.capturedBtX = lx1 * cosLobe - ly1 * sinLobe
        connectivityPicker.capturedBtY = lx1 * sinLobe + ly1 * cosLobe
    }

    function openWifiMode() {
        closeFinishTimer.stop()
        nucleusShrinkTimer.stop()
        root.isClosingHub = false
        if (!root.hubOpen) {
            root.randomizeOrbitalPositions()
            root.hubOpen = true
            root.nucleusExpanded = true
        }
        root.captureSatellitePositions()
        root.activeMode = "wifi"
        if (connectivityPicker) connectivityPicker.openWifi()
    }

    function openBluetoothMode() {
        closeFinishTimer.stop()
        nucleusShrinkTimer.stop()
        root.isClosingHub = false
        if (!root.hubOpen) {
            root.randomizeOrbitalPositions()
            root.hubOpen = true
            root.nucleusExpanded = true
        }
        root.captureSatellitePositions()
        root.activeMode = "bluetooth"
        if (connectivityPicker) connectivityPicker.openBluetooth()
    }

    function closeConnectivityPicker() {
        if (connectivityPicker) connectivityPicker.closePicker()
        else root.activeMode = "hub"
    }

    function openBatteryMode() {
        closeFinishTimer.stop()
        nucleusShrinkTimer.stop()
        root.isClosingHub = false
        if (!root.hubOpen) {
            root.randomizeOrbitalPositions()
            root.hubOpen = true
            root.nucleusExpanded = true
        }
        root.activeMode = "battery"
        root.focusedLobe = ""
        if (batteryOrbitSection) batteryOrbitSection.openSection()
    }

    function closeBatteryMode() {
        if (batteryOrbitSection) batteryOrbitSection.closeSection()
        else {
            root.activeMode = "hub"
            root.focusedLobe = "connect"
        }
    }

    function openWallpaperMode() {
        root.close()
        root.openWallpapers()
    }


    function openPowerMode() {
        closeFinishTimer.stop()
        nucleusShrinkTimer.stop()
        root.isClosingHub = false
        if (!root.hubOpen) {
            root.randomizeOrbitalPositions()
            root.hubOpen = true
            root.nucleusExpanded = true
        }
        root.activeMode = "power"
        root.powerAction = "none"
        root.powerActionT = 0.0
        root.focusedLobe = ""
        root.randomizePowerPositions()
        globalKeyHandler.forceActiveFocus()
    }

    function openCalendarMode() {
        closeFinishTimer.stop()
        nucleusShrinkTimer.stop()
        root.isClosingHub = false
        if (!root.hubOpen) {
            root.randomizeOrbitalPositions()
            root.hubOpen = true
            root.nucleusExpanded = true
        }
        root.activeMode = "calendar"
        root.focusedLobe = ""
    }

    Timer {
        id: focusSearchTimer
        interval: 75
        onTriggered: {
            if (appSearchInput) {
                appSearchInput.forceActiveFocus()
            }
        }
    }

    function openLauncherMode(initialText) {
        closeFinishTimer.stop()
        nucleusShrinkTimer.stop()
        root.isClosingHub = false
        if (!root.hubOpen) {
            root.randomizeOrbitalPositions()
            root.hubOpen = true
            root.nucleusExpanded = true
        }
        root.activeMode = "appsearch"
        root.focusedLobe = "launch"
        root.launcherTab = "apps"
        root.calcResult = ""
        root.hasCalcResult = false
        root.refreshClipboard()
        if (appSearchInput) {
            appSearchInput.text = (initialText !== undefined && initialText !== null) ? initialText : ""
        }
        root.loadApps()
        focusSearchTimer.restart()
    }

    function toggleLauncher() {
        if (root.hubOpen && root.activeMode === "appsearch") {
            root.close()
        } else {
            root.openLauncherMode()
        }
    }

    function toggleLyrics() {
        if (dateLyricsCaption) {
            dateLyricsCaption.showLyrics = !dateLyricsCaption.showLyrics
        }
    }

    function setLyricsMode(show) {
        if (dateLyricsCaption) {
            dateLyricsCaption.showLyrics = show
        }
    }

    /* ── Randomize Orbital Positions & Distances on Each Open ── */
    function randomizeOrbitalPositions() {
        if (!lobeConnect || !lobeLaunch || !lobeSpaces || !lobeAlerts) return

        // 4 dedicated sectors spanning the upper dome (175° .. 360°)
        // Completely leaves the bottom 170° clear — orbs never enter the music overlay/controls region!
        // Each lobe occupies a designated quadrant for consistent mental model, with subtle organic jitter.
        var lobeSectorMap = [
            { lobe: lobeSpaces,  min: 180.0, max: 205.0 }, // Left: Core Apps & Dev Shortcuts
            { lobe: lobeConnect, min: 225.0, max: 250.0 }, // Top-Left: Hardware & Connectivity
            { lobe: lobeAlerts,  min: 290.0, max: 315.0 }, // Top-Right: Productivity & Time
            { lobe: lobeLaunch,  min: 335.0, max: 360.0 }  // Right: System Utilities & Capture
        ]

        for (var k = 0; k < lobeSectorMap.length; k++) {
            var item = lobeSectorMap[k]
            if (!item.lobe) continue
            var angle = item.min + (Math.random() * (item.max - item.min))
            if (angle >= 360.0) angle -= 360.0
            var dist = Math.round(124.0 + (Math.random() * 26.0))
            item.lobe.targetAngle = angle
            item.lobe.orbitalRadius = dist
        }
    }

    /* ── Power Menu Configuration & Backend Driver ── */
    readonly property string powerConfigFile: {
        var envDir = Quickshell.env("CARBON_CONFIG_DIR")
        if (envDir && envDir.length > 0) return envDir + "/carbon-bar-mode.json"
        return (Quickshell.env("HOME") || "") + "/.config/carbon/carbon-bar-mode.json"
    }

    property string powerAnimMode: "full" // "full" | "short" | "none"
    property real powerHoldMs: 600.0
    property real powerConfirmHoldMs: 800.0
    property bool powerEnableLogout: false
    property bool showRestingAtom: true

    readonly property bool powerReducedMotion: (CarbonCore.theme.reducedMotion || root.powerAnimMode === "none")
    readonly property real powerDurationScale: (root.powerAnimMode === "short" ? 0.5 : 1.0)

    FileView {
        id: powerConfigWatcher
        path: root.powerConfigFile
        watchChanges: true
        printErrors: false
        onFileChanged: powerConfigWatcher.reload()
        onLoaded: root.loadPowerConfig()
    }

    function loadPowerConfig() {
        try {
            const raw = powerConfigWatcher.text().trim()
            if (!raw) return
            const cfg = JSON.parse(raw)
            if (cfg.nucleus) {
                if (cfg.nucleus.showRestingAtom !== undefined) {
                    root.showRestingAtom = Boolean(cfg.nucleus.showRestingAtom)
                }
            }
            if (cfg.power) {
                if (cfg.power.animation) root.powerAnimMode = String(cfg.power.animation)
                if (cfg.power.holdMs !== undefined) root.powerHoldMs = Math.max(100.0, Number(cfg.power.holdMs) || 600.0)
                if (cfg.power.confirmHoldMs !== undefined) root.powerConfirmHoldMs = Math.max(100.0, Number(cfg.power.confirmHoldMs) || 800.0)
                if (cfg.power.enableLogout !== undefined) root.powerEnableLogout = Boolean(cfg.power.enableLogout)
            }
        } catch (e) {}
    }

    /* ── Blank Tile Customization Configuration ── */
    readonly property string blankTileConfigFile: {
        var envDir = Quickshell.env("CARBON_CONFIG_DIR")
        if (envDir && envDir.length > 0) return envDir + "/carbon-blank-tile.json"
        return (Quickshell.env("HOME") || "") + "/.config/carbon/carbon-blank-tile.json"
    }

    property var blankTileConfig: ({ enabled: false, cropPath: "", opacity: 1.0, timestamp: 0 })

    FileView {
        id: blankTileConfigWatcher
        path: root.blankTileConfigFile
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: root.reloadBlankTileConfig()
        onLoaded: root.reloadBlankTileConfig()
    }

    function reloadBlankTileConfig() {
        try {
            blankTileConfigWatcher.reload()
            const raw = blankTileConfigWatcher.text().trim()
            if (raw) root.blankTileConfig = JSON.parse(raw)
        } catch (e) {}
    }

    /* ── Weather State for Tile ── */
    property string weatherTemp: "--"
    property string weatherIcon: "󰖐"
    property string weatherDesc: ""
    readonly property string weatherScriptPath: (Quickshell.env("HOME") || "") + "/.local/share/quickshell/carbon/scripts/carbon-weather.py"
    readonly property string weatherCacheFile: "/tmp/carbon-weather-cache.json"

    FileView {
        id: weatherCacheWatcher
        path: root.weatherCacheFile
        watchChanges: true
        printErrors: false
        onFileChanged: weatherCacheWatcher.reload()
        onLoaded: {
            try {
                const raw = weatherCacheWatcher.text().trim()
                if (raw) {
                    const d = JSON.parse(raw)
                    if (d.temp) root.weatherTemp = d.temp
                    if (d.icon) root.weatherIcon = d.icon
                    if (d.description) root.weatherDesc = d.description
                }
            } catch (e) {}
        }
    }

    Process {
        id: weatherPoller
        command: ["python3", root.weatherScriptPath, "status"]
        running: false
        stdout: StdioCollector {
            waitForEnd: true
            onTextChanged: {
                if (text && text.trim().length > 0) {
                    try {
                        var d = JSON.parse(text.trim())
                        if (d) {
                            if (d.temp) root.weatherTemp = d.temp
                            if (d.icon) root.weatherIcon = d.icon
                            if (d.description) root.weatherDesc = d.description
                        }
                    } catch (e) {}
                }
            }
        }
    }

    /* ── Power State & Action Variables ── */
    property bool isPressingNucleus: false
    property real nucleusHoldProgress: 0.0

    property string heldPowerOrb: ""
    property string lastHeldPowerOrb: ""
    property real orbHoldProgress: 0.0
    property string hoveredPowerOrb: ""

    property string powerAction: "none" // "none" | "lock" | "sleep" | "restart" | "shutdown"
    property real powerActionT: 0.0     // action timeline time in ms (scaled)
    property string powerErrorMessage: ""
    property real powerBloomRadius: 0.0

    property bool lockFired: false
    property bool sleepFired: false
    property bool restartFired: false
    property bool shutdownFired: false

    property real innerElectronAngle: 0.0
    property real outerElectronAngle: 0.0

    // Easing helpers
    function easeOutCubic(p) {
        var x = Math.max(0.0, Math.min(1.0, p))
        return 1.0 - Math.pow(1.0 - x, 3.0)
    }

    function easeInOutCubic(p) {
        var x = Math.max(0.0, Math.min(1.0, p))
        return x < 0.5 ? 4.0 * x * x * x : 1.0 - Math.pow(-2.0 * x + 2.0, 3.0) / 2.0
    }

    /* ── Fixed Power Orb Bloom Data (r=86px, angles: -150°, -60°, 30°, 120°) ── */
    readonly property var powerOrbData: [
        { id: "lock", icon: "lock", deg: -150.0, dist: 86.0, iconColor: "#FFFFFF", holdColor: "#FFFFFF", name: "Lock", isDestructive: false },
        { id: "sleep", icon: "bedtime", deg: -60.0, dist: 86.0, iconColor: "#FFFFFF", holdColor: "#FFFFFF", name: "Sleep", isDestructive: false },
        { id: "restart", icon: "restart_alt", deg: 30.0, dist: 86.0, iconColor: "#FFFFFF", holdColor: "#FFFFFF", name: "Restart", isDestructive: true },
        { id: "shutdown", icon: "power_settings_new", deg: 120.0, dist: 86.0, iconColor: "#F87171", holdColor: "#F87171", name: "Shut down", isDestructive: true }
    ]

    function randomizePowerPositions() {
        // Compatibility hook: maintain fixed radial layout per rules
        root.hoveredPowerOrb = ""
        root.heldPowerOrb = ""
        root.orbHoldProgress = 0.0
    }

    /* ── Power Hold-and-Drain Driver (Runs only during hold/drain, NEVER at rest) ── */
    FrameAnimation {
        id: powerHoldDriver
        running: (root.isPressingNucleus || root.nucleusHoldProgress > 0.0 ||
                  root.heldPowerOrb !== "" || root.orbHoldProgress > 0.0) &&
                  root.powerAction === "none"
        onTriggered: {
            var dt = frameTime * 1000.0

            // 1. Nucleus Hold & Early-Release Drain
            if (root.isPressingNucleus) {
                root.nucleusHoldProgress = Math.min(1.0, root.nucleusHoldProgress + dt / root.powerHoldMs)
                if (root.nucleusHoldProgress >= 1.0) {
                    root.nucleusHoldProgress = 0.0
                    root.isPressingNucleus = false
                    root.justOpenedPower = true
                    root.openPowerMode()
                }
            } else if (root.nucleusHoldProgress > 0.0) {
                root.nucleusHoldProgress = Math.max(0.0, root.nucleusHoldProgress - dt * 0.004)
            }

            // 2. Destructive Orb Hold & Early-Release Drain
            if (root.heldPowerOrb !== "") {
                root.orbHoldProgress = Math.min(1.0, root.orbHoldProgress + dt / root.powerConfirmHoldMs)
                if (root.orbHoldProgress >= 1.0) {
                    var actionToTrigger = root.heldPowerOrb
                    root.heldPowerOrb = ""
                    root.orbHoldProgress = 0.0
                    if (actionToTrigger === "lock" && root.powerEnableLogout) {
                        Quickshell.execDetached(["hyprctl", "dispatch", "exit"])
                        root.close()
                    } else {
                        root.triggerPowerAction(actionToTrigger)
                    }
                }
            } else if (root.orbHoldProgress > 0.0) {
                root.orbHoldProgress = Math.max(0.0, root.orbHoldProgress - dt * 0.004)
            }
        }
    }

    /* ── Action Trigger, Cancellation & Execution ── */
    function triggerPowerAction(action) {
        if (root.powerAction !== "none") return
        if (!root.hubOpen) {
            root.hubOpen = true
        }
        root.activeMode = "power"
        root.powerErrorMessage = ""
        root.heldPowerOrb = ""
        root.orbHoldProgress = 0.0
        root.isPressingNucleus = false
        root.nucleusHoldProgress = 0.0
        root.lockFired = false
        root.sleepFired = false
        root.restartFired = false
        root.shutdownFired = false

        if (root.powerReducedMotion) {
            root.powerAction = action
            root.powerActionT = 0.0
            reducedMotionTimer.action = action
            reducedMotionTimer.restart()
            return
        }

        root.powerAction = action
        root.powerActionT = 0.0
        root.innerElectronAngle = 0.0
        root.outerElectronAngle = 0.0

        if (action === "sleep") {
            // Lock first so resume displays the lock screen
            CarbonCore.lockTransition.startLock(false)
        }
    }

    function cancelPowerAction() {
        if (root.powerAction === "none") return false
        var t = root.powerActionT
        var cancellable = false

        if (root.powerReducedMotion) {
            cancellable = reducedMotionTimer.running
        } else if (root.powerAction === "lock" && t < 400.0) {
            cancellable = true
        } else if (root.powerAction === "sleep" && t < 700.0) {
            cancellable = true
        } else if (root.powerAction === "restart" && t < 1400.0) {
            cancellable = true
        } else if (root.powerAction === "shutdown" && t < 2300.0) {
            cancellable = true
        }

        if (cancellable) {
            reducedMotionTimer.stop()
            root.powerAction = "none"
            root.powerActionT = 0.0
            root.lockFired = false
            root.sleepFired = false
            root.restartFired = false
            root.shutdownFired = false
            return true
        }
        return false
    }

    Timer {
        id: reducedMotionTimer
        property string action: ""
        interval: 300
        onTriggered: {
            if (action === "lock") {
                CarbonCore.lockTransition.startLock(false)
                root.requestLock()
            } else if (action === "sleep") {
                root.executeSleep()
            } else if (action === "restart") {
                root.executeReboot()
            } else if (action === "shutdown") {
                root.executeShutdown()
            }
        }
    }

    /* ── Action Animation Driver (Runs only during action, NEVER at rest) ── */
    FrameAnimation {
        id: powerActionDriver
        running: root.activeMode === "power" && root.powerAction !== "none" && !root.powerReducedMotion
        onTriggered: {
            var dt = (frameTime * 1000.0) / Math.max(0.1, root.powerDurationScale)
            root.powerActionT += dt
            var t = root.powerActionT

            if (root.powerAction === "lock") {
                root.innerElectronAngle += dt * 0.0011
                root.outerElectronAngle -= dt * 0.0007

                // Never delay real lock beyond 450ms
                if (t >= 400.0 && !root.lockFired) {
                    root.lockFired = true
                    CarbonCore.lockTransition.startLock(false)
                    root.requestLock()
                }
            } else if (root.powerAction === "sleep") {
                // Decay electron speed: exp(-(t-500)/350)
                var decay = (t < 500.0) ? 1.0 : Math.exp(-(t - 500.0) / 350.0)
                root.innerElectronAngle += dt * 0.0011 * decay
                root.outerElectronAngle -= dt * 0.0007 * decay

                // At 1400ms: dim finished -> run systemctl suspend
                if (t >= 1400.0 && !root.sleepFired) {
                    root.sleepFired = true
                    root.executeSleep()
                }
            } else if (root.powerAction === "restart") {
                var mult = 1.0
                if (t >= 500.0 && t < 1300.0) {
                    mult = 1.0 + (t - 500.0) / 120.0
                } else if (t >= 1300.0 && t < 1600.0) {
                    mult = 1.0 + 800.0 / 120.0
                }
                root.innerElectronAngle += dt * 0.0011 * mult
                root.outerElectronAngle -= dt * 0.0007 * mult

                // At 1800ms (black frame): fire reboot command
                if (t >= 1800.0 && !root.restartFired) {
                    root.restartFired = true
                    root.executeReboot()
                }

                // At 2600ms: atom turns back into clock
                if (t >= 2650.0) {
                    root.powerAction = "none"
                    root.powerActionT = 0.0
                    root.restartFired = false
                }
            } else if (root.powerAction === "shutdown") {
                root.innerElectronAngle += dt * 0.0011
                root.outerElectronAngle -= dt * 0.0007

                // At 3000ms: fire poweroff command
                if (t >= 3000.0 && !root.shutdownFired) {
                    root.shutdownFired = true
                    root.executeShutdown()
                }
            }
        }
    }

    /* ── System Command Execution & Inhibitor Check ── */
    Process {
        id: powerActionProc
        property string actionName: ""
        property string errorText: ""
        command: []
        stderr: SplitParser {
            onRead: data => {
                powerActionProc.errorText += data + " "
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                console.log("[PowerAction] Command failed:", actionName, "exitCode:", exitCode, "err:", errorText)
                var msg = errorText.trim()
                if (!msg) msg = "systemctl failed with exit code " + exitCode
                root.handlePowerCommandFailed(msg)
            } else {
                if (actionName === "sleep") {
                    root.handleSleepResume()
                }
            }
        }
    }

    function executeSleep() {
        powerActionProc.actionName = "sleep"
        powerActionProc.errorText = ""
        powerActionProc.command = ["systemctl", "suspend"]
        powerActionProc.running = true
    }

    function executeReboot() {
        powerActionProc.actionName = "restart"
        powerActionProc.errorText = ""
        powerActionProc.command = ["systemctl", "reboot"]
        powerActionProc.running = true
    }

    function executeShutdown() {
        powerActionProc.actionName = "shutdown"
        powerActionProc.errorText = ""
        powerActionProc.command = ["systemctl", "poweroff"]
        powerActionProc.running = true
    }

    function handlePowerCommandFailed(reason) {
        root.powerErrorMessage = reason
        root.powerAction = "none"
        root.powerActionT = 0.0
        root.lockFired = false
        root.sleepFired = false
        root.restartFired = false
        root.shutdownFired = false
    }

    function handleSleepResume() {
        // Resume reverses screen dim over 500ms and resets all menu state
        wakeReverseAnimation.restart()
    }

    property real powerDimOverride: 1.0
    SequentialAnimation {
        id: wakeReverseAnimation
        PropertyAction { target: root; property: "powerDimOverride"; value: 1.0 }
        NumberAnimation {
            target: root
            property: "powerDimOverride"
            to: 0.0
            duration: 500
            easing.type: Easing.OutCubic
        }
        ScriptAction {
            script: {
                root.powerAction = "none"
                root.powerActionT = 0.0
                root.sleepFired = false
                root.close()
            }
        }
    }

    /* ── Mathematics for 6 Bohr Electrons During Action ── */
    function getPowerElectronPos(index) {
        var t = root.powerActionT

        if (root.powerAction === "shutdown") {
            var t0 = 0.0
            var r0 = 40.0
            var dir = -1.0
            var baseAngle = 0.0

            if (index < 4) {
                // 4 Outer electrons (indices 0..3): detach 260ms apart starting at 500ms
                t0 = 500.0 + index * 260.0
                r0 = 40.0
                dir = -1.0
                baseAngle = -0.0007 * t0 + index * (Math.PI / 2.0)
            } else {
                // 2 Inner electrons (indices 4..5): detach 260ms apart starting at 1540ms
                t0 = 1540.0 + (index - 4) * 260.0
                r0 = 22.0
                dir = 1.0
                baseAngle = 0.0011 * t0 + (index - 4) * Math.PI
            }

            if (t < t0) {
                var curAngle = (index < 4)
                    ? (root.outerElectronAngle + index * (Math.PI / 2.0))
                    : (root.innerElectronAngle + (index - 4) * Math.PI)
                return {
                    x: r0 * Math.cos(curAngle),
                    y: r0 * Math.sin(curAngle),
                    alpha: 1.0,
                    vx: -Math.sin(curAngle) * dir,
                    vy: Math.cos(curAngle) * dir
                }
            }

            var dt = t - t0
            var r = r0 + dt * 0.12 + dt * dt * 0.0003
            var tangentDist = Math.sqrt(Math.max(0.0, r * r - r0 * r0))
            var tx = r0 * Math.cos(baseAngle) + dir * tangentDist * (-Math.sin(baseAngle))
            var ty = r0 * Math.sin(baseAngle) + dir * tangentDist * (Math.cos(baseAngle))
            var alpha = Math.max(0.0, 1.0 - dt / 700.0)

            return {
                x: tx,
                y: ty,
                alpha: alpha,
                vx: -Math.sin(baseAngle) * dir,
                vy: Math.cos(baseAngle) * dir
            }
        }

        // Lock, Sleep, Restart
        var rCur = 0.0
        var thetaCur = 0.0
        var alphaCur = 1.0
        var isInner = (index >= 4)

        if (isInner) {
            var idxIn = index - 4
            thetaCur = root.innerElectronAngle + idxIn * Math.PI
            if (t < 500.0) {
                rCur = 22.0 * root.easeOutCubic(t / 500.0)
            } else if (root.powerAction === "restart") {
                if (t < 1300.0) {
                    rCur = 22.0
                } else if (t < 1600.0) {
                    rCur = 22.0 * (1.0 - root.easeInOutCubic((t - 1300.0) / 300.0))
                } else if (t < 2100.0) {
                    rCur = 0.0
                } else if (t < 2600.0) {
                    rCur = 22.0 * root.easeOutCubic((t - 2100.0) / 500.0)
                } else {
                    rCur = 22.0
                }
            } else {
                rCur = 22.0
            }
        } else {
            thetaCur = root.outerElectronAngle + index * (Math.PI / 2.0)
            if (t < 500.0) {
                rCur = 40.0 * root.easeOutCubic(t / 500.0)
            } else if (root.powerAction === "restart") {
                if (t < 1300.0) {
                    rCur = 40.0
                } else if (t < 1600.0) {
                    rCur = 40.0 * (1.0 - root.easeInOutCubic((t - 1300.0) / 300.0))
                } else if (t < 2100.0) {
                    rCur = 0.0
                } else if (t < 2600.0) {
                    rCur = 40.0 * root.easeOutCubic((t - 2100.0) / 500.0)
                } else {
                    rCur = 40.0
                }
            } else {
                rCur = 40.0
            }
        }

        if (root.powerAction === "sleep") {
            if (t >= 500.0 && t <= 1200.0) {
                alphaCur = 1.0 - 0.75 * ((t - 500.0) / 700.0)
            } else if (t > 1200.0) {
                alphaCur = 0.25
            }
        }

        var velX = -Math.sin(thetaCur) * (isInner ? 1.0 : -1.0)
        var velY = Math.cos(thetaCur) * (isInner ? 1.0 : -1.0)

        return {
            x: rCur * Math.cos(thetaCur),
            y: rCur * Math.sin(thetaCur),
            alpha: alphaCur,
            vx: velX,
            vy: velY
        }
    }

    /* ── Dynamic Orbit Ring Alpha ── */
    readonly property real powerOrbitRingAlpha: {
        if (root.activeMode !== "power" || root.powerAction === "none") return 0.0
        var t = root.powerActionT
        if (t < 500.0) return 0.14 * root.easeOutCubic(t / 500.0)

        if (root.powerAction === "restart") {
            if (t < 1300.0) return 0.14 + 0.36 * ((t - 500.0) / 800.0)
            if (t < 1600.0) return 0.50 * (1.0 - (t - 1300.0) / 300.0)
            if (t < 2100.0) return 0.0
            if (t < 2600.0) return 0.14 * root.easeOutCubic((t - 2100.0) / 500.0)
            return 0.0
        }

        if (root.powerAction === "shutdown") {
            if (t < 2200.0) return 0.14
            if (t < 2600.0) return 0.14 * (1.0 - (t - 2200.0) / 400.0)
            return 0.0
        }

        return 0.14
    }

    /* ── Dynamic Screen Dimmer Scrim Opacity ── */
    readonly property real effectiveScrimOpacity: {
        if (root.notifPanelOpen) {
            return 0.50
        }
        if (root.activeMode !== "power" || root.powerAction === "none") {
            return root.hubProgress * 0.42
        }
        if (root.powerReducedMotion) {
            return 0.42 + 0.58 * Math.min(1.0, root.powerActionT / 300.0)
        }
        var t = root.powerActionT
        if (root.powerAction === "sleep") {
            if (root.powerDimOverride < 0.999) return 0.72 * root.powerDimOverride
            if (t < 700.0) return 0.42
            var p = Math.min(1.0, (t - 700.0) / 700.0)
            return 0.42 + (0.72 - 0.42) * root.easeInOutCubic(p)
        }
        if (root.powerAction === "restart") {
            if (t < 1400.0) return 0.42
            if (t < 1600.0) {
                var p1 = Math.min(1.0, (t - 1400.0) / 200.0)
                return 0.42 + (0.92 - 0.42) * root.easeInOutCubic(p1)
            }
            if (t < 2100.0) return 0.92
            var p2 = Math.min(1.0, (t - 2100.0) / 500.0)
            return 0.92 - (0.92 - 0.42) * root.easeOutCubic(p2)
        }
        if (root.powerAction === "shutdown") {
            if (t < 2300.0) return 0.42
            var p3 = Math.min(1.0, (t - 2300.0) / 700.0)
            return 0.42 + (1.0 - 0.42) * p3
        }
        return 0.42
    }

    /* ── Colors / Theme Tokens ── */
    readonly property color colTeal: CarbonCore.theme.accent || "#00F0FF"
    readonly property color colPurple: CarbonCore.theme.m3tertiary || "#c084fc"
    readonly property color colCoral: CarbonCore.theme.err || "#f87171"
    readonly property color colAmber: CarbonCore.theme.warn || "#fbbf24"
    readonly property color colBgDark: (CarbonCore.theme.isDark ? CarbonCore.theme.bg : "#0e0e14") || "#0e0e14"
    readonly property color colFg: (CarbonCore.theme.isDark ? CarbonCore.theme.fg : "#e6e4f0") || "#e6e4f0"
    readonly property color colFgDim: (CarbonCore.theme.isDark && CarbonCore.theme.fgDim && (0.299 * CarbonCore.theme.fgDim.r + 0.587 * CarbonCore.theme.fgDim.g + 0.114 * CarbonCore.theme.fgDim.b < 0.45)) ? Qt.rgba(1, 1, 1, 0.68) : ((CarbonCore.theme.isDark ? CarbonCore.theme.fgDim : "#94a3b8") || "#94a3b8")

    /* ── Time & Date (Zero-Wakeup SystemClock.Minutes) ── */
    SystemClock { id: nucleusMinuteClock; precision: SystemClock.Minutes }
    readonly property var currentTime: nucleusMinuteClock.date

    readonly property string hourStr: {
        var h = root.currentTime.getHours()
        return h < 10 ? "0" + h : String(h)
    }
    readonly property string minStr: {
        var m = root.currentTime.getMinutes()
        return m < 10 ? "0" + m : String(m)
    }
    readonly property string timeStr: hourStr + ":" + minStr

    readonly property string dateCaptionStr: {
        var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return days[root.currentTime.getDay()] + " " + root.currentTime.getDate() + " " + months[root.currentTime.getMonth()]
    }

    /* ── Services Integration ── */
    // 1. Audio Sink
    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property int audioVol: (audioSink && audioSink.audio) ? Math.round(audioSink.audio.volume * 100) : 50
    property bool osdOpenedHub: false

    function stepVolume(delta) {
        if (controlRing) {
            if (!controlRing.isOpen) {
                controlRing.openOsd("volume")
            }
            controlRing.stepLevel(delta)
        } else if (audioSink && audioSink.audio) {
            audioSink.audio.volume = Math.max(0.0, Math.min(1.0, audioSink.audio.volume + delta))
        }
    }

    function stepBrightness(delta) {
        if (controlRing) {
            if (!controlRing.isOpen) {
                controlRing.openOsd("brightness")
            }
            controlRing.stepLevel(delta)
        }
    }

    function toggleVolumeMute() {
        if (controlRing) {
            if (!controlRing.isOpen) {
                controlRing.openOsd("volume")
            }
            controlRing.toggleMute()
        } else if (audioSink && audioSink.audio) {
            audioSink.audio.muted = !audioSink.audio.muted
        }
    }

    function openVolumeMode() {
        if (controlRing) controlRing.openSticky("volume")
    }

    function openBrightnessMode() {
        if (controlRing) controlRing.openSticky("brightness")
    }

    function toggleControlRing(kind) {
        if (controlRing) controlRing.openSticky(kind)
    }

    // 2. Battery
    readonly property var batteryDev: UPower.displayDevice
    readonly property int batteryPct: batteryDev ? Math.round(batteryDev.percentage * 100) : 100
    readonly property bool isCharging: batteryDev ? (batteryDev.state === 1 || batteryDev.state === 4) : false

    // 3. Workspaces (Hyprland)
    property int activeWs: 1
    Connections {
        target: Hyprland.focusedMonitor
        function onActiveWorkspaceChanged() {
            if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.activeWorkspace) {
                root.activeWs = Hyprland.focusedMonitor.activeWorkspace.id
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name
            if (n === "workspace" || n === "workspacev2") {
                const id = parseInt(event.data, 10)
                if (!isNaN(id) && id > 0) root.activeWs = id
            }
        }
    }
    function switchWorkspace(id) {
        root.activeWs = id
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ workspace = " + id + " })"])
    }

    /* ── Spotlight Engine for App Launcher (Vanish Mode) ── */
    property string launcherTab: "apps" // "apps" | "clipboard" | "commands"
    property string calcResult: ""
    property bool hasCalcResult: false
    property var clipboardItems: []

    readonly property var systemActions: [
        {
            id: "screenshot-region",
            title: "Screenshot Region",
            desc: "Select a region on screen and copy to clipboard",
            glyph: "crop",
            run: () => {
                root.close()
                Quickshell.execDetached(["sh", root.home + "/.config/hypr/scripts/carbon-screenshot-region.sh"])
            }
        },
        {
            id: "screenshot-full",
            title: "Screenshot Full Screen",
            desc: "Capture all monitors and save to Pictures",
            glyph: "photo_camera",
            run: () => {
                root.close()
                Quickshell.execDetached(["sh", root.home + "/.config/hypr/scripts/carbon-screenshot-full.sh"])
            }
        },
        {
            id: "wallpaper",
            title: "Change Wallpaper",
            desc: "Open Carbon dynamic wallpaper picker",
            glyph: "wallpaper",
            run: () => {
                root.openWallpaperMode()
            }
        },
        {
            id: "config",
            title: "Carbon Config & Theme Editor",
            desc: "Configure shell layout, notch mode, and keybinds",
            glyph: "settings",
            run: () => {
                root.close()
                Quickshell.execDetached(["python3", root.home + "/.config/hypr/scripts/carbon-config-editor.py"])
            }
        },
        {
            id: "terminal",
            title: "Open Terminal",
            desc: "Launch kitty terminal emulator",
            glyph: "terminal",
            run: () => {
                root.close()
                Quickshell.execDetached(["kitty"])
            }
        },
        {
            id: "lock",
            title: "Lock Screen",
            desc: "Lock the desktop session with Carbon Lock",
            glyph: "lock",
            run: () => {
                root.close()
                Quickshell.execDetached(["sh", root.home + "/.config/hypr/scripts/carbon-ipc.sh", "lock"])
            }
        },
        {
            id: "suspend",
            title: "Sleep / Suspend",
            desc: "Put the system into low power sleep mode",
            glyph: "bedtime",
            run: () => {
                root.close()
                Quickshell.execDetached(["systemctl", "suspend"])
            }
        },
        {
            id: "restart-shell",
            title: "Restart Carbon Shell",
            desc: "Reload Quickshell process and UI",
            glyph: "refresh",
            run: () => {
                root.close()
                Quickshell.execDetached(["sh", "-c", "systemctl --user restart carbon-quickshell.service 2>/dev/null || (pkill -9 quickshell; sleep 0.4; quickshell --config " + root.home + "/.local/share/quickshell/carbon &)"])
            }
        }
    ]

    /* Clipboard Fetcher via cliphist */
    Process {
        id: hubCliphistProcess
        command: ["sh", "-c", "cliphist list | head -n 40"]
        running: false
        stdout: StdioCollector {
            id: hubClipCol
            waitForEnd: true
        }
        onExited: {
            const raw = String(hubClipCol.text || "").trim()
            if (!raw) return
            const lines = raw.split("\n")
            const items = []
            for (let i = 0; i < lines.length; i++) {
                const l = lines[i]
                if (!l) continue
                const tabIdx = l.indexOf("\t")
                if (tabIdx > 0) {
                    const id = l.substring(0, tabIdx).trim()
                    const preview = l.substring(tabIdx + 1).trim()
                    items.push({ id: id, raw: l, preview: preview })
                }
            }
            root.clipboardItems = items
            root.filterApps(appSearchInput ? appSearchInput.text : "")
        }
    }

    function refreshClipboard() {
        hubCliphistProcess.running = false
        hubCliphistProcess.running = true
    }

    /* Calculator via qalc */
    Timer {
        id: hubQalcDebounceTimer
        interval: 60
        onTriggered: {
            const q = appSearchInput ? appSearchInput.text.trim() : ""
            if (q.length === 0) {
                root.calcResult = ""
                root.hasCalcResult = false
                return
            }
            const hasMath = /^[=]/.test(q) || (/[0-9]/.test(q) && /[+\-*\/^%=()]/.test(q)) || /(sqrt|sin|cos|tan|log|ln|pi|to\s+[a-z]+)/i.test(q)
            if (hasMath) {
                const expr = q.replace(/^=\s*/, "")
                hubQalcProcess.running = false
                hubQalcProcess.command = ["qalc", "-t", "-m", "500", expr]
                hubQalcProcess.running = true
            } else {
                root.calcResult = ""
                root.hasCalcResult = false
            }
        }
    }

    Process {
        id: hubQalcProcess
        running: false
        stdout: StdioCollector {
            id: hubQalcCol
            waitForEnd: true
        }
        onExited: {
            const res = String(hubQalcCol.text || "").trim()
            if (res.length > 0 && !res.toLowerCase().startsWith("error") && !res.toLowerCase().includes("syntax error") && !res.toLowerCase().includes("parse error")) {
                root.calcResult = res
                root.hasCalcResult = true
            } else {
                root.calcResult = ""
                root.hasCalcResult = false
            }
            root.filterApps(appSearchInput ? appSearchInput.text : "")
        }
    }

    function copyCalcResult() {
        if (!root.calcResult) return
        Quickshell.execDetached(["sh", "-c", "printf '%s' " + JSON.stringify(root.calcResult) + " | wl-copy"])
        root.close()
    }

    // 4. Notifications
    readonly property int unreadNotifCount: CarbonCore.notificationService.unreadCount

    /* ── Animation Progress Constants ── */
    property real hubProgress: root.nucleusExpanded ? 1.0 : 0.0
    Behavior on hubProgress {
        NumberAnimation {
            duration: 260
            easing.type: Easing.InOutCubic
        }
    }

    /* ── Media Playback Morph Progress (0.0 = idle carbon clock, 1.0 = media playing) ── */
    readonly property bool isMediaPlaying: CarbonCore.lyricsService.hasTrack && CarbonCore.lyricsService.isPlaying
    property real mediaPlayProgress: isMediaPlaying ? 1.0 : 0.0
    Behavior on mediaPlayProgress {
        NumberAnimation {
            duration: 450
            easing.type: Easing.InOutCubic
        }
    }

    /* ── Dim Scrim Background ── */
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: root.effectiveScrimOpacity
        visible: opacity > 0.005
        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (root.isClosingHub) return
                if (root.notifPanelOpen) {
                    root.notifPanelOpen = false
                    return
                }
                if (root.activeMode === "power") {
                    // In power mode, do not close on background click — only close on Escape key
                    return
                } else {
                    root.close()
                }
            }
        }
    }

    /* ── Keyboard Handling (Escape to close or back, typing to search) ── */
    Item {
        id: globalKeyHandler
        focus: root.hubOpen && !root.isClosingHub && root.activeMode !== "appsearch" && root.activeMode !== "wifi" && root.activeMode !== "bluetooth" && root.activeMode !== "calendar"
        Keys.onEscapePressed: {
            if (root.notifPanelOpen) {
                root.notifPanelOpen = false
            } else if (controlRing && controlRing.isOpen) {
                controlRing.closeRing()
            } else if (root.activeMode === "wifi" || root.activeMode === "bluetooth") {
                if (connectivityPicker) connectivityPicker.goBack()
            } else if (root.activeMode === "battery") {
                root.closeBatteryMode()
            } else if (root.activeMode === "power") {
                if (root.cancelPowerAction()) return
                root.close()
            } else if (root.activeMode === "appsearch" || root.activeMode === "calendar") {
                root.activeMode = "hub"
            } else if (root.focusedLobe !== "") {
                root.focusedLobe = ""
            } else {
                root.close()
            }
        }
        Keys.onPressed: (event) => {
            if (root.activeMode === "hub" && event.text && event.text.length > 0 && (!event.modifiers || event.modifiers === Qt.ShiftModifier)) {
                const ch = event.text
                if (ch.trim().length > 0) {
                    root.openLauncherMode(ch)
                }
            }
        }
    }

    /* ══════════════════════════════════════════════════════════════════════════
       PHASE 1: Resting Carbon Dot & Expanding Ripple + Nucleus
       ══════════════════════════════════════════════════════════════════════════ */

    // Full Hub Arena Centered
    Item {
        id: hubCenter
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        readonly property real maxSlideUp: Math.max(0.0, ((root.height / 2) + 340) - (root.height - 24))
        anchors.verticalCenterOffset: -(maxSlideUp * (connectivityPicker ? connectivityPicker.transitionProgress : 0.0))
        width: 1
        height: 1

        /* ══════════════════════════════════════════════════════════════════════
           PHASE 2: The Four sp3 Hybrid Orbital Lobes
           Teardrop Bezier Curves: M0,0 C22,-36 80,-38 100,0 C80,38 22,36 0,0
           ══════════════════════════════════════════════════════════════════════ */
        Item {
            id: lobesLayer
            anchors.centerIn: parent
            readonly property real pickerShrink: (connectivityPicker && (root.activeMode === "wifi" || root.activeMode === "bluetooth" || connectivityPicker.transitionProgress > 0.001)) ? Math.max(0.0, 1.0 - connectivityPicker.transitionProgress) : 1.0
            scale: pickerShrink
            visible: (root.hubOpen || root.isClosingHub || (root.hubProgress > 0.01)) && (root.activeMode === "hub" || (connectivityPicker && connectivityPicker.transitionProgress > 0.001)) && !(controlRing && controlRing.isOpen)
            opacity: (root.activeMode === "hub" && !(controlRing && controlRing.isOpen)) ? (((root.hubOpen || root.isClosingHub) ? 1.0 : root.hubProgress) * pickerShrink) : pickerShrink
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            // Lobe template component

            // ── 1. CONNECT (Top-Left / Hardware & Connectivity, Color: Teal) ──────────
            NucleusOrbitalLobe { root: root; connectivityPicker: connectivityPicker; controlRing: controlRing;
                id: lobeConnect
                lobeId: "connect"
                targetAngle: 235
                baseScale: 1.00
                staggerDelay: 0
                retractDelay: 135
                idleDuration: 5200
                idlePhaseDelay: 0
                lobeColor: root.colTeal
                iconGlyph: "sliders"
                lobeTitle: "Connect"

                satelliteModel: [
                    {
                        icon: "wifi",
                        isActive: root.activeMode === "wifi",
                        action: function() {
                            root.openWifiMode()
                        }
                    },
                    {
                        icon: "bluetooth",
                        isActive: root.activeMode === "bluetooth",
                        action: function() {
                            root.openBluetoothMode()
                        }
                    },
                    {
                        icon: "volume",
                        isActive: controlRing && controlRing.isOpen && controlRing.kind === "volume",
                        action: function() {
                            root.toggleControlRing("volume")
                        }
                    },
                    {
                        icon: "sun",
                        isActive: controlRing && controlRing.isOpen && controlRing.kind === "brightness",
                        visible: controlRing ? controlRing.hasBacklight : true,
                        action: function() {
                            root.toggleControlRing("brightness")
                        }
                    }
                ]
            }

            // ── 2. LAUNCH / UTILITIES (Right / System Utilities & Capture, Color: Purple) ────
            NucleusOrbitalLobe { root: root; connectivityPicker: connectivityPicker; controlRing: controlRing;
                id: lobeLaunch
                lobeId: "launch"
                targetAngle: 345
                baseScale: 0.88
                staggerDelay: 90
                retractDelay: 90
                idleDuration: 6200
                idlePhaseDelay: 1200
                lobeColor: root.colPurple
                iconGlyph: "command"
                lobeTitle: "Utilities"

                satelliteModel: [
                    {
                        icon: "search",
                        isActive: root.activeMode === "appsearch",
                        action: function() {
                            root.openLauncherMode()
                        }
                    },
                    {
                        icon: "crop",
                        isActive: false,
                        action: function() {
                            Quickshell.execDetached(["grimblast", "copysave", "area"])
                        }
                    },
                    {
                        icon: "file-text",
                        isActive: false,
                        action: function() {
                            Quickshell.execDetached(["sh", "-c", "kitty -e micro || kitty"])
                        }
                    },
                    {
                        icon: "settings",
                        isActive: false,
                        action: function() {
                            Quickshell.execDetached(["sh", (Quickshell.env("HOME") || "") + "/.config/carbon/scripts/carbon-ipc.sh", "wallpaper"])
                        }
                    }
                ]
            }

            // ── 3. SPACES / APPS (Left / Core Apps & Dev Shortcuts, Color: Coral) ──────────
            NucleusOrbitalLobe { root: root; connectivityPicker: connectivityPicker; controlRing: controlRing;
                id: lobeSpaces
                lobeId: "spaces"
                targetAngle: 195
                baseScale: 1.05
                staggerDelay: 180
                retractDelay: 45
                idleDuration: 5600
                idlePhaseDelay: 2400
                lobeColor: root.colCoral
                iconGlyph: "layout-grid"
                lobeTitle: "Apps"

                satelliteModel: [
                    {
                        icon: "terminal",
                        isActive: false,
                        action: function() {
                            Quickshell.execDetached(["kitty"])
                        }
                    },
                    {
                        icon: "globe",
                        isActive: false,
                        action: function() {
                            Quickshell.execDetached(["xdg-open", "https://google.com"])
                        }
                    },
                    {
                        icon: "code",
                        isActive: false,
                        action: function() {
                            Quickshell.execDetached(["sh", "-c", "code || antigravity || kitty -e micro || kitty"])
                        }
                    },
                    {
                        icon: "folder",
                        isActive: false,
                        action: function() {
                            Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") || "."])
                        }
                    }
                ]
            }

            // ── 4. ALERTS (Top-Right / Productivity & Time, Color: Amber) ──────────
            NucleusOrbitalLobe { root: root; connectivityPicker: connectivityPicker; controlRing: controlRing;
                id: lobeAlerts
                lobeId: "alerts"
                targetAngle: 305
                baseScale: 1.00
                staggerDelay: 270
                retractDelay: 0
                idleDuration: 6800
                idlePhaseDelay: 3600
                lobeColor: root.colAmber
                iconGlyph: "sparkles"
                lobeTitle: "Alerts"

                satelliteModel: [
                    {
                        // Small bell: toggles notification panel
                        icon: "bell",
                        isActive: root.notifPanelOpen,
                        customBg: root.notifPanelOpen ? "#ffffff" : undefined,
                        customColor: root.notifPanelOpen ? "#0f1416" : undefined,
                        customBorder: root.notifPanelOpen ? "#ffffff" : undefined,
                        hasRing: root.notifPanelOpen,
                        badgeCount: root.notifPanelOpen ? 0 : root.unreadNotifCount,
                        action: function() {
                            root.toggleNotifPanel()
                        }
                    },
                    {
                        // Calendar
                        icon: "calendar",
                        isActive: root.activeMode === "calendar",
                        action: function() {
                            root.openCalendarMode()
                        }
                    },
                    {
                        // Clipboard
                        icon: "clipboard",
                        isActive: false,
                        action: function() {
                            Quickshell.execDetached(["sh", "-c", "cliphist list | fuzzel -d | cliphist decode | wl-copy || true"])
                        }
                    },
                    {
                        // Focus / Timer
                        icon: "timer",
                        isActive: false,
                        action: function() {
                            Quickshell.execDetached(["notify-send", "Focus Timer", "25-minute focus session started", "-i", "alarm"])
                        }
                    }
                ]
            }
        }

        /* ══════════════════════════════════════════════════════════════════════
           CENTER NUCLEUS ORB (Lockscreen ValenceDot Bohr Atom Styling)
           - Glowing outer neon halo matching lockscreen dots
           - Vibrant crisp core disc (White with neon accent border)
           - Inner bright dot when resting; clear bold time display when open
           ══════════════════════════════════════════════════════════════════════ */

        // Resting Carbon Valence Orbit Rings & 6 Electrons (fades in as core disc shrinks)
        Item {
            id: hubRestingElectrons
            z: -1
            anchors.centerIn: parent
            visible: root.showRestingAtom && root.hubProgress < 0.65 && root.activeMode === "hub"
            opacity: Math.max(0.0, Math.min(1.0, (0.65 - root.hubProgress) / 0.65))
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.InOutCubic } }

            // Ring 1 (Inner, 2 electrons)
            Rectangle {
                anchors.centerIn: parent
                width: 40; height: 40; radius: 20
                color: "transparent"
                border.color: Qt.rgba(root.colTeal.r, root.colTeal.g, root.colTeal.b, 0.22)
                border.width: 1

                Item {
                    id: hubRing1Orbit
                    anchors.centerIn: parent
                    width: parent.width; height: parent.height
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -3.5; width: 6; height: 6; radius: 3; color: root.colTeal
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - 2.5; width: 6; height: 6; radius: 3; color: root.colTeal
                    }

                    NumberAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 18000
                        loops: Animation.Infinite
                        easing.type: Easing.Linear
                        running: hubRestingElectrons.visible && hubRestingElectrons.opacity > 0.01
                    }
                }
            }

            // Ring 2 (Outer, 4 electrons)
            Rectangle {
                anchors.centerIn: parent
                width: 72; height: 72; radius: 36
                color: "transparent"
                border.color: Qt.rgba(root.colTeal.r, root.colTeal.g, root.colTeal.b, 0.16)
                border.width: 1

                Item {
                    id: hubRing2Orbit
                    anchors.centerIn: parent
                    width: parent.width; height: parent.height
                    rotation: 45
                    Repeater {
                        model: 4
                        delegate: Item {
                            anchors.fill: parent
                            rotation: index * 90
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: -3.5; width: 6; height: 6; radius: 3; color: root.colTeal
                            }
                        }
                    }

                    NumberAnimation on rotation {
                        from: 45
                        to: -315
                        duration: 28000
                        loops: Animation.Infinite
                        easing.type: Easing.Linear
                        running: hubRestingElectrons.visible && hubRestingElectrons.opacity > 0.01
                    }
                }
            }
        }

        /* ══════════════════════════════════════════════════════════════════════
           ROAMING CARBON SVG DASHED ORBITS & COMET SATELLITES (Compact Reference Match)
           ══════════════════════════════════════════════════════════════════════ */
        Canvas {
            id: roamingCarbonOrbits
            z: 2
            anchors.centerIn: parent
            width: 148
            height: 148
            visible: (root.hubProgress > 0.05) && (root.activeMode === "hub") && !(controlRing && controlRing.isOpen)
            opacity: (root.hubProgress > 0.15 && root.activeMode === "hub" && !(controlRing && controlRing.isOpen)) ? root.hubProgress : 0.0
            scale: 0.8 + (0.2 * root.hubProgress)
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            renderTarget: Canvas.FramebufferObject
            renderStrategy: Canvas.Threaded

            Connections {
                target: root
                function onContinuousPhaseChanged() {
                    if (roamingCarbonOrbits.visible) roamingCarbonOrbits.requestPaint()
                }
                function onMediaPlayProgressChanged() {
                    if (roamingCarbonOrbits.visible) roamingCarbonOrbits.requestPaint()
                }
            }

            onPaint: {
                var ctx = getContext("2d")
                ctx.save()
                ctx.clearRect(0, 0, width, height)

                var cx = width / 2.0
                var cy = height / 2.0
                var phase = root.continuousPhase
                var m = root.mediaPlayProgress // 0.0 = idle (Pic 2), 1.0 = playing (Pic 1)

                // Theme primary accent color (warm gold/champagne/teal)
                var primaryCol = (CarbonCore.theme.primary || root.colTeal || Qt.rgba(201/255, 190/255, 146/255, 1.0))

                ctx.lineCap = "round"

                // ── Track 1 (Inner Arc, r = 37.0px): Exactly 3 pieces of equal length (28px each), 120° apart ──
                if (m < 0.99) {
                    var r1 = 37.0
                    var a1 = -phase * 0.28
                    var alpha1 = 0.38 * (1.0 - m)
                    var arcHalfSpan1 = (28.0 / r1) / 2.0
                    var stepAngle1 = (2.0 * Math.PI) / 3.0

                    ctx.save()
                    ctx.setLineDash([])
                    ctx.lineWidth = 3.8
                    ctx.strokeStyle = Qt.rgba(240/255, 242/255, 240/255, alpha1)
                    for (var k = 0; k < 3; k++) {
                        var angle1 = a1 + (k * stepAngle1)
                        ctx.beginPath()
                        ctx.arc(cx, cy, r1, angle1 - arcHalfSpan1, angle1 + arcHalfSpan1)
                        ctx.stroke()
                    }
                    ctx.restore()
                }

                // ── Track 2 (Mid Arc / Ring after Visualizer): Exactly 3 pieces of equal length (38px each), 120° apart ──
                // In idle: r = 48.0px. When media plays: expands to r = 54.0px with space for visualizer
                var r2 = 48.0 + (6.0 * m)
                var a2 = phase * 0.24
                var arcHalfSpan2 = (38.0 / r2) / 2.0
                var stepAngle2 = (2.0 * Math.PI) / 3.0
                var alpha2 = 0.36 + (0.09 * m)

                ctx.save()
                ctx.setLineDash([])
                ctx.lineWidth = 3.8
                ctx.strokeStyle = Qt.rgba(240/255, 242/255, 240/255, alpha2)
                for (var i = 0; i < 3; i++) {
                    var centerAngle = a2 + (i * stepAngle2)
                    ctx.beginPath()
                    ctx.arc(cx, cy, r2, centerAngle - arcHalfSpan2, centerAngle + arcHalfSpan2)
                    ctx.stroke()
                }
                ctx.restore()

                // ── Track 3 (Satellite Orbit Track & 2 Bullseye Satellites, r = 59.5px) ──
                // Present in normal idle mode (Pic 2); removed when media is playing to create breathing room
                if (m < 0.99) {
                    var r3 = 59.5
                    var satRadius = 59.5
                    var satAngle = -phase * 0.24
                    var tailAngleRad = 36.0 * (Math.PI / 180.0) // 36° tail
                    var satAlphaFactor = (1.0 - m)
                    var alpha3 = 0.26 * satAlphaFactor

                    // ── Synchronized Orbit Arcs (placed symmetrically in gaps between the 2 orbs so they never collide) ──
                    var arcHalfSpan3 = (34.0 * Math.PI) / 180.0 // 68° arc length
                    var gapMidOffset = (Math.PI + tailAngleRad) / 2.0 // Center of gap between comet tail and next satellite

                    ctx.save()
                    ctx.setLineDash([])
                    ctx.lineWidth = 2.4
                    ctx.strokeStyle = Qt.rgba(240/255, 242/255, 240/255, alpha3)
                    for (var s = 0; s < 2; s++) {
                        var midAngle = satAngle + gapMidOffset + (s * Math.PI)
                        ctx.beginPath()
                        ctx.arc(cx, cy, r3, midAngle - arcHalfSpan3, midAngle + arcHalfSpan3)
                        ctx.stroke()
                    }
                    ctx.restore()

                    // ── Two Bullseye Satellite Nodes with 36° Fading Comet Tails (r = 59.5px) ──
                    function drawSatellite(centerAngle) {
                        var tailSteps = 8
                        var tailStepAngle = tailAngleRad / tailSteps
                        for (var t = 0; t < tailSteps; t++) {
                            var aStart = centerAngle + t * tailStepAngle
                            var aEnd = centerAngle + (t + 1) * tailStepAngle
                            var frac = 1.0 - (t / tailSteps)
                            var alpha = frac * 0.60 * satAlphaFactor
                            ctx.beginPath()
                            ctx.arc(cx, cy, satRadius, aStart, aEnd)
                            ctx.lineWidth = 2.2 * (0.5 + 0.5 * frac)
                            ctx.strokeStyle = Qt.rgba(primaryCol.r, primaryCol.g, primaryCol.b, alpha)
                            ctx.stroke()
                        }

                        var sx = cx + satRadius * Math.cos(centerAngle)
                        var sy = cy + satRadius * Math.sin(centerAngle)

                        ctx.beginPath()
                        ctx.arc(sx, sy, 5.8, 0, 2 * Math.PI)
                        ctx.lineWidth = 1.2
                        ctx.strokeStyle = Qt.rgba(primaryCol.r, primaryCol.g, primaryCol.b, 0.70 * satAlphaFactor)
                        ctx.fillStyle = Qt.rgba(primaryCol.r, primaryCol.g, primaryCol.b, 0.12 * satAlphaFactor)
                        ctx.fill()
                        ctx.stroke()

                        ctx.beginPath()
                        ctx.arc(sx, sy, 3.0, 0, 2 * Math.PI)
                        ctx.fillStyle = Qt.rgba(primaryCol.r, primaryCol.g, primaryCol.b, satAlphaFactor)
                        ctx.fill()
                    }

                    drawSatellite(satAngle)
                    drawSatellite(satAngle + Math.PI)
                }

                ctx.restore()
            }
        }

        Item {
            id: nucleusCore
            anchors.centerIn: parent
            width: {
                if (root.activeMode === "power" && root.powerAction !== "none" && !root.powerReducedMotion) {
                    var t = root.powerActionT
                    if (t < 500.0) {
                        return 44.0 - 28.0 * root.easeOutCubic(t / 500.0)
                    }
                    if (root.powerAction === "restart" && t >= 2100.0 && t <= 2600.0) {
                        return 16.0 + 28.0 * root.easeOutCubic((t - 2100.0) / 500.0)
                    }
                    if (root.powerAction === "restart" && t > 2600.0) {
                        return 44.0
                    }
                    return 16.0
                }
                if (root.activeMode === "power") return 44.0
                return root.nucleusExpanded ? 58 : 16
            }
            height: width
            z: 10
            visible: (root.activeMode === "hub" || root.activeMode === "power")
            opacity: {
                if (root.activeMode === "power" && root.powerAction === "shutdown" && root.powerActionT >= 2200.0 && !root.powerReducedMotion) {
                    return Math.max(0.0, 1.0 - (root.powerActionT - 2200.0) / 400.0)
                }
                if (!root.showRestingAtom && root.isClosingHub) {
                    return root.hubProgress
                }
                return (root.activeMode === "hub" || root.activeMode === "power") ? 1.0 : 0.0
            }
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.InOutCubic } }

            // Glowing Outer Halo (matches lockscreen ValenceDot halo)
            Rectangle {
                id: nucleusHalo
                z: 0
                anchors.centerIn: parent
                width: nucleusCore.width + (root.nucleusExpanded ? 24 : 10)
                height: width
                radius: width / 2
                color: Qt.rgba(root.colTeal.r, root.colTeal.g, root.colTeal.b, 0.28)
                opacity: (root.activeMode === "power") ? 0.0 : (root.nucleusExpanded ? 0.40 : 0.25)
                Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.InOutCubic } }
            }

            // Siri-style Audio Visualizer (Liquid Halo & Selectable Designs)
            VisualizerHost {
                id: nucleusVisualizerHost
                z: 1
                anchors.centerIn: parent
                width: 140
                height: 140
                hostVisible: (root.hubOpen || root.hubProgress > 0.05) && (root.activeMode === "hub")
                opacity: (root.activeMode === "hub") ? (root.nucleusExpanded ? root.mediaPlayProgress : (root.mediaPlayProgress * 0.90)) : 0.0
                scale: 0.58 + (0.42 * root.hubProgress)
                Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            }

            // Clockwise Halo Ring (radius 27px, fills white clockwise over 600ms on hold)
            Shape {
                id: nucleusHoldRingShape
                anchors.centerIn: parent
                width: 54
                height: 54
                z: 3
                visible: root.nucleusHoldProgress > 0.001
                ShapePath {
                    strokeWidth: 2.5
                    strokeColor: "#FFFFFF"
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    startX: 27
                    startY: 0
                    PathAngleArc {
                        centerX: 27
                        centerY: 27
                        radiusX: 27
                        radiusY: 27
                        startAngle: -90
                        sweepAngle: Math.max(0.1, Math.min(359.9, root.nucleusHoldProgress * 360.0))
                    }
                }
            }

            // Lock Seal Ring (radius 52px, 2px white, sweeps clockwise 500-1000ms)
            Shape {
                id: lockSealRing
                anchors.centerIn: parent
                width: 104
                height: 104
                z: 4
                visible: root.powerAction === "lock" && root.powerActionT >= 500.0 && root.powerActionT <= 1200.0 && !root.powerReducedMotion
                ShapePath {
                    strokeWidth: 2.0
                    strokeColor: "#FFFFFF"
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    startX: 52
                    startY: 0
                    PathAngleArc {
                        centerX: 52
                        centerY: 52
                        radiusX: 52
                        radiusY: 52
                        startAngle: -90
                        sweepAngle: Math.max(0.1, Math.min(359.9, 360.0 * root.easeOutCubic(Math.min(1.0, (root.powerActionT - 500.0) / 500.0))))
                    }
                }
            }

            // Restart Flash Disc (radius expands to 60px, alpha 0.5 -> 0, at 1300-1600ms)
            Rectangle {
                anchors.centerIn: parent
                z: 5
                visible: root.powerAction === "restart" && root.powerActionT >= 1300.0 && root.powerActionT <= 1600.0 && !root.powerReducedMotion
                readonly property real pFlash: Math.min(1.0, (root.powerActionT - 1300.0) / 300.0)
                width: (60.0 * 2) * root.easeOutCubic(pFlash)
                height: width
                radius: width / 2
                color: "#FFFFFF"
                opacity: 0.5 * (1.0 - pFlash)
            }

            // Vibrant Core Disc (Sleek Dark Matugen Glass Surface with Crisp White Text)
            Rectangle {
                id: nucleusCoreDisc
                z: 2
                anchors.fill: parent
                radius: width / 2
                color: Qt.rgba(0.08, 0.085, 0.10, 0.92)
                border.color: (root.activeMode === "power")
                    ? "transparent"
                    : Qt.rgba(root.colTeal.r, root.colTeal.g, root.colTeal.b, 0.35)
                border.width: (root.activeMode === "power") ? 0 : 1.0
                Behavior on border.width { NumberAnimation { duration: 240; easing.type: Easing.InOutCubic } }

                // Time readout inside disc when open (fades out 0-500ms on action)
                Text {
                    anchors.centerIn: parent
                    visible: opacity > 0.01 && !(root.powerAction === "lock" && root.powerActionT >= 1000.0)
                    opacity: (root.activeMode === "power" && root.powerAction !== "none" && !root.powerReducedMotion)
                        ? Math.max(0.0, 1.0 - root.powerActionT / 500.0)
                        : root.hubProgress
                    text: {
                        if (controlRing && controlRing.isOpen) return controlRing.centerReadoutText
                        return root.timeStr
                    }
                    font.family: "JetBrainsMono Nerd Font, Valley Sans, Rubik, monospace"
                    font.pixelSize: CarbonCore.theme.fontPx((controlRing && controlRing.isOpen) ? 15 : ((root.activeMode === "power") ? 11 : 12.5))
                    font.bold: true
                    font.letterSpacing: 0.6
                    color: "#FFFFFF"
                }

                // Lock glyph replacing nucleus at t >= 1000ms
                Text {
                    anchors.centerIn: parent
                    visible: root.powerAction === "lock" && root.powerActionT >= 1000.0 && !root.powerReducedMotion
                    text: "lock"
                    font.family: CarbonCore.theme.fontIcon
                    font.pixelSize: 10
                    color: "#FFFFFF"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton

                    onPressed: {
                        root.justOpenedPower = false
                        if (!root.isClosingHub && (root.activeMode === "hub" || (root.activeMode === "power" && root.powerAction === "none"))) {
                            root.isPressingNucleus = true
                        }
                    }
                    onReleased: {
                        root.isPressingNucleus = false
                    }
                    onCanceled: {
                        root.isPressingNucleus = false
                    }
                    onClicked: {
                        root.isPressingNucleus = false
                        if (root.isClosingHub) return
                        if (root.justOpenedPower) {
                            root.justOpenedPower = false
                            return
                        }
                        if (controlRing && controlRing.isOpen) {
                            if (controlRing.kind === "volume") {
                                controlRing.toggleMute()
                            } else {
                                controlRing.closeRing()
                            }
                        } else if (root.activeMode === "wifi" || root.activeMode === "bluetooth") {
                            if (connectivityPicker) connectivityPicker.goBack()
                        } else if (root.activeMode === "power") {
                            // In power mode, do not close on click — only close on Escape key!
                            return
                        } else {
                            root.toggle()
                        }
                    }
                    onWheel: wheel => {
                        var delta = (wheel.angleDelta.y > 0) ? 0.03 : -0.03
                        root.stepVolume(delta)
                    }
                }
            }
        }

        /* ── Power Action Atom Bohr Orbit Layer (22px & 40px orbits + 6 electrons) ── */
        Item {
            id: powerAtomLayer
            anchors.centerIn: parent
            width: 240
            height: 240
            z: 9
            visible: root.activeMode === "power" && root.powerAction !== "none" && !root.powerReducedMotion

            // Orbit Ring 1 (Inner, r=22)
            Rectangle {
                anchors.centerIn: parent
                width: 44; height: 44; radius: 22
                color: "transparent"
                border.color: "#FFFFFF"
                border.width: 1.0
                opacity: root.powerOrbitRingAlpha
            }

            // Orbit Ring 2 (Outer, r=40)
            Rectangle {
                anchors.centerIn: parent
                width: 80; height: 80; radius: 40
                color: "transparent"
                border.color: "#FFFFFF"
                border.width: 1.0
                opacity: root.powerOrbitRingAlpha
            }

            // 6 Bohr Electrons (2 inner, 4 outer)
            Repeater {
                model: 6
                delegate: Item {
                    id: powerElectronItem
                    required property int index
                    readonly property var pos: root.getPowerElectronPos(index)

                    x: (powerAtomLayer.width / 2) + pos.x - 3
                    y: (powerAtomLayer.height / 2) + pos.y - 3
                    width: 6
                    height: 6
                    opacity: pos.alpha

                    Rectangle {
                        anchors.fill: parent
                        radius: 3
                        color: "#FFFFFF"
                    }

                    // Restart speed trail ghost dot (ramps mult 500-1300ms)
                    Rectangle {
                        anchors.fill: parent
                        radius: 3
                        color: "#FFFFFF"
                        visible: root.powerAction === "restart" && root.powerActionT >= 500.0 && root.powerActionT <= 1300.0
                        opacity: 0.35
                        transform: Translate {
                            x: -powerElectronItem.pos.vx * 4.5
                            y: -powerElectronItem.pos.vy * 4.5
                        }
                    }
                }
            }
        }

        /* ══════════════════════════════════════════════════════════════════════
           OUTERMOST ORBITAL PROGRESS RING (r = 67.5px, Bold Neon Track)
           ══════════════════════════════════════════════════════════════════════ */
        Item {
            id: musicProgressRing
            anchors.centerIn: parent
            width: 154
            height: 154
            z: 12
            visible: (opacity > 0.01) && CarbonCore.lyricsService.hasTrack && root.activeMode === "hub" && !(controlRing && controlRing.isOpen)
            opacity: (root.hubProgress > 0.35 && CarbonCore.lyricsService.hasTrack && root.activeMode === "hub" && !(controlRing && controlRing.isOpen)) ? root.mediaPlayProgress : 0.0
            scale: 0.8 + (0.2 * root.hubProgress)
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

            readonly property real rawProgress: (CarbonCore.lyricsService.totalLength > 0)
                ? Math.max(0.0, Math.min(1.0, CarbonCore.lyricsService.currentPosition / CarbonCore.lyricsService.totalLength)) : 0.0

            property real animProgress: rawProgress
            Behavior on animProgress {
                NumberAnimation { duration: 150; easing.type: Easing.Linear }
            }

            readonly property real trackRadius: 67.5
            readonly property real centerOffset: 77.0
            readonly property real currentAngleRad: -Math.PI / 2 + (2 * Math.PI * animProgress)

            // 1. Faint Outermost Guide Ring
            Rectangle {
                anchors.centerIn: parent
                width: 135
                height: 135
                radius: 67.5
                color: "transparent"
                border.width: 1.0
                border.color: Qt.rgba(1, 1, 1, 0.08)
            }

            // 2. Bold Neon Accent Progress Arc
            Shape {
                id: progressShape
                anchors.fill: parent
                visible: musicProgressRing.animProgress > 0.001

                ShapePath {
                    strokeWidth: 2.8
                    strokeColor: root.colTeal
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    startX: musicProgressRing.centerOffset
                    startY: musicProgressRing.centerOffset - musicProgressRing.trackRadius
                    PathAngleArc {
                        centerX: musicProgressRing.centerOffset
                        centerY: musicProgressRing.centerOffset
                        radiusX: musicProgressRing.trackRadius
                        radiusY: musicProgressRing.trackRadius
                        startAngle: -90
                        sweepAngle: (musicProgressRing.animProgress > 0.001)
                            ? Math.min(359.9, musicProgressRing.animProgress * 360.0)
                            : 0.0
                    }
                }
            }

            // Leading Specular Glowing Dot at progress head
            Rectangle {
                id: progressDot
                visible: musicProgressRing.animProgress > 0.005
                width: 7
                height: 7
                radius: 3.5
                color: "#FFFFFF"
                x: musicProgressRing.centerOffset + musicProgressRing.trackRadius * Math.cos(musicProgressRing.currentAngleRad) - 3.5
                y: musicProgressRing.centerOffset + musicProgressRing.trackRadius * Math.sin(musicProgressRing.currentAngleRad) - 3.5

                Rectangle {
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    radius: 7
                    color: Qt.rgba(root.colTeal.r, root.colTeal.g, root.colTeal.b, 0.65)
                    z: -1
                }
            }

            // Interactive Click & Drag to Seek on Outer Circle
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                function seekFromMouse(mouse) {
                    const dx = mouse.x - width / 2;
                    const dy = mouse.y - height / 2;
                    const dist = Math.sqrt(dx * dx + dy * dy);
                    if (dist >= 52 && dist <= 84) {
                        let angle = Math.atan2(dy, dx);
                        let frac = (angle + Math.PI / 2) / (2 * Math.PI);
                        if (frac < 0) frac += 1.0;
                        CarbonCore.lyricsService.seekFraction(frac);
                    }
                }

                onPressed: (mouse) => {
                    const dx = mouse.x - width / 2;
                    const dy = mouse.y - height / 2;
                    const dist = Math.sqrt(dx * dx + dy * dy);
                    if (dist < 52) {
                        mouse.accepted = false;
                    }
                }
                onClicked: (mouse) => seekFromMouse(mouse)
                onPositionChanged: (mouse) => {
                    if (pressed) seekFromMouse(mouse);
                }
            }
        }

        /* ══════════════════════════════════════════════════════════════════════
           ORGANIC MUSIC & SYNCED LYRICS OVERLAY (Barless, pure circular geometry)
           ══════════════════════════════════════════════════════════════════════ */
        Item {
            id: nucleusMusicOverlay
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.bottom
            anchors.topMargin: 74
            Behavior on anchors.topMargin { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            width: 320
            height: 84
            z: 15
            visible: (opacity > 0.01) && CarbonCore.lyricsService.hasTrack && root.activeMode === "hub" && !(controlRing && controlRing.isOpen)
            opacity: (root.hubProgress > 0.25 && CarbonCore.lyricsService.hasTrack && root.activeMode === "hub" && !(controlRing && controlRing.isOpen)) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

            property bool forceMetadata: false
            readonly property bool showingLyrics: !forceMetadata && CarbonCore.lyricsService.hasLyrics && (CarbonCore.lyricsService.currentLine.trim().length > 0)

            ColumnLayout {
                anchors.fill: parent
                spacing: 5

                // ── 1. Track Info Display ──
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        // Circular Album Art Micro-Orb
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 13
                            color: "#181B22"
                            border.color: Qt.rgba(root.colTeal.r, root.colTeal.g, root.colTeal.b, 0.5)
                            border.width: 1.2
                            clip: true

                            Image {
                                anchors.fill: parent
                                source: CarbonCore.lyricsService.artUrl
                                sourceSize: Qt.size(52, 52)
                                fillMode: Image.PreserveAspectCrop
                                visible: status === Image.Ready && source !== ""
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "music_note"
                                font.family: CarbonCore.theme.fontIcon
                                font.pixelSize: 14
                                color: root.colTeal
                                visible: !CarbonCore.lyricsService.artUrl || CarbonCore.lyricsService.artUrl === ""
                            }
                        }

                        ColumnLayout {
                            spacing: 1

                            Text {
                                text: CarbonCore.lyricsService.trackTitle || "Playing Track"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(12)
                                font.bold: true
                                color: "#FFFFFF"
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                Layout.maximumWidth: 250
                            }

                            Text {
                                text: CarbonCore.lyricsService.trackArtist || "Unknown Artist"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                color: root.colFgDim
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                Layout.maximumWidth: 250
                            }
                        }
                    }

                    // Scrolling on track area also morphs the bottom caption between date and lyrics
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onWheel: (wheel) => {
                            if (wheel.angleDelta.y < 0) dateLyricsCaption.showLyrics = true
                            else if (wheel.angleDelta.y > 0) dateLyricsCaption.showLyrics = false
                        }
                        onClicked: {
                            dateLyricsCaption.showLyrics = !dateLyricsCaption.showLyrics
                        }
                    }
                }

                // ── 2. ValenceDot Circular Transport Controls Row ──
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 12

                    // Elapsed Time Readout
                    Text {
                        text: CarbonCore.lyricsService.formatTime(CarbonCore.lyricsService.currentPosition)
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(9)
                        color: root.colFgDim
                    }

                    // Skip Previous Button (26px circle, 36px hit target)
                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 13
                        color: prevMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0.08, 0.10, 0.14, 0.75)
                        border.color: prevMouse.containsMouse ? root.colTeal : Qt.rgba(1, 1, 1, 0.14)
                        border.width: 1.2
                        scale: prevMouse.containsMouse ? 1.14 : 1.0
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "skip_previous"
                            font.family: CarbonCore.theme.fontIcon
                            font.pixelSize: 15
                            color: prevMouse.containsMouse ? root.colTeal : "#D0D6E0"
                        }

                        MouseArea {
                            id: prevMouse
                            anchors.centerIn: parent
                            width: 36
                            height: 36
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: CarbonCore.lyricsService.skipPrevious()
                        }
                    }

                    // Play / Pause Button (32px ValenceDot circle with halo, 44px hit target)
                    Item {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width + 10
                            height: width
                            radius: width / 2
                            color: Qt.rgba(root.colTeal.r, root.colTeal.g, root.colTeal.b, 0.35)
                            visible: playMouse.containsMouse || CarbonCore.lyricsService.isPlaying
                            opacity: playMouse.containsMouse ? 0.75 : 0.40
                            Behavior on opacity { NumberAnimation { duration: 180 } }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: CarbonCore.lyricsService.isPlaying ? root.colTeal : "#FFFFFF"
                            border.color: root.colTeal
                            border.width: 1.8
                            scale: playMouse.containsMouse ? 1.12 : 1.0
                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                            Text {
                                anchors.centerIn: parent
                                text: CarbonCore.lyricsService.isPlaying ? "pause" : "play_arrow"
                                font.family: CarbonCore.theme.fontIcon
                                font.pixelSize: 18
                                color: "#0b0e14"
                            }
                        }

                        MouseArea {
                            id: playMouse
                            anchors.centerIn: parent
                            width: 44
                            height: 44
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: CarbonCore.lyricsService.togglePlaying()
                        }
                    }

                    // Skip Next Button (26px circle, 36px hit target)
                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 13
                        color: nextMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0.08, 0.10, 0.14, 0.75)
                        border.color: nextMouse.containsMouse ? root.colTeal : Qt.rgba(1, 1, 1, 0.14)
                        border.width: 1.2
                        scale: nextMouse.containsMouse ? 1.14 : 1.0
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "skip_next"
                            font.family: CarbonCore.theme.fontIcon
                            font.pixelSize: 15
                            color: nextMouse.containsMouse ? root.colTeal : "#D0D6E0"
                        }

                        MouseArea {
                            id: nextMouse
                            anchors.centerIn: parent
                            width: 36
                            height: 36
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: CarbonCore.lyricsService.skipNext()
                        }
                    }

                    // Total Duration Readout
                    Text {
                        text: (CarbonCore.lyricsService.totalLength > 0) ? CarbonCore.lyricsService.formatTime(CarbonCore.lyricsService.totalLength) : "--:--"
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(9)
                        color: root.colFgDim
                    }
                }
            }
        }

        /* ══════════════════════════════════════════════════════════════════════
           MORPHING DATE / SYNCED LYRICS CAPTION
           - Scroll DOWN or Click: Morphs smoothly into Synced Lyrics
           - Scroll UP or Click: Morphs smoothly into Day, Date & Month
           ══════════════════════════════════════════════════════════════════════ */
        Item {
            id: dateLyricsCaption
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.bottom
            anchors.topMargin: ((root.activeMode === "wifi" || root.activeMode === "bluetooth" || root.activeMode === "power") ? 134 : ((CarbonCore.lyricsService.hasTrack && root.activeMode === "hub") ? 166 : 82))
            Behavior on anchors.topMargin { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            visible: root.hubProgress > 0.1 && (root.activeMode === "hub" || root.activeMode === "wifi" || root.activeMode === "bluetooth") && !(controlRing && controlRing.isOpen)
            opacity: ((root.activeMode === "hub" || root.activeMode === "wifi" || root.activeMode === "bluetooth") && !(controlRing && controlRing.isOpen)) ? root.hubProgress : 0.0
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            width: 360
            height: 24
            clip: true

            property bool showLyrics: false

            Connections {
                target: CarbonCore.lyricsService
                function onHasTrackChanged() {
                    if (!CarbonCore.lyricsService.hasTrack) dateLyricsCaption.showLyrics = false
                }
            }

            // 1. Date View (Slides up and fades out when lyrics are shown)
            Item {
                id: dateView
                anchors.fill: parent
                opacity: (!dateLyricsCaption.showLyrics && root.activeMode === "hub") ? 1.0 : 0.0
                y: !dateLyricsCaption.showLyrics ? 0 : -14
                Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        text: root.dateCaptionStr
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(12)
                        font.bold: true
                        color: root.colFgDim
                    }
                }
            }

            // 2. Synced Lyrics View (Slides in from bottom and fades in when lyrics are shown)
            Item {
                id: lyricsView
                anchors.fill: parent
                opacity: (dateLyricsCaption.showLyrics && root.activeMode === "hub") ? 1.0 : 0.0
                y: dateLyricsCaption.showLyrics ? 0 : 14
                Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        id: activeLyricText
                        text: {
                            if (!CarbonCore.lyricsService.hasTrack) return "No media playing"
                            if (CarbonCore.lyricsService.hasLyrics && CarbonCore.lyricsService.currentLine.trim().length > 0) {
                                return CarbonCore.lyricsService.currentLine
                            }
                            if (CarbonCore.lyricsService.hasLyrics) {
                                return "· · ·"
                            }
                            return "No Synced Lyrics"
                        }
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(12)
                        font.bold: true
                        color: (CarbonCore.lyricsService.hasLyrics && CarbonCore.lyricsService.currentLine.trim().length > 0) ? root.colTeal : root.colFgDim
                        elide: Text.ElideRight
                        Layout.maximumWidth: 320
                        horizontalAlignment: Text.AlignHCenter

                        Behavior on color { ColorAnimation { duration: 180 } }

                        Connections {
                            target: CarbonCore.lyricsService
                            function onCurrentLineChanged() {
                                lyricTextPulse.restart()
                            }
                        }

                        SequentialAnimation {
                            id: lyricTextPulse
                            NumberAnimation { target: activeLyricText; property: "opacity"; to: 0.35; duration: 90; easing.type: Easing.OutQuad }
                            NumberAnimation { target: activeLyricText; property: "opacity"; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }

            // 3. Connectivity Caption View (Shows Wi-Fi / Bluetooth status, SSID, security, signal, etc.)
            Item {
                id: connectivityCaptionView
                anchors.fill: parent
                visible: root.activeMode === "wifi" || root.activeMode === "bluetooth"
                opacity: (root.activeMode === "wifi" || root.activeMode === "bluetooth") ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: (connectivityPicker && connectivityPicker.captionText) ? connectivityPicker.captionText : ""
                    font.family: CarbonCore.theme.font
                    font.pixelSize: CarbonCore.theme.fontPx(12)
                    font.bold: true
                    color: root.colFgDim
                    elide: Text.ElideMiddle
                    width: parent.width - 24
                    horizontalAlignment: Text.AlignHCenter
                }
            }



            // 5. Power Orbit Caption View
            Item {
                id: powerCaptionView
                anchors.fill: parent
                visible: root.activeMode === "power"
                opacity: (root.activeMode === "power") ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: {
                        if (root.powerErrorMessage.length > 0) return root.powerErrorMessage
                        if (root.powerAction === "lock") return "Locking..."
                        if (root.powerAction === "sleep") return "sleeping"
                        if (root.powerAction === "restart") return "Restarting..."
                        if (root.powerAction === "shutdown") return "shutting down..."

                        if (root.heldPowerOrb === "restart" || root.heldPowerOrb === "shutdown") {
                            return (root.heldPowerOrb === "restart" ? "Restart" : "Shut down") + " (holding to confirm...)"
                        }
                        if (root.hoveredPowerOrb === "lock") {
                            return root.powerEnableLogout ? "Lock (hold for log out)" : "Lock"
                        }
                        if (root.hoveredPowerOrb === "sleep") return "Sleep"
                        if (root.hoveredPowerOrb === "restart") return "Restart — hold to confirm"
                        if (root.hoveredPowerOrb === "shutdown") return "Shut down — hold to confirm"
                        return "power actions / tap nucleus or Esc to return"
                    }
                    font.family: CarbonCore.theme.font
                    font.pixelSize: CarbonCore.theme.fontPx(12)
                    font.bold: true
                    color: (root.powerErrorMessage.length > 0) ? root.colCoral : root.colFgDim
                    elide: Text.ElideMiddle
                    width: parent.width - 24
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            // Interactive MouseArea: Scroll Down -> Lyrics, Scroll Up -> Date, Click -> Toggle
            MouseArea {
                id: dateCaptionMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onWheel: (wheel) => {
                    if (root.activeMode !== "hub") return
                    if (wheel.angleDelta.y < 0) {
                        // Scroll down: morph to lyrics
                        dateLyricsCaption.showLyrics = true
                    } else if (wheel.angleDelta.y > 0) {
                        // Scroll up: morph to date
                        dateLyricsCaption.showLyrics = false
                    }
                }

                onClicked: {
                    if (root.activeMode === "hub") {
                        if (dateLyricsCaption.showLyrics) {
                            dateLyricsCaption.showLyrics = false
                        } else {
                            root.openCalendarMode()
                        }
                    }
                }
            }
        }

        /* ══════════════════════════════════════════════════════════════════════
           PHASE 3: Enhanced Spotlight App Launcher (Inside Vanish Mode)
           Exact preserved dimensions: width: 380, height: 460
           Features: Apps, Clipboard, Commands & Real-time Calculator
           ══════════════════════════════════════════════════════════════════════ */
        Item {
            id: appSearchContainer
            anchors.centerIn: parent
            z: 80
            visible: root.hubOpen && root.activeMode === "appsearch"
            opacity: (root.hubOpen && root.activeMode === "appsearch") ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            width: 440
            readonly property bool isSearchEmpty: !appSearchInput.text || appSearchInput.text.trim().length === 0
            height: isSearchEmpty ? 344 : 460
            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            // Consume clicks inside the search container so clicking on empty areas doesn't close the hub
            MouseArea {
                anchors.fill: parent
                onClicked: (mouse) => mouse.accepted = true
            }

            // Outer Glow / Halo
            Rectangle {
                anchors.fill: parent
                anchors.margins: -4
                radius: 32
                color: "transparent"
                border.color: Qt.rgba(root.colPurple.r, root.colPurple.g, root.colPurple.b, 0.25)
                border.width: 4
                opacity: 0.8
            }

            // Main Glass Card
            Rectangle {
                anchors.fill: parent
                radius: 28
                color: Qt.rgba(root.colBgDark.r, root.colBgDark.g, root.colBgDark.b, 0.94)
                border.color: Qt.rgba(root.colPurple.r, root.colPurple.g, root.colPurple.b, 0.45)
                border.width: 1.5

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 8

                    // 1. Search Bar Pill
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        radius: 21
                        color: Qt.rgba(0, 0, 0, 0.42)
                        border.color: appSearchInput.activeFocus ? root.colPurple : Qt.rgba(root.colPurple.r, root.colPurple.g, root.colPurple.b, 0.3)
                        border.width: appSearchInput.activeFocus ? 2 : 1
                        Behavior on border.color { ColorAnimation { duration: 160 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: {
                                    if (root.launcherTab === "clipboard") return "content_paste"
                                    if (root.launcherTab === "commands") return "terminal"
                                    return "search"
                                }
                                font.family: CarbonCore.theme.fontIcon
                                font.pixelSize: 18
                                color: root.colPurple
                            }

                            TextInput {
                                id: appSearchInput
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(14)
                                font.weight: Font.Medium
                                color: "#ffffff"
                                clip: true
                                selectByMouse: true
                                selectionColor: Qt.rgba(root.colPurple.r, root.colPurple.g, root.colPurple.b, 0.5)

                                Text {
                                    text: {
                                        if (root.launcherTab === "clipboard") return "Search clipboard history..."
                                        if (root.launcherTab === "commands") return "Search system commands..."
                                        return "Search apps, math (=2+2), or >cmd..."
                                    }
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(13)
                                    color: Qt.rgba(1, 1, 1, 0.35)
                                    visible: !appSearchInput.text && !appSearchInput.inputMethodComposing
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                onTextChanged: {
                                    hubQalcDebounceTimer.restart()
                                    root.filterApps(text)
                                }

                                Keys.onDownPressed: (event) => {
                                    if (appMatches.count > 0) {
                                        root.selectedAppIndex = Math.min(appMatches.count - 1, root.selectedAppIndex + 1)
                                        appListView.positionViewAtIndex(root.selectedAppIndex, ListView.Contain)
                                    }
                                    event.accepted = true
                                }
                                Keys.onUpPressed: (event) => {
                                    if (appMatches.count > 0) {
                                        root.selectedAppIndex = Math.max(0, root.selectedAppIndex - 1)
                                        appListView.positionViewAtIndex(root.selectedAppIndex, ListView.Contain)
                                    }
                                    event.accepted = true
                                }
                                Keys.onReturnPressed: (event) => {
                                    root.executeCurrentItem()
                                    event.accepted = true
                                }
                                Keys.onEscapePressed: (event) => {
                                    if (text.length > 0) {
                                        text = ""
                                    } else {
                                        root.activeMode = "hub"
                                    }
                                    event.accepted = true
                                }
                                Keys.onTabPressed: (event) => {
                                    const tabs = ["apps", "clipboard", "commands"]
                                    const nextIdx = (tabs.indexOf(root.launcherTab) + 1) % tabs.length
                                    root.launcherTab = tabs[nextIdx]
                                    root.filterApps(text)
                                    event.accepted = true
                                }
                            }

                            // Clear / Close button
                            Item {
                                Layout.preferredWidth: 22
                                Layout.preferredHeight: 22
                                visible: appSearchInput.text.length > 0
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 11
                                    color: clearHover.hovered ? Qt.rgba(1, 1, 1, 0.15) : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: "close"
                                        font.family: CarbonCore.theme.fontIcon
                                        font.pixelSize: 13
                                        color: Qt.rgba(1, 1, 1, 0.6)
                                    }
                                    HoverHandler { id: clearHover }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            appSearchInput.text = ""
                                            appSearchInput.forceActiveFocus()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    /* ── Idle State Container: Top Black Tile + Bottom Music Card ── */
                    ColumnLayout {
                        id: idleContainer
                        Layout.fillWidth: true
                        spacing: 8
                        visible: appSearchContainer.isSearchEmpty

                        /* 1. Top Black Tile (Empty container for user personalization) */
                        Rectangle {
                            id: blackTile
                            Layout.fillWidth: true
                            Layout.preferredHeight: 86
                            radius: 14
                            color: "#111116"
                            border.color: Qt.rgba(1, 1, 1, 0.12)
                            border.width: 1

                            // Mask Item defining the 14px rounded corner shape
                            Item {
                                id: blackTileMask
                                anchors.fill: parent
                                visible: false
                                layer.enabled: idleContainer.visible && blackTileImg.visible
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 14
                                    color: "#ffffff"
                                }
                            }

                            // Masked image layer ensuring corners are 100% round
                            Item {
                                anchors.fill: parent
                                layer.enabled: idleContainer.visible && blackTileImg.visible
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: blackTileMask
                                }

                                Image {
                                    id: blackTileImg
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectCrop
                                    source: (root.blankTileConfig && root.blankTileConfig.enabled && root.blankTileConfig.cropPath)
                                            ? ("file://" + root.blankTileConfig.cropPath + "?t=" + (root.blankTileConfig.timestamp || 0))
                                            : ""
                                    visible: Boolean(root.blankTileConfig && root.blankTileConfig.enabled && root.blankTileConfig.cropPath)
                                    opacity: (root.blankTileConfig && root.blankTileConfig.opacity !== undefined) ? root.blankTileConfig.opacity : 1.0
                                    cache: false
                                }
                            }

                            // Weather Indicator on the right side of the tile (unpilled, larger icon, temp below)
                            Column {
                                id: weatherCol
                                anchors.right: parent.right
                                anchors.rightMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.weatherIcon
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 28
                                    color: root.colPurple
                                    style: Text.Outline
                                    styleColor: Qt.rgba(0, 0, 0, 0.75)
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.weatherTemp
                                    font.family: CarbonCore.theme.fontFamily
                                    font.pixelSize: CarbonCore.theme.fontPx(13)
                                    font.weight: Font.Bold
                                    color: CarbonCore.theme.fg
                                    style: Text.Outline
                                    styleColor: Qt.rgba(0, 0, 0, 0.75)
                                }
                            }
                        }

                        /* 2. Bottom Music Overlay Card (Exact Middle Bar Notch Mode Layout) */
                        Rectangle {
                            id: musicCard
                            Layout.fillWidth: true
                            Layout.preferredHeight: 166
                            radius: 14
                            color: Qt.rgba(0.08, 0.09, 0.12, 0.95)
                            border.color: Qt.rgba(root.colPurple.r, root.colPurple.g, root.colPurple.b, 0.35)
                            border.width: 1
                            clip: true

                            // Subtle blurred/dimmed album art ambient background
                            Image {
                                anchors.fill: parent
                                source: CarbonCore.lyricsService.artUrl
                                fillMode: Image.PreserveAspectCrop
                                opacity: 0.14
                                visible: status === Image.Ready && source != ""
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6

                                /* Header: Device / App Badge */
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: "music_note"
                                        font.family: CarbonCore.theme.fontIcon
                                        font.pixelSize: 13
                                        color: root.colTeal
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: {
                                            if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.description && Pipewire.defaultAudioSink.description.length > 0)
                                                return Pipewire.defaultAudioSink.description
                                            if (CarbonCore.lyricsService.activePlayer && CarbonCore.lyricsService.activePlayer.identity && CarbonCore.lyricsService.activePlayer.identity.length > 0)
                                                return CarbonCore.lyricsService.activePlayer.identity
                                            return "Audio Output"
                                        }
                                        font.family: "Valley Sans"
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                        color: Qt.rgba(1, 1, 1, 0.78)
                                        elide: Text.ElideRight
                                    }
                                }

                                /* Track Title & Artist + Album Art Thumbnail */
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            Layout.fillWidth: true
                                            text: CarbonCore.lyricsService.hasTrack ? CarbonCore.lyricsService.trackTitle : "No Media Playing"
                                            font.family: "Valley Sans"
                                            font.pixelSize: 13
                                            font.bold: true
                                            color: "#ffffff"
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: CarbonCore.lyricsService.hasTrack ? (CarbonCore.lyricsService.trackArtist || "Unknown Artist") : "Waiting for playback..."
                                            font.family: "Valley Sans"
                                            font.pixelSize: 10
                                            color: root.colTeal
                                            elide: Text.ElideRight
                                        }
                                    }

                                    // Album Art Thumbnail
                                    Rectangle {
                                        Layout.preferredWidth: 42
                                        Layout.preferredHeight: 42
                                        radius: 8
                                        color: Qt.rgba(0.12, 0.14, 0.18, 0.9)
                                        border.color: Qt.rgba(root.colTeal.r, root.colTeal.g, root.colTeal.b, 0.35)
                                        border.width: 1
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            source: CarbonCore.lyricsService.artUrl
                                            fillMode: Image.PreserveAspectCrop
                                            visible: status === Image.Ready && source != ""
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "music_note"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: 18
                                            color: CarbonCore.lyricsService.isPlaying ? root.colTeal : Qt.rgba(1, 1, 1, 0.45)
                                            visible: !CarbonCore.lyricsService.artUrl || CarbonCore.lyricsService.artUrl === ""
                                        }
                                    }
                                }

                                /* Animated Wavy Visualizer & Interactive Progress Bar */
                                RichWidgets.WavySeekBar {
                                    Layout.fillWidth: true
                                    waveHeight: 14
                                    barHeight: 6
                                    timeLabelSize: 8
                                    accentColor: root.colTeal
                                    accentLitColor: root.colTeal
                                }

                                /* Transport Controls Row (No lyrics!) */
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignHCenter

                                    Item { Layout.fillWidth: true }

                                    // Shuffle
                                    Rectangle {
                                        Layout.preferredWidth: 26
                                        Layout.preferredHeight: 26
                                        radius: 13
                                        color: shufHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "shuffle"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: 14
                                            color: shufHov.hovered ? root.colTeal : Qt.rgba(1, 1, 1, 0.65)
                                        }
                                        HoverHandler { id: shufHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Quickshell.execDetached(["playerctl", "shuffle", "Toggle"])
                                        }
                                    }

                                    Item { Layout.preferredWidth: 10 }

                                    // Previous
                                    Rectangle {
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        radius: 14
                                        color: prevHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "skip_previous"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: 18
                                            color: prevHov.hovered ? root.colTeal : "#ffffff"
                                        }
                                        HoverHandler { id: prevHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: CarbonCore.lyricsService.skipPrevious()
                                        }
                                    }

                                    Item { Layout.preferredWidth: 8 }

                                    // Play / Pause (Distinct Pill)
                                    Rectangle {
                                        Layout.preferredWidth: 36
                                        Layout.preferredHeight: 36
                                        radius: 18
                                        color: root.colTeal
                                        scale: playHov.hovered ? 1.06 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 120 } }
                                        Text {
                                            anchors.centerIn: parent
                                            text: CarbonCore.lyricsService.isPlaying ? "pause" : "play_arrow"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: 20
                                            color: "#0b0e14"
                                        }
                                        HoverHandler { id: playHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: CarbonCore.lyricsService.togglePlaying()
                                        }
                                    }

                                    Item { Layout.preferredWidth: 8 }

                                    // Next
                                    Rectangle {
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        radius: 14
                                        color: nextHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "skip_next"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: 18
                                            color: nextHov.hovered ? root.colTeal : "#ffffff"
                                        }
                                        HoverHandler { id: nextHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: CarbonCore.lyricsService.skipNext()
                                        }
                                    }

                                    Item { Layout.preferredWidth: 10 }

                                    // Loop
                                    Rectangle {
                                        Layout.preferredWidth: 26
                                        Layout.preferredHeight: 26
                                        radius: 13
                                        color: loopHov.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: "repeat"
                                            font.family: CarbonCore.theme.fontIcon
                                            font.pixelSize: 14
                                            color: loopHov.hovered ? root.colTeal : Qt.rgba(1, 1, 1, 0.65)
                                        }
                                        HoverHandler { id: loopHov }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Quickshell.execDetached(["playerctl", "loop", "Track"])
                                        }
                                    }

                                    Item { Layout.fillWidth: true }
                                }
                            }
                        }
                    }

                    // 2. Category Filter Tabs (Apps | Clipboard | Commands)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        spacing: 6
                        visible: !appSearchContainer.isSearchEmpty

                        Repeater {
                            model: [
                                { id: "apps", label: "Apps", icon: "apps" },
                                { id: "clipboard", label: "Clipboard", icon: "content_paste" },
                                { id: "commands", label: "Commands", icon: "terminal" }
                            ]
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 24
                                radius: 12
                                readonly property bool isCurrent: root.launcherTab === modelData.id
                                color: isCurrent ? Qt.rgba(root.colPurple.r, root.colPurple.g, root.colPurple.b, 0.28) : (tabHov.hovered ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.25))
                                border.color: isCurrent ? root.colPurple : "transparent"
                                border.width: 1

                                Behavior on color { ColorAnimation { duration: 120 } }

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        text: modelData.icon
                                        font.family: CarbonCore.theme.fontIcon
                                        font.pixelSize: 12
                                        color: isCurrent ? root.colPurple : Qt.rgba(1, 1, 1, 0.5)
                                    }
                                    Text {
                                        text: modelData.label
                                        font.family: "Valley Sans"
                                        font.pixelSize: 11
                                        font.weight: isCurrent ? Font.Bold : Font.Normal
                                        color: isCurrent ? "#ffffff" : Qt.rgba(1, 1, 1, 0.6)
                                    }
                                }

                                HoverHandler { id: tabHov }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.launcherTab = modelData.id
                                        root.filterApps(appSearchInput.text)
                                        appSearchInput.forceActiveFocus()
                                    }
                                }
                            }
                        }
                    }

                    // 3. Live Calculation Card (When Math Expression Detected)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        radius: 12
                        color: Qt.rgba(root.colTeal.r, root.colTeal.g, root.colTeal.b, 0.16)
                        border.color: Qt.rgba(root.colTeal.r, root.colTeal.g, root.colTeal.b, 0.5)
                        border.width: 1
                        visible: root.hasCalcResult && root.calcResult.length > 0

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Rectangle {
                                width: 28
                                height: 28
                                radius: 8
                                color: root.colTeal
                                Layout.alignment: Qt.AlignVCenter

                                Text {
                                    anchors.centerIn: parent
                                    text: "calculate"
                                    font.family: CarbonCore.theme.fontIcon
                                    font.pixelSize: 16
                                    color: "#0b0e14"
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: root.calcResult
                                    font.family: "Valley Sans"
                                    font.pixelSize: 14
                                    font.weight: Font.Bold
                                    color: "#ffffff"
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: "Press Enter to copy result"
                                    font.family: "Valley Sans"
                                    font.pixelSize: 9
                                    color: Qt.rgba(1, 1, 1, 0.55)
                                }
                            }

                            Rectangle {
                                width: 56
                                height: 22
                                radius: 6
                                color: Qt.rgba(root.colTeal.r, root.colTeal.g, root.colTeal.b, 0.28)
                                Layout.alignment: Qt.AlignVCenter

                                Text {
                                    anchors.centerIn: parent
                                    text: "↵ Copy"
                                    font.family: "Valley Sans"
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                    color: root.colTeal
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.copyCalcResult()
                        }
                    }

                    // 4. Results List (Apps / Clipboard / Commands)
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: !appSearchContainer.isSearchEmpty

                        ListView {
                            id: appListView
                            anchors.fill: parent
                            clip: true
                            spacing: 4
                            boundsBehavior: Flickable.StopAtBounds
                            model: ListModel { id: appMatches }

                            delegate: Rectangle {
                                id: appRow
                                width: appListView.width
                                height: 44
                                radius: 12
                                readonly property bool isSelected: index === root.selectedAppIndex

                                color: isSelected
                                    ? Qt.rgba(root.colPurple.r, root.colPurple.g, root.colPurple.b, 0.22)
                                    : (rowHover.hovered ? Qt.rgba(1, 1, 1, 0.05) : "transparent")
                                border.color: isSelected
                                    ? Qt.rgba(root.colPurple.r, root.colPurple.g, root.colPurple.b, 0.5)
                                    : "transparent"
                                border.width: 1
                                Behavior on color { ColorAnimation { duration: 120 } }

                                HoverHandler {
                                    id: rowHover
                                    onHoveredChanged: {
                                        if (hovered) root.selectedAppIndex = index
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.selectedAppIndex = index
                                        root.executeCurrentItem()
                                    }
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 12
                                    spacing: 10

                                    // Icon / Glyph
                                    Rectangle {
                                        Layout.preferredWidth: 30
                                        Layout.preferredHeight: 30
                                        radius: 15
                                        color: Qt.rgba(0, 0, 0, 0.35)
                                        border.color: isSelected ? root.colPurple : Qt.rgba(1, 1, 1, 0.1)
                                        border.width: 1

                                        Image {
                                            id: appIconImg
                                            anchors.centerIn: parent
                                            width: 20
                                            height: 20
                                            source: (model.itemType === "app" && model.icon) ? Quickshell.iconPath(model.icon, "application-x-executable") : ""
                                            sourceSize: Qt.size(40, 40)
                                            fillMode: Image.PreserveAspectFit
                                            visible: model.itemType === "app" && status === Image.Ready
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: !appIconImg.visible
                                            text: {
                                                if (model.glyph && model.glyph.length > 0) return model.glyph
                                                if (model.name && model.name.length > 0) return model.name.charAt(0).toUpperCase()
                                                return "apps"
                                            }
                                            font.family: (model.glyph && model.glyph.length > 0) ? CarbonCore.theme.fontIcon : "JetBrainsMono Nerd Font"
                                            font.pixelSize: CarbonCore.theme.fontPx((model.glyph && model.glyph.length > 0) ? 15 : 12)
                                            font.bold: true
                                            color: root.colPurple
                                        }
                                    }

                                    // Details (Title & Subtitle)
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            text: model.name || ""
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(13)
                                            font.weight: isSelected ? Font.DemiBold : Font.Normal
                                            color: isSelected ? "#ffffff" : Qt.rgba(1, 1, 1, 0.88)
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            visible: text.length > 0
                                            text: model.comment || ""
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(10)
                                            color: Qt.rgba(1, 1, 1, 0.45)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    // Action Return Glyph
                                    Text {
                                        visible: isSelected
                                        text: "keyboard_return"
                                        font.family: CarbonCore.theme.fontIcon
                                        font.pixelSize: 14
                                        color: root.colPurple
                                        opacity: 0.8
                                    }
                                }
                            }
                        }

                        // Empty State
                        Item {
                            anchors.fill: parent
                            visible: appMatches.count === 0 && (!root.hasCalcResult || root.calcResult.length === 0)

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "search_off"
                                    font.family: CarbonCore.theme.fontIcon
                                    font.pixelSize: 28
                                    color: Qt.rgba(root.colPurple.r, root.colPurple.g, root.colPurple.b, 0.4)
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "No applications found"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(12)
                                    color: Qt.rgba(1, 1, 1, 0.4)
                                }
                            }
                        }
                    }

                    // 5. Bottom Footer Hint Pill
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 12
                        visible: !appSearchContainer.isSearchEmpty

                        RowLayout {
                            spacing: 3
                            Text {
                                text: "↑↓"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.bold: true
                                color: Qt.rgba(1, 1, 1, 0.45)
                            }
                            Text {
                                text: "Navigate"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                color: Qt.rgba(1, 1, 1, 0.35)
                            }
                        }

                        RowLayout {
                            spacing: 3
                            Text {
                                text: "↵"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.bold: true
                                color: root.colPurple
                            }
                            Text {
                                text: "Launch"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                color: Qt.rgba(1, 1, 1, 0.35)
                            }
                        }

                        RowLayout {
                            spacing: 3
                            Text {
                                text: "ESC"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                font.bold: true
                                color: Qt.rgba(1, 1, 1, 0.45)
                            }
                            Text {
                                text: "Back"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                color: Qt.rgba(1, 1, 1, 0.35)
                            }
                        }
                    }
                }
            }
        }


        /* ══════════════════════════════════════════════════════════════════════
           PHASE 5: Monochrome Orbit-Orb Connectivity Picker (Wi-Fi & Bluetooth)
           ══════════════════════════════════════════════════════════════════════ */
        ConnectivityOrbitPicker {
            id: connectivityPicker
            anchors.centerIn: parent
            visible: root.hubOpen && (root.activeMode === "wifi" || root.activeMode === "bluetooth") && (transitionProgress > 0.001)
            opacity: visible ? 1.0 : 0.0

            onBackRequested: {
                root.activeMode = "hub"
                root.focusedLobe = "connect"
            }
        }

        /* ══════════════════════════════════════════════════════════════════════
           PHASE 5.5: Battery Orbit Section & Power Profile Switcher
           ══════════════════════════════════════════════════════════════════════ */
        BatteryOrbitSection {
            id: batteryOrbitSection
            anchors.centerIn: parent
            z: 2

            onBackRequested: {
                root.activeMode = "hub"
                root.focusedLobe = "connect"
            }
        }

        /* ══════════════════════════════════════════════════════════════════════
           PHASE 6: Monochrome Volume & Brightness Control Ring
           ══════════════════════════════════════════════════════════════════════ */
        ControlRing {
            id: controlRing
            anchors.centerIn: parent
            z: 1
        }

        Connections {
            target: controlRing
            function onIsOpenChanged() {
                if (!controlRing.isOpen && root.osdOpenedHub) {
                    root.osdOpenedHub = false
                    root.close()
                }
            }
        }

        /* ══════════════════════════════════════════════════════════════════════
           PHASE 7: Radial Orbital Power Menu (Vanish Mode Nucleus Power Satellites)
           ══════════════════════════════════════════════════════════════════════ */
        Item {
            id: powerOrbitLayer
            anchors.centerIn: parent
            width: 320
            height: 320
            z: 2
            visible: opacity > 0.005
            opacity: (root.activeMode === "power" && root.hubOpen && root.powerAction === "none") ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            property real bloomRadius: (root.activeMode === "power" && root.hubOpen && root.powerAction === "none") ? 86.0 : 0.0
            Behavior on bloomRadius { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

            // 4 Circular Satellite Action Buttons (angles: -150°, -60°, 30°, 120°, 38px orbs)
            Repeater {
                model: root.powerOrbData

                delegate: Item {
                    id: powerOrbItem
                    required property var modelData
                    required property int index

                    readonly property real rad: modelData.deg * (Math.PI / 180.0)
                    readonly property real targetX: (powerOrbitLayer.width / 2) + (powerOrbitLayer.bloomRadius * Math.cos(rad)) - (width / 2)
                    readonly property real targetY: (powerOrbitLayer.height / 2) + (powerOrbitLayer.bloomRadius * Math.sin(rad)) - (height / 2)

                    x: targetX
                    y: targetY
                    width: 38
                    height: 38

                    scale: orbMouse.containsMouse ? 1.12 : 1.0
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                    // Destructive Orb Hold Confirmation Ring (radius 24px, fills clockwise over 800ms)
                    Shape {
                        anchors.centerIn: parent
                        width: 48
                        height: 48
                        visible: (root.heldPowerOrb === powerOrbItem.modelData.id ||
                                 (root.heldPowerOrb === "" && root.lastHeldPowerOrb === powerOrbItem.modelData.id && root.orbHoldProgress > 0.001))
                        ShapePath {
                            strokeWidth: 2.2
                            strokeColor: powerOrbItem.modelData.holdColor
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            startX: 24
                            startY: 0
                            PathAngleArc {
                                centerX: 24
                                centerY: 24
                                radiusX: 24
                                radiusY: 24
                                startAngle: -90
                                sweepAngle: Math.max(0.1, Math.min(359.9, root.orbHoldProgress * 360.0))
                            }
                        }
                    }

                    // Circular satellite disk
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "#141418"
                        border.color: orbMouse.containsMouse
                            ? Qt.rgba(1, 1, 1, 0.75)
                            : Qt.rgba(1, 1, 1, 0.32)
                        border.width: 1.5
                        Behavior on border.color { ColorAnimation { duration: 160 } }

                        Text {
                            anchors.centerIn: parent
                            text: powerOrbItem.modelData.icon
                            font.family: CarbonCore.theme.fontIcon
                            font.pixelSize: 20
                            color: powerOrbItem.modelData.iconColor
                        }
                    }

                    MouseArea {
                        id: orbMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.hoveredPowerOrb = powerOrbItem.modelData.id
                        onExited: {
                            if (root.hoveredPowerOrb === powerOrbItem.modelData.id) {
                                root.hoveredPowerOrb = ""
                            }
                        }
                        onPressed: {
                            if (powerOrbItem.modelData.isDestructive) {
                                root.lastHeldPowerOrb = powerOrbItem.modelData.id
                                root.heldPowerOrb = powerOrbItem.modelData.id
                            } else if (powerOrbItem.modelData.id === "lock" && root.powerEnableLogout) {
                                root.lastHeldPowerOrb = "lock"
                                root.heldPowerOrb = "lock"
                            }
                        }
                        onReleased: {
                            if (root.heldPowerOrb === powerOrbItem.modelData.id) {
                                root.heldPowerOrb = ""
                            }
                        }
                        onCanceled: {
                            if (root.heldPowerOrb === powerOrbItem.modelData.id) {
                                root.heldPowerOrb = ""
                            }
                        }
                        onClicked: {
                            if (!powerOrbItem.modelData.isDestructive) {
                                if (powerOrbItem.modelData.id === "lock" && root.powerEnableLogout && root.orbHoldProgress >= 0.99) {
                                    return
                                }
                                root.triggerPowerAction(powerOrbItem.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }


    /* ── App Scanning & Filtering Logic (Reusing DesktopEntries) ── */
    property var allAppsList: []
    property int selectedAppIndex: 0

    function loadApps() {
        const values = DesktopEntries.applications.values || []
        const list = []
        for (let i = 0; i < values.length; i++) {
            const e = values[i]
            if (!e || e.noDisplay || !e.name || !e.command || e.command.length === 0) continue
            list.push(e)
        }
        list.sort((a, b) => a.name.localeCompare(b.name))
        root.allAppsList = list
        filterApps(appSearchInput ? appSearchInput.text : "")
    }

    function refreshAppList() {
        root.loadApps()
    }

    function filterApps(needle) {
        appMatches.clear()
        const raw = (needle || "").trim()
        const n = raw.toLowerCase()

        // 1. If in clipboard mode or prefixed with "clip " or "c "
        if (root.launcherTab === "clipboard" || n.startsWith("c ") || n.startsWith("clip ")) {
            const subQ = n.startsWith("clip ") ? n.substring(5).trim() : (n.startsWith("c ") ? n.substring(2).trim() : n)
            for (let i = 0; i < root.clipboardItems.length; i++) {
                const item = root.clipboardItems[i]
                if (subQ.length === 0 || (item.preview && item.preview.toLowerCase().includes(subQ))) {
                    appMatches.append({
                        itemType: "clipboard",
                        name: item.preview || "",
                        comment: "Press Enter to copy to clipboard",
                        icon: "",
                        glyph: "content_paste",
                        appIndex: i,
                        clipId: item.id || ""
                    })
                }
            }
            root.selectedAppIndex = 0
            return
        }

        // 2. If in commands mode or prefixed with ">"
        if (root.launcherTab === "commands" || n.startsWith(">")) {
            const subQ = n.startsWith(">") ? n.substring(1).trim() : n
            for (let i = 0; i < root.systemActions.length; i++) {
                const act = root.systemActions[i]
                if (subQ.length === 0 || act.title.toLowerCase().includes(subQ) || act.desc.toLowerCase().includes(subQ)) {
                    appMatches.append({
                        itemType: "action",
                        name: act.title,
                        comment: act.desc,
                        icon: "",
                        glyph: act.glyph || "terminal",
                        appIndex: i,
                        actionId: act.id
                    })
                }
            }
            root.selectedAppIndex = 0
            return
        }

        // 3. Applications mode (default)
        let count = 0
        for (let i = 0; i < root.allAppsList.length && count < 30; i++) {
            const a = root.allAppsList[i]
            const name = a.name || ""
            const comment = a.comment || a.genericName || ""
            if (n.length === 0 || name.toLowerCase().includes(n) || comment.toLowerCase().includes(n)) {
                appMatches.append({
                    itemType: "app",
                    name: name,
                    comment: comment,
                    icon: a.icon || "",
                    glyph: "apps",
                    appIndex: i,
                    clipId: "",
                    actionId: ""
                })
                count++
            }
        }
        root.selectedAppIndex = 0
    }

    function executeCurrentItem() {
        const q = appSearchInput ? appSearchInput.text.trim() : ""
        const isMathQuery = root.hasCalcResult && (/^[=]/.test(q) || /[+\-*\/^%]/.test(q) || /(sqrt|sin|cos|tan|log|ln)/i.test(q))

        if (root.hasCalcResult && (root.selectedAppIndex <= 0 || isMathQuery)) {
            root.copyCalcResult()
            return
        }

        if (root.selectedAppIndex < 0 || root.selectedAppIndex >= appMatches.count) {
            if (root.hasCalcResult) {
                root.copyCalcResult()
            }
            return
        }

        const item = appMatches.get(root.selectedAppIndex)
        if (!item) return

        if (item.itemType === "action") {
            for (let i = 0; i < root.systemActions.length; i++) {
                if (root.systemActions[i].id === item.actionId) {
                    root.systemActions[i].run()
                    return
                }
            }
        } else if (item.itemType === "clipboard") {
            root.close()
            Quickshell.execDetached(["sh", "-c", "cliphist decode " + item.clipId + " | wl-copy"])
        } else {
            root.launchAppIndex(item.appIndex)
        }
    }

    function launchAppIndex(idx) {
        if (idx < 0 || idx >= root.allAppsList.length) return
        const entry = root.allAppsList[idx]
        if (!entry) return
        if (entry.runInTerminal) {
            Quickshell.execDetached(["kitty", "-e", "sh", "-c", entry.command.join(" ")])
        } else {
            entry.execute()
        }
        root.close()
    }

    function launchApp(entry) {
        if (!entry) return
        if (entry.runInTerminal) {
            Quickshell.execDetached(["kitty", "-e", "sh", "-c", entry.command.join(" ")])
        } else {
            entry.execute()
        }
        root.close()
    }

    /* ══════════════════════════════════════════════════════════════════════
       PHASE 5.5: Modular Carbon Calendar UI Modal (Top-Level Fullscreen Layer)
       ══════════════════════════════════════════════════════════════════════ */
    Component {
        id: compNucleusCalendar
        RichWidgets.CarbonCalendar {}
    }
    Loader {
        id: calendarModalLoader
        anchors.fill: parent
        z: 100
        active: root.hubOpen && root.activeMode === "calendar"
        sourceComponent: active ? compNucleusCalendar : null
        onLoaded: {
            if (item) {
                item.open = Qt.binding(() => root.hubOpen && root.activeMode === "calendar")
                item.closeRequested.connect(() => { root.activeMode = "hub" })
            }
        }
    }

    /* ══════════════════════════════════════════════════════════════════════
       PHASE 5.6: Minimalist Notification Panel (296px Width)
       Placed to the LEFT of Nucleus (right edge 176px left of Nucleus center,
       top = Math.max(nucleusY - 225, 24)), blooms from Second Bell sub-lobe
       (scale 0.28 -> 1.0, opacity 0 -> 1).
       ══════════════════════════════════════════════════════════════════════ */
    readonly property point bellSatelliteScreenPos: {
        if (!lobeAlerts) return Qt.point(root.width / 2, root.height / 2)
        // Hub center coordinates on root screen
        const hubX = root.width / 2
        const hubY = (root.height / 2) + hubCenter.anchors.verticalCenterOffset
        // Lobe rotation
        const lobeDeg = lobeAlerts.rotation
        const lobeRad = lobeDeg * (Math.PI / 180.0)
        // Bell satellite is index 0 (angle: -57°)
        const satRad = -57.0 * (Math.PI / 180.0)
        const satR = 64.0
        // Satellite coordinates in lobe's local frame
        const localX = lobeAlerts.orbitalRadius + (satR * Math.cos(satRad))
        const localY = satR * Math.sin(satRad)
        // Rotate by lobe angle
        const worldX = hubX + (localX * Math.cos(lobeRad) - localY * Math.sin(lobeRad))
        const worldY = hubY + (localX * Math.sin(lobeRad) + localY * Math.cos(lobeRad))
        return Qt.point(worldX, worldY)
    }

    NotificationPanel {
        id: notifPanel
        z: 90
        open: root.notifPanelOpen && root.hubOpen && !root.isClosingHub
        visible: opacity > 0.005

        property real panelProgress: open ? 1.0 : 0.0
        Behavior on panelProgress {
            NumberAnimation {
                duration: 320
                easing.type: Easing.OutBack
                easing.overshoot: 1.15
            }
        }

        opacity: panelProgress

        // Placement: Placed to the LEFT of Nucleus (right edge 176px left of Nucleus center, top = Math.max(nucleusY - 225, 24))
        readonly property real nucleusX: root.width / 2
        readonly property real nucleusY: (root.height / 2) + hubCenter.anchors.verticalCenterOffset
        readonly property real targetRightX: nucleusX - 176
        readonly property real computedX: {
            if (targetRightX - width < 24) {
                // If near left edge, flip to right of Nucleus
                return Math.min(root.width - width - 24, nucleusX + 176)
            }
            return Math.max(24, targetRightX - width)
        }
        readonly property real computedY: Math.max(24, Math.min(root.height - height - 24, nucleusY - 225))

        x: computedX
        y: computedY

        // Blooms from Second Bell sub-lobe (scale 0.28 -> 1.0)
        transform: Scale {
            origin.x: Math.max(0, Math.min(notifPanel.width, root.bellSatelliteScreenPos.x - notifPanel.x))
            origin.y: Math.max(0, Math.min(notifPanel.height, root.bellSatelliteScreenPos.y - notifPanel.y))
            xScale: 0.28 + (0.72 * notifPanel.panelProgress)
            yScale: 0.28 + (0.72 * notifPanel.panelProgress)
        }

        onCloseRequested: {
            root.notifPanelOpen = false
        }
    }

    Component { id: compLiquidHalo; LiquidHalo {} }
            component NucleusOrbitalLobe: Item {
    property var root: null; property var connectivityPicker: null; property var controlRing: null
                id: lobeItem
                property string lobeId: ""
                property real targetAngle: 0
                property real orbitalRadius: 155
                property real baseScale: 1.0
                property color lobeColor: root.colTeal
                property string iconGlyph: ""
                property string lobeTitle: ""
                property int staggerDelay: 0
                property int retractDelay: 0

                Behavior on orbitalRadius { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                Behavior on targetAngle { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }

                // Gentle organic quantum idle float (continuous 60fps harmonic, zero pause/restart)
                property int idleDuration: 5400
                property int idlePhaseDelay: 0
                readonly property real idleAngleOffset: (!root.isClosingHub && !lobeItem.isThisFocused && (root.activeMode === "hub" || root.activeMode === ""))
                    ? (1.4 * Math.sin(root.continuousPhase * 0.75 + (lobeItem.idlePhaseDelay / 5400.0) * 6.28318))
                    : 0.0
                readonly property real idleDistOffset: (!root.isClosingHub && !lobeItem.isThisFocused && (root.activeMode === "hub" || root.activeMode === ""))
                    ? (2.5 * Math.cos(root.continuousPhase * 0.75 + (lobeItem.idlePhaseDelay / 5400.0) * 6.28318))
                    : 0.0

                // Alerts Lobe remains in its natural orbit position (no jumping away from cursor)
                readonly property bool isThisAlerts: lobeItem.lobeId === "alerts"
                readonly property bool isAlertsFocused: root.focusedLobe === "alerts"
                readonly property real alertShiftX: 0
                readonly property real alertShiftY: 0

                property real animAlertX: 0
                property real animAlertY: 0

                // Origin is at center of hub, with gentle radial displacement + alert shift
                readonly property real idleRad: targetAngle * (Math.PI / 180.0)
                x: ((isThisFocused || root.isClosingHub) ? 0 : (idleDistOffset * Math.cos(idleRad))) + animAlertX
                y: ((isThisFocused || root.isClosingHub) ? 0 : (idleDistOffset * Math.sin(idleRad))) + animAlertY
                width: 1
                height: 1
                transformOrigin: Item.TopLeft

                // Geometry
                readonly property bool isThisFocused: root.focusedLobe === lobeItem.lobeId
                readonly property bool isAnyFocused: root.focusedLobe !== ""

                // Dynamic Scale & Opacity:
                // Keep Alert Lobe identical in scale to other lobes when focused
                readonly property real targetScale: isThisFocused
                    ? 0.92
                    : (isAnyFocused ? (baseScale * 0.45) : baseScale)
                readonly property real targetAlpha: isThisFocused
                    ? 1.0
                    : (isAnyFocused ? 0.35 : 1.0)

                property real focusScale: targetScale
                Behavior on focusScale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                property real focusAlpha: targetAlpha
                Behavior on focusAlpha { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                property real bloomAnim: 0.0

                Connections {
                    target: root
                    function onHubOpenChanged() {
                        if (root.hubOpen && !root.isClosingHub && root.activeMode === "hub") {
                            lobeRetractSeq.stop()
                            lobeBloomSeq.restart()
                        }
                    }
                    function onIsClosingHubChanged() {
                        if (root.isClosingHub) {
                            lobeBloomSeq.stop()
                            lobeRetractSeq.restart()
                        } else if (root.hubOpen && root.activeMode === "hub") {
                            lobeRetractSeq.stop()
                            lobeBloomSeq.restart()
                        }
                    }
                    function onActiveModeChanged() {
                        if (root.hubOpen && !root.isClosingHub && root.activeMode === "hub") {
                            lobeRetractSeq.stop()
                            lobeBloomSeq.restart()
                        } else if (root.activeMode !== "hub") {
                            lobeBloomSeq.stop()
                            lobeRetractSeq.restart()
                        }
                    }
                }

                // Dynamic distance: on opening and closing, the satellites physically travel between the central nucleus and orbit
                readonly property real currentRadius: lobeItem.orbitalRadius * bloomAnim

                SequentialAnimation {
                    id: lobeRetractSeq
                    PauseAnimation { duration: lobeItem.retractDelay }
                    NumberAnimation {
                        target: lobeItem
                        property: "bloomAnim"
                        to: 0.0
                        duration: 250
                        easing.type: Easing.InCubic
                    }
                }

                SequentialAnimation {
                    id: lobeBloomSeq
                    running: root.hubOpen && !root.isClosingHub && root.activeMode === "hub"
                    PauseAnimation { duration: lobeItem.staggerDelay }
                    NumberAnimation {
                        target: lobeItem
                        property: "bloomAnim"
                        from: 0.0
                        to: 1.0
                        duration: 360
                        easing.type: Easing.OutCubic
                    }
                }

                rotation: targetAngle + (isThisFocused ? 0.0 : idleAngleOffset)
                scale: focusScale * (0.68 + 0.32 * bloomAnim)
                opacity: focusAlpha * (bloomAnim > 0.04 ? 1.0 : (bloomAnim * 25.0))

                property int hoveredSatellitesCount: 0
                readonly property bool isClusterHovered: lobeMouse.containsMouse || bridgeMouse.containsMouse || (hoveredSatellitesCount > 0)

                Timer {
                    id: unfocusDebounceTimer
                    interval: 420
                    repeat: false
                    onTriggered: {
                        if (lobeItem.lobeId === "alerts" && root.notifPanelOpen) {
                            return
                        }
                        if (!lobeItem.isClusterHovered && root.focusedLobe === lobeItem.lobeId && (root.activeMode === "hub" || root.activeMode === "")) {
                            root.focusedLobe = ""
                        }
                    }
                }

                Connections {
                    target: root
                    function onFocusedLobeChanged() {
                        if (root.focusedLobe !== lobeItem.lobeId) {
                            lobeItem.hoveredSatellitesCount = 0
                            unfocusDebounceTimer.stop()
                        }
                    }
                    function onHubOpenChanged() {
                        if (!root.hubOpen) {
                            lobeItem.hoveredSatellitesCount = 0
                            unfocusDebounceTimer.stop()
                        }
                    }
                }

                // ── Hit bridge keeping hover active when traversing between lobe button and satellites ──
                Item {
                    id: lobeHitBridge
                    x: lobeItem.currentRadius - 35
                    y: -85
                    width: 135
                    height: 170
                    visible: lobeItem.isThisFocused
                    z: -1
                    MouseArea {
                        id: bridgeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: {
                            lobeItem.hoveredSatellitesCount++
                            unfocusDebounceTimer.stop()
                        }
                        onExited: {
                            lobeItem.hoveredSatellitesCount = Math.max(0, lobeItem.hoveredSatellitesCount - 1)
                            if (lobeItem.hoveredSatellitesCount === 0 && !lobeMouse.containsMouse) {
                                unfocusDebounceTimer.restart()
                            }
                        }
                        onPressed: (mouse) => { mouse.accepted = true }
                        onReleased: (mouse) => { mouse.accepted = true }
                        onClicked: (mouse) => { mouse.accepted = true }
                    }
                }

                // ── 48px Standalone Round Icon Button at dynamic orbitalRadius ──
                Item {
                    id: lobeTipButton
                    readonly property real btnSize: 48
                    x: lobeItem.currentRadius - (btnSize / 2)
                    y: -(btnSize / 2)
                    width: btnSize
                    height: btnSize

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: lobeMouse.containsMouse 
                               ? Qt.rgba(lobeItem.lobeColor.r, lobeItem.lobeColor.g, lobeItem.lobeColor.b, 0.40) 
                               : (lobeItem.isThisFocused 
                                  ? Qt.rgba(lobeItem.lobeColor.r, lobeItem.lobeColor.g, lobeItem.lobeColor.b, 0.30)
                                  : Qt.rgba(root.colBgDark.r, root.colBgDark.g, root.colBgDark.b, 0.92))
                        border.color: lobeItem.lobeColor
                        border.width: 2.0
                        scale: lobeMouse.containsMouse ? 1.08 : 1.0
                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                        UiAtoms.MonolineIcon {
                            anchors.centerIn: parent
                            name: lobeItem.iconGlyph
                            size: 22
                            strokeColor: lobeMouse.containsMouse || lobeItem.isThisFocused ? "#ffffff" : lobeItem.lobeColor
                            strokeWidth: 1.75
                            rotation: -lobeItem.rotation
                        }

                        // Alerts Lobe Unread Count Badge (top-right, coral #f2705f, 2px dark border, bump scale 1 -> 1.6 -> 1 over 500ms)
                        Rectangle {
                            id: notifBadgeItem
                            visible: lobeItem.lobeId === "alerts" && CarbonCore.notificationService.unreadCount > 0
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: -4
                            anchors.rightMargin: -4
                            width: Math.max(18, badgeText.implicitWidth + 8)
                            height: 18
                            radius: 9
                            color: CarbonCore.theme.accent
                            border.color: root.colBgDark
                            border.width: 2.0
                            rotation: -lobeItem.rotation

                            property real badgeBump: 1.0
                            scale: badgeBump
                            transformOrigin: Item.Center

                            SequentialAnimation {
                                id: notifBadgeBumpAnim
                                NumberAnimation { target: notifBadgeItem; property: "badgeBump"; to: 1.6; duration: 200; easing.type: Easing.OutBack }
                                NumberAnimation { target: notifBadgeItem; property: "badgeBump"; to: 1.0; duration: 300; easing.type: Easing.OutCubic }
                            }

                            Connections {
                                target: CarbonCore.notificationService
                                function onUnreadCountChanged() {
                                    if (CarbonCore.notificationService.unreadCount > 0 && lobeItem.lobeId === "alerts") {
                                        notifBadgeBumpAnim.restart()
                                    }
                                }
                            }

                            Text {
                                id: badgeText
                                anchors.centerIn: parent
                                text: CarbonCore.notificationService.unreadCount > 9 ? "9+" : String(CarbonCore.notificationService.unreadCount)
                                font.family: "Valley Sans"
                                font.pixelSize: 10
                                font.bold: true
                                color: CarbonCore.theme.accentFg
                            }
                        }

                        // Alerts Lobe DND Moon Mark (bottom-left, lavender #c9d0ff on dark circle)
                        Rectangle {
                            visible: lobeItem.lobeId === "alerts" && CarbonCore.notificationService.dnd
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.bottomMargin: -3
                            anchors.leftMargin: -3
                            width: 16
                            height: 16
                            radius: 8
                            color: root.colBgDark
                            border.color: "#c9d0ff"
                            border.width: 1.5
                            rotation: -lobeItem.rotation

                            UiAtoms.MonolineIcon {
                                anchors.centerIn: parent
                                name: "moon"
                                size: 10
                                strokeColor: "#c9d0ff"
                                strokeWidth: 1.5
                            }
                        }
                    }

                    MouseArea {
                        id: lobeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            unfocusDebounceTimer.stop()
                            if (root.hubOpen && !root.isClosingHub && (root.activeMode === "hub" || root.activeMode === "")) {
                                root.focusedLobe = lobeItem.lobeId
                            }
                        }
                        onExited: {
                            if (lobeItem.hoveredSatellitesCount === 0) {
                                unfocusDebounceTimer.restart()
                            }
                        }
                        onClicked: {
                            if (!root.isClosingHub) {
                                root.focusLobe(lobeItem.lobeId)
                            }
                        }
                    }
                }

                /* ══════════════════════════════════════════════════════════════
                   PHASE 3: Satellites around tip when focused
                   Smooth blooming OutBack spring blossom animation
                   ══════════════════════════════════════════════════════════════ */
                Item {
                    id: satellitesContainer
                    x: lobeItem.currentRadius
                    y: 0
                    visible: opacity > 0.005
                    opacity: lobeItem.isThisFocused ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                    Repeater {
                        model: lobeItem.satelliteModel
                        delegate: Item {
                            id: satDelegateItem
                            required property int index
                            required property var modelData

                            // Symmetrical 4-node arc (38° spacing, 64px radius: centers ~41.7px apart for 38px nodes -> no overlap)
                            readonly property var satAngles: [-57, -19, 19, 57]
                            readonly property real relDeg: (index < satAngles.length) ? satAngles[index] : 0
                            readonly property real relRad: relDeg * (Math.PI / 180.0)
                            readonly property real satRadius: 64

                            property real satPop: lobeItem.isThisFocused ? 1.0 : 0.0
                            Behavior on satPop {
                                NumberAnimation {
                                    duration: 280
                                    easing.type: Easing.OutCubic
                                }
                            }

                            readonly property real subLobeSize: 38

                            // Radial position smoothly blooms outward with fluid spring
                            x: (satRadius * Math.cos(relRad) * satPop) - width / 2
                            y: (satRadius * Math.sin(relRad) * satPop) - height / 2
                            width: subLobeSize
                            height: subLobeSize
                            visible: (modelData.visible !== undefined) ? modelData.visible : true
                            scale: 0.35 + 0.65 * satPop
                            opacity: Math.min(1.0, satPop * 1.5)

                            // Circular Satellite Button
                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: {
                                    if (modelData.customBg !== undefined) return modelData.customBg
                                    if (modelData.isActive) return Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.45)
                                    if (satMouse.containsMouse) return Qt.rgba(CarbonCore.theme.surface.r, CarbonCore.theme.surface.g, CarbonCore.theme.surface.b, 0.95)
                                    return Qt.rgba(CarbonCore.theme.surface.r, CarbonCore.theme.surface.g, CarbonCore.theme.surface.b, 0.78)
                                }
                                border.color: {
                                    if (modelData.customBorder !== undefined) return modelData.customBorder
                                    if (modelData.isActive || satMouse.containsMouse) return CarbonCore.theme.primary
                                    return Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.42)
                                }
                                border.width: (modelData.customBorderWidth !== undefined) ? modelData.customBorderWidth : 1.5
                                scale: satMouse.containsMouse ? 1.12 : 1.0
                                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                                // Soft outer glow/ring when satellite has active ring (e.g. open panel)
                                Rectangle {
                                    visible: modelData.hasRing === true
                                    anchors.centerIn: parent
                                    width: parent.width + 8
                                    height: parent.height + 8
                                    radius: width / 2
                                    color: "transparent"
                                    border.color: Qt.rgba(1, 1, 1, 0.35)
                                    border.width: 1.5
                                }

                                UiAtoms.MonolineIcon {
                                    anchors.centerIn: parent
                                    name: modelData.icon || ""
                                    size: 19
                                    strokeColor: {
                                        if (modelData.customColor !== undefined) return modelData.customColor
                                        if (modelData.isActive || satMouse.containsMouse) return "#ffffff"
                                        return Qt.lighter(CarbonCore.theme.primary, 1.35)
                                    }
                                    strokeWidth: 1.75
                                    rotation: -lobeItem.rotation
                                }

                                // Unread notification dot indicator (vibrant solid red circle, no numbers)
                                Item {
                                    anchors.centerIn: parent
                                    width: parent.width
                                    height: parent.height
                                    rotation: -lobeItem.rotation
                                    visible: modelData.badgeCount !== undefined && modelData.badgeCount > 0

                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.topMargin: 2
                                        anchors.rightMargin: 2
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: "#ff2222"
                                        border.width: 1
                                        border.color: Qt.rgba(0, 0, 0, 0.45)
                                    }
                                }

                                MouseArea {
                                    id: satMouse
                                    anchors.centerIn: parent
                                    width: 44
                                    height: 44
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        lobeItem.hoveredSatellitesCount++
                                        unfocusDebounceTimer.stop()
                                    }
                                    onExited: {
                                        lobeItem.hoveredSatellitesCount = Math.max(0, lobeItem.hoveredSatellitesCount - 1)
                                        if (lobeItem.hoveredSatellitesCount === 0 && !lobeMouse.containsMouse && !bridgeMouse.containsMouse) {
                                            unfocusDebounceTimer.restart()
                                        }
                                    }
                                    onClicked: {
                                        modelData.action()
                                    }
                                }
                            }
                        }
                    }
                }

                // Placeholder property overridden per lobe instance
                property var satelliteModel: []
            }
    // === modules/ConnectivityOrbitPicker.qml ===
    /**
     * ConnectivityOrbitPicker.qml
     *
     * Nucleus Hub Attached Wi-Fi & Bluetooth Picker.
     * - Sits directly below the nucleus on a horizontal layout
     * - Two tabs at (-84px, 0) and (+84px, 0) on the nucleus line
     * - Live captured satellite start/end positions preserving full randomness
     * - Horizontal carousel row at y = +104px (selected radius 36, neighbors shrinking & fading)
     * - Details & action rows with primary pill, 2-step Forget ("Sure?"), and status
     * - Password pill with masked/plain text, blinking caret, eye toggle, submit arrow, stdin piping
     * - Bluetooth BlueZ passkey agent confirmation
     * - Dual-orb scanning indicator around nucleus or selected item
     * - Hub slide-up when near screen bottom
     * - Smooth cubic easing, zero wobble, nothing animates at rest, nothing runs while closed
     */
    component ConnectivityOrbitPicker: Item {
        id: root

        /* ── Mode & State Machine ── */
        // pickerMode: "none" | "wifi" | "bluetooth"
        property string pickerMode: "none"
        // state: "list" | "pass" | "busy" | "passkey"
        property string state: "list"
        property bool standaloneMode: false

        readonly property bool isOpen: root.pickerMode === "wifi" || root.pickerMode === "bluetooth"
        readonly property bool reducedMotion: Boolean(CarbonCore.theme.reducedMotion)

        signal backRequested()

        /* ── Captured Satellite Positions (From Lobe Connect) ── */
        property real capturedWifiX: -84
        property real capturedWifiY: -84
        property real capturedBtX: 84
        property real capturedBtY: -84

        /* ── Open / Close Transition Progress (0.0 .. 1.0) ── */
        property real transitionProgress: 0.0

        NumberAnimation {
            id: openAnim
            target: root
            property: "transitionProgress"
            from: 0.0
            to: 1.0
            duration: root.reducedMotion ? 0 : 450
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: closeAnim
            target: root
            property: "transitionProgress"
            from: 1.0
            to: 0.0
            duration: root.reducedMotion ? 0 : 400
            easing.type: Easing.OutCubic
            onFinished: {
                root.pickerMode = "none"
                root.state = "list"
                root.backRequested()
            }
        }

        /* ── Selection & Scrolling ── */
        property int selectedIndex: 0
        property real scrollOffset: 0.0
        property bool isDragging: false
        property real dragStartX: 0.0
        property real dragStartOffset: 0.0

        Behavior on scrollOffset {
            enabled: !root.isDragging && !root.reducedMotion
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        Timer {
            id: snapTimer
            interval: 160
            repeat: false
            onTriggered: {
                const listLen = root.pickerMode === "bluetooth" ? root.btList.length : root.wifiList.length
                if (listLen > 0) {
                    root.selectedIndex = Math.max(0, Math.min(listLen - 1, Math.round(root.scrollOffset)))
                    root.scrollOffset = root.selectedIndex
                }
            }
        }

        /* ── Two-Step Forget State ── */
        property bool forgetPending: false
        Timer {
            id: forgetResetTimer
            interval: 2500
            onTriggered: root.forgetPending = false
        }

        /* ── Status Messages ── */
        property string statusText: ""
        property bool isStatusError: false
        property real wrongPasswordFlash: 0.0

        Behavior on wrongPasswordFlash {
            NumberAnimation { duration: 800; easing.type: Easing.OutCubic }
        }

        /* ── Success Pulse Ring ── */
        property real successPulseScale: 1.0
        property real successPulseAlpha: 0.0

        ParallelAnimation {
            id: successPulseAnim
            NumberAnimation {
                target: root
                property: "successPulseScale"
                from: 1.0
                to: 2.11 // 36px * 2.11 ~ 76px
                duration: root.reducedMotion ? 0 : 700
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: root
                property: "successPulseAlpha"
                from: 0.85
                to: 0.0
                duration: root.reducedMotion ? 0 : 700
                easing.type: Easing.OutCubic
            }
        }

        /* ── Dual-Orb Rotation Scanning Animation ── */
        property bool scanAnimRunning: false
        property real scanOrbAngle: 0.0

        Timer {
            id: scanOrbTimer
            interval: 16
            running: root.isOpen && (root.scanAnimRunning || root.state === "busy")
            repeat: true
            onTriggered: {
                root.scanOrbAngle = (root.scanOrbAngle + 0.005 * 16.0) % (2.0 * Math.PI)
            }
        }

        Timer {
            id: initialScanTimer
            interval: 3000
            onTriggered: {
                if (!root.wifiScanning && !root.btScanning) root.scanAnimRunning = false
            }
        }

        Timer {
            id: manualScanTimer
            interval: 2500
            onTriggered: {
                if (!root.wifiScanning && !root.btScanning) root.scanAnimRunning = false
            }
        }

        /* ── Password Entry State ── */
        property string passwordInput: ""
        property bool showPassword: false
        property bool caretVisible: true

        Timer {
            id: caretBlinkTimer
            interval: 500
            running: root.state === "pass"
            repeat: true
            onTriggered: root.caretVisible = !root.caretVisible
        }

        /* ── Bluetooth Passkey Confirmation State ── */
        property string pendingPasskey: ""
        property string pendingMac: ""
        property string pendingDevName: ""

        /* ── Data Models ── */
        property var wifiList: []
        property var btList: []
        property bool wifiScanning: false
        property bool btScanning: false
        property bool btAdapterAvailable: true
        property bool btPowered: true

        readonly property var currentItem: {
            if (root.pickerMode === "bluetooth") {
                if (root.selectedIndex >= 0 && root.selectedIndex < root.btList.length) {
                    return root.btList[root.selectedIndex]
                }
            } else {
                if (root.selectedIndex >= 0 && root.selectedIndex < root.wifiList.length) {
                    return root.wifiList[root.selectedIndex]
                }
            }
            return null
        }

        /* ── Public Control API ── */
        function openWifi() {
            root.pickerMode = "wifi"
            root.state = "list"
            root.selectedIndex = 0
            root.scrollOffset = 0.0
            root.statusText = ""
            root.isStatusError = false
            root.forgetPending = false
            root.scanAnimRunning = true
            initialScanTimer.restart()
            openAnim.restart()
            root.fetchSavedNetworks()
            root.rescanWifi()
        }

        function openBluetooth() {
            root.pickerMode = "bluetooth"
            root.state = "list"
            root.selectedIndex = 0
            root.scrollOffset = 0.0
            root.statusText = ""
            root.isStatusError = false
            root.forgetPending = false
            root.scanAnimRunning = true
            initialScanTimer.restart()
            openAnim.restart()
            startBtBackend()
        }

        function rescanBluetooth() {
            root.scanAnimRunning = true
            if (btBackendProc.running) {
                try {
                    btBackendProc.write(JSON.stringify({ action: "power_on" }) + "\n")
                } catch (e) {}
            } else {
                startBtBackend()
            }
            manualScanTimer.restart()
        }

        function goBack() {
            if (root.state === "pass" || root.state === "passkey") {
                root.state = "list"
                root.passwordInput = ""
                root.statusText = ""
                return
            }
            closePicker()
        }

        function resetPicker() {
            openAnim.stop()
            closeAnim.stop()
            stopBtBackend()
            transitionProgress = 0.0
            pickerMode = "none"
            state = "list"
            scanAnimRunning = false
        }

        function closePicker() {
            stopBtBackend()
            closeAnim.restart()
        }

        function switchTab(mode) {
            if (root.pickerMode === mode) return
            root.pickerMode = mode
            root.state = "list"
            root.selectedIndex = 0
            root.scrollOffset = 0.0
            root.statusText = ""
            root.isStatusError = false
            root.forgetPending = false
            if (mode === "bluetooth") {
                startBtBackend()
            } else {
                stopBtBackend()
                root.rescanWifi()
            }
        }

        /* ── Wi-Fi Backend via nmcli & carbon-wifi.py ── */
        property var savedConnections: []

        Process {
            id: savedWifiProc
            command: ["nmcli", "-t", "-f", "NAME", "connection", "show"]
            running: false
            stdout: StdioCollector {
                id: savedWifiCol
                waitForEnd: true
            }
            onExited: {
                const raw = String(savedWifiCol.text || "").trim()
                if (!raw) {
                    root.savedConnections = []
                    return
                }
                const lines = raw.split("\n")
                const saved = []
                for (let i = 0; i < lines.length; i++) {
                    const s = lines[i].trim()
                    if (s.length > 0 && s !== "lo" && s !== "Wired connection 1") {
                        saved.push(s)
                    }
                }
                root.savedConnections = saved
                root.rescanWifi()
            }
        }

        function fetchSavedNetworks() {
            savedWifiProc.running = false
            savedWifiProc.running = true
        }

        function parseWifiScanOutput(raw) {
            if (!raw) return
            const lines = raw.split("\n")
            const seen = {}
            const list = []

            for (let i = 0; i < lines.length; i++) {
                const parts = lines[i].split(":")
                if (parts.length >= 3) {
                    const inUse = (parts[0].trim() === "*")
                    const ssid = parts[1].trim()
                    const signal = parseInt(parts[2].trim(), 10) || 0
                    const security = parts.length >= 4 ? parts.slice(3).join(":").trim() : ""

                    if (ssid.length > 0 && !seen[ssid]) {
                        seen[ssid] = true
                        const isSaved = root.savedConnections.indexOf(ssid) !== -1
                        list.push({
                            ssid: ssid,
                            name: ssid,
                            signal: signal,
                            security: security,
                            connected: inUse,
                            saved: isSaved,
                            deviceType: "wifi"
                        })
                    }
                }
            }

            // Sort: connected first, then saved, then by signal descending
            list.sort((a, b) => {
                if (a.connected && !b.connected) return -1
                if (!a.connected && b.connected) return 1
                if (a.saved && !b.saved) return -1
                if (!a.saved && b.saved) return 1
                return b.signal - a.signal
            })

            root.wifiList = list
            if (root.selectedIndex >= list.length) {
                root.selectedIndex = Math.max(0, list.length - 1)
                root.scrollOffset = root.selectedIndex
            }
        }

        Process {
            id: wifiCachedProc
            command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "no"]
            running: false
            stdout: StdioCollector {
                id: wifiCachedCol
                waitForEnd: true
            }
            onExited: {
                root.parseWifiScanOutput(String(wifiCachedCol.text || "").trim())
            }
        }

        Process {
            id: wifiScanProc
            command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "yes"]
            running: false
            stdout: StdioCollector {
                id: wifiScanCol
                waitForEnd: true
            }
            onExited: {
                root.wifiScanning = false
                root.scanAnimRunning = false
                root.parseWifiScanOutput(String(wifiScanCol.text || "").trim())
            }
        }

        function rescanWifi() {
            wifiCachedProc.running = false
            wifiCachedProc.running = true
            if (wifiScanProc.running) return
            root.wifiScanning = true
            wifiScanProc.running = false
            wifiScanProc.running = true
        }

        /* Python Helper Process for Stdin Password & BlueZ Backend */
        Process {
            id: wifiActionProc
            command: ["python3", Quickshell.env("HOME") + "/carbon-shell/quickshell/carbon/scripts/carbon-wifi.py"]
            running: false
            stdout: SplitParser {
                onRead: (line) => {
                    const s = line.trim()
                    if (!s) return
                    try {
                        const data = JSON.parse(s)
                        if (data.event === "result") {
                            root.handleWifiResult(data)
                        }
                    } catch (e) {}
                }
            }
        }

        function ensureWifiActionProc() {
            if (!wifiActionProc.running) wifiActionProc.running = true
        }

        function handleWifiResult(data) {
            if (data.action === "connect") {
                if (data.status === "success") {
                    root.state = "list"
                    root.statusText = "connected - " + data.ssid
                    root.isStatusError = false
                    successPulseAnim.restart()
                    root.fetchSavedNetworks()
                } else {
                    if (data.error === "wrong_password") {
                        root.wrongPasswordFlash = 1.0
                        root.statusText = "wrong password, try again"
                        root.isStatusError = true
                        root.passwordInput = ""
                        flashTimer.restart()
                    } else if (data.error === "network_not_found") {
                        root.state = "list"
                        root.statusText = "network not found"
                        root.isStatusError = true
                    } else if (data.error === "no_response") {
                        root.state = "list"
                        root.statusText = "no response"
                        root.isStatusError = true
                    } else {
                        root.state = "list"
                        root.statusText = "connection failed"
                        root.isStatusError = true
                    }
                }
            } else if (data.action === "disconnect" || data.action === "forget") {
                root.state = "list"
                root.statusText = ""
                root.fetchSavedNetworks()
            }
        }

        Timer {
            id: flashTimer
            interval: 800
            onTriggered: root.wrongPasswordFlash = 0.0
        }

        /* ── Bluetooth Backend via carbon-bluetooth.py ── */
        Process {
            id: btBackendProc
            command: ["python3", Quickshell.env("HOME") + "/carbon-shell/quickshell/carbon/scripts/carbon-bluetooth.py"]
            running: false
            stdout: SplitParser {
                onRead: (line) => {
                    const s = line.trim()
                    if (!s) return
                    try {
                        const data = JSON.parse(s)
                        root.handleBtEvent(data)
                    } catch (e) {}
                }
            }
        }

        function startBtBackend() {
            if (!btBackendProc.running) btBackendProc.running = true
        }

        function stopBtBackend() {
            if (btBackendProc.running) {
                try {
                    btBackendProc.write(JSON.stringify({ action: "stop" }) + "\n")
                } catch (e) {}
                btBackendProc.running = false
            }
        }

        function handleBtEvent(data) {
            if (data.type === "devices") {
                const rawList = data.list || []
                // Order: connected, then paired, then nearby by RSSI
                rawList.sort((a, b) => {
                    if (a.connected && !b.connected) return -1
                    if (!a.connected && b.connected) return 1
                    if (a.paired && !b.paired) return -1
                    if (!a.paired && b.paired) return 1
                    return (b.rssi || -999) - (a.rssi || -999)
                })
                root.btList = rawList
                if (root.selectedIndex >= rawList.length) {
                    root.selectedIndex = Math.max(0, rawList.length - 1)
                    root.scrollOffset = root.selectedIndex
                }
            } else if (data.type === "adapter_state") {
                root.btAdapterAvailable = Boolean(data.available)
                root.btPowered = Boolean(data.powered)
                if (!root.btPowered) {
                    root.statusText = "bluetooth off"
                }
            } else if (data.type === "scan_state") {
                root.btScanning = Boolean(data.scanning)
                if (!root.btScanning) root.scanAnimRunning = false
            } else if (data.type === "passkey_request") {
                root.pendingMac = data.mac || ""
                root.pendingDevName = data.name || ""
                root.pendingPasskey = String(data.passkey || "")
                root.state = "passkey"
                root.statusText = "does this code match the device?"
                root.isStatusError = false
            } else if (data.type === "action_result") {
                if (data.success) {
                    root.state = "list"
                    root.statusText = ""
                    root.isStatusError = false
                    if (data.action === "connect" || data.action === "pair") {
                        successPulseAnim.restart()
                    }
                } else {
                    root.state = "list"
                    root.statusText = (data.error && data.error.includes("reject"))
                        ? ("pairing rejected by " + (root.pendingDevName || "device"))
                        : (data.error || "action failed")
                    root.isStatusError = true
                }
            }
        }

        /* ── Action Executors ── */
        function runPrimaryAction() {
            if (!root.currentItem) return

            if (root.pickerMode === "wifi") {
                const item = root.currentItem
                if (item.connected) {
                    // Disconnect
                    root.state = "busy"
                    root.statusText = "disconnecting…"
                    ensureWifiActionProc()
                    wifiActionProc.write(JSON.stringify({ action: "disconnect", ssid: item.ssid }) + "\n")
                } else if (item.saved) {
                    // Saved connect
                    root.state = "busy"
                    root.statusText = "connecting to " + item.ssid + "…"
                    ensureWifiActionProc()
                    wifiActionProc.write(JSON.stringify({ action: "connect", ssid: item.ssid, is_saved: true }) + "\n")
                } else if (!item.security || item.security.length === 0) {
                    // Open network connect
                    root.state = "busy"
                    root.statusText = "connecting to " + item.ssid + "…"
                    ensureWifiActionProc()
                    wifiActionProc.write(JSON.stringify({ action: "connect", ssid: item.ssid, is_saved: false }) + "\n")
                } else if (item.security.includes("802.1X") || item.security.includes("Enterprise")) {
                    root.statusText = "needs a system dialog"
                    ensureWifiActionProc()
                    wifiActionProc.write(JSON.stringify({ action: "launch_editor" }) + "\n")
                } else {
                    // Secured new network -> open password pill
                    root.state = "pass"
                    root.passwordInput = ""
                    root.statusText = ""
                    root.isStatusError = false
                }
            } else {
                // Bluetooth
                if (!root.btPowered) {
                    if (btBackendProc.running) {
                        btBackendProc.write(JSON.stringify({ action: "power_on" }) + "\n")
                    }
                    return
                }
                const item = root.currentItem
                root.state = "busy"
                if (item.connected) {
                    root.statusText = "disconnecting…"
                    btBackendProc.write(JSON.stringify({ action: "disconnect", mac: item.mac }) + "\n")
                } else if (item.paired) {
                    root.statusText = "connecting to " + item.name + "…"
                    btBackendProc.write(JSON.stringify({ action: "connect", mac: item.mac }) + "\n")
                } else {
                    root.statusText = "pairing with " + item.name + "…"
                    btBackendProc.write(JSON.stringify({ action: "pair", mac: item.mac }) + "\n")
                }
            }
        }

        function runForgetAction() {
            if (!root.currentItem) return
            if (root.pickerMode === "wifi") {
                const item = root.currentItem
                ensureWifiActionProc()
                wifiActionProc.write(JSON.stringify({ action: "forget", ssid: item.ssid }) + "\n")
            } else {
                const item = root.currentItem
                if (btBackendProc.running) {
                    btBackendProc.write(JSON.stringify({ action: "forget", mac: item.mac }) + "\n")
                }
            }
        }

        function submitPassword() {
            if (!root.currentItem || root.passwordInput.length === 0) return
            root.state = "busy"
            root.statusText = "connecting to " + root.currentItem.ssid + "…"
            ensureWifiActionProc()
            wifiActionProc.write(JSON.stringify({
                action: "connect",
                ssid: root.currentItem.ssid,
                password: root.passwordInput,
                is_saved: false
            }) + "\n")
        }

        /* ══════════════════════════════════════════════════════════════════════
           KEYBOARD FOCUS & EVENT ROUTING
           ══════════════════════════════════════════════════════════════════════ */
        Item {
            id: keyboardHandler
            anchors.fill: parent
            focus: root.isOpen

            Keys.onPressed: (event) => {
                if (!root.isOpen) return

                // 1. Password state keyboard handler
                if (root.state === "pass") {
                    if (event.key === Qt.Key_Escape) {
                        root.state = "list"
                        root.passwordInput = ""
                        event.accepted = true
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.submitPassword()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Backspace) {
                        if (root.passwordInput.length > 0) {
                            root.passwordInput = root.passwordInput.substring(0, root.passwordInput.length - 1)
                        }
                        event.accepted = true
                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
                        Quickshell.execDetached(["sh", "-c", "wl-paste -n > /tmp/carbon_paste_tmp.txt && python3 -c 'import sys; v=open(\"/tmp/carbon_paste_tmp.txt\").read().strip(); print(v)'"])
                        event.accepted = true
                    } else if (event.text && event.text.length > 0 && event.text.charCodeAt(0) >= 32) {
                        root.passwordInput += event.text
                        event.accepted = true
                    }
                    return
                }

                // 2. Bluetooth Passkey state
                if (root.state === "passkey") {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (btBackendProc.running) btBackendProc.write(JSON.stringify({ action: "confirm_passkey" }) + "\n")
                        event.accepted = true
                    } else if (event.key === Qt.Key_Escape) {
                        if (btBackendProc.running) btBackendProc.write(JSON.stringify({ action: "cancel_passkey" }) + "\n")
                        root.state = "list"
                        event.accepted = true
                    }
                    return
                }

                // 3. Normal List state
                if (event.key === Qt.Key_Escape) {
                    root.goBack()
                    event.accepted = true
                } else if (event.key === Qt.Key_Tab) {
                    root.switchTab(root.pickerMode === "wifi" ? "bluetooth" : "wifi")
                    event.accepted = true
                } else if (event.key === Qt.Key_Left) {
                    const listLen = root.pickerMode === "bluetooth" ? root.btList.length : root.wifiList.length
                    if (listLen > 0) {
                        root.selectedIndex = Math.max(0, root.selectedIndex - 1)
                        root.scrollOffset = root.selectedIndex
                    }
                    event.accepted = true
                } else if (event.key === Qt.Key_Right) {
                    const listLen = root.pickerMode === "bluetooth" ? root.btList.length : root.wifiList.length
                    if (listLen > 0) {
                        root.selectedIndex = Math.min(listLen - 1, root.selectedIndex + 1)
                        root.scrollOffset = root.selectedIndex
                    }
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.runPrimaryAction()
                    event.accepted = true
                }
            }
        }

        /* ══════════════════════════════════════════════════════════════════════
           VISUAL LAYOUT (Centered at Nucleus (0, 0))
           ══════════════════════════════════════════════════════════════════════ */
        visible: root.transitionProgress > 0.001

        // ── 0. STANDALONE HEADER & FROSTED SURFACE (When opened from Control Center) ──
        Item {
            id: standaloneHeader
            visible: root.standaloneMode
            anchors.horizontalCenter: parent.horizontalCenter
            y: -178
            width: 360
            height: 32

            RowLayout {
                anchors.fill: parent
                spacing: 8

                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: standaloneBackHov.containsMouse ? (CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10)) : "transparent"
                    border.width: 1
                    border.color: standaloneBackHov.containsMouse ? CarbonCore.theme.accent : Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.3)
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "arrow_back"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 15
                        color: standaloneBackHov.containsMouse ? CarbonCore.theme.accent : CarbonCore.theme.fg
                    }

                    MouseArea {
                        id: standaloneBackHov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.goBack()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: root.pickerMode === "wifi" ? "Wi-Fi Networks" : "Bluetooth Devices"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(11)
                        font.weight: Font.Bold
                        color: CarbonCore.theme.fg
                    }

                    Text {
                        text: root.pickerMode === "wifi"
                              ? (root.wifiScanning ? "Scanning wireless networks…" : (root.wifiList.length + " networks in range"))
                              : (!root.btPowered ? "Bluetooth turned off" : (root.btScanning ? "Scanning nearby devices…" : (root.btList.length + " devices available")))
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(7.5)
                        color: CarbonCore.theme.fgDim
                    }
                }

                /* Pill Tab Switcher: Wi-Fi | BT */
                Rectangle {
                    height: 28
                    radius: 14
                    color: CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
                    border.width: 1
                    border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.25)
                    Layout.preferredWidth: 112

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 2
                        spacing: 2

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 12
                            color: root.pickerMode === "wifi" ? CarbonCore.theme.accent : "transparent"
                            Behavior on color { ColorAnimation { duration: 140 } }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 3
                                Text {
                                    text: "wifi"
                                    font.family: CarbonCore.theme.fontIcon
                                    font.pixelSize: 12
                                    color: root.pickerMode === "wifi" ? (CarbonCore.theme.isDark ? "#101116" : "#ffffff") : CarbonCore.theme.fgDim
                                }
                                Text {
                                    text: "Wi-Fi"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: CarbonCore.theme.fontPx(7)
                                    font.weight: root.pickerMode === "wifi" ? Font.Bold : Font.Normal
                                    color: root.pickerMode === "wifi" ? (CarbonCore.theme.isDark ? "#101116" : "#ffffff") : CarbonCore.theme.fgDim
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchTab("wifi")
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 12
                            color: root.pickerMode === "bluetooth" ? CarbonCore.theme.accent : "transparent"
                            Behavior on color { ColorAnimation { duration: 140 } }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 3
                                Text {
                                    text: "bluetooth"
                                    font.family: CarbonCore.theme.fontIcon
                                    font.pixelSize: 12
                                    color: root.pickerMode === "bluetooth" ? (CarbonCore.theme.isDark ? "#101116" : "#ffffff") : CarbonCore.theme.fgDim
                                }
                                Text {
                                    text: "BT"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: CarbonCore.theme.fontPx(7)
                                    font.weight: root.pickerMode === "bluetooth" ? Font.Bold : Font.Normal
                                    color: root.pickerMode === "bluetooth" ? (CarbonCore.theme.isDark ? "#101116" : "#ffffff") : CarbonCore.theme.fgDim
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchTab("bluetooth")
                            }
                        }
                    }
                }

                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: standaloneRescanHov.containsMouse ? (CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10)) : "transparent"
                    border.width: 1
                    border.color: standaloneRescanHov.containsMouse ? CarbonCore.theme.accent : Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.3)
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: "refresh"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 15
                        color: (root.wifiScanning || root.btScanning || standaloneRescanHov.containsMouse) ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                    }

                    MouseArea {
                        id: standaloneRescanHov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.pickerMode === "wifi") root.rescanWifi()
                            else root.rescanBluetooth()
                        }
                    }
                }
            }
        }

        // Inner Frosted Card Surface for Standalone Control Center Mode
        Rectangle {
            id: standaloneCardSurface
            visible: root.standaloneMode
            anchors.horizontalCenter: parent.horizontalCenter
            y: -136
            width: 360
            height: 314
            radius: 16
            color: CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.04)
            border.width: 1
            border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.25)

            // Subtle ambient accent halo behind the selected orbit item
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 90 - height / 2
                width: 140
                height: 140
                radius: 70
                color: CarbonCore.theme.accent
                opacity: CarbonCore.theme.isDark ? 0.07 : 0.05
            }
        }

        // ── 1. TWO TAB SLOTS ON NUCLEUS HORIZONTAL LINE (y = 0) ──
        Item {
            id: tabsContainer
            visible: !root.standaloneMode
            anchors.centerIn: parent
            width: 1
            height: 1

            // Interpolate live from captured positions to (-84, 0) and (+84, 0)
            readonly property real p: root.transitionProgress

            // WiFi Tab (Only shown when Wi-Fi is active)
            Rectangle {
                visible: root.pickerMode === "wifi"
                x: root.capturedWifiX + (-84.0 - root.capturedWifiX) * tabsContainer.p - (width / 2)
                y: root.capturedWifiY + (0.0 - root.capturedWifiY) * tabsContainer.p - (height / 2)
                width: 40
                height: 40
                radius: 20
                readonly property bool isActive: root.pickerMode === "wifi"
                color: isActive ? CarbonCore.theme.accent : Qt.rgba(CarbonCore.theme.bgAlt.r, CarbonCore.theme.bgAlt.g, CarbonCore.theme.bgAlt.b, 0.92)
                border.color: isActive ? CarbonCore.theme.accentLit : CarbonCore.theme.outline
                border.width: isActive ? 2.0 : 1.2

                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                Text {
                    anchors.centerIn: parent
                    text: "wifi"
                    font.family: CarbonCore.theme.fontIcon
                    font.pixelSize: 18
                    color: parent.isActive ? (CarbonCore.theme.isDark ? "#101116" : "#FFFFFF") : CarbonCore.theme.fg
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.switchTab("wifi")
                }
            }

            // Bluetooth Tab (Only shown when Bluetooth is active)
            Rectangle {
                visible: root.pickerMode === "bluetooth"
                x: root.capturedBtX + (84.0 - root.capturedBtX) * tabsContainer.p - (width / 2)
                y: root.capturedBtY + (0.0 - root.capturedBtY) * tabsContainer.p - (height / 2)
                width: 40
                height: 40
                radius: 20
                readonly property bool isActive: root.pickerMode === "bluetooth"
                color: isActive ? CarbonCore.theme.accent : Qt.rgba(CarbonCore.theme.bgAlt.r, CarbonCore.theme.bgAlt.g, CarbonCore.theme.bgAlt.b, 0.92)
                border.color: isActive ? CarbonCore.theme.accentLit : CarbonCore.theme.outline
                border.width: isActive ? 2.0 : 1.2

                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                Text {
                    anchors.centerIn: parent
                    text: "bluetooth"
                    font.family: CarbonCore.theme.fontIcon
                    font.pixelSize: 18
                    color: parent.isActive ? (CarbonCore.theme.isDark ? "#101116" : "#FFFFFF") : CarbonCore.theme.fg
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.switchTab("bluetooth")
                }
            }
        }

        // ── 2. DUAL-ORB SCANNING / BUSY ROTATION ANIMATION ──
        Item {
            id: rotatingOrbsLayer
            anchors.horizontalCenter: parent.horizontalCenter
            width: 1
            height: 1
            visible: root.scanAnimRunning || root.state === "busy"
            opacity: visible ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            // When busy (connecting/pairing): center around selected item
            // When scanning: center around nucleus (or -46 in standalone mode)
            readonly property real targetCenterY: root.standaloneMode ? -46.0 : ((root.state === "busy") ? 104.0 : 0.0)
            readonly property real targetRadius: (root.state === "busy") ? 44.0 : 40.0

            y: targetCenterY

            // Orb 1 (Radius 4.0, diameter 8.0, theme accent)
            Rectangle {
                x: (rotatingOrbsLayer.targetRadius * Math.cos(root.scanOrbAngle)) - (width / 2)
                y: (rotatingOrbsLayer.targetRadius * Math.sin(root.scanOrbAngle)) - (height / 2)
                width: 8.0
                height: 8.0
                radius: 4.0
                color: CarbonCore.theme.accentLit
            }

            // Orb 2 (Radius 4.0, diameter 8.0, theme accent, opposite side +PI)
            Rectangle {
                x: (rotatingOrbsLayer.targetRadius * Math.cos(root.scanOrbAngle + Math.PI)) - (width / 2)
                y: (rotatingOrbsLayer.targetRadius * Math.sin(root.scanOrbAngle + Math.PI)) - (height / 2)
                width: 8.0
                height: 8.0
                radius: 4.0
                color: CarbonCore.theme.accentLit
            }
        }

        // ── 3. HORIZONTAL ROUND ITEM ROW (y = +104px in Nucleus, -46px in Control Center) ──
        Item {
            id: listRowLayer
            anchors.horizontalCenter: parent.horizontalCenter
            width: 1
            height: 1

            // Transition: fly from nucleus center (0, 0) to (0, 104) starting at 25% of transition
            readonly property real listProgress: root.standaloneMode ? root.transitionProgress : Math.max(0.0, Math.min(1.0, (root.transitionProgress - 0.25) / 0.75))
            y: root.standaloneMode ? -46.0 : (104.0 * listProgress)
            opacity: listProgress

            // Input Capture Area for Wheel & Drag Scroll
            MouseArea {
                anchors.centerIn: parent
                width: root.standaloneMode ? 356 : 440
                height: 90
                hoverEnabled: true

                onWheel: (wheel) => {
                    const listLen = root.pickerMode === "bluetooth" ? root.btList.length : root.wifiList.length
                    if (listLen <= 0) return
                    const delta = (wheel.angleDelta.y > 0) ? -0.6 : 0.6
                    root.scrollOffset = Math.max(0, Math.min(listLen - 1, root.scrollOffset + delta))
                    snapTimer.restart()
                }

                onPressed: (mouse) => {
                    root.isDragging = true
                    root.dragStartX = mouse.x
                    root.dragStartOffset = root.scrollOffset
                    snapTimer.stop()
                }

                onPositionChanged: (mouse) => {
                    if (!root.isDragging) return
                    const dx = mouse.x - root.dragStartX
                    const listLen = root.pickerMode === "bluetooth" ? root.btList.length : root.wifiList.length
                    root.scrollOffset = Math.max(0, Math.min(listLen - 1, root.dragStartOffset - (dx / 50.0)))
                }

                onReleased: {
                    root.isDragging = false
                    snapTimer.restart()
                }
            }

            // Visible Items Repeater
            Repeater {
                model: root.pickerMode === "bluetooth" ? root.btList : root.wifiList

                delegate: Item {
                    id: itemDelegate
                    required property int index
                    required property var modelData

                    // Distance from current scroll position
                    readonly property real dist: Math.abs(index - root.scrollOffset)
                    visible: dist <= (root.standaloneMode ? 2.5 : 4.2)

                    // Layout formula: spacing 66px, max radius 36, shrinks by 13px per slot, min radius 11px
                    readonly property real itemRadius: Math.max(11.0, 36.0 - 13.0 * dist)
                    readonly property real itemAlpha: root.standaloneMode
                        ? Math.max(0.0, Math.min(1.0, 1.25 - 0.45 * dist))
                        : Math.max(0.0, Math.min(1.0, 1.3 - 0.32 * dist))
                    readonly property bool isSelected: Math.abs(index - root.selectedIndex) < 0.5
                    readonly property bool isSavedOrPaired: Boolean(modelData.saved || modelData.paired)
                    readonly property bool isConnected: Boolean(modelData.connected)

                    // Fly from center with stagger
                    readonly property real slotTargetX: (index - root.scrollOffset) * 66.0
                    readonly property real itemAnimP: Math.max(0.0, Math.min(1.0, (listRowLayer.listProgress - (dist * 0.08)) / Math.max(0.01, 1.0 - (dist * 0.08))))
                    readonly property real curX: slotTargetX * itemAnimP
                    readonly property real curY: root.standaloneMode ? (10.0 * (1.0 - itemAnimP)) : (-104.0 * (1.0 - itemAnimP))

                    x: curX - itemRadius
                    y: curY - itemRadius
                    width: itemRadius * 2
                    height: itemRadius * 2
                    opacity: itemAlpha * itemAnimP

                    // Success Pulse Ring on connected item
                    Rectangle {
                        anchors.centerIn: parent
                        visible: isSelected && root.successPulseAlpha > 0.001
                        width: (itemDelegate.itemRadius * 2) * root.successPulseScale
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.color: CarbonCore.theme.accentLit
                        border.width: 2.0
                        opacity: root.successPulseAlpha
                    }

                    // Main Circle Item
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: isConnected
                               ? CarbonCore.theme.accent
                               : (isSelected
                                  ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, CarbonCore.theme.isDark ? 0.22 : 0.16)
                                  : (CarbonCore.theme.isDark ? Qt.rgba(CarbonCore.theme.bgAlt.r, CarbonCore.theme.bgAlt.g, CarbonCore.theme.bgAlt.b, 0.92) : Qt.rgba(0, 0, 0, 0.07)))
                        border.color: isConnected
                                      ? CarbonCore.theme.accentLit
                                      : (isSelected
                                         ? CarbonCore.theme.accent
                                         : (isSavedOrPaired
                                            ? Qt.rgba(CarbonCore.theme.accentLit.r, CarbonCore.theme.accentLit.g, CarbonCore.theme.accentLit.b, 0.55)
                                            : Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.45)))
                        border.width: isSelected ? 2.4 : 1.2
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        // Icon inside circle
                        Text {
                            anchors.centerIn: parent
                            text: {
                                if (root.pickerMode === "wifi") {
                                    const sig = modelData.signal || 0
                                    if (sig >= 75) return "wifi"
                                    if (sig >= 45) return "network_wifi_2_bar"
                                    return "network_wifi_1_bar"
                                } else {
                                    const dt = modelData.deviceType || ""
                                    if (dt === "headphones") return "headphones"
                                    if (dt === "speaker") return "speaker"
                                    if (dt === "phone") return "smartphone"
                                    if (dt === "watch") return "watch"
                                    if (dt === "keyboard") return "keyboard"
                                    if (dt === "mouse") return "mouse"
                                    if (dt === "gamepad") return "sports_esports"
                                    return "bluetooth"
                                }
                            }
                            font.family: CarbonCore.theme.fontIcon
                            font.pixelSize: Math.max(9, Math.round(itemDelegate.itemRadius * 0.52))
                            color: isConnected
                                   ? (CarbonCore.theme.isDark ? "#101116" : "#FFFFFF")
                                   : (isSelected ? CarbonCore.theme.accentLit : CarbonCore.theme.fg)
                        }

                        // Small Lock Badge for secured Wi-Fi
                        Text {
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            anchors.margins: Math.max(2, itemDelegate.itemRadius * 0.12)
                            visible: (root.pickerMode === "wifi") && Boolean(modelData.security && modelData.security.length > 0) && !isConnected && itemDelegate.itemRadius >= 20
                            text: "lock"
                            font.family: CarbonCore.theme.fontIcon
                            font.pixelSize: Math.max(8, Math.round(itemDelegate.itemRadius * 0.32))
                            color: isSelected ? CarbonCore.theme.accentLit : CarbonCore.theme.fgDim
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (itemDelegate.isSelected) {
                                root.runPrimaryAction()
                            } else {
                                root.selectedIndex = itemDelegate.index
                                root.scrollOffset = itemDelegate.index
                            }
                        }
                    }
                }
            }
        }

        // ── 4. LABELS UNDER THE ROW (Line 1 Name & Line 2 Details) ──
        Item {
            id: labelsLayer
            anchors.horizontalCenter: parent.horizontalCenter
            width: 344
            height: 48
            y: root.standaloneMode ? 12.0 : 160.0
            opacity: listRowLayer.listProgress

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 3

                // Line 1: Name
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.maximumWidth: 336
                    text: root.currentItem ? (root.currentItem.name || root.currentItem.ssid || "") : (root.pickerMode === "wifi" ? (root.wifiScanning ? "Scanning for networks…" : "No networks found") : (root.btScanning ? "Discovering devices…" : "No devices found"))
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(12)
                    font.bold: true
                    color: CarbonCore.theme.fg
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                // Line 2: Details line
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: {
                        if (!root.currentItem) return ""
                        if (root.pickerMode === "wifi") {
                            const secStr = (root.currentItem.security && root.currentItem.security.length > 0) ? "secured" : "open"
                            const savedStr = root.currentItem.saved ? "saved" : ""
                            const sigStr = "signal " + (root.currentItem.signal || 0) + "%"
                            const posStr = (root.selectedIndex + 1) + "/" + root.wifiList.length
                            return secStr + (savedStr ? " · " + savedStr : "") + " · " + sigStr + " · " + posStr
                        } else {
                            const typeStr = root.currentItem.deviceType || "device"
                            const stateStr = root.currentItem.connected ? "connected" : (root.currentItem.paired ? "paired" : "nearby")
                            const batStr = (root.currentItem.battery !== undefined && root.currentItem.battery >= 0) ? ("battery " + root.currentItem.battery + "%") : ""
                            const posStr = (root.selectedIndex + 1) + "/" + root.btList.length
                            return typeStr + " · " + stateStr + (batStr ? " · " + batStr : "") + " · " + posStr
                        }
                    }
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(8.5)
                    color: CarbonCore.theme.fgDim
                }
            }
        }

        // ── 5. ACTION ROW ──
        Item {
            id: actionRowLayer
            anchors.horizontalCenter: parent.horizontalCenter
            width: 344
            height: 64
            y: root.standaloneMode ? 74.0 : 236.0
            opacity: listRowLayer.listProgress

            // A. Normal List / Busy State
            RowLayout {
                anchors.centerIn: parent
                spacing: 8
                visible: root.state === "list" || root.state === "busy"

                readonly property bool hasForget: Boolean(root.currentItem && (root.currentItem.saved || root.currentItem.paired))

                // Primary Pill Button
                Rectangle {
                    Layout.preferredWidth: parent.hasForget ? 130 : 170
                    Layout.preferredHeight: 36
                    radius: 18
                    color: primaryBtnHov.containsMouse ? CarbonCore.theme.accentLit : CarbonCore.theme.accent
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: {
                            if (root.state === "busy") return "…"
                            if (root.pickerMode === "wifi") {
                                if (!root.currentItem) return "Connect"
                                return root.currentItem.connected ? "Disconnect" : "Connect"
                            } else {
                                if (!root.btPowered) return "Turn on"
                                if (!root.currentItem) return "Pair"
                                if (root.currentItem.connected) return "Disconnect"
                                if (root.currentItem.paired) return "Connect"
                                return "Pair"
                            }
                        }
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                        font.bold: true
                        color: CarbonCore.theme.isDark ? "#101116" : "#FFFFFF"
                    }

                    MouseArea {
                        id: primaryBtnHov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.runPrimaryAction()
                    }
                }

                // Ghost Forget Pill (84px)
                Rectangle {
                    visible: parent.hasForget
                    Layout.preferredWidth: 84
                    Layout.preferredHeight: 36
                    radius: 18
                    color: forgetBtnHov.containsMouse ? CarbonCore.theme.bgHover : (CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.06))
                    border.color: root.forgetPending ? CarbonCore.theme.err : (forgetBtnHov.containsMouse ? CarbonCore.theme.accent : Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.45))
                    border.width: 1.2
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: root.forgetPending ? "Sure?" : "Forget"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(9)
                        font.bold: root.forgetPending
                        color: root.forgetPending ? CarbonCore.theme.err : CarbonCore.theme.fg
                    }

                    MouseArea {
                        id: forgetBtnHov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!root.forgetPending) {
                                root.forgetPending = true
                                forgetResetTimer.restart()
                            } else {
                                root.forgetPending = false
                                forgetResetTimer.stop()
                                root.runForgetAction()
                            }
                        }
                    }
                }
            }

            // B. Password Entry State (Wi-Fi)
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 6
                visible: root.state === "pass"

                RowLayout {
                    spacing: 8
                    Layout.alignment: Qt.AlignHCenter

                    // 214px Password Pill
                    Rectangle {
                        Layout.preferredWidth: 214
                        Layout.preferredHeight: 36
                        radius: 18
                        color: CarbonCore.theme.isDark ? Qt.rgba(CarbonCore.theme.bgAlt.r, CarbonCore.theme.bgAlt.g, CarbonCore.theme.bgAlt.b, 0.92) : Qt.rgba(0, 0, 0, 0.06)
                        border.color: root.wrongPasswordFlash > 0.01 ? CarbonCore.theme.err : CarbonCore.theme.accent
                        border.width: 1.2

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 10
                            spacing: 6

                            Text {
                                text: "lock"
                                font.family: CarbonCore.theme.fontIcon
                                font.pixelSize: 15
                                color: CarbonCore.theme.fgDim
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                // Placeholder
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: root.passwordInput.length === 0
                                    text: "password"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                    color: CarbonCore.theme.fgDim
                                    opacity: 0.6
                                }

                                // Password Text / Masked Dots with Caret
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2

                                    Text {
                                        text: root.showPassword ? root.passwordInput : "●".repeat(root.passwordInput.length)
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: root.showPassword ? CarbonCore.theme.fontPx(9.5) : 10
                                        color: CarbonCore.theme.fg
                                    }

                                    Text {
                                        visible: root.caretVisible
                                        text: "|"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 14
                                        color: CarbonCore.theme.accentLit
                                    }
                                }
                            }

                            // Eye toggle button
                            Text {
                                text: root.showPassword ? "visibility" : "visibility_off"
                                font.family: CarbonCore.theme.fontIcon
                                font.pixelSize: 16
                                color: CarbonCore.theme.fgDim
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.showPassword = !root.showPassword
                                }
                            }
                        }
                    }

                    // Submit Arrow Button (radius 17px, diameter 34px)
                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: 17
                        color: CarbonCore.theme.accent

                        Text {
                            anchors.centerIn: parent
                            text: "arrow_forward"
                            font.family: CarbonCore.theme.fontIcon
                            font.pixelSize: 18
                            color: CarbonCore.theme.isDark ? "#101116" : "#FFFFFF"
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.submitPassword()
                        }
                    }
                }

                // Cancel ghost pill
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 84
                    Layout.preferredHeight: 26
                    radius: 13
                    color: CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.06)
                    border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.4)
                    border.width: 1.0

                    Text {
                        anchors.centerIn: parent
                        text: "Cancel"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(8)
                        color: CarbonCore.theme.fgDim
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.state = "list"
                            root.passwordInput = ""
                        }
                    }
                }
            }

            // C. Bluetooth Passkey Confirmation State
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 6
                visible: root.state === "passkey"

                // 190px Passkey Pill (18px mono)
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 190
                    Layout.preferredHeight: 36
                    radius: 18
                    color: CarbonCore.theme.isDark ? Qt.rgba(CarbonCore.theme.bgAlt.r, CarbonCore.theme.bgAlt.g, CarbonCore.theme.bgAlt.b, 0.92) : Qt.rgba(0, 0, 0, 0.06)
                    border.color: CarbonCore.theme.accent
                    border.width: 1.2

                    Text {
                        anchors.centerIn: parent
                        text: root.pendingPasskey
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(13)
                        font.bold: true
                        color: CarbonCore.theme.fg
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 90
                        Layout.preferredHeight: 30
                        radius: 15
                        color: CarbonCore.theme.accent
                        Text {
                            anchors.centerIn: parent
                            text: "Confirm"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: CarbonCore.theme.fontPx(8.5)
                            font.bold: true
                            color: CarbonCore.theme.isDark ? "#101116" : "#FFFFFF"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (btBackendProc.running) btBackendProc.write(JSON.stringify({ action: "confirm_passkey" }) + "\n")
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 80
                        Layout.preferredHeight: 30
                        radius: 15
                        color: CarbonCore.theme.isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.06)
                        border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.4)
                        border.width: 1.0
                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: CarbonCore.theme.fontPx(8.5)
                            color: CarbonCore.theme.fg
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (btBackendProc.running) btBackendProc.write(JSON.stringify({ action: "cancel_passkey" }) + "\n")
                                root.state = "list"
                            }
                        }
                    }
                }
            }
        }

        // ── 6. STATUS LINE BELOW ACTION ROW ──
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: actionRowLayer.bottom
            anchors.topMargin: 4
            opacity: listRowLayer.listProgress
            text: root.statusText
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: CarbonCore.theme.fontPx(8.5)
            color: root.isStatusError ? CarbonCore.theme.err : CarbonCore.theme.fgDim
        }

        // ── 7. SCAN BUTTON (Bottom-Right of Picker) ──
        RowLayout {
            visible: !root.standaloneMode
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: 154
            y: 240
            spacing: 5
            opacity: listRowLayer.listProgress

            Rectangle {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                radius: 15
                color: Qt.rgba(CarbonCore.theme.bgAlt.r, CarbonCore.theme.bgAlt.g, CarbonCore.theme.bgAlt.b, 0.85)
                border.color: CarbonCore.theme.outline
                border.width: 1.0

                Text {
                    anchors.centerIn: parent
                    text: "refresh"
                    font.family: CarbonCore.theme.fontIcon
                    font.pixelSize: 15
                    color: CarbonCore.theme.fg
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.scanAnimRunning = true
                        manualScanTimer.restart()
                        if (root.pickerMode === "bluetooth") {
                            if (btBackendProc.running) btBackendProc.write(JSON.stringify({ action: "power_on" }) + "\n")
                        } else {
                            root.rescanWifi()
                        }
                    }
                }
            }

            Text {
                text: "scan"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: CarbonCore.theme.fontPx(8)
                color: CarbonCore.theme.fgDim
            }
        }
    }
    // === modules/BatteryOrbitSection.qml ===
    /**
     * BatteryOrbitSection.qml
     *
     * Nucleus Hub Attached Battery & Power Mode Section.
     * Blooms smoothly from the nucleus when the Battery satellite is triggered in Vanish Mode.
     *
     * Features:
     * - Fluid Wavy Liquid Battery Card displaying real-time charge %, time remaining & draw
     * - Direct Power Mode switching between:
     *     1. Power Saving (Eco)
     *     2. Balanced (Normal)
     *     3. Performance (High)
     *     4. Ultra (Game Mode / Direct Scanout via hypr-gamemode)
     * - Seamless back navigation return to orbital lobes
     * - Clean 1px accent outlines on hover (zero solid dark fills)
     */
    component BatteryOrbitSection: Item {
        id: root

        /* ── Mode & State ── */
        property bool isOpen: false
        property real transitionProgress: 0.0
        readonly property bool reducedMotion: Boolean(CarbonCore.theme.reducedMotion)
        signal backRequested()

        readonly property string home: Quickshell.env("HOME") || ""
        readonly property string powerProfileScript: root.home + "/.config/hypr/scripts/carbon-power-profile.sh"

        /* ── Battery State ── */
        readonly property var battery: UPower.displayDevice
        readonly property bool hasBattery: battery ? battery.isPresent : false
        readonly property real batteryPct: battery ? battery.percentage : 1.0
        readonly property int batteryState: battery ? battery.state : UPowerDeviceState.FullyCharged
        readonly property bool isCharging: batteryState === UPowerDeviceState.Charging
        readonly property bool isFull: batteryState === UPowerDeviceState.FullyCharged || root.batteryPct >= 0.99

        property real animatedPct: root.batteryPct
        Behavior on animatedPct { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }

        readonly property color statusColor: {
            if (root.isCharging) return CarbonCore.theme.accentLit
            if (root.batteryPct < 0.20) return CarbonCore.theme.err
            if (root.batteryPct < 0.40) return CarbonCore.theme.warn
            return CarbonCore.theme.accent
        }

        readonly property string timeEstimateStr: {
            if (root.isFull) return "Fully Charged"
            if (root.isCharging) {
                if (battery && battery.timeToFull > 0) {
                    const hrs = Math.floor(battery.timeToFull / 3600)
                    const mins = Math.floor((battery.timeToFull % 3600) / 60)
                    return hrs > 0 ? (hrs + "h " + mins + "m until full") : (mins + "m until full")
                }
                return "Charging..."
            }
            if (battery && battery.timeToEmpty > 0) {
                const hrs = Math.floor(battery.timeToEmpty / 3600)
                const mins = Math.floor((battery.timeToEmpty % 3600) / 60)
                return hrs > 0 ? (hrs + "h " + mins + "m remaining") : (mins + "m remaining")
            }
            return "On Battery"
        }

        /* ── Power Profile State ── */
        property string activeProfile: "balanced"

        Process {
            id: profileGetProc
            command: [root.powerProfileScript, "get"]
            stdout: SplitParser {
                onRead: line => {
                    const p = line.trim()
                    if (p.length > 0) root.activeProfile = p
                }
            }
        }

        Timer {
            id: profilePollTimer
            interval: 3000
            running: root.isOpen && root.visible
            repeat: true
            triggeredOnStart: true
            onTriggered: {
                if (!profileGetProc.running) {
                    profileGetProc.command = [root.powerProfileScript, "get"]
                    profileGetProc.running = true
                }
            }
        }

        function setProfile(p) {
            root.activeProfile = p
            Quickshell.execDetached([root.powerProfileScript, "set", p])
            profilePollTimer.restart()
        }

        /* ── Transitions ── */
        NumberAnimation {
            id: openAnim
            target: root
            property: "transitionProgress"
            from: 0.0
            to: 1.0
            duration: root.reducedMotion ? 0 : 380
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: closeAnim
            target: root
            property: "transitionProgress"
            from: 1.0
            to: 0.0
            duration: root.reducedMotion ? 0 : 320
            easing.type: Easing.OutCubic
            onFinished: {
                root.isOpen = false
                root.backRequested()
            }
        }

        function openSection() {
            closeAnim.stop()
            root.isOpen = true
            openAnim.restart()
            if (!profileGetProc.running) {
                profileGetProc.command = [root.powerProfileScript, "get"]
                profileGetProc.running = true
            }
        }

        function closeSection() {
            openAnim.stop()
            closeAnim.restart()
        }

        width: 360
        height: 360
        visible: root.isOpen && (root.transitionProgress > 0.001)
        opacity: root.transitionProgress
        scale: 0.94 + 0.06 * root.transitionProgress

        /* ── Back Navigation Pill (Top) ── */
        Rectangle {
            id: backPill
            anchors.horizontalCenter: parent.horizontalCenter
            y: -150 * root.transitionProgress
            width: 72
            height: 28
            radius: 14
            color: backMouse.containsMouse ? Qt.alpha(CarbonCore.theme.accent, 0.15) : Qt.alpha(CarbonCore.theme.bgAlt, 0.90)
            border.color: backMouse.containsMouse ? CarbonCore.theme.accent : CarbonCore.theme.outline
            border.width: 1

            Behavior on color { ColorAnimation { duration: 150 } }
            Behavior on border.color { ColorAnimation { duration: 150 } }

            RowLayout {
                anchors.centerIn: parent
                spacing: 4

                Text {
                    text: "arrow_back"
                    font.family: CarbonCore.theme.fontIcon
                    font.pixelSize: 14
                    color: backMouse.containsMouse ? CarbonCore.theme.accentLit : CarbonCore.theme.fg
                }

                Text {
                    text: "Hub"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(10)
                    font.weight: Font.Bold
                    color: backMouse.containsMouse ? CarbonCore.theme.accentLit : CarbonCore.theme.fg
                }
            }

            MouseArea {
                id: backMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.closeSection()
            }
        }

        /* ── Top Card: Wavy Liquid Battery & Stats Capsule ── */
        Rectangle {
            id: batteryCard
            anchors.horizontalCenter: parent.horizontalCenter
            y: -108 * root.transitionProgress
            width: 340
            height: 84
            radius: 18
            color: Qt.alpha(CarbonCore.theme.bgAlt, 0.92)
            border.color: root.isCharging ? root.statusColor : CarbonCore.theme.outline
            border.width: root.isCharging ? 1.5 : 1.0
            clip: true

            Behavior on border.color { ColorAnimation { duration: 250 } }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 12

                /* Wavy Mini Liquid Tank */
                Rectangle {
                    id: wavyTank
                    Layout.preferredWidth: 64
                    Layout.fillHeight: true
                    radius: 12
                    color: Qt.alpha(root.statusColor, 0.10)
                    border.color: root.isCharging ? root.statusColor : Qt.alpha(root.statusColor, 0.35)
                    border.width: 1
                    clip: true

                    property real wavePhase: 0.0
                    FrameAnimation {
                        running: root.isOpen && root.visible
                        onTriggered: {
                            wavyTank.wavePhase += frameTime * 0.90
                            wCanvas.requestPaint()
                        }
                    }

                    Canvas {
                        id: wCanvas
                        anchors.fill: parent

                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)

                            const fillPct = Math.min(1.0, Math.max(0.0, root.animatedPct))
                            const waterLevelY = height - fillPct * height
                            const amp = root.isCharging ? 3.5 : 2.5
                            const waveLength = width * 0.9
                            const phase = wavyTank.wavePhase

                            // Liquid Fill
                            ctx.save()
                            ctx.beginPath()
                            ctx.moveTo(0, height)
                            ctx.lineTo(0, waterLevelY)

                            for (let x = 0; x <= width; x += 3) {
                                const y = waterLevelY + Math.sin((x / waveLength) * Math.PI * 2 + phase) * amp
                                ctx.lineTo(x, y)
                            }

                            ctx.lineTo(width, height)
                            ctx.closePath()

                            const grad = ctx.createLinearGradient(0, waterLevelY, 0, height)
                            grad.addColorStop(0, root.statusColor)
                            grad.addColorStop(1, Qt.darker(root.statusColor, 1.4))
                            ctx.fillStyle = grad
                            ctx.fill()
                            ctx.restore()
                        }
                    }

                    // Bolt Icon in center if charging
                    Text {
                        anchors.centerIn: parent
                        visible: root.isCharging
                        text: "bolt"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 22
                        color: "#ffffff"
                        style: Text.Raised
                        styleColor: "#80000000"
                    }
                }

                /* Stats Column */
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 3

                    // Top: % and status badge
                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: Math.round(root.batteryPct * 100) + "%"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: CarbonCore.theme.fontPx(22)
                            font.weight: Font.Bold
                            color: CarbonCore.theme.fg
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            height: 20
                            width: stateLabel.implicitWidth + 14
                            radius: 10
                            color: Qt.alpha(root.statusColor, 0.20)
                            border.color: root.statusColor
                            border.width: 1

                            Text {
                                id: stateLabel
                                anchors.centerIn: parent
                                text: root.isCharging ? "CHARGING" : (root.isFull ? "FULL" : "ON BATTERY")
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: CarbonCore.theme.fontPx(8)
                                font.weight: Font.Bold
                                color: root.statusColor
                            }
                        }
                    }

                    // Middle: Time estimate
                    Text {
                        text: root.timeEstimateStr
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(11)
                        font.weight: Font.Medium
                        color: CarbonCore.theme.fg
                    }

                    // Bottom: Power draw / device label
                    Text {
                        text: (battery && battery.energyRate > 0)
                            ? ("Discharge Rate: " + battery.energyRate.toFixed(1) + " W")
                            : "Battery Health: 100%"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(8.5)
                        color: CarbonCore.theme.fgDim
                    }
                }
            }
        }

        /* ── Bottom Section: 4 Power Mode Action Cards ── */
        Rectangle {
            id: powerModeContainer
            anchors.horizontalCenter: parent.horizontalCenter
            y: 48 * root.transitionProgress
            width: 340
            height: 86
            radius: 18
            color: Qt.alpha(CarbonCore.theme.bgAlt, 0.92)
            border.color: CarbonCore.theme.outline
            border.width: 1.0

            RowLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                Repeater {
                    model: [
                        { id: "power-saver", label: "Power Saver", sub: "Eco Mode", icon: "eco" },
                        { id: "balanced",    label: "Balanced",    sub: "Standard", icon: "balance" },
                        { id: "performance", label: "Performance", sub: "Max Clock", icon: "bolt" },
                        { id: "ultra",       label: "Ultra",       sub: "Game Mode", icon: "sports_esports" }
                    ]

                    delegate: Rectangle {
                        id: modeCard
                        required property var modelData
                        required property int index

                        readonly property bool isActive: (root.activeProfile === modelData.id)

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 12
                        color: isActive ? Qt.alpha(CarbonCore.theme.accent, 0.22) : (modeMouse.containsMouse ? Qt.alpha(CarbonCore.theme.accent, 0.08) : Qt.alpha(CarbonCore.theme.bg, 0.70))
                        border.width: isActive ? 1.5 : 1.0
                        border.color: isActive ? CarbonCore.theme.accentLit : (modeMouse.containsMouse ? CarbonCore.theme.accent : CarbonCore.theme.outline)

                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 2

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.icon
                                font.family: CarbonCore.theme.fontIcon
                                font.pixelSize: 20
                                color: modeCard.isActive ? CarbonCore.theme.accentLit : (modeMouse.containsMouse ? CarbonCore.theme.fg : CarbonCore.theme.fgDim)
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.label
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                font.weight: Font.Bold
                                color: modeCard.isActive ? CarbonCore.theme.accentLit : CarbonCore.theme.fg
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.sub
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: CarbonCore.theme.fontPx(7)
                                color: modeCard.isActive ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                            }
                        }

                        MouseArea {
                            id: modeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setProfile(modelData.id)
                        }
                    }
                }
            }
        }
    }
    // === modules/ControlRing.qml ===
    /**
     * ControlRing:
     * Minimalist monochrome radial volume & brightness control centered around the Nucleus.
     * 
     * - 270° circular arc from 135° (bottom-left) to 45° (bottom-right) at radius 76px.
     * - Liquid Halo harmonic 3-layer fluid effect behind arc with continuous, unpausing flow.
     * - Borderless 420x420 canvas so fluid layers are never clipped or boxed.
     * - Auto-closes smoothly when user is done increasing or decreasing.
     * - Matugen warm-shifted color pipeline with saturation fallback.
     * - Zero timers and zero CPU usage when closed (0% CPU at rest).
     */
    component ControlRing: Item {
        id: root

        // Configuration / Modes
        property string kind: "volume"        // "volume" | "brightness"
        property string ringMode: "closed"    // "closed" | "active"
        readonly property bool isOpen: ringMode !== "closed"

        // Large canvas footprint to guarantee fluid layers are completely borderless and unclipped
        implicitWidth: 420
        implicitHeight: 420

        readonly property real cx: width / 2
        readonly property real cy: height / 2
        readonly property real arcRadius: 76

        // Smooth unroll / roll-up animation
        property real openProgress: 0.0
        Behavior on openProgress {
            NumberAnimation {
                duration: 340
                easing.type: Easing.OutCubic
            }
        }

        onIsOpenChanged: {
            openProgress = isOpen ? 1.0 : 0.0
            if (isOpen) {
                speedFactor = 0.5
                resetOsdTimer()
            } else {
                osdHideTimer.stop()
                isDragging = false
            }
        }

        /* ── 1. Audio & Backlight Backends ────────────────────────────────── */
        // PipeWire Audio
        readonly property var audioSink: Pipewire.defaultAudioSink
        readonly property real rawVolume: (audioSink && audioSink.audio) ? audioSink.audio.volume : 0.5
        readonly property bool isMuted: (audioSink && audioSink.audio) ? audioSink.audio.muted : false
        readonly property string sinkName: (audioSink && audioSink.description) ? audioSink.description : "Default Audio"

        // Brightness state
        property real brightnessLevel: (CarbonCore.sysBackend && CarbonCore.sysBackend.rawMaxBrightness > 0) ? Math.max(0.01, Math.min(1.0, CarbonCore.sysBackend.rawBrightness / CarbonCore.sysBackend.rawMaxBrightness)) : 0.45
        property string backlightDevice: (CarbonCore.sysBackend && CarbonCore.sysBackend.backlightDevice) ? CarbonCore.sysBackend.backlightDevice : "intel_backlight"
        property bool hasBacklight: CarbonCore.sysBackend ? (CarbonCore.sysBackend.backlightDevice !== "") : true

        // Target normalized level (0.0 to 1.0)
        readonly property real currentLevel: (kind === "volume")
            ? (isMuted ? 0.0 : Math.max(0.0, Math.min(1.0, rawVolume)))
            : Math.max(0.01, Math.min(1.0, brightnessLevel))

        // Display level with smooth mute drain or gentle easing
        property real displayLevel: currentLevel
        onCurrentLevelChanged: {
            trailAdd(displayAngleRad)
            speedFactor = 0.6
            if (isOpen && !isDragging) {
                resetOsdTimer()
            }
        }

        Behavior on displayLevel {
            NumberAnimation {
                duration: root.isMuted ? 260 : 120
                easing.type: Easing.OutCubic
            }
        }

        // Ping animations at 0% and 100%
        property real pingProgress: 0.0
        property real pingAngle: 0.0
        property bool pingActive: false

        NumberAnimation {
            id: pingAnim
            target: root
            property: "pingProgress"
            from: 0.0
            to: 1.0
            duration: 650
            easing.type: Easing.OutCubic
            onFinished: root.pingActive = false
        }

        function triggerPing(angleDeg) {
            pingAngle = angleDeg
            pingActive = true
            pingAnim.restart()
        }

        // Hardware Setters
        function setLevel(val, notify) {
            val = Math.max(0.0, Math.min(1.0, val))
            if (kind === "volume") {
                if (audioSink && audioSink.audio) {
                    if (audioSink.audio.muted && val > 0.001) {
                        audioSink.audio.muted = false
                    }
                    audioSink.audio.volume = val
                }
            } else {
                val = Math.max(0.01, val)
                brightnessLevel = val
                setBrightnessProcess(val)
            }

            if (val <= 0.001) triggerPing(135)
            else if (val >= 0.999) triggerPing(45)
        }

        function stepLevel(delta) {
            if (kind === "volume") {
                var nv = Math.max(0.0, Math.min(1.0, rawVolume + delta))
                setLevel(nv, true)
            } else {
                var nb = Math.max(0.01, Math.min(1.0, brightnessLevel + delta))
                setLevel(nb, true)
            }
        }

        function toggleMute() {
            if (kind === "volume" && audioSink && audioSink.audio) {
                audioSink.audio.muted = !audioSink.audio.muted
                if (!audioSink.audio.muted && audioSink.audio.volume <= 0.01) {
                    audioSink.audio.volume = 0.25
                }
                resetOsdTimer()
            }
        }

        function setBrightnessProcess(val) {
            var pct = Math.max(1, Math.min(100, Math.round(val * 100)))
            Quickshell.execDetached(["brightnessctl", "set", pct + "%", "-q"])
        }

        // Brightness hardware poller & udev monitor
        Process {
            id: brightWatcher
            command: [
                "sh", "-c",
                "brightnessctl -m 2>/dev/null | head -n1; " +
                "exec udevadm monitor --subsystem-match=backlight --udev 2>/dev/null | while read -r line; do " +
                "  case \"$line\" in *change*) brightnessctl -m 2>/dev/null | head -n1;; esac; " +
                "done"
            ]
            running: root.visible && root.isOpen && root.kind === "brightness"
            stdout: SplitParser {
                onRead: line => {
                    var parts = line.trim().split(",")
                    if (parts.length >= 4) {
                        root.hasBacklight = true
                        root.backlightDevice = parts[0]
                        var pStr = parts[3].replace("%", "").trim()
                        var pVal = parseInt(pStr, 10)
                        if (!isNaN(pVal)) {
                            root.brightnessLevel = Math.max(0.01, Math.min(1.0, pVal / 100.0))
                        }
                    }
                }
            }
        }

        /* ── 2. Unified Auto-Close Timer ──────────────────────────────────── */
        Timer {
            id: osdHideTimer
            interval: 1800
            repeat: false
            onTriggered: {
                root.closeRing()
            }
        }

        function resetOsdTimer() {
            if (root.isOpen && !root.isDragging) {
                osdHideTimer.restart()
            }
        }

        function openControl(k) {
            kind = k
            ringMode = "active"
            resetOsdTimer()
        }

        function openSticky(k) {
            openControl(k)
        }

        function openOsd(k) {
            openControl(k)
        }

        function closeRing() {
            ringMode = "closed"
        }

        /* ── 3. Matugen & Color Pipeline ──────────────────────────────────── */
        function getSaturation(c) {
            var r = c.r, g = c.g, b = c.b
            var max = Math.max(r, Math.max(g, b))
            var min = Math.min(r, Math.min(g, b))
            var delta = max - min
            var l = (max + min) / 2.0
            if (l <= 0.0 || l >= 1.0 || delta === 0) return 0.0
            return delta / (1.0 - Math.abs(2.0 * l - 1.0))
        }

        function getWarmShift(c, targetLightness) {
            if (targetLightness < 0.6) return Qt.rgba(232/255, 120/255, 70/255, 1.0)
            if (targetLightness < 0.8) return Qt.rgba(239/255, 159/255, 39/255, 1.0)
            return Qt.rgba(255/255, 236/255, 190/255, 1.0)
        }

        readonly property color colVolumeLayer0: {
            if (getSaturation(CarbonCore.theme.m3primary) < 0.25) return Qt.rgba(93/255, 202/255, 165/255, 1.0)
            return CarbonCore.theme.m3primary
        }
        readonly property color colVolumeLayer1: {
            if (getSaturation(CarbonCore.theme.m3primary) < 0.25) return Qt.rgba(133/255, 183/255, 235/255, 1.0)
            return CarbonCore.theme.m3secondary
        }
        readonly property color colVolumeLayer2: {
            if (getSaturation(CarbonCore.theme.m3primary) < 0.25) return Qt.rgba(175/255, 169/255, 236/255, 1.0)
            return CarbonCore.theme.m3tertiary
        }

        readonly property color colBrightLayer0: {
            if (getSaturation(CarbonCore.theme.m3primary) < 0.25) return Qt.rgba(232/255, 120/255, 70/255, 1.0)
            return getWarmShift(CarbonCore.theme.m3primary, 0.55)
        }
        readonly property color colBrightLayer1: {
            if (getSaturation(CarbonCore.theme.m3primary) < 0.25) return Qt.rgba(239/255, 159/255, 39/255, 1.0)
            return getWarmShift(CarbonCore.theme.m3primary, 0.70)
        }
        readonly property color colBrightLayer2: {
            if (getSaturation(CarbonCore.theme.m3primary) < 0.25) return Qt.rgba(255/255, 236/255, 190/255, 1.0)
            return getWarmShift(CarbonCore.theme.m3primary, 0.90)
        }

        readonly property color brightnessMidColor: colBrightLayer1

        readonly property color arcFillColor: (kind === "volume")
            ? Qt.rgba(1.0, 1.0, 1.0, isMuted ? 0.30 : 0.95)
            : Qt.rgba(brightnessMidColor.r, brightnessMidColor.g, brightnessMidColor.b, 0.95)

        /* ── 4. Liquid Halo Behind Arc (Continuous, Never Pauses/Restarts) ─── */
        property real speedFactor: 0.0
        property real lagG0: 0.0
        property real lagG1: 0.0
        property real lagG2: 0.0

        property real phase0_1: 0.0
        property real phase0_2: 0.0
        property real phase1_1: 0.0
        property real phase1_2: 0.0
        property real phase2_1: 0.0
        property real phase2_2: 0.0

        FrameAnimation {
            id: frameAnim
            running: (root.isOpen || root.openProgress > 0.005) && root.visible
            onTriggered: {
                var targetL = root.displayLevel
                var dtSec = (frameTime && frameTime > 0.0) ? Math.min(0.05, Math.max(0.005, frameTime)) : 0.016
                var lerpRate = Math.min(1.0, dtSec * 14.0)
                root.lagG0 += (targetL - root.lagG0) * lerpRate
                root.lagG1 += (targetL - root.lagG1) * (lerpRate * 0.65)
                root.lagG2 += (targetL - root.lagG2) * (lerpRate * 0.32)

                // Soft decay of speed factor
                root.speedFactor += (0.0 - root.speedFactor) * (dtSec * 3.0)

                // Continuous calm phase drift: never wraps, never jerks
                var drift = (1.0 + 0.38 * root.speedFactor) * dtSec

                root.phase0_1 += drift
                root.phase0_2 -= drift * 0.72
                root.phase1_1 -= drift * 1.15
                root.phase1_2 += drift * 0.84
                root.phase2_1 += drift * 1.28
                root.phase2_2 -= drift * 0.91

                trailPrune()

                haloCanvas.requestPaint()
                arcCanvas.requestPaint()
            }
        }

        // Liquid Halo Canvas (Full & Borderless, 420x420 bounds)
        Canvas {
            id: haloCanvas
            anchors.fill: parent
            renderTarget: Canvas.FramebufferObject
            renderStrategy: Canvas.Threaded
            opacity: root.openProgress
            visible: opacity > 0.001

            onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                if (root.openProgress < 0.01) return

                var cx = root.cx
                var cy = root.cy
                var isVol = (root.kind === "volume")
                var lvl = root.displayLevel
                var spd = root.speedFactor
                var twoPi = 2.0 * Math.PI
                var numSamples = 120

                // Inner warm disc for brightness
                if (!isVol && root.brightnessLevel > 0.01) {
                    ctx.save()
                    ctx.beginPath()
                    ctx.arc(cx, cy, 68 * (0.4 + 0.6 * root.openProgress), 0, twoPi)
                    ctx.fillStyle = Qt.rgba(root.colBrightLayer1.r, root.colBrightLayer1.g, root.colBrightLayer1.b, 0.07 * root.brightnessLevel * root.openProgress)
                    ctx.fill()
                    ctx.restore()
                }

                var layers = [
                    {
                        g: root.lagG0, m1: 2, m2: 3, p1: root.phase0_1, p2: root.phase0_2,
                        col: isVol ? root.colVolumeLayer0 : root.colBrightLayer0, idx: 0
                    },
                    {
                        g: root.lagG1, m1: 3, m2: 5, p1: root.phase1_1, p2: root.phase1_2,
                        col: isVol ? root.colVolumeLayer1 : root.colBrightLayer1, idx: 1
                    },
                    {
                        g: root.lagG2, m1: 4, m2: 2, p1: root.phase2_1, p2: root.phase2_2,
                        col: isVol ? root.colVolumeLayer2 : root.colBrightLayer2, idx: 2
                    }
                ]

                for (var li = 0; li < layers.length; li++) {
                    var l = layers[li]
                    var i = l.idx
                    var r0 = isVol
                        ? (76 + 12 + l.g * 50 + 1.5 * i)
                        : (76 + 10 + l.g * 40 + 1.5 * i)
                    var A = isVol
                        ? ((3 + 8 * spd + 3 * lvl) * (1 + 0.25 * i))
                        : ((2 + 8 * root.brightnessLevel + 8 * spd + 3 * lvl) * (1 + 0.25 * i))

                    // Smooth radius scale during unroll
                    r0 = (30 + (r0 - 30) * root.openProgress)

                    var alpha = isVol ? 0.20 : (0.10 + 0.18 * root.brightnessLevel)
                    alpha = alpha * root.openProgress

                    ctx.save()
                    ctx.beginPath()
                    for (var s = 0; s <= numSamples; s++) {
                        var theta = (s / numSamples) * twoPi
                        var r = r0 + A * (0.6 * Math.sin(l.m1 * theta + l.p1) + 0.4 * Math.sin(l.m2 * theta + l.p2 + i))
                        var px = cx + r * Math.cos(theta)
                        var py = cy + r * Math.sin(theta)
                        if (s === 0) ctx.moveTo(px, py)
                        else ctx.lineTo(px, py)
                    }
                    ctx.closePath()
                    ctx.fillStyle = Qt.rgba(l.col.r, l.col.g, l.col.b, alpha)
                    ctx.fill()
                    ctx.restore()
                }
            }
        }

        /* ── 5. Knob Comet Trail ──────────────────────────────────────────── */
        property var trailPoints: []

        function trailAdd(angleRad) {
            var now = Date.now()
            trailPoints.push({ angle: angleRad, time: now })
        }

        function trailPrune() {
            var now = Date.now()
            var updated = []
            for (var i = 0; i < trailPoints.length; i++) {
                if (now - trailPoints[i].time < 260) {
                    updated.push(trailPoints[i])
                }
            }
            trailPoints = updated
        }

        /* ── 6. Arc, Ticks, Knob, Trail & Pings Canvas ─────────────────────── */
        readonly property real displayAngleDeg: 135 + displayLevel * 270
        readonly property real displayAngleRad: displayAngleDeg * Math.PI / 180

        Canvas {
            id: arcCanvas
            anchors.fill: parent
            renderTarget: Canvas.FramebufferObject
            renderStrategy: Canvas.Threaded
            opacity: root.openProgress
            visible: opacity > 0.001

            onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                if (root.openProgress < 0.01) return

                var cx = root.cx
                var cy = root.cy
                var rad = 30 + (root.arcRadius - 30) * root.openProgress
                var trackWidth = 6

                var startAngleRad = 135 * Math.PI / 180
                var maxSweepDeg = 270 * root.openProgress
                var endAngleRad = (135 + maxSweepDeg) * Math.PI / 180

                // 1. Track Arc (white @ 0.18 alpha, 6px round caps)
                ctx.save()
                ctx.beginPath()
                ctx.arc(cx, cy, rad, startAngleRad, (135 + 270) * Math.PI / 180, false)
                ctx.lineWidth = trackWidth
                ctx.lineCap = "round"
                ctx.strokeStyle = Qt.rgba(1.0, 1.0, 1.0, 0.18 * root.openProgress)
                ctx.stroke()
                ctx.restore()

                // 2. 5 Tick Marks (at 0%, 25%, 50%, 75%, 100%)
                var tickPcts = [0.0, 0.25, 0.50, 0.75, 1.0]
                for (var ti = 0; ti < 5; ti++) {
                    var tp = tickPcts[ti]
                    var tAngleDeg = 135 + tp * 270
                    var tAngleRad = tAngleDeg * Math.PI / 180

                    var tPop = Math.max(0.0, Math.min(1.0, root.openProgress * 1.3 - 0.18 * ti))
                    if (tPop <= 0.01) continue

                    var isPassed = (root.displayLevel >= tp)
                    var tLen = (isPassed ? 7.0 : 4.0) * tPop
                    var tAlpha = (isPassed ? 0.90 : 0.25) * tPop

                    var rInner = rad + 10
                    var rOuter = rad + 10 + tLen

                    var x1 = cx + rInner * Math.cos(tAngleRad)
                    var y1 = cy + rInner * Math.sin(tAngleRad)
                    var x2 = cx + rOuter * Math.cos(tAngleRad)
                    var y2 = cy + rOuter * Math.sin(tAngleRad)

                    ctx.save()
                    ctx.beginPath()
                    ctx.moveTo(x1, y1)
                    ctx.lineTo(x2, y2)
                    ctx.lineWidth = 1.5
                    ctx.lineCap = "round"
                    ctx.strokeStyle = Qt.rgba(1.0, 1.0, 1.0, tAlpha)
                    ctx.stroke()
                    ctx.restore()
                }

                // 3. Fill Arc
                var currentFillSweepDeg = 270 * root.displayLevel * root.openProgress
                var fillEndAngleRad = (135 + currentFillSweepDeg) * Math.PI / 180

                if (currentFillSweepDeg > 0.5) {
                    ctx.save()
                    ctx.beginPath()
                    ctx.arc(cx, cy, rad, startAngleRad, fillEndAngleRad, false)
                    ctx.lineWidth = trackWidth
                    ctx.lineCap = "round"
                    ctx.strokeStyle = root.arcFillColor
                    ctx.stroke()
                    ctx.restore()
                }

                // 4. Knob Comet Trail (over 260ms)
                var now = Date.now()
                for (var tri = 0; tri < root.trailPoints.length; tri++) {
                    var pt = root.trailPoints[tri]
                    var age = now - pt.time
                    if (age >= 260) continue
                    var trFrac = 1.0 - (age / 260.0)
                    var trR = 3.0 + (7.0 - 3.0) * trFrac
                    var trAlpha = 0.40 * trFrac * root.openProgress

                    var trX = cx + rad * Math.cos(pt.angle)
                    var trY = cy + rad * Math.sin(pt.angle)

                    ctx.save()
                    ctx.beginPath()
                    ctx.arc(trX, trY, trR / 2, 0, 2 * Math.PI)
                    ctx.fillStyle = Qt.rgba(root.arcFillColor.r, root.arcFillColor.g, root.arcFillColor.b, trAlpha)
                    ctx.fill()
                    ctx.restore()
                }

                // 5. Knob
                var knobAngleRad = fillEndAngleRad
                var kx = cx + rad * Math.cos(knobAngleRad)
                var ky = cy + rad * Math.sin(knobAngleRad)

                // Dragging Halo (15px halo @ alpha 0.2)
                if (root.isDragging) {
                    ctx.save()
                    ctx.beginPath()
                    ctx.arc(kx, ky, 7.5, 0, 2 * Math.PI)
                    ctx.fillStyle = Qt.rgba(1.0, 1.0, 1.0, 0.20)
                    ctx.fill()
                    ctx.restore()
                }

                // Knob disc or hollow ring
                ctx.save()
                ctx.beginPath()
                if (root.isMuted && root.kind === "volume") {
                    ctx.arc(kx, ky, 4.0, 0, 2 * Math.PI)
                    ctx.lineWidth = 1.8
                    ctx.strokeStyle = Qt.rgba(1.0, 1.0, 1.0, 0.85 * root.openProgress)
                    ctx.stroke()
                } else {
                    ctx.arc(kx, ky, 4.5, 0, 2 * Math.PI)
                    ctx.fillStyle = root.arcFillColor
                    ctx.fill()
                }
                ctx.restore()

                // 6. End Pings
                if (root.pingActive && root.pingProgress < 1.0) {
                    var pAngleRad = root.pingAngle * Math.PI / 180
                    var px = cx + rad * Math.cos(pAngleRad)
                    var py = cy + rad * Math.sin(pAngleRad)
                    var pRad = 4.5 + 20.0 * root.pingProgress
                    var pAlpha = 0.70 * (1.0 - root.pingProgress)

                    ctx.save()
                    ctx.beginPath()
                    ctx.arc(px, py, pRad, 0, 2 * Math.PI)
                    ctx.lineWidth = 1.5
                    ctx.strokeStyle = Qt.rgba(1.0, 1.0, 1.0, pAlpha)
                    ctx.stroke()
                    ctx.restore()
                }
            }
        }

        /* ── 7. End Icons (45° below horizontal at radius +24 = 100px) ───── */
        readonly property real startIconRad: (135 * Math.PI / 180)
        readonly property real startIconX: cx + (arcRadius + 24) * Math.cos(startIconRad)
        readonly property real startIconY: cy + (arcRadius + 24) * Math.sin(startIconRad)

        Text {
            x: root.startIconX - width / 2
            y: root.startIconY - height / 2
            visible: root.openProgress > 0.05
            opacity: 0.70 * root.openProgress
            text: (root.kind === "volume") ? "volume_mute" : "light_mode"
            font.family: CarbonCore.theme.fontIcon
            font.pixelSize: 13
            color: "#FFFFFF"
        }

        readonly property real endIconRad: (45 * Math.PI / 180)
        readonly property real endIconX: cx + (arcRadius + 24) * Math.cos(endIconRad)
        readonly property real endIconY: cy + (arcRadius + 24) * Math.sin(endIconRad)

        Text {
            x: root.endIconX - width / 2
            y: root.endIconY - height / 2
            visible: root.openProgress > 0.05
            opacity: 0.70 * root.openProgress
            text: (root.kind === "volume") ? "volume_up" : "wb_sunny"
            font.family: CarbonCore.theme.fontIcon
            font.pixelSize: 13
            color: "#FFFFFF"
        }

        /* ── 8. Center Readout & Bottom Gap Caption ───────────────────────── */
        readonly property string centerReadoutText: {
            if (root.kind === "volume" && root.isMuted) return "mute"
            return Math.round(root.currentLevel * 100) + "%"
        }

        readonly property string captionLine1: {
            var base = (root.kind === "volume") ? "volume" : "brightness"
            if (root.kind === "volume" && root.isMuted) base += " · muted"
            return base
        }

        readonly property string captionLine2: {
            if (root.kind === "volume") return root.sinkName
            return root.backlightDevice
        }

        Item {
            id: bottomGapCaption
            x: root.cx - width / 2
            y: root.cy + root.arcRadius + 14
            width: 160
            height: 28
            visible: root.openProgress > 0.1
            opacity: root.openProgress

            Column {
                anchors.centerIn: parent
                spacing: 1

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.captionLine1
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(11)
                    font.bold: true
                    color: "#FFFFFF"
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.captionLine2
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(9)
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.60)
                    elide: Text.ElideMiddle
                    width: 150
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }

        /* ── 9. Mouse Hit Band & Dragging Interaction ─────────────────────── */
        property bool isDragging: false

        MouseArea {
            id: hitBand
            anchors.fill: parent
            enabled: root.isOpen && root.openProgress > 0.5
            hoverEnabled: true

            function handlePointer(mouseX, mouseY) {
                var dx = mouseX - root.cx
                var dy = mouseY - root.cy
                var dist = Math.sqrt(dx * dx + dy * dy)

                if (dist < 46 || dist > 112) return

                var angleRad = Math.atan2(dy, dx)
                var angleDeg = (angleRad * 180 / Math.PI + 360) % 360

                var sweep = (angleDeg - 135 + 360) % 360
                var val = 0.0

                if (sweep <= 270) {
                    val = sweep / 270.0
                } else {
                    if (sweep <= 315) {
                        val = 1.0
                    } else {
                        val = 0.0
                    }
                }

                root.setLevel(val, true)
                root.resetOsdTimer()
            }

            onPressed: mouse => {
                var dx = mouse.x - root.cx
                var dy = mouse.y - root.cy
                var dist = Math.sqrt(dx * dx + dy * dy)
                if (dist >= 46 && dist <= 112) {
                    root.isDragging = true
                    osdHideTimer.stop()
                    handlePointer(mouse.x, mouse.y)
                }
            }

            onPositionChanged: mouse => {
                if (root.isDragging) {
                    handlePointer(mouse.x, mouse.y)
                }
            }

            onReleased: {
                if (root.isDragging) {
                    root.isDragging = false
                    root.resetOsdTimer()
                }
            }

            onCanceled: {
                root.isDragging = false
                root.resetOsdTimer()
            }
        }
    }
    // === modules/NotificationPanel.qml ===
    /**
     * NotificationPanel.qml
     *
     * Slim Minimalist Vanish-Mode Notification Center (296px Width)
     * - 296px width, height: Math.min(450, screenH - 48), radius: 26
     * - Glass surface rgba(12, 15, 18, 0.78) with 28px blur & 1px rgba(255,255,255, 0.09) border
     * - Header: "Notifications" (16px weight 800) + dynamic subtitle ("N unread", "All caught up", or "Do not disturb is on")
     *   + Two 30px circular buttons (DND toggle & Clear All)
     * - ReactBits Micro-Interaction 1: Rubber-Segment Category Pill (All / Chat / System) with OutBack and rubber stretch
     * - ReactBits Micro-Interaction 2: Vertical Glide-Select Hover Follower behind cards with 2.5px coral left bar
     * - Flickable scroll list with non-stealing gestures and smooth WheelHandler
     * - Empty State: Centered 48px bell circle, "All quiet", "No new notifications right now"
     * - Clear All: Staggers card slide-out by 50ms, dismisses daemon notifs, and transitions cleanly to empty state
     */
    component NotificationPanel: Rectangle {
        id: panelRoot

        property bool open: false
        property bool isClearing: false
        signal closeRequested()

        width: 340
        implicitWidth: 340
        implicitHeight: Math.min(450, (panelRoot.parent ? panelRoot.parent.height : 768) - 48)
        height: implicitHeight
        radius: 26
        color: Qt.rgba(CarbonCore.theme.m3surfaceContainer.r, CarbonCore.theme.m3surfaceContainer.g, CarbonCore.theme.m3surfaceContainer.b, 0.88)
        border.width: 1
        border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.35)
        clip: true

        // MultiEffect Shadow container (preserves crisp razor-sharp text)
        layer.enabled: panelRoot.visible
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "#000000"
            shadowOpacity: 0.70
            shadowBlur: 0.40
            shadowVerticalOffset: 24
        }

        // Top VisionOS Specular Rim Highlight
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            height: 1
            color: Qt.rgba(255/255, 255/255, 255/255, 0.16)
        }

        // Tab state: 0 = "All", 1 = "Chat", 2 = "System"
        property int currentTab: 0

        function getFilteredItems(tab, items) {
            if (!items || items.length === 0) return []
            var res = []
            for (var i = 0; i < items.length; i++) {
                var item = items[i]
                if (!item) continue
                var cat = String(item.category || "system").toLowerCase()
                if (tab === 0) {
                    res.push(item)
                } else if (tab === 1 && cat === "chat") {
                    res.push(item)
                } else if (tab === 2 && cat === "system") {
                    res.push(item)
                }
            }
            return res
        }

        readonly property var allItems: CarbonCore.notificationService.list || []
        readonly property var tabItems: panelRoot.getFilteredItems(panelRoot.currentTab, panelRoot.allItems)

        readonly property int totalCount: tabItems.length
        readonly property int unreadCount: {
            var c = 0
            for (var i = 0; i < tabItems.length; i++) {
                if (tabItems[i] && tabItems[i].unread) c++
            }
            return c
        }

        readonly property int chatCount: {
            var c = 0
            var items = panelRoot.allItems
            for (var i = 0; i < items.length; i++) {
                if (items[i] && String(items[i].category || "").toLowerCase() === "chat") c++
            }
            return c
        }

        readonly property int systemCount: {
            var c = 0
            var items = panelRoot.allItems
            for (var i = 0; i < items.length; i++) {
                if (items[i] && String(items[i].category || "").toLowerCase() === "system") c++
            }
            return c
        }

        readonly property string subtitleText: {
            if (CarbonCore.notificationService.dnd) return "Do not disturb is on"
            if (panelRoot.unreadCount > 0) return panelRoot.unreadCount + " unread"
            return "All caught up"
        }

        // Reference to currently hovered card for Vertical Glide-Select Follower
        property var hoveredCardItem: null

        function handleCardHovered(cardItem, hovered) {
            if (hovered) {
                panelRoot.hoveredCardItem = cardItem
            } else if (panelRoot.hoveredCardItem === cardItem) {
                panelRoot.hoveredCardItem = null
            }
        }

        // ── Working Clear All with Smooth Stagger ──────────────────────────────────
        function clearCurrentTab() {
            if (panelRoot.totalCount === 0 || panelRoot.isClearing) return
            panelRoot.isClearing = true
            panelRoot.hoveredCardItem = null

            var targetCat = (panelRoot.currentTab === 0) ? "all" : ((panelRoot.currentTab === 1) ? "chat" : "system")
            var count = cardRepeater.count
            var stepMs = count > 1 ? Math.min(30, Math.floor(150 / count)) : 0

            // Trigger staggered slide-out on visible card delegates
            for (var i = 0; i < count; i++) {
                var card = cardRepeater.itemAt(i)
                if (card && typeof card.triggerClearAnimation === "function") {
                    card.triggerClearAnimation(i * stepMs)
                }
            }

            // Timer to commit clearing in model after staggered slide completes
            clearCommitTimer.targetCat = targetCat
            clearCommitTimer.interval = Math.min(350, (count * stepMs) + 240)
            clearCommitTimer.restart()
        }

        Timer {
            id: clearCommitTimer
            property string targetCat: "all"
            repeat: false
            onTriggered: {
                CarbonCore.notificationService.clearCategory(targetCat)
                panelRoot.hoveredCardItem = null
                panelRoot.isClearing = false
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // ── 1. Minimal Header ────────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: "Notifications"
                        font.family: "Manrope"
                        font.pixelSize: 16
                        font.weight: Font.ExtraBold // 800
                        color: CarbonCore.theme.fg
                    }

                    Text {
                        text: panelRoot.subtitleText
                        font.family: "Manrope"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: CarbonCore.notificationService.dnd ? CarbonCore.theme.accent : CarbonCore.theme.fgDim
                    }
                }

                // Two 30px Circular Action Buttons
                RowLayout {
                    spacing: 6

                    // 1. DND Toggle Button (Moon)
                    Rectangle {
                        width: 30
                        height: 30
                        radius: 15
                        color: CarbonCore.notificationService.dnd
                            ? CarbonCore.theme.accent
                            : (dndBtnMouse.containsMouse ? CarbonCore.theme.bgHover : Qt.rgba(255/255, 255/255, 255/255, 0.06))
                        border.width: 1
                        border.color: CarbonCore.notificationService.dnd ? CarbonCore.theme.accent : Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.30)
                        scale: dndBtnMouse.pressed ? 0.92 : (dndBtnMouse.containsMouse ? 1.08 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: "notifications_off"
                            font.family: CarbonCore.theme.fontIcon
                            font.pixelSize: 14
                            color: CarbonCore.notificationService.dnd ? CarbonCore.theme.accentFg : CarbonCore.theme.fg
                        }

                        MouseArea {
                            id: dndBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: CarbonCore.notificationService.toggleDnd()
                        }
                    }

                    // 2. Clear All Button (Trash)
                    Rectangle {
                        width: 30
                        height: 30
                        radius: 15
                        visible: panelRoot.totalCount > 0
                        color: clearBtnMouse.containsMouse
                            ? Qt.rgba(CarbonCore.theme.err.r, CarbonCore.theme.err.g, CarbonCore.theme.err.b, 0.25)
                            : Qt.rgba(255/255, 255/255, 255/255, 0.06)
                        border.width: 1
                        border.color: clearBtnMouse.containsMouse ? CarbonCore.theme.err : Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.30)
                        scale: clearBtnMouse.pressed ? 0.92 : (clearBtnMouse.containsMouse ? 1.08 : 1.0)
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Text {
                            anchors.centerIn: parent
                            text: "delete"
                            font.family: CarbonCore.theme.fontIcon
                            font.pixelSize: 14
                            color: clearBtnMouse.containsMouse ? CarbonCore.theme.err : CarbonCore.theme.fg
                        }

                        MouseArea {
                            id: clearBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panelRoot.clearCurrentTab()
                        }
                    }
                }
            }

            // ── 2. ReactBits Rubber-Segment Category Pill (All / Chat / System) ─
            Rectangle {
                id: categoryTrack
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: 999
                color: CarbonCore.theme.bgAlt
                border.width: 1
                border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.30)

                readonly property real segmentWidth: (width - 6) / 3

                // Sliding Rubber Indicator Pill
                Rectangle {
                    id: rubberPill
                    x: 3 + (panelRoot.currentTab * categoryTrack.segmentWidth)
                    y: 3
                    width: categoryTrack.segmentWidth
                    height: 24
                    radius: 999
                    color: CarbonCore.theme.accent
                    transformOrigin: Item.Center

                    Behavior on x {
                        NumberAnimation {
                            duration: 360
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.15
                        }
                    }

                    // Rubber stretch animation on tab change
                    SequentialAnimation {
                        id: rubberAnim
                        ParallelAnimation {
                            NumberAnimation { target: rubberPill; property: "scale"; to: 1.0; duration: 1 }
                            NumberAnimation { target: rubberPillScale; property: "xScale"; to: 1.22; duration: 160; easing.type: Easing.OutQuad }
                            NumberAnimation { target: rubberPillScale; property: "yScale"; to: 0.84; duration: 160; easing.type: Easing.OutQuad }
                        }
                        ParallelAnimation {
                            NumberAnimation { target: rubberPillScale; property: "xScale"; to: 1.0; duration: 200; easing.type: Easing.OutBack }
                            NumberAnimation { target: rubberPillScale; property: "yScale"; to: 1.0; duration: 200; easing.type: Easing.OutBack }
                        }
                    }

                    transform: Scale {
                        id: rubberPillScale
                        origin.x: rubberPill.width / 2
                        origin.y: rubberPill.height / 2
                        xScale: 1.0
                        yScale: 1.0
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 0

                    Repeater {
                        model: ["All", "Chat", "System"]
                        delegate: Item {
                            required property int index
                            required property string modelData

                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    text: modelData
                                    font.family: "Manrope"
                                    font.pixelSize: 11
                                    font.weight: panelRoot.currentTab === index ? Font.Bold : Font.Medium
                                    color: panelRoot.currentTab === index ? CarbonCore.theme.accentFg : CarbonCore.theme.fgDim
                                }

                                Rectangle {
                                    visible: {
                                        var cnt = (index === 0) ? panelRoot.allItems.length : ((index === 1) ? panelRoot.chatCount : panelRoot.systemCount)
                                        return cnt > 0
                                    }
                                    Layout.preferredWidth: Math.max(15, tabBadgeText.implicitWidth + 6)
                                    Layout.preferredHeight: 14
                                    radius: 7
                                    color: panelRoot.currentTab === index ? Qt.rgba(0, 0, 0, 0.22) : Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.18)

                                    Text {
                                        id: tabBadgeText
                                        anchors.centerIn: parent
                                        text: {
                                            var cnt = (index === 0) ? panelRoot.allItems.length : ((index === 1) ? panelRoot.chatCount : panelRoot.systemCount)
                                            return cnt > 99 ? "99+" : String(cnt)
                                        }
                                        font.family: "Manrope"
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        color: panelRoot.currentTab === index ? CarbonCore.theme.accentFg : CarbonCore.theme.accent
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (panelRoot.currentTab !== index) {
                                        panelRoot.currentTab = index
                                        rubberAnim.restart()
                                        panelRoot.hoveredCardItem = null
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── 3. Scrollable List & ReactBits Vertical Glide-Select Follower ───
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                // Empty State
                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 10
                    visible: panelRoot.totalCount === 0

                    // Centered 48px Bell Circle
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        width: 48
                        height: 48
                        radius: 24
                        color: Qt.rgba(255/255, 255/255, 255/255, 0.05)
                        border.width: 1
                        border.color: Qt.rgba(255/255, 255/255, 255/255, 0.10)

                        Text {
                            anchors.centerIn: parent
                            text: "notifications"
                            font.family: CarbonCore.theme.fontIcon
                            font.pixelSize: 22
                            color: Qt.rgba(244/255, 246/255, 245/255, 0.45)
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: panelRoot.currentTab === 1 ? "No chat messages" : (panelRoot.currentTab === 2 ? "No system alerts" : "All quiet")
                        font.family: "Manrope"
                        font.pixelSize: 14
                        font.weight: Font.Bold
                        color: CarbonCore.theme.fg
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: panelRoot.currentTab === 1 ? "Messages from chat and social apps will appear here" : (panelRoot.currentTab === 2 ? "System, hardware, and OS alerts will appear here" : "No new notifications right now")
                        font.family: "Manrope"
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: CarbonCore.theme.fgDim
                    }
                }

                // Scrollable Content
                Flickable {
                    id: notifFlickable
                    anchors.fill: parent
                    contentHeight: listContainer.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.VerticalFlick
                    interactive: true
                    clip: true
                    visible: panelRoot.totalCount > 0

                    WheelHandler {
                        target: notifFlickable
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: (event) => {
                            var delta = -event.angleDelta.y * 0.75
                            var maxY = Math.max(0, notifFlickable.contentHeight - notifFlickable.height)
                            notifFlickable.contentY = Math.max(0, Math.min(maxY, notifFlickable.contentY + delta))
                        }
                    }

                    Item {
                        id: listContainer
                        width: notifFlickable.width
                        implicitHeight: cardColumn.implicitHeight + 8

                        // ReactBits Vertical Glide-Select Hover Follower
                        Rectangle {
                            id: hoverFollower
                            z: 0
                            x: 0
                            width: parent.width
                            radius: 16
                            color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.08)
                            border.width: 1
                            border.color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.20)
                            visible: opacity > 0.01
                            opacity: panelRoot.hoveredCardItem ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }

                            // Stable last-known position — only update while a card IS hovered.
                            // This prevents the follower from snapping to y:0 the moment
                            // hoveredCardItem becomes null (which happens before the fade-out finishes).
                            property real stableY: 0
                            property real stableH: 48

                            Connections {
                                target: panelRoot
                                function onHoveredCardItemChanged() {
                                    var card = panelRoot.hoveredCardItem
                                    if (card) {
                                        hoverFollower.stableY = card.y
                                        hoverFollower.stableH = card.height
                                    }
                                    // When null: keep stableY/stableH as-is so the follower
                                    // stays in place and fades out smoothly where it was.
                                }
                            }

                            // Animate toward the stable position with SmoothedAnimation
                            // for velocity-continuous gliding (no snapping on rapid hovers)
                            Behavior on y {
                                SmoothedAnimation { velocity: 900; easing.type: Easing.OutCubic }
                            }
                            Behavior on height {
                                SmoothedAnimation { velocity: 600; easing.type: Easing.OutCubic }
                            }

                            y: hoverFollower.stableY
                            height: hoverFollower.stableH

                            // 2.5px vertical indicator bar on left edge
                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: 8
                                anchors.bottomMargin: 8
                                anchors.leftMargin: 2
                                width: 2.5
                                radius: 1.25
                                color: CarbonCore.theme.accent
                            }
                        }

                        // Card List Column
                        Column {
                            id: cardColumn
                            z: 1
                            width: parent.width
                            spacing: 8

                            Repeater {
                                id: cardRepeater
                                model: panelRoot.tabItems

                                delegate: NotificationCard {
                                    id: cardDelegate
                                    required property var modelData
                                    required property int index

                                    notifItem: modelData
                                    cardIndex: index
                                    width: cardColumn.width

                                    onCardHoveredChanged: function(cardItem, hovered) {
                                        panelRoot.handleCardHovered(cardItem, hovered)
                                    }

                                    onDismissRequested: function(item) {
                                        if (item && item.id !== undefined) {
                                            CarbonCore.notificationService.dismiss(item.id)
                                        }
                                        if (panelRoot.hoveredCardItem === cardDelegate) {
                                            panelRoot.hoveredCardItem = null
                                        }
                                    }

                                    onActionInvoked: function(item, actionObj) {
                                        CarbonCore.notificationService.invokeAction(item, actionObj)
                                    }
                                }
                            }
                        }
                    }
                }

                // Top and Bottom Smooth Fade Edges
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 12
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(12/255, 15/255, 18/255, 0.95) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                    visible: notifFlickable.visible && notifFlickable.contentY > 2
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 12
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Qt.rgba(12/255, 15/255, 18/255, 0.95) }
                    }
                    visible: notifFlickable.visible
                }
            }
        }
    }
    // === modules/NotificationCard.qml ===
    /**
     * NotificationCard.qml
     *
     * Minimalist Vanish-Mode Notification Card (296px panel width compatible)
     * - Padding: 11px 12px, Radius: 16
     * - Top row: 6px unread coral dot + notif.appName (10.5px bold uppercase) + relative timestamp ("now", "2m")
     * - Middle: notif.summary (13px weight 700 #f4f6f5)
     * - Bottom: notif.body (12px rgba(244, 246, 245, 0.68)), clamped to 2 lines when collapsed, up to 8 lines when expanded
     * - Slide-Commit Swipe Dismissal (commitThreshold = 85px) with rubber drag resistance past 85px and commit badge
     * - Non-stealing gesture scrolling: drag.axis = Drag.XAxis, wheel events pass directly through to parent Flickable
     */
    component NotificationCard: Item {
        id: root

        required property var notifItem
        required property int cardIndex

        signal dismissRequested(var item)
        signal actionInvoked(var item, var actionObj)
        signal cardHoveredChanged(var cardItem, bool hovered)

        readonly property bool isUnread: root.notifItem ? (root.notifItem.unread === true) : false
        readonly property var actionsList: (root.notifItem && root.notifItem.actions) ? root.notifItem.actions : []
        readonly property bool hasActions: actionsList.length > 0

        property bool isExpanded: false
        property bool isDying: false
        property bool isClearing: false

        width: parent ? parent.width : 272
        implicitWidth: 272
        height: isDying ? 0 : (cardContentCol.implicitHeight + 22)
        clip: true

        Behavior on height {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }

        opacity: isDying ? 0.0 : 1.0
        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        function triggerClearAnimation(delayMs) {
            root.isClearing = true
            root.slideTargetX = root.width + 60
            clearTimer.interval = delayMs
            clearTimer.restart()
        }

        Timer {
            id: clearTimer
            repeat: false
            onTriggered: {
                slideOutAnim.restart()
            }
        }

        property real slideTargetX: 0

        function commitSlideOut(dir) {
            root.slideTargetX = dir * (root.width + 60)
            slideOutAnim.restart()
        }

        // Slide-out animation for dismiss
        SequentialAnimation {
            id: slideOutAnim
            ParallelAnimation {
                NumberAnimation {
                    target: cardBody
                    property: "x"
                    to: root.slideTargetX !== 0 ? root.slideTargetX : (cardBody.x >= 0 ? (root.width + 60) : (-root.width - 60))
                    duration: 220
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: cardBody
                    property: "opacity"
                    to: 0.0
                    duration: 200
                    easing.type: Easing.OutQuad
                }
            }
            ScriptAction {
                script: {
                    root.isDying = true
                    if (!root.isClearing) {
                        collapseTimer.restart()
                    }
                }
            }
        }

        Timer {
            id: collapseTimer
            interval: 210
            repeat: false
            onTriggered: {
                if (!root.isClearing) {
                    root.dismissRequested(root.notifItem)
                }
            }
        }

        function activateAndRedirect() {
            if (root.notifItem && root.notifItem.unread) {
                CarbonCore.notificationService.markRead(root.notifItem.id)
            }
            var app = root.notifItem ? String(root.notifItem.appName || "").trim() : ""
            var icon = root.notifItem ? String(root.notifItem.appIcon || "").trim() : ""
            var term = app.toLowerCase()
            if (term) {
                Quickshell.execDetached(["sh", "-c",
                    "target=\"" + term + "\"; " +
                    "addr=$(hyprctl clients -j | jq -r --arg t \"$target\" '.[] | select((.class | ascii_downcase | contains($t)) or (.initialClass | ascii_downcase | contains($t)) or (.title | ascii_downcase | contains($t))) | .address' | head -n1); " +
                    "if [ -n \"$addr\" ] && [ \"$addr\" != \"null\" ]; then " +
                    "  hyprctl dispatch focuswindow address:$addr; " +
                    "else " +
                    "  gtk-launch \"$target\" 2>/dev/null || gtk-launch \"" + icon + "\" 2>/dev/null || \"$target\" & " +
                    "fi"
                ])
            }
            root.isExpanded = !root.isExpanded
        }

        /* ── 1. Behind-the-card Commit Pill Track (revealed on horizontal swipe) ── */
        Rectangle {
            id: commitTrack
            anchors.fill: parent
            radius: 16
            color: Qt.rgba(CarbonCore.theme.m3surfaceVariant.r, CarbonCore.theme.m3surfaceVariant.g, CarbonCore.theme.m3surfaceVariant.b, 0.45)
            border.width: 1
            border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.25)
            visible: Math.abs(cardBody.x) > 2

            readonly property bool swipingLeft: cardBody.x < 0
            readonly property real commitProgress: Math.min(1.0, Math.abs(cardBody.x) / 75.0)
            readonly property bool isCommitted: Math.abs(cardBody.x) >= 74.0

            // Slide-Commit Handle
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: commitTrack.swipingLeft ? (parent.width - width - 12) : 12
                width: commitTrack.isCommitted ? 42 : (30 + 8 * commitTrack.commitProgress)
                height: 30
                radius: 15
                color: commitTrack.isCommitted ? CarbonCore.theme.accent : Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.20 * commitTrack.commitProgress)
                border.width: 1
                border.color: commitTrack.isCommitted ? CarbonCore.theme.accent : Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.35)

                scale: commitTrack.isCommitted ? 1.12 : (0.85 + 0.15 * commitTrack.commitProgress)
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    text: commitTrack.isCommitted ? "✓" : (commitTrack.swipingLeft ? "←" : "→")
                    font.family: "Manrope"
                    font.pixelSize: commitTrack.isCommitted ? 14 : 12
                    font.weight: Font.Bold
                    color: commitTrack.isCommitted ? CarbonCore.theme.accentFg : CarbonCore.theme.fg
                }
            }
        }

        /* ── 2. Front Interactive Card Body ── */
        Rectangle {
            id: cardBody
            width: parent.width
            height: parent.height
            radius: 16
            color: root.isUnread
                ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.08)
                : Qt.rgba(CarbonCore.theme.m3surfaceContainerHigh.r, CarbonCore.theme.m3surfaceContainerHigh.g, CarbonCore.theme.m3surfaceContainerHigh.b, 0.65)
            border.width: 1
            border.color: root.isUnread
                ? Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.40)
                : Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.20)

            // Smooth return animation when released below commit threshold
            Behavior on x {
                id: cardXAnim
                enabled: !cardDragArea.pressed && !slideOutAnim.running
                NumberAnimation { duration: 250; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
            }

            // Horizontal swipe gesture area (non-stealing)
            MouseArea {
                id: cardDragArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                property real startRootX: 0
                property real startRootY: 0
                property bool isHorizontalDrag: false

                // Do NOT capture wheel events: propagate cleanly to parent Flickable
                onWheel: (wheel) => {
                    wheel.accepted = false
                }

                onEntered: {
                    root.cardHoveredChanged(root, true)
                }
                onExited: {
                    root.cardHoveredChanged(root, false)
                }

                onPressed: (mouse) => {
                    var p = cardDragArea.mapToItem(root, mouse.x, mouse.y)
                    startRootX = p.x
                    startRootY = p.y
                    isHorizontalDrag = false
                }

                onPositionChanged: (mouse) => {
                    if (pressed) {
                        var p = cardDragArea.mapToItem(root, mouse.x, mouse.y)
                        var dx = p.x - startRootX
                        var dy = p.y - startRootY
                        if (!isHorizontalDrag && Math.abs(dx) > 6 && Math.abs(dx) > Math.abs(dy)) {
                            isHorizontalDrag = true
                        }
                        if (isHorizontalDrag) {
                            // Apply rubber resistance beyond 75px commit threshold
                            if (Math.abs(dx) > 75) {
                                var sign = dx > 0 ? 1 : -1
                                var excess = Math.abs(dx) - 75
                                cardBody.x = sign * (75 + (excess * 0.35))
                            } else {
                                cardBody.x = dx
                            }
                        }
                    }
                }

                onReleased: (mouse) => {
                    if (isHorizontalDrag) {
                        if (Math.abs(cardBody.x) >= 74) {
                            // Slide Commit confirmed!
                            root.commitSlideOut(cardBody.x > 0 ? 1 : -1)
                        } else {
                            // Spring back to 0
                            cardBody.x = 0
                        }
                        isHorizontalDrag = false
                    }
                }

                onCanceled: {
                    cardBody.x = 0
                    isHorizontalDrag = false
                }

                onClicked: (mouse) => {
                    if (!isHorizontalDrag && Math.abs(cardBody.x) < 5) {
                        root.activateAndRedirect()
                    }
                }
            }

            // Inner Card Content Layout (Padding: 11px 12px)
            ColumnLayout {
                id: cardContentCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                anchors.topMargin: 11
                anchors.bottomMargin: 11
                spacing: 5

                // ── Top Row: App Icon + 6px coral dot + App Name (11px bold uppercase) + Relative Timestamp ──
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // App Icon (18px x 18px)
                    Rectangle {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        radius: 5
                        color: Qt.rgba(CarbonCore.theme.m3surfaceVariant.r, CarbonCore.theme.m3surfaceVariant.g, CarbonCore.theme.m3surfaceVariant.b, 0.40)
                        border.width: 1
                        border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.20)
                        clip: true

                        Image {
                            id: iconImg
                            anchors.centerIn: parent
                            width: 14
                            height: 14
                            fillMode: Image.PreserveAspectFit
                            source: {
                                var icon = root.notifItem ? (root.notifItem.appIcon || "") : ""
                                if (icon.indexOf("/") !== -1 || icon.startsWith("file:")) return icon
                                if (icon) {
                                    var p = Quickshell.iconPath(icon, "")
                                    if (p) return p
                                }
                                var app = root.notifItem ? (root.notifItem.appName || "") : ""
                                if (app) {
                                    var pApp = Quickshell.iconPath(app.toLowerCase(), "")
                                    if (pApp) return pApp
                                    var pDash = Quickshell.iconPath(app.toLowerCase().replace(/\s+/g, "-"), "")
                                    if (pDash) return pDash
                                }
                                return ""
                            }
                            visible: status === Image.Ready && source !== ""
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !iconImg.visible
                            text: {
                                var n = root.notifItem ? (root.notifItem.appName || "") : ""
                                return n.length > 0 ? n.charAt(0).toUpperCase() : "•"
                            }
                            font.family: "Manrope"
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            color: CarbonCore.theme.accent
                        }
                    }

                    // 6px Unread Accent Dot
                    Rectangle {
                        visible: root.isUnread
                        Layout.preferredWidth: 6
                        Layout.preferredHeight: 6
                        radius: 3
                        color: CarbonCore.theme.accent
                    }

                    // App Name in 11px bold uppercase
                    Text {
                        text: {
                            var app = root.notifItem ? (root.notifItem.appName || "System") : "System"
                            return app.toUpperCase()
                        }
                        font.family: "Manrope"
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        font.letterSpacing: 0.6
                        color: CarbonCore.theme.fgDim
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    // Relative Timestamp ("now", "2m", "1h")
                    Text {
                        text: root.notifItem ? (root.notifItem.timeStr || "now") : "now"
                        font.family: "Manrope"
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: CarbonCore.theme.fgFaint
                        Layout.alignment: Qt.AlignRight
                    }
                }

                // ── Middle: Summary in 13px weight 700 ──
                Text {
                    Layout.fillWidth: true
                    text: root.notifItem ? (root.notifItem.summary || "Notification") : "Notification"
                    font.family: "Manrope"
                    font.pixelSize: 13
                    font.weight: Font.Bold
                    color: CarbonCore.theme.fg
                    wrapMode: Text.Wrap
                    maximumLineCount: root.isExpanded ? 4 : 2
                    elide: Text.ElideRight
                    visible: text.length > 0
                }

                // ── Bottom: Body in 12px ──
                Text {
                    Layout.fillWidth: true
                    text: root.notifItem ? (root.notifItem.body || "") : ""
                    font.family: "Manrope"
                    font.pixelSize: 12
                    font.weight: Font.Normal
                    lineHeight: 1.25
                    color: CarbonCore.theme.fgDim
                    wrapMode: Text.Wrap
                    maximumLineCount: root.isExpanded ? 8 : 2
                    elide: Text.ElideRight
                    visible: text.length > 0
                }

                // ── Action Pills (Revealed when expanded) ──
                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    spacing: 6
                    visible: root.isExpanded

                    Repeater {
                        model: root.actionsList
                        delegate: Rectangle {
                            id: actBtn
                            required property var modelData
                            height: 24
                            width: actText.implicitWidth + 16
                            radius: 12
                            color: actMouse.containsMouse ? CarbonCore.theme.bgHover : Qt.rgba(255/255, 255/255, 255/255, 0.08)
                            border.width: 1
                            border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.30)

                            Text {
                                id: actText
                                anchors.centerIn: parent
                                text: actBtn.modelData.text || "Action"
                                font.family: "Manrope"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: CarbonCore.theme.fg
                            }

                            MouseArea {
                                id: actMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (actBtn.modelData && typeof actBtn.modelData.invoke === "function") {
                                        actBtn.modelData.invoke()
                                    }
                                    root.actionInvoked(root.notifItem, actBtn.modelData)
                                }
                            }
                        }
                    }

                    // Explicit "Dismiss" Pill
                    Rectangle {
                        id: dismissPill
                        height: 24
                        width: dismissText.implicitWidth + 16
                        radius: 12
                        color: dismissMouse.containsMouse ? Qt.rgba(CarbonCore.theme.err.r, CarbonCore.theme.err.g, CarbonCore.theme.err.b, 0.25) : Qt.rgba(255/255, 255/255, 255/255, 0.06)
                        border.width: 1
                        border.color: dismissMouse.containsMouse ? CarbonCore.theme.err : Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.25)

                        Text {
                            id: dismissText
                            anchors.centerIn: parent
                            text: "Dismiss"
                            font.family: "Manrope"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: dismissMouse.containsMouse ? CarbonCore.theme.err : CarbonCore.theme.fgDim
                        }

                        MouseArea {
                            id: dismissMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                slideOutAnim.restart()
                            }
                        }
                    }
                }
            }
        }
    }
    // === modules/visualizers/VisualizerHost.qml ===
    /**
     * VisualizerHost:
     * Dynamic host and audio source manager for Nucleus audio visualizers.
     * 
     * - Manages single cava child process on-demand (only while playing & visible)
     * - Parses 48 audio bands normalized to 0.0..1.0
     * - Reads musicVisualizer ("liquidHalo" | "none") from carbon-bar-mode.json
     * - Modular design registry: adding a new design requires only 1 file and 1 registry entry
     */
    component VisualizerHost: Item {
        id: root

        /* ── Visibility / Activation Gating ── */
        property bool hostVisible: true
        readonly property bool isPlaying: {
            if (CarbonCore.lyricsService.isPlaying) return true
            if (Mpris.players) {
                var list = Mpris.players.values !== undefined ? Mpris.players.values : Mpris.players
                if (list && list.length > 0) {
                    for (var i = 0; i < list.length; i++) {
                        if (list[i] && list[i].playbackState === MprisPlaybackState.Playing) return true
                    }
                }
            }
            return false
        }
        readonly property bool activeAndVisible: hostVisible && (root.opacity > 0.05) && root.visible

        implicitWidth: 140
        implicitHeight: 140

        /* ── Audio Bands Data (48 bands, 0.0 .. 1.0) ── */
        property var bands: []

        function resetBands() {
            var arr = new Array(48)
            for (var i = 0; i < 48; i++) {
                arr[i] = 0.0
            }
            root.bands = arr
        }

        Component.onCompleted: {
            root.resetBands()
            root.reloadConfig()
        }

        /* ── Configuration: musicVisualizer ("liquidHalo" | "none") ── */
        property string visualizerDesign: "liquidHalo"
        readonly property string configDir: Quickshell.env("CARBON_CONFIG_DIR") || ((Quickshell.env("HOME") || "") + "/.config/carbon")
        readonly property string configPath: root.configDir + "/carbon-bar-mode.json"

        FileView {
            id: cfgFile
            path: root.configPath
            watchChanges: true
            blockLoading: true
            printErrors: false
            onLoaded: root.reloadConfig()
            onFileChanged: root.reloadConfig()
        }

        function reloadConfig() {
            try {
                var txt = cfgFile.text().trim()
                if (txt.length > 0) {
                    var d = JSON.parse(txt)
                    if (d.musicVisualizer !== undefined && d.musicVisualizer !== null) {
                        root.visualizerDesign = String(d.musicVisualizer).trim()
                        return
                    }
                }
            } catch (e) {
                console.log("[VisualizerHost] Config parse error:", e)
            }
            root.visualizerDesign = "liquidHalo"
        }

        /* ── Cava Subprocess Pipeline (Runs ONLY when active, visible, and playing) ── */
        readonly property bool cavaNeeded: (root.visualizerDesign !== "none") && root.activeAndVisible && root.isPlaying
        readonly property string cavaConfPath: root.configDir + "/cava-nucleus.conf"

        Process {
            id: cavaProc
            command: ["cava", "-p", root.cavaConfPath]
            running: root.cavaNeeded

            onRunningChanged: {
                if (!running) {
                    root.resetBands()
                }
            }

            stdout: SplitParser {
                splitMarker: "\n"
                onRead: line => {
                    var trimmed = line.trim()
                    if (trimmed.length === 0) return
                    var parts = trimmed.split(";")
                    if (parts.length >= 48) {
                        var vals = new Array(48)
                        for (var i = 0; i < 48; i++) {
                            var n = parseFloat(parts[i]) || 0.0
                            vals[i] = Math.max(0.0, Math.min(1.0, n / 1000.0))
                        }
                        root.bands = vals
                    }
                }
            }
        }

        /* ── Theme Color Roles ── */
        readonly property color colAccent1: (CarbonCore.theme.palette && CarbonCore.theme.palette.teal)
            ? CarbonCore.theme.col(CarbonCore.theme.palette.teal, CarbonCore.theme.accent)
            : CarbonCore.theme.accent
        readonly property color colAccent2: (CarbonCore.theme.palette && CarbonCore.theme.palette.blue)
            ? CarbonCore.theme.col(CarbonCore.theme.palette.blue, CarbonCore.theme.m3secondary)
            : CarbonCore.theme.m3secondary
        readonly property color colAccent3: (CarbonCore.theme.palette && CarbonCore.theme.palette.tertiary)
            ? CarbonCore.theme.col(CarbonCore.theme.palette.tertiary, CarbonCore.theme.m3tertiary)
            : CarbonCore.theme.m3tertiary

        /* ── Reduced Motion Check ── */
        readonly property bool reducedMotion: Boolean(CarbonCore.theme.reducedMotion)

        /* ── Selectable Visualizer Design Registry ── */
        readonly property var designRegistry: ({
            "liquidHalo": "liquidHalo"
        })

        readonly property string selectedSource: (root.visualizerDesign !== "none" && root.designRegistry[root.visualizerDesign])
            ? String(root.designRegistry[root.visualizerDesign])
            : ""

        /* ── Dynamic Design Loader ── */
        Loader {
            id: visualizerLoader
            anchors.fill: parent
            active: root.activeAndVisible && (root.selectedSource !== "")
            sourceComponent: (root.activeAndVisible && root.selectedSource === "liquidHalo") ? compLiquidHalo : null

            onLoaded: {
                if (item) {
                    item.bands = Qt.binding(() => root.bands)
                    item.playing = Qt.binding(() => root.isPlaying && root.activeAndVisible)
                    item.colorAccent1 = Qt.binding(() => root.colAccent1)
                    item.colorAccent2 = Qt.binding(() => root.colAccent2)
                    item.colorAccent3 = Qt.binding(() => root.colAccent3)
                    item.reducedMotion = Qt.binding(() => root.reducedMotion)
                }
            }
        }
    }
    // === modules/visualizers/LiquidHalo.qml ===
    /**
     * LiquidHalo:
     * Siri-style three-layer audio-reactive liquid rings centered on the nucleus.
     *
     * - 3 layered, translucent, closed liquid rings centered at (cx, cy)
     * - Layer 1 (bass): bands 0-5, m=(2,3), amp=16px, accent role 1 (teal)
     * - Layer 2 (mids): bands 6-20, m=(3,5), amp=13px, accent role 2 (blue)
     * - Layer 3 (treble): bands 21-47, m=(4,2), amp=11px, accent role 3 (purple)
     * - Fast attack (0.20), silky release (0.08), low-pass filter (0.10)
     * - Calms into completely motionless, perfect concentric circles when paused/idle
     * - Zero timers or animations run while idle (0% CPU at rest)
     */
    component LiquidHalo: Item {
        id: root

        /* ── Standard Common Visualizer Interface ── */
        property var bands: []
        property bool playing: false
        property color colorAccent1: "#00F0FF"
        property color colorAccent2: "#3B82F6"
        property color colorAccent3: "#A855F7"
        property bool reducedMotion: false

        implicitWidth: 140
        implicitHeight: 140

        /* ── Internal Filter States ── */
        property real stage1Bass: 0.0
        property real drawBass: 0.0
        property real stage1Mids: 0.0
        property real drawMids: 0.0
        property real stage1Treble: 0.0
        property real drawTreble: 0.0

        /* ── Harmonic Phase States (rad) ── */
        property real phase1_1: 0.0
        property real phase1_2: 0.0
        property real phase2_1: 0.0
        property real phase2_2: 0.0
        property real phase3_1: 0.0
        property real phase3_2: 0.0

        /* ── Animation Controller (Endless continuous loop, 0 pause/restart) ── */
        property real speedFactor: 0.18
        property bool isAnimating: false
        property real lastFrameMs: 0.0

        onPlayingChanged: {
            if (playing) isAnimating = true
        }
        onVisibleChanged: {
            if (visible && (playing || drawBass > 0.002 || drawMids > 0.002 || drawTreble > 0.002)) isAnimating = true
        }

        FrameAnimation {
            id: frameAnim
            running: root.isAnimating && root.visible
            onTriggered: root.updateFrame(frameTime)
        }

        function updateFrame(dtSec) {
            var dt = (dtSec && dtSec > 0.0) ? Math.min(32.0, Math.max(8.0, dtSec * 1000.0)) : 16.0

            /* 1. Extract Raw Energies from 48 Cava Bands */
            var rawBass = 0.0
            var rawMids = 0.0
            var rawTreble = 0.0

            if (root.playing && root.bands && root.bands.length >= 48) {
                // Bass: bands 0-5 with transient peak weighting (boosted sensitivity)
                var bSum = 0.0, bPeak = 0.0
                for (var b = 0; b <= 5; b++) {
                    var bv = root.bands[b] || 0.0
                    bSum += bv
                    if (bv > bPeak) bPeak = bv
                }
                rawBass = Math.min(1.0, (bSum / 6.0) * 1.50 + bPeak * 0.35)

                // Mids: bands 6-20 with transient peak weighting
                var mSum = 0.0, mPeak = 0.0
                for (var m = 6; m <= 20; m++) {
                    var mv = root.bands[m] || 0.0
                    mSum += mv
                    if (mv > mPeak) mPeak = mv
                }
                rawMids = Math.min(1.0, (mSum / 15.0) * 1.60 + mPeak * 0.35)

                // Treble: bands 21-47 with transient peak weighting
                var tSum = 0.0, tPeak = 0.0
                for (var t = 21; t <= 47; t++) {
                    var tv = root.bands[t] || 0.0
                    tSum += tv
                    if (tv > tPeak) tPeak = tv
                }
                rawTreble = Math.min(1.0, (tSum / 27.0) * 1.70 + tPeak * 0.35)
            }

            /* 2. Smoothing: Sensitive Attack (0.32), Natural Release (0.10), Low-Pass (0.22) */
            // Bass
            if (rawBass > root.stage1Bass) {
                root.stage1Bass += (rawBass - root.stage1Bass) * 0.32
            } else {
                root.stage1Bass += (rawBass - root.stage1Bass) * 0.10
            }
            root.drawBass += (root.stage1Bass - root.drawBass) * 0.22

            // Mids
            if (rawMids > root.stage1Mids) {
                root.stage1Mids += (rawMids - root.stage1Mids) * 0.32
            } else {
                root.stage1Mids += (rawMids - root.stage1Mids) * 0.10
            }
            root.drawMids += (root.stage1Mids - root.drawMids) * 0.22

            // Treble
            if (rawTreble > root.stage1Treble) {
                root.stage1Treble += (rawTreble - root.stage1Treble) * 0.32
            } else {
                root.stage1Treble += (rawTreble - root.stage1Treble) * 0.10
            }
            root.drawTreble += (root.stage1Treble - root.drawTreble) * 0.22

            /* 3. Speed Factor Easing (continuous seamless loop, relaxes to gentle idle baseline 0.18) */
            const targetSpeed = (root.playing && !root.reducedMotion) ? 1.0 : 0.0
            root.speedFactor += (targetSpeed - root.speedFactor) * (root.playing ? 0.10 : 0.08)

            /* 4. Phase Drift (continuous monotonic advance, never wraps, never snaps) */
            if (!root.reducedMotion && root.speedFactor > 0.0001) {
                // Layer 1 (bass, m=2, 3)
                root.phase1_1 += root.speedFactor * 0.70 * (1.0 + root.drawBass) * (dt / 1000.0)
                root.phase1_2 -= root.speedFactor * 0.50 * (1.0 + root.drawBass) * (dt / 1000.0)

                // Layer 2 (mids, m=3, 5)
                root.phase2_1 -= root.speedFactor * 0.80 * (1.0 + root.drawMids) * (dt / 1000.0)
                root.phase2_2 += root.speedFactor * 0.60 * (1.0 + root.drawMids) * (dt / 1000.0)

                // Layer 3 (treble, m=4, 2)
                root.phase3_1 += root.speedFactor * 0.90 * (1.0 + root.drawTreble) * (dt / 1000.0)
                root.phase3_2 -= root.speedFactor * 0.70 * (1.0 + root.drawTreble) * (dt / 1000.0)
            }

            /* 5. Calmly stop FrameAnimation at rest (0% idle CPU) */
            if (!root.visible || (!root.playing && root.speedFactor < 0.002 && root.drawBass < 0.002 && root.drawMids < 0.002 && root.drawTreble < 0.002)) {
                root.speedFactor = 0.0
                root.drawBass = 0.0
                root.drawMids = 0.0
                root.drawTreble = 0.0
                root.isAnimating = false
            } else {
                root.isAnimating = true
            }

            haloCanvas.requestPaint()
        }

        Component.onCompleted: {
            haloCanvas.requestPaint()
        }

        /* ── Render Canvas ── */
        Canvas {
            id: haloCanvas
            anchors.fill: parent
            renderTarget: Canvas.FramebufferObject
            renderStrategy: Canvas.Threaded

            onPaint: {
                var ctx = getContext("2d")
                ctx.save()
                ctx.clearRect(0, 0, width, height)

                var cx = width / 2.0
                var cy = height / 2.0
                var bassOffset = root.drawBass * 3.8

                // Helper to sample and draw a smooth closed ring (capped at r=48.8 to stay cleanly inside 54px outer ring)
                function drawClosedRing(baseRadius, amp, m1, m2, p1, p2, col) {
                    var samples = 64
                    var step = (2.0 * Math.PI) / samples

                    ctx.beginPath()
                    for (var i = 0; i <= samples; i++) {
                        var theta = i * step
                        var deformation = (amp > 0.0001)
                            ? amp * (0.6 * Math.sin(m1 * theta + p1) + 0.4 * Math.sin(m2 * theta + p2))
                            : 0.0
                        var r = Math.min(48.8, baseRadius + deformation)
                        var px = cx + r * Math.cos(theta)
                        var py = cy + r * Math.sin(theta)

                        if (i === 0) {
                            ctx.moveTo(px, py)
                        } else {
                            ctx.lineTo(px, py)
                        }
                    }
                    ctx.closePath()

                    // Translucent liquid fill
                    ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, 0.22)
                    ctx.fill()

                    // Crisp contour stroke
                    ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.75)
                    ctx.lineWidth = 1.3
                    ctx.stroke()
                }

                // Layer 3 (treble): base 33 + bassOffset + 2.2px, harmonics 4 & 2
                drawClosedRing(
                    33.0 + bassOffset + 2.2,
                    1.8 + root.drawTreble * 9.5,
                    4, 2,
                    root.phase3_1, root.phase3_2,
                    root.colorAccent3
                )

                // Layer 2 (mids): base 33 + bassOffset + 1.1px, harmonics 3 & 5
                drawClosedRing(
                    33.0 + bassOffset + 1.1,
                    2.0 + root.drawMids * 10.5,
                    3, 5,
                    root.phase2_1, root.phase2_2,
                    root.colorAccent2
                )

                // Layer 1 (bass): base 33 + bassOffset + 0.0px, harmonics 2 & 3
                drawClosedRing(
                    33.0 + bassOffset,
                    2.5 + root.drawBass * 12.0,
                    2, 3,
                    root.phase1_1, root.phase1_2,
                    root.colorAccent1
                )

                ctx.restore()
            }
        }
    }
}
