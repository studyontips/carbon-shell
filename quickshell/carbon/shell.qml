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

ShellRoot {
    id: shellRoot

    property bool audioBorderEnabled: true
    property string pendingCommandChannel: "overview"
    property string pendingCommandTelemetryMode: ""
    property var pendingCanvasNode: null

    Timer {
        id: idleGcTimer
        interval: 240000
        repeat: true
        running: !(shellRoot.launcherOpen || shellRoot.spotlightOpen || shellRoot.wallpaperPickerOpen || shellRoot.settingsHubOpen || shellRoot.commandCenterOpen || shellRoot.spatialCanvasOpen || shellRoot.focusHudOpen || shellRoot.overviewOpen || shellRoot.powerOpen || CarbonCore.lockState.isLocked)
        onTriggered: { if (typeof gc === "function") gc() }
    }

    property bool launcherLoaded: false
    property bool spotlightLoaded: false
    property bool wallpaperPickerLoaded: false
    property bool settingsHubLoaded: false
    property bool focusHudLoaded: false
    property bool commandCenterLoaded: false
    property bool spatialCanvasLoaded: false
    property bool mixerLoaded: false
    property bool brightnessLoaded: false
    property bool batteryLoaded: false
    property bool wifiLoaded: false
    property bool btLoaded: false
    property bool trayLoaded: false
    property bool musicLoaded: false
    property bool smallMusicLoaded: false
    property bool powerLoaded: false
    property bool overviewLoaded: false
    property bool lockScreenLoaded: false
    property bool nucleusHubLoaded: false
    property var _activeNucleusHubLoader: null

    Timer { id: nucleusHubUnloadTimer; interval: 300000; onTriggered: { if (!shellRoot.nucleusHubItem.hubOpen && !shellRoot.nucleusHubItem.isClosing) { shellRoot.nucleusHubLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: launcherUnloadTimer; interval: 450; onTriggered: { if (!shellRoot.launcherOpen) { shellRoot.launcherLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: spotlightUnloadTimer; interval: 450; onTriggered: { if (!shellRoot.spotlightOpen) { shellRoot.spotlightLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: wpPickerUnloadTimer; interval: 500; onTriggered: { if (!shellRoot.wallpaperPickerOpen) { shellRoot.wallpaperPickerLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: settingsUnloadTimer; interval: 500; onTriggered: { if (!shellRoot.settingsHubOpen) { shellRoot.settingsHubLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: focusHudUnloadTimer; interval: 900; onTriggered: { if (!shellRoot.focusHudOpen) { shellRoot.focusHudLoaded = false; shellRoot.focusHudItem = null; CarbonCore.scheduleGc() } } }
    Timer { id: ccUnloadTimer; interval: 500; onTriggered: { if (!shellRoot.commandCenterOpen && !shellRoot.commandCenterAnimatingOut) { shellRoot.commandCenterLoaded = false; shellRoot.commandCenterItem = null; CarbonCore.scheduleGc() } } }
    Timer { id: scUnloadTimer; interval: 550; onTriggered: { if (!shellRoot.spatialCanvasOpen && !shellRoot.spatialCanvasAnimatingOut) { shellRoot.spatialCanvasLoaded = false; shellRoot.spatialCanvasItem = null; CarbonCore.scheduleGc() } } }
    Timer { id: mixerUnloadTimer; interval: 450; onTriggered: { if (!shellRoot.mixerOpen) { shellRoot.mixerLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: brightUnloadTimer; interval: 450; onTriggered: { if (!shellRoot.brightnessOpen) { shellRoot.brightnessLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: batUnloadTimer; interval: 450; onTriggered: { if (!shellRoot.batteryOpen) { shellRoot.batteryLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: wifiUnloadTimer; interval: 450; onTriggered: { if (!shellRoot.wifiOpen) { shellRoot.wifiLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: btUnloadTimer; interval: 450; onTriggered: { if (!shellRoot.btOpen) { shellRoot.btLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: trayUnloadTimer; interval: 450; onTriggered: { if (!shellRoot.trayOpen) { shellRoot.trayLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: musicUnloadTimer; interval: 500; onTriggered: { if (!shellRoot.musicOpen) { shellRoot.musicLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: smallMusicUnloadTimer; interval: 450; onTriggered: { if (!shellRoot.smallMusicOpen) { shellRoot.smallMusicLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: powerUnloadTimer; interval: 450; onTriggered: { if (!shellRoot.powerOpen) { shellRoot.powerLoaded = false; CarbonCore.scheduleGc() } } }
    Timer { id: overviewUnloadTimer; interval: 450; onTriggered: { if (!shellRoot.overviewOpen) { shellRoot.overviewLoaded = false; CarbonCore.scheduleGc() } } }

    Connections {
        target: shellRoot
        function onLauncherOpenChanged() { if (shellRoot.launcherOpen) { launcherUnloadTimer.stop(); shellRoot.launcherLoaded = true } else launcherUnloadTimer.restart() }
        function onSpotlightOpenChanged() { if (shellRoot.spotlightOpen) { spotlightUnloadTimer.stop(); shellRoot.spotlightLoaded = true } else spotlightUnloadTimer.restart() }
        function onWallpaperPickerOpenChanged() { if (shellRoot.wallpaperPickerOpen) { wpPickerUnloadTimer.stop(); shellRoot.wallpaperPickerLoaded = true } else wpPickerUnloadTimer.restart() }
        function onSettingsHubOpenChanged() { if (shellRoot.settingsHubOpen) { settingsUnloadTimer.stop(); shellRoot.settingsHubLoaded = true } else settingsUnloadTimer.restart() }
        function onFocusHudOpenChanged() { if (shellRoot.focusHudOpen) { focusHudUnloadTimer.stop(); shellRoot.focusHudLoaded = true } else focusHudUnloadTimer.restart() }
        function onCommandCenterOpenChanged() {
            CarbonCore.globalState.isCommandCenterOpen = shellRoot.spatialCanvasOpen || shellRoot.commandCenterOpen
            if (shellRoot.commandCenterOpen) { ccUnloadTimer.stop(); shellRoot.commandCenterLoaded = true } else ccUnloadTimer.restart()
        }
        function onSpatialCanvasOpenChanged() {
            CarbonCore.globalState.isCommandCenterOpen = shellRoot.spatialCanvasOpen || shellRoot.commandCenterOpen
            if (shellRoot.spatialCanvasOpen) { scUnloadTimer.stop(); shellRoot.spatialCanvasLoaded = true } else scUnloadTimer.restart()
        }
        function onMixerOpenChanged() { if (shellRoot.mixerOpen) { mixerUnloadTimer.stop(); shellRoot.mixerLoaded = true } else mixerUnloadTimer.restart() }
        function onBrightnessOpenChanged() { if (shellRoot.brightnessOpen) { brightUnloadTimer.stop(); shellRoot.brightnessLoaded = true } else brightUnloadTimer.restart() }
        function onBatteryOpenChanged() { if (shellRoot.batteryOpen) { batUnloadTimer.stop(); shellRoot.batteryLoaded = true } else batUnloadTimer.restart() }
        function onWifiOpenChanged() { if (shellRoot.wifiOpen) { wifiUnloadTimer.stop(); shellRoot.wifiLoaded = true } else wifiUnloadTimer.restart() }
        function onBtOpenChanged() { if (shellRoot.btOpen) { btUnloadTimer.stop(); shellRoot.btLoaded = true } else btUnloadTimer.restart() }
        function onTrayOpenChanged() { if (shellRoot.trayOpen) { trayUnloadTimer.stop(); shellRoot.trayLoaded = true } else trayUnloadTimer.restart() }
        function onMusicOpenChanged() { if (shellRoot.musicOpen) { musicUnloadTimer.stop(); shellRoot.musicLoaded = true } else musicUnloadTimer.restart() }
        function onSmallMusicOpenChanged() { if (shellRoot.smallMusicOpen) { smallMusicUnloadTimer.stop(); shellRoot.smallMusicLoaded = true } else smallMusicUnloadTimer.restart() }
        function onPowerOpenChanged() { if (shellRoot.powerOpen) { powerUnloadTimer.stop(); shellRoot.powerLoaded = true } else powerUnloadTimer.restart() }
        function onOverviewOpenChanged() { if (shellRoot.overviewOpen) { overviewUnloadTimer.stop(); shellRoot.overviewLoaded = true } else overviewUnloadTimer.restart() }
    }

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string carbonConfigDir: Quickshell.env("CARBON_CONFIG_DIR") || (shellRoot.home + "/.config/carbon")
    property bool launcherOpen: false
    property bool wallpaperPickerOpen: false
    property bool settingsHubOpen: false
    property string settingsHubActiveTab: "Appearance"
    property real shellScale: (CarbonCore.theme && CarbonCore.theme.shellScale !== undefined) ? CarbonCore.theme.shellScale : 1.0
    property string wallpaperSource: "local"
    property var wallpaperModItem: null
    property var launcherItem: null
    property var spotlightItem: null
    property var controlsItem: null
    property var musicItem: null
    property var smallMusicItem: null
    property var wpItem: null
    property var mixerItem: null
    property var brightnessItem: null
    property var batteryItem: null
    property var wifiItem: null
    property var btItem: null
    property var trayItem: null
    property var notifItem: null
    property var calendarItem: null
    property var centerDashboardItem: null
    property var focusHudItem: null
    property var commandCenterItem: null
    property var spatialCanvasItem: null

    property bool commandCenterOpen: false
    property bool commandCenterAnimatingOut: false
    function openCommandCenter() {
        shellRoot.closeAllPopupsExcept("commandCenter")
        shellRoot.commandCenterAnimatingOut = false
        shellRoot.commandCenterOpen = true
        shellRoot.pendingCommandChannel = "overview"
        shellRoot.pendingCommandTelemetryMode = ""
        if (shellRoot.commandCenterItem) shellRoot.commandCenterItem.currentChannel = "overview"
    }
    function closeCommandCenter() {
        if (!shellRoot.commandCenterOpen && !shellRoot.commandCenterAnimatingOut) return
        shellRoot.commandCenterAnimatingOut = true
        shellRoot.commandCenterOpen = false
    }
    property real lastCommandCenterToggleTime: 0
    function toggleCommandCenter() {
        var now = Date.now()
        if (now - shellRoot.lastCommandCenterToggleTime < 250) return
        shellRoot.lastCommandCenterToggleTime = now
        if (shellRoot.commandCenterOpen) shellRoot.closeCommandCenter()
        else shellRoot.openCommandCenter()
    }

    property bool spatialCanvasOpen: false
    property bool spatialCanvasAnimatingOut: false
    function openSpatialCanvas() {
        shellRoot.closeAllPopupsExcept("spatialCanvas")
        shellRoot.spatialCanvasAnimatingOut = false
        shellRoot.spatialCanvasOpen = true
        shellRoot.pendingCanvasNode = null
        if (shellRoot.spatialCanvasItem) shellRoot.spatialCanvasItem.zoomToOverview()
    }
    function openSpatialCanvasNode(gx, gy) {
        shellRoot.closeAllPopupsExcept("spatialCanvas")
        shellRoot.spatialCanvasAnimatingOut = false
        shellRoot.spatialCanvasOpen = true
        shellRoot.pendingCanvasNode = ({ gx: gx, gy: gy })
        if (shellRoot.spatialCanvasItem) {
            shellRoot.spatialCanvasItem.zoomToNode(gx, gy)
        }
    }
    function closeSpatialCanvas() {
        if (!shellRoot.spatialCanvasOpen && !shellRoot.spatialCanvasAnimatingOut) return
        shellRoot.spatialCanvasAnimatingOut = true
        shellRoot.spatialCanvasOpen = false
    }
    property real lastSpatialCanvasToggleTime: 0
    function toggleSpatialCanvas() {
        var now = Date.now()
        if (now - shellRoot.lastSpatialCanvasToggleTime < 250) return
        shellRoot.lastSpatialCanvasToggleTime = now
        if (shellRoot.spatialCanvasOpen) shellRoot.closeSpatialCanvas()
        else shellRoot.openSpatialCanvas()
    }

    property bool focusHudOpen: false
    function openFocusHud() {
        shellRoot.closeAllPopupsExcept("focus")
        shellRoot.focusHudOpen = true
    }
    function closeFocusHud() {
        if (shellRoot.focusHudItem && typeof shellRoot.focusHudItem.cleanupBeforeHide === "function") {
            shellRoot.focusHudItem.cleanupBeforeHide()
        }
        shellRoot.focusHudOpen = false
    }
    function toggleFocusHud() {
        if (shellRoot.focusHudOpen) shellRoot.closeFocusHud()
        else shellRoot.openFocusHud()
    }

    property bool spotlightOpen: false
    function openSpotlight() {
        shellRoot.closeAllPopupsExcept("spotlight")
        shellRoot.launcherOpen = false
        shellRoot.spotlightOpen = true
    }
    function closeSpotlight() {
        shellRoot.spotlightOpen = false
    }
    function toggleSpotlight() {
        if (shellRoot.spotlightOpen) shellRoot.closeSpotlight()
        else shellRoot.openSpotlight()
    }

    /* Launcher style */
    property string launcherStyle: "spotlight"

    FileView {
        id: launcherConfigFile
        path: shellRoot.carbonConfigDir + "/carbon-launcher.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: shellRoot.reloadLauncherConfig()
        onFileChanged: shellRoot.reloadLauncherConfig()
    }

    FileView {
        id: hyprLauncherConfigFile
        path: shellRoot.home + "/.config/hypr/carbon-launcher.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: shellRoot.reloadLauncherConfig()
        onFileChanged: shellRoot.reloadLauncherConfig()
    }

    function reloadLauncherConfig() {
        try {
            var txt = launcherConfigFile.text()
            if (!txt || txt.trim().length === 0) txt = hyprLauncherConfigFile.text()
            if (!txt || txt.trim().length === 0) return
            var d = JSON.parse(txt)
            if (d && (d.launcherStyle || d.defaultLauncher)) {
                shellRoot.launcherStyle = d.launcherStyle || d.defaultLauncher
            }
        } catch (e) {
            console.log("Error loading launcher config: " + e)
        }
    }

    function toggleDefaultLauncher() {
        if (shellRoot.launcherStyle === "launcher") {
            shellRoot.toggleLauncher()
        } else {
            shellRoot.toggleSpotlight()
        }
    }

    function closeAllPopupsExcept(keep) {
        if (shellRoot.nucleusHubItem && shellRoot.nucleusHubItem.hubOpen) {
            shellRoot.nucleusHubItem.close()
        }
        if (keep !== "spotlight") { shellRoot.spotlightOpen = false }
        if (keep !== "launcher") { shellRoot.launcherOpen = false }
        if (keep !== "mixer") { shellRoot.mixerOpen = false; shellRoot.mixerPinned = false }
        if (keep !== "brightness") { shellRoot.brightnessOpen = false; shellRoot.brightnessPinned = false }
        if (keep !== "battery") { shellRoot.batteryOpen = false; shellRoot.batteryPinned = false }
        if (keep !== "tray") { shellRoot.trayOpen = false; shellRoot.trayPinned = false }
        if (keep !== "music") { shellRoot.musicOpen = false; shellRoot.musicPinned = false; shellRoot.musicHovered = false }
        if (keep !== "smallMusic") { shellRoot.smallMusicOpen = false; shellRoot.smallMusicPinned = false; shellRoot.smallMusicHovered = false }
        if (keep !== "wifi") { shellRoot.wifiOpen = false; shellRoot.wifiPinned = false }
        if (keep !== "bt") { shellRoot.btOpen = false; shellRoot.btPinned = false }
        if (keep !== "calendar") { shellRoot.calendarOpen = false; shellRoot.calendarPinned = false }
        if (keep !== "notif") { shellRoot.notifOpen = false; shellRoot.notifPinned = false }
        if (keep !== "centerDashboard") { shellRoot.centerDashboardOpen = false; shellRoot.centerDashboardPinned = false }
        if (keep !== "controls") { shellRoot.controlsVisible = false; shellRoot.controlsPinned = false }
        if (keep !== "commandCenter") { shellRoot.commandCenterOpen = false; shellRoot.commandCenterAnimatingOut = false }
        if (keep !== "spatialCanvas") { shellRoot.spatialCanvasOpen = false; shellRoot.spatialCanvasAnimatingOut = false }
        if (keep !== "focus") { shellRoot.closeFocusHud() }
        if (keep !== "settings") { shellRoot.settingsHubOpen = false }
    }

    property bool smallMusicOpen: false
    property bool smallMusicPinned: false
    property bool smallMusicHovered: false
    function openSmallMusic() {
        shellRoot.closeAllPopupsExcept("smallMusic")
        shellRoot.smallMusicOpen = true
    }
    function closeSmallMusic() { shellRoot.smallMusicOpen = false; shellRoot.smallMusicPinned = false }
    function toggleSmallMusic() {
        if (shellRoot.smallMusicOpen) {
            shellRoot.closeSmallMusic()
        } else {
            shellRoot.closeAllPopupsExcept("smallMusic")
            shellRoot.smallMusicPinned = true
            shellRoot.smallMusicOpen = true
        }
    }

    Timer {
        id: smallMusicLeaveTimer
        interval: 350
        onTriggered: {
            if ((shellRoot.barMode !== "minimal" || !shellRoot.smallMusicPinned) && !shellRoot.smallMusicHovered) shellRoot.closeSmallMusic()
        }
    }

    /* Calendar popup state */
    property bool calendarOpen: false
    property bool calendarPinned: false
    property bool centerDashboardAwaitingHover: false
    function openCalendar() {
        if (shellRoot.barMode === "nucleus") {
            if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.openCalendarMode()
            return
        }
        centerDashboardLeaveTimer.stop()
        shellRoot.centerDashboardPinned = false
        shellRoot.centerDashboardAwaitingHover = true
        shellRoot.openCenterDashboard()
        centerDashboardLeaveTimer.interval = 1000
        centerDashboardLeaveTimer.restart()
    }
    function closeCalendar() {
        if (shellRoot.barMode === "nucleus") {
            if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.activeMode = "hub"
            return
        }
        shellRoot.closeCenterDashboard()
    }
    function toggleCalendar() {
        if (shellRoot.barMode === "nucleus") {
            if (shellRoot.nucleusHubItem) {
                if (shellRoot.nucleusHubItem.hubOpen && shellRoot.nucleusHubItem.activeMode === "calendar") {
                    shellRoot.nucleusHubItem.close()
                } else {
                    shellRoot.nucleusHubItem.openCalendarMode()
                }
            }
            return
        }
        shellRoot.toggleCenterDashboard()
    }

    onCalendarOpenChanged: {
        if (shellRoot.calendarOpen) { calendarOutTimer.stop(); shellRoot.calendarHidden = false }
        else { calendarOutTimer.restart() }
    }

    Timer {
        id: calendarLeaveTimer
        interval: 400
        onTriggered: {
            if (!shellRoot.calendarPinned && !shellRoot.calendarHovered) shellRoot.closeCalendar()
        }
    }

    Timer {
        id: calendarOutTimer
        interval: 90
        onTriggered: shellRoot.calendarHidden = true
    }

    /* Center Dashboard state */
    property var notchCenterItem: null
    property bool centerDashboardOpen: false
    property bool centerDashboardPinned: false
    property bool centerDashboardHovered: false
    property bool centerDashboardHidden: true

    function openCenterDashboard(pinned) {
        centerDashboardLeaveTimer.stop()
        shellRoot.closeAllPopupsExcept("centerDashboard")
        if (pinned !== undefined) shellRoot.centerDashboardPinned = pinned
        else shellRoot.centerDashboardPinned = true
        shellRoot.centerDashboardOpen = true
    }
    function closeCenterDashboard(force) {
        shellRoot.centerDashboardPinned = false
        shellRoot.centerDashboardOpen = false
    }
    function toggleCenterDashboard() {
        if (shellRoot.centerDashboardOpen) {
            shellRoot.centerDashboardPinned = false
            shellRoot.centerDashboardOpen = false
        } else {
            shellRoot.closeAllPopupsExcept("centerDashboard")
            shellRoot.centerDashboardPinned = true
            shellRoot.centerDashboardOpen = true
        }
    }

    onCenterDashboardOpenChanged: {
        if (shellRoot.centerDashboardOpen) {
            centerDashboardOutTimer.stop()
            shellRoot.centerDashboardHidden = false
        } else {
            centerDashboardOutTimer.restart()
        }
    }

    Timer {
        id: centerDashboardLeaveTimer
        interval: 450
        onTriggered: {
            if (!shellRoot.centerDashboardPinned && !shellRoot.centerDashboardHovered) {
                shellRoot.centerDashboardAwaitingHover = false
                shellRoot.closeCenterDashboard()
            }
        }
    }

    Timer {
        id: centerDashboardOutTimer
        interval: 180
        onTriggered: shellRoot.centerDashboardHidden = true
    }

    /* Mixer popup state: open/pinned (click) or hover-release behaviour. */
    property bool mixerOpen: false
    property bool mixerPinned: false
    property bool mixerHovered: false
    property bool mixerHidden: true

    function openMixer() {
        shellRoot.closeAllPopupsExcept("mixer")
        shellRoot.mixerOpen = true
    }
    function closeMixer() { shellRoot.mixerOpen = false; shellRoot.mixerPinned = false }
    function toggleMixer() {
        if (shellRoot.mixerOpen) { shellRoot.closeMixer() }
        else { shellRoot.closeAllPopupsExcept("mixer"); shellRoot.mixerPinned = true; shellRoot.mixerOpen = true }
    }

    onMixerOpenChanged: {
        if (shellRoot.mixerOpen) { mixerOutTimer.stop(); shellRoot.mixerHidden = false }
        else { mixerOutTimer.restart() }
    }

    /* Hover-leave: close briefly after the pointer leaves both the bar icon
     * and the popup, unless the popup is pinned (clicked). */
    Timer {
        id: mixerLeaveTimer
        interval: 350
        onTriggered: {
            if (!shellRoot.mixerPinned && !shellRoot.mixerHovered) shellRoot.closeMixer()
        }
    }

    /* Fade-out grace: keep the window alive a moment so the close animation
     * is visible before the layer surface unmaps. */
    Timer {
        id: mixerOutTimer
        interval: 90
        onTriggered: shellRoot.mixerHidden = true
    }

    /* Brightness popup state: open/pinned (click) or hover-release behaviour. */
    property bool brightnessOpen: false
    property bool brightnessPinned: false
    property bool brightnessHovered: false
    property bool brightnessHidden: true

    function openBrightness() {
        shellRoot.closeAllPopupsExcept("brightness")
        shellRoot.brightnessOpen = true
    }
    function closeBrightness() { shellRoot.brightnessOpen = false; shellRoot.brightnessPinned = false }
    function toggleBrightness() {
        if (shellRoot.brightnessOpen) { shellRoot.closeBrightness() }
        else { shellRoot.closeAllPopupsExcept("brightness"); shellRoot.brightnessPinned = true; shellRoot.brightnessOpen = true }
    }

    onBrightnessOpenChanged: {
        if (shellRoot.brightnessOpen) { brightnessOutTimer.stop(); shellRoot.brightnessHidden = false }
        else { brightnessOutTimer.restart() }
    }

    Timer {
        id: brightnessLeaveTimer
        interval: 350
        onTriggered: {
            if (!shellRoot.brightnessPinned && !shellRoot.brightnessHovered) shellRoot.closeBrightness()
        }
    }

    Timer {
        id: brightnessOutTimer
        interval: 90
        onTriggered: shellRoot.brightnessHidden = true
    }

    /* Battery popup state: open/pinned (click) or hover-release behaviour. */
    property bool batteryOpen: false
    property bool batteryPinned: false
    property bool batteryHovered: false
    property bool batteryHidden: true

    function openBattery() {
        if (shellRoot.barMode === "pill") {
            shellRoot.closeAllPopupsExcept("controls")
            shellRoot.controlsPinned = true
            shellRoot.controlsVisible = true
            if (controlsItem) {
                controlsItem.wifiPopupOpen = false
                controlsItem.btPopupOpen = false
                controlsItem.audioPopupOpen = false
                controlsItem.mode = 2
            }
        } else {
            shellRoot.closeAllPopupsExcept("battery")
            shellRoot.batteryOpen = true
        }
    }
    function closeBattery() {
        if (shellRoot.barMode === "pill") {
            shellRoot.closeControls()
        } else {
            shellRoot.batteryOpen = false
            shellRoot.batteryPinned = false
        }
    }
    function toggleBattery() {
        if (shellRoot.barMode === "pill") {
            if (shellRoot.controlsVisible && controlsItem && controlsItem.mode === 2) {
                shellRoot.closeControls()
            } else {
                shellRoot.closeAllPopupsExcept("controls")
                shellRoot.controlsPinned = true
                shellRoot.controlsVisible = true
                if (controlsItem) {
                    controlsItem.wifiPopupOpen = false
                    controlsItem.btPopupOpen = false
                    controlsItem.audioPopupOpen = false
                    controlsItem.mode = 2
                }
            }
        } else {
            if (shellRoot.batteryOpen) {
                shellRoot.closeBattery()
            } else {
                shellRoot.closeAllPopupsExcept("battery")
                shellRoot.batteryPinned = true
                shellRoot.batteryOpen = true
            }
        }
    }

    onBatteryOpenChanged: {
        if (shellRoot.batteryOpen) { batteryOutTimer.stop(); shellRoot.batteryHidden = false }
        else { batteryOutTimer.restart() }
    }

    Timer {
        id: batteryLeaveTimer
        interval: 350
        onTriggered: {
            if (!shellRoot.batteryPinned && !shellRoot.batteryHovered) shellRoot.closeBattery()
        }
    }

    Timer {
        id: batteryOutTimer
        interval: 90
        onTriggered: shellRoot.batteryHidden = true
    }

    /* Notification Popup State */
    property bool notifOpen: false
    property bool notifPinned: false
    property bool notifHovered: false
    property bool notifHidden: true

    function openNotif() {
        shellRoot.closeAllPopupsExcept("notif")
        shellRoot.notifOpen = true
    }
    function closeNotif() {
        shellRoot.notifOpen = false
        shellRoot.notifPinned = false
    }
    function toggleNotif() {
        if (shellRoot.notifOpen) {
            shellRoot.closeNotif()
        } else {
            shellRoot.closeAllPopupsExcept("notif")
            shellRoot.notifPinned = true
            shellRoot.notifOpen = true
        }
    }

    onNotifOpenChanged: {
        if (shellRoot.notifOpen) { notifOutTimer.stop(); shellRoot.notifHidden = false }
        else { notifOutTimer.restart() }
    }
    Timer {
        id: notifOutTimer
        interval: 240
        onTriggered: shellRoot.notifHidden = true
    }
    property bool trayOpen: false
    property bool trayPinned: false
    property bool trayHovered: false
    property bool trayHidden: true

    function openTray() {
        shellRoot.closeAllPopupsExcept("tray")
        shellRoot.trayOpen = true
    }
    function closeTray() { shellRoot.trayOpen = false; shellRoot.trayPinned = false }
    function toggleTray() {
        if (shellRoot.trayOpen) {
            shellRoot.closeTray()
        } else {
            shellRoot.closeAllPopupsExcept("tray")
            shellRoot.trayPinned = true
            shellRoot.trayOpen = true
        }
    }

    onTrayOpenChanged: {
        if (shellRoot.trayOpen) { trayOutTimer.stop(); shellRoot.trayHidden = false }
        else { trayOutTimer.restart() }
    }

    Timer {
        id: trayLeaveTimer
        interval: 350
        onTriggered: {
            if (!shellRoot.trayPinned && !shellRoot.trayHovered) shellRoot.closeTray()
        }
    }

    Timer {
        id: trayOutTimer
        interval: 90
        onTriggered: shellRoot.trayHidden = true
    }

    /* Wifi popup state */
    property bool wifiOpen: false
    property bool wifiPinned: false
    property bool wifiHovered: false
    property bool wifiHidden: true

    function openWifi() {
        if (shellRoot.barMode === "pill") {
            shellRoot.closeAllPopupsExcept("controls")
            shellRoot.controlsPinned = true
            shellRoot.controlsVisible = true
            if (controlsItem) {
                controlsItem.mode = 0
                controlsItem.openWifiDetails()
            }
        } else {
            shellRoot.closeAllPopupsExcept("wifi")
            if (!wifiProbe.running) wifiProbe.running = true
            if (!wifiNameProbe.running) wifiNameProbe.running = true
            shellRoot.wifiOpen = true
        }
    }
    function closeWifi() {
        if (shellRoot.barMode === "pill") {
            shellRoot.closeControls()
        } else {
            shellRoot.wifiOpen = false
            shellRoot.wifiPinned = false
        }
    }
    function toggleWifi() {
        if (shellRoot.barMode === "pill") {
            if (shellRoot.controlsVisible && controlsItem && controlsItem.wifiPopupOpen) {
                shellRoot.closeControls()
            } else {
                shellRoot.closeAllPopupsExcept("controls")
                shellRoot.controlsPinned = true
                shellRoot.controlsVisible = true
                if (controlsItem) {
                    controlsItem.mode = 0
                    controlsItem.openWifiDetails()
                }
            }
        } else {
            if (shellRoot.wifiOpen) { shellRoot.closeWifi() }
            else { shellRoot.closeAllPopupsExcept("wifi"); shellRoot.wifiPinned = true; shellRoot.wifiOpen = true }
        }
    }

    onWifiOpenChanged: {
        if (shellRoot.wifiOpen) { wifiOutTimer.stop(); shellRoot.wifiHidden = false }
        else { wifiOutTimer.restart() }
    }

    Timer {
        id: wifiLeaveTimer
        interval: 350
        onTriggered: {
            if (!shellRoot.wifiPinned && !shellRoot.wifiHovered) shellRoot.closeWifi()
        }
    }

    Timer {
        id: wifiOutTimer
        interval: 90
        onTriggered: shellRoot.wifiHidden = true
    }

    /* Bluetooth popup state */
    property bool btOpen: false
    property bool btPinned: false
    property bool btHovered: false
    property bool btHidden: true

    function openBt() {
        if (shellRoot.barMode === "pill") {
            shellRoot.closeAllPopupsExcept("controls")
            shellRoot.controlsPinned = true
            shellRoot.controlsVisible = true
            if (controlsItem) {
                controlsItem.mode = 0
                controlsItem.openBtDetails()
            }
        } else {
            shellRoot.closeAllPopupsExcept("bt")
            if (!btProbe.running) btProbe.running = true
            if (!btNameProbe.running) btNameProbe.running = true
            shellRoot.btOpen = true
        }
    }
    function closeBt() {
        if (shellRoot.barMode === "pill") {
            shellRoot.closeControls()
        } else {
            shellRoot.btOpen = false
            shellRoot.btPinned = false
        }
    }
    function toggleBt() {
        if (shellRoot.barMode === "pill") {
            if (shellRoot.controlsVisible && controlsItem && controlsItem.btPopupOpen) {
                shellRoot.closeControls()
            } else {
                shellRoot.closeAllPopupsExcept("controls")
                shellRoot.controlsPinned = true
                shellRoot.controlsVisible = true
                if (controlsItem) {
                    controlsItem.mode = 0
                    controlsItem.openBtDetails()
                }
            }
        } else {
            if (shellRoot.btOpen) { shellRoot.closeBt() }
            else { shellRoot.closeAllPopupsExcept("bt"); shellRoot.btPinned = true; shellRoot.btOpen = true }
        }
    }

    onBtOpenChanged: {
        if (shellRoot.btOpen) { btOutTimer.stop(); shellRoot.btHidden = false }
        else { btOutTimer.restart() }
    }

    Timer {
        id: btLeaveTimer
        interval: 350
        onTriggered: {
            if (!shellRoot.btPinned && !shellRoot.btHovered) shellRoot.closeBt()
        }
    }

    Timer {
        id: btOutTimer
        interval: 90
        onTriggered: shellRoot.btHidden = true
    }

    /* ── Zero-process Native Networking & Bluetooth (Obsidian-style) ── */
    readonly property var _wifiDev: {
        const devs = Networking.devices ? Networking.devices.values : []
        for (let i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi) return devs[i]
        }
        return null
    }
    readonly property var _connectedWifiNet: {
        if (!_wifiDev || !_wifiDev.networks) return null
        const nets = _wifiDev.networks.values
        for (let i = 0; i < nets.length; i++) {
            if (nets[i].connected) return nets[i]
        }
        return null
    }
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property string wifiName: _connectedWifiNet ? (_connectedWifiNet.name || "") : ""
    function toggleWifiPower() { Networking.wifiEnabled = !Networking.wifiEnabled }

    readonly property bool btOn: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
    readonly property string btName: {
        if (!Bluetooth.devices) return ""
        const devs = Bluetooth.devices.values
        for (let i = 0; i < devs.length; i++) {
            if (devs[i].connected) return (devs[i].name || devs[i].alias || devs[i].deviceName || "Connected")
        }
        return ""
    }
    function toggleBtPower() {
        if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled
        else Quickshell.execDetached(["sh", "-c", "bluetoothctl power " + (shellRoot.btOn ? "off" : "on")])
    }
    QtObject { id: wifiProbe; property bool running: false }
    QtObject { id: wifiNameProbe; property bool running: false }
    QtObject { id: btProbe; property bool running: false }
    QtObject { id: btNameProbe; property bool running: false }

    /* Power menu state */
    property bool powerOpen: false
    function openPower() { shellRoot.powerOpen = true }
    function closePower() { shellRoot.powerOpen = false }
    function togglePower() { shellRoot.powerOpen = !shellRoot.powerOpen }

    /* Workspaces & Windows Overview state */
    property bool overviewOpen: false
    function openOverview() { shellRoot.overviewOpen = true }
    function closeOverview() { shellRoot.overviewOpen = false }
    function toggleOverview() { shellRoot.overviewOpen = !shellRoot.overviewOpen }

    /* Wallpaper transition state */
    property bool wallpaperTransitionOpen: false
    property bool wallpaperTransitionPendingFinish: false
    property string wallpaperTransitionText: "Applying Wallpaper"

    function startWallpaperTransition(name) {
        shellRoot.wallpaperTransitionText = "Applying Wallpaper"
        shellRoot.wallpaperTransitionPendingFinish = false
        shellRoot.wallpaperTransitionOpen = true
    }

    function finishWallpaperTransition() {
        shellRoot.wallpaperTransitionPendingFinish = true
    }

    function openLauncher() {
        shellRoot.closeAllPopupsExcept("launcher")
        shellRoot.spotlightOpen = false
        shellRoot.closeWallpaperPicker()
        shellRoot.launcherOpen = true
    }
    property real lastLauncherToggleTime: 0
    function closeLauncher() {
        shellRoot.launcherOpen = false
        // Preserve active workspace so Hyprland does not revert to old workspace where launcher opened
        Quickshell.execDetached(["sh", "-c", "ws=$(hyprctl activeworkspace -j | jq -r .id 2>/dev/null); [ -n \"$ws\" ] && (sleep 0.05 && hyprctl dispatch workspace \"$ws\")"])
    }
    function toggleLauncher() {
        var now = Date.now()
        if (now - shellRoot.lastLauncherToggleTime < 280) return
        shellRoot.lastLauncherToggleTime = now
        if (shellRoot.launcherOpen) closeLauncher(); else openLauncher()
    }

    property real lastWpToggleTime: 0
    function openWallpaperPicker() {
        shellRoot.closeLauncher()
        shellRoot.wallpaperPickerOpen = true
    }
    function closeWallpaperPicker() { shellRoot.wallpaperPickerOpen = false }
    function toggleWallpaperPicker() {
        var now = Date.now()
        if (now - shellRoot.lastWpToggleTime < 280) return
        shellRoot.lastWpToggleTime = now
        if (shellRoot.wallpaperPickerOpen) closeWallpaperPicker(); else openWallpaperPicker()
    }

    property real lastSettingsToggleTime: 0
    function openSettingsHub() {
        shellRoot.closeLauncher()
        shellRoot.settingsHubOpen = true
    }
    function closeSettingsHub() { shellRoot.settingsHubOpen = false }
    function toggleSettingsHub() {
        var now = Date.now()
        if (now - shellRoot.lastSettingsToggleTime < 280) return
        shellRoot.lastSettingsToggleTime = now
        if (shellRoot.settingsHubOpen) closeSettingsHub(); else openSettingsHub()
    }
    onLauncherOpenChanged: {
        if (!shellRoot.launcherOpen && shellRoot.launcherItem)
            shellRoot.launcherItem.resetToApps()
    }

    /* Music popup & notch dropdown state */
    property bool musicOpen: false
    property bool musicPinned: false
    property bool musicHovered: false
    property bool musicHidden: true

    function openMusic() {
        shellRoot.closeAllPopupsExcept("music")
        shellRoot.musicOpen = true
        shellRoot.musicHovered = true
        musicLeaveTimer.stop()
    }
    function closeMusic() {
        shellRoot.musicOpen = false
        shellRoot.musicPinned = false
        shellRoot.musicHovered = false
    }
    function toggleMusic() {
        if (shellRoot.musicOpen && shellRoot.musicPinned) {
            shellRoot.musicPinned = false
            shellRoot.musicOpen = false
        } else {
            shellRoot.closeAllPopupsExcept("music")
            shellRoot.musicPinned = true
            shellRoot.musicOpen = true
        }
    }

    onMusicOpenChanged: {
        if (shellRoot.musicOpen) {
            musicOutTimer.stop()
            shellRoot.musicHidden = false
        } else {
            musicOutTimer.restart()
        }
    }

    Timer {
        id: musicLeaveTimer
        interval: 320
        onTriggered: {
            if (!shellRoot.musicPinned && !shellRoot.musicHovered) {
                shellRoot.musicOpen = false
            }
        }
    }

    Timer {
        id: musicOutTimer
        interval: 220
        onTriggered: shellRoot.musicHidden = true
    }

    /* Mode Transitions */
    signal triggerWallpaperTransition()
    property bool nucleusTransitionActive: false
    property bool nucleusTransitionEnabled: false
    property string nucleusTransitionWord: "Wooshh!!"
    property string nucleusTransitionAnimation: "quantum"

    function startNucleusTransition(force) {
        if (!force && !shellRoot.nucleusTransitionEnabled) {
            shellRoot.barMode = "nucleus"
            return
        }
        shellRoot.nucleusTransitionActive = true
        shellRoot.triggerWallpaperTransition()
    }

    function finishNucleusTransition() {
        shellRoot._switchingBarMode = true
        switchGuardTimer.restart()
        shellRoot.barMode = "nucleus"
        shellRoot.nucleusTransitionActive = false
        Quickshell.execDetached(["python3", "-c",
            "import json, os\n" +
            "dirs = [os.environ.get('CARBON_CONFIG_DIR', os.path.expanduser('~/.config/carbon')), os.path.expanduser('~/.config/hypr')]\n" +
            "for dir in dirs:\n" +
            "  try:\n" +
            "    os.makedirs(dir, exist_ok=True)\n" +
            "    p = os.path.join(dir, 'carbon-bar-mode.json')\n" +
            "    d = json.load(open(p)) if os.path.exists(p) else {}\n" +
            "    d['mode'] = 'nucleus'\n" +
            "    d['islandStyle'] = 'nucleus'\n" +
            "    t = p + '.tmp'\n" +
            "    with open(t, 'w') as f: json.dump(d, f, indent=2)\n" +
            "    os.replace(t, p)\n" +
            "  except Exception: pass\n"
        ])
    }

    /* Bar Mode */
    property string barMode: ""
    property bool workspaceOsdActive: false
    property bool showWorkspaceOsd: true
    property var nucleusRestingSpin: "hover"
    property bool nucleusRestingVisible: true
    property bool screenshotFreezeActive: false
    onBarModeChanged: {
        console.log("[BAR-MODE CHANGED] New root.barMode is now: " + shellRoot.barMode)
        Quickshell.execDetached(["bash", shellRoot.home + "/.config/hypr/scripts/carbon-mode-keybinds.sh", shellRoot.barMode])
    }

    FileView {
        id: barModeFile
        path: shellRoot.carbonConfigDir + "/carbon-bar-mode.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: shellRoot.reloadBarMode()
        onFileChanged: shellRoot.reloadBarMode()
    }

    FileView {
        id: hyprBarModeFile
        path: shellRoot.home + "/.config/hypr/carbon-bar-mode.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: shellRoot.reloadBarMode()
        onFileChanged: shellRoot.reloadBarMode()
    }

    Timer {
        id: barModePoller
        interval: 30000
        running: true
        repeat: true
        onTriggered: {
            if (!shellRoot._switchingBarMode) {
                shellRoot.reloadBarMode()
            }
        }
    }

    property string islandStyle: "notch"
    property int islandPage: 0
    property bool islandPersistent: true
    property bool islandHovered: false
    property string batteryLayout: "horizontal"
    property bool showVinylDisc: true
    property bool showEqualizer: true
    property bool autoExpandOnTrack: false
    readonly property bool islandRevealed: islandPersistent || islandHovered || mixerOpen || trayOpen || brightnessOpen || batteryOpen || wifiOpen || btOpen || calendarOpen || centerDashboardOpen || smallMusicOpen

    property bool _switchingBarMode: false

    Timer {
        id: switchGuardTimer
        interval: 2200
        onTriggered: shellRoot._switchingBarMode = false
    }

    function reloadBarMode() {
        if (shellRoot._switchingBarMode) {
            return
        }
        try {
            barModeFile.reload()
            var txt = barModeFile.text().trim()
            if (!txt || txt.length === 0) {
                hyprBarModeFile.reload()
                txt = hyprBarModeFile.text().trim()
            }

            if (txt.length > 0) {
                const d = JSON.parse(txt)
                if (d.nucleus) {
                    if (d.nucleus.transition !== undefined) {
                        shellRoot.nucleusTransitionEnabled = Boolean(d.nucleus.transition)
                    }
                    if (d.nucleus.transitionWord) {
                        shellRoot.nucleusTransitionWord = String(d.nucleus.transitionWord)
                    }
                    if (d.nucleus.animation) {
                        shellRoot.nucleusTransitionAnimation = String(d.nucleus.animation)
                    }
                    if (d.nucleus.restingSpin !== undefined) {
                        shellRoot.nucleusRestingSpin = d.nucleus.restingSpin
                    }
                    if (d.nucleus.showRestingAtom !== undefined) {
                        shellRoot.nucleusRestingVisible = Boolean(d.nucleus.showRestingAtom)
                    }
                }
                if (d.mode) {
                    var target = String(d.mode).toLowerCase()
                    if (target === "three_islands" || target === "pill") target = "notch"
                    if (target === "vanish") target = "nucleus"
                    if (target === "island") target = "notch"
                    if (target === "minimal") target = "minimal_notch"
                    if (shellRoot.barMode !== target) {
                        console.log("[BAR-MODE] Switching mode from", shellRoot.barMode, "to", target)
                        shellRoot.barMode = target
                    }
                }
                if (d.islandStyle) {
                    shellRoot.islandStyle = d.islandStyle
                }
                if (d.islandPersistent !== undefined) {
                    shellRoot.islandPersistent = Boolean(d.islandPersistent)
                }
                if (d.batteryLayout) {
                    shellRoot.batteryLayout = String(d.batteryLayout).toLowerCase()
                }
                if (d.showWorkspaceOsd !== undefined) {
                    shellRoot.showWorkspaceOsd = Boolean(d.showWorkspaceOsd)
                }
                if (shellRoot.barMode === "pill" || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") {
                    if (shellRoot.mainBarEdge !== "top" && shellRoot.mainBarEdge !== "bottom") {
                        shellRoot.mainBarEdge = "top"
                        shellRoot.barEdge = "top"
                        shellRoot.musicBarEdge = "top"
                    }
                }
            }
        } catch (e) {
            console.log("Error loading bar mode: " + e)
        }
        if (shellRoot.barMode === "") shellRoot.barMode = "notch"
    }

    function switchBarMode(m) {
        console.log("[BAR-MODE] switchBarMode called with: " + m)
        if (!m) return
        m = String(m).toLowerCase()
        if (m === "three_islands" || m === "pill") m = "notch"
        if (m === "vanish") m = "nucleus"
        if (m === "island") m = "notch"
        if (m === "minimal") m = "minimal_notch"
        if (m === "nucleus" && shellRoot.barMode !== "nucleus" && shellRoot.nucleusTransitionEnabled) {
            shellRoot.startNucleusTransition(false)
            return
        }
        shellRoot._switchingBarMode = true
        switchGuardTimer.restart()
        shellRoot.barMode = m
        console.log("[BAR-MODE] switchBarMode set root.barMode to: " + shellRoot.barMode)
        Quickshell.execDetached(["python3", "-c",
            "import json, os\n" +
            "dirs = [os.environ.get('CARBON_CONFIG_DIR', os.path.expanduser('~/.config/carbon')), os.path.expanduser('~/.config/hypr')]\n" +
            "for dir in dirs:\n" +
            "  try:\n" +
            "    os.makedirs(dir, exist_ok=True)\n" +
            "    p = os.path.join(dir, 'carbon-bar-mode.json')\n" +
            "    d = json.load(open(p)) if os.path.exists(p) else {}\n" +
            "    if d.get('mode') != '" + m + "':\n" +
            "      d['mode'] = '" + m + "'\n" +
            "      d['islandStyle'] = '" + m + "'\n" +
            "      t = p + '.tmp'\n" +
            "      with open(t, 'w') as f: json.dump(d, f, indent=2)\n" +
            "      os.replace(t, p)\n" +
            "  except Exception: pass\n"
        ])
    }

    function switchIslandStyle(s) {
        if (!s) return
        shellRoot.islandStyle = s
        Quickshell.execDetached(["python3", "-c",
            "import json, os; dir=os.environ.get('CARBON_CONFIG_DIR', os.path.expanduser('~/.config/carbon')); os.makedirs(dir, exist_ok=True); p=os.path.join(dir, 'carbon-bar-mode.json'); d=json.load(open(p)) if os.path.exists(p) else {}; d['islandStyle']='" + s + "'; json.dump(d, open(p,'w'), indent=2)"])
    }

    function switchIslandPersistent(p) {
        shellRoot.islandPersistent = Boolean(p)
        Quickshell.execDetached(["python3", "-c",
            "import json, os; dir=os.environ.get('CARBON_CONFIG_DIR', os.path.expanduser('~/.config/carbon')); os.makedirs(dir, exist_ok=True); p=os.path.join(dir, 'carbon-bar-mode.json'); d=json.load(open(p)) if os.path.exists(p) else {}; d['islandPersistent']=" + (p ? "True" : "False") + "; json.dump(d, open(p,'w'), indent=2)"])
    }

    function setRestingAtomVisible(vis) {
        shellRoot.nucleusRestingVisible = Boolean(vis)
        if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.showRestingAtom = shellRoot.nucleusRestingVisible
        Quickshell.execDetached(["python3", "-c",
            "import json, os\n" +
            "dirs = [os.environ.get('CARBON_CONFIG_DIR', os.path.expanduser('~/.config/carbon')), os.path.expanduser('~/.config/hypr')]\n" +
            "for d in dirs:\n" +
            "  try:\n" +
            "    os.makedirs(d, exist_ok=True)\n" +
            "    p = os.path.join(d, 'carbon-bar-mode.json')\n" +
            "    data = json.load(open(p)) if os.path.exists(p) else {}\n" +
            "    if 'nucleus' not in data or not isinstance(data['nucleus'], dict): data['nucleus'] = {}\n" +
            "    data['nucleus']['showRestingAtom'] = " + (vis ? "True" : "False") + "\n" +
            "    tmp = p + '.tmp'\n" +
            "    with open(tmp, 'w') as f: json.dump(data, f, indent=2)\n" +
            "    os.replace(tmp, p)\n" +
            "  except Exception: pass\n"
        ])
    }

    property real shellOpacity: CarbonCore.theme.shellOpacity
    property bool shellBlur: true
    property int basePillHeight: 36
    property int baseNotchHeight: 34
    property int baseNotchEarRadius: 10
    property int baseNotchBottomRadius: 14
    property int baseAppGap: 8

    property int pillHeight: Math.round(shellRoot.basePillHeight * shellRoot.shellScale)
    property int notchHeight: Math.round(shellRoot.baseNotchHeight * shellRoot.shellScale)
    property int notchEarRadius: Math.round(shellRoot.baseNotchEarRadius * shellRoot.shellScale)
    property int notchBottomRadius: Math.round(shellRoot.baseNotchBottomRadius * shellRoot.shellScale)
    property int sideNotchBottomRadius: Math.round(Math.min(8 * shellRoot.shellScale, shellRoot.notchBottomRadius))
    property int appGap: Math.round(shellRoot.baseAppGap * shellRoot.shellScale)
    property int pillAppGap: shellRoot.appGap
    property int notchAppGap: shellRoot.appGap
    property real pillOpacity: shellRoot.shellOpacity
    property bool pillBlur: shellRoot.shellBlur
    property real notchOpacity: shellRoot.shellOpacity
    property bool notchBlur: shellRoot.shellBlur
    property real minimalOpacity: shellRoot.shellOpacity
    property bool minimalBlur: shellRoot.shellBlur

    /* Minimal Notch */
    readonly property bool screenRecordingActive: false
    property bool focusEnabled: (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.dnd !== undefined) ? CarbonCore.theme.dnd : false
    property alias tideFocusEnabled: shellRoot.focusEnabled
    onFocusEnabledChanged: {
        if (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.dnd !== shellRoot.focusEnabled)
            CarbonCore.theme.dnd = shellRoot.focusEnabled
        if (typeof CarbonCore.notificationService !== "undefined" && CarbonCore.notificationService.dnd !== shellRoot.focusEnabled)
            CarbonCore.notificationService.dnd = shellRoot.focusEnabled
    }
    Connections {
        target: CarbonCore.theme
        function onDndChanged() {
            if (shellRoot.focusEnabled !== CarbonCore.theme.dnd)
                shellRoot.focusEnabled = CarbonCore.theme.dnd
        }
    }
    property bool tideNightLightEnabled: false
    property bool islandAutoHideRuntimeEnabled: true

    function forEachTideWindow(callback) {
        const windows = tideIslandVariants.instances ? tideIslandVariants.instances : [];
        for (let index = 0; index < windows.length; index++) {
            const inst = windows[index];
            const window = (inst && "item" in inst) ? inst.item : inst;
            if (window)
                callback(window);
        }
    }

    function forFocusedTideWindow(callback) {
        const windows = tideIslandVariants.instances ? tideIslandVariants.instances : [];
        let fallbackWindow = null;
        for (let index = 0; index < windows.length; index++) {
            const inst = windows[index];
            const window = (inst && "item" in inst) ? inst.item : inst;
            if (window && !fallbackWindow)
                fallbackWindow = window;
            if (window && window.monitorFocused) {
                callback(window);
                return;
            }
        }
        if (fallbackWindow)
            callback(fallbackWindow);
    }

    function anyTideOverviewOpen() {
        const windows = tideIslandVariants.instances ? tideIslandVariants.instances : [];
        for (let index = 0; index < windows.length; index++) {
            const inst = windows[index];
            const window = (inst && "item" in inst) ? inst.item : inst;
            if (window && window.overviewPhase !== "closed")
                return true;
        }
        return false;
    }

    function prepareOverviewAll() {
        forEachTideWindow((window) => window.prepareOverview());
    }

    function cancelPreparedOverviewAll() {
        forEachTideWindow((window) => window.cancelPreparedOverview());
    }

    function openOverviewAll() {
        forEachTideWindow((window) => window.openOverview());
    }

    function closeOverviewAll() {
        forEachTideWindow((window) => window.closeOverview());
    }

    function toggleOverviewAll() {
        if (anyTideOverviewOpen())
            closeOverviewAll();
        else
            openOverviewAll();
    }

    function anyIslandShown() {
        const windows = tideIslandVariants.instances ? tideIslandVariants.instances : [];
        for (let index = 0; index < windows.length; index++) {
            const inst = windows[index];
            const window = (inst && "item" in inst) ? inst.item : inst;
            if (window && window.autoHideTargetVisible)
                return true;
        }
        return false;
    }

    function showIslandAll() {
        forEachTideWindow((window) => {
            if (window && window.showIslandWindow)
                window.showIslandWindow();
        });
    }

    function hideIslandAll() {
        forEachTideWindow((window) => {
            if (window && window.hideIslandWindow)
                window.hideIslandWindow();
        });
    }

    function toggleIslandAll() {
        if (anyIslandShown())
            hideIslandAll();
        else
            showIslandAll();
    }

    function refreshIslandAutoHideAll() {
        forEachTideWindow((window) => {
            if (window && window.refreshAutoHideWindow)
                window.refreshAutoHideWindow();
        });
    }

    function toggleNotchAll() {
        forEachTideWindow((window) => {
            if (window && window.toggleNotchMode)
                window.toggleNotchMode();
        });
    }

    function setNotchModeAll(enabled) {
        forEachTideWindow((window) => {
            if (window && window.setNotchMode)
                window.setNotchMode(enabled);
        });
    }

    function refreshOverviewWallpaperCaches(wallpaperPath) {
        forEachTideWindow((window) => {
            if (window && wallpaperPath !== undefined && wallpaperPath !== null && String(wallpaperPath) !== "") {
                window.wallpaperPickerActiveWallpaper = String(wallpaperPath);
            }
            if (window && window.prewarmWallpaperCache)
                window.prewarmWallpaperCache();
        });
    }

    function showTideNotificationAll(appName, summary, body) {
        forEachTideWindow((window) => {
            if (window && window.showNotification)
                window.showNotification(appName, summary, body);
        });
    }
    property int barHeight: shellRoot.barMode === "notch" ? shellRoot.notchHeight : shellRoot.pillHeight
    property string barEdge: "top"
    property string mainBarEdge: "top"
    property string musicBarEdge: "top"
    property string musicBarContent: "both"
    property string leftAlign: "left"
    property string centerAlign: "center"
    property string rightAlign: "right"
    property string leftEdge: "top"
    property string centerEdge: "top"
    property string rightEdge: "top"

    /* Panel corner placement for Quick Settings (Control Center):
     * - Top-right (default floating desktop location)
     * - Bottom edge -> "bottom_right" or "bottom_left"
     */
    readonly property string controlsCorner: {
        return (shellRoot.mainBarEdge === "bottom" || shellRoot.barEdge === "bottom") ? "bottom_right" : "top_right"
    }

    readonly property int popupTopMargin: {
        if (shellRoot.mainBarEdge === "bottom") return 0
        if (shellRoot.barMode === "notch") return shellRoot.notchHeight + 4
        if (shellRoot.barMode === "pill") return shellRoot.pillHeight + 10
        if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") return (shellRoot.islandStyle === "notch" ? shellRoot.notchHeight + 6 : shellRoot.pillHeight + 16)
        return 0
    }

    readonly property int popupBottomMargin: {
        if (shellRoot.mainBarEdge !== "bottom") return 0
        if (shellRoot.barMode === "notch") return shellRoot.notchHeight + 4
        if (shellRoot.barMode === "pill") return shellRoot.pillHeight + 10
        if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") return (shellRoot.islandStyle === "notch" ? shellRoot.notchHeight + 6 : shellRoot.pillHeight + 16)
        return 0
    }

    readonly property int popupRightMargin: {
        if (shellRoot.barMode === "notch") return 12
        if (shellRoot.barMode === "pill") return Math.max(12, Math.round(((Quickshell.screens[0] ? Quickshell.screens[0].width : 1920) - 1000) / 2))
        return 0
    }

    FileView {
        id: barPosFile
        path: shellRoot.carbonConfigDir + "/carbon-bar-position.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: shellRoot.applyBarPos(barPosFile.text())
        onFileChanged: {
            reload()
            shellRoot.applyBarPos(barPosFile.text())
        }
    }

    function applyBarPos(txt) {
        if (!txt) return
        try {
            var d = JSON.parse(txt)
            var chosenEdge = "top"
            if (d.mainBarEdge === "bottom" || d.edge === "bottom") {
                chosenEdge = "bottom"
            }
            shellRoot.mainBarEdge = chosenEdge
            shellRoot.musicBarEdge = chosenEdge
            shellRoot.barEdge = chosenEdge
            shellRoot.leftEdge = chosenEdge
            shellRoot.centerEdge = chosenEdge
            shellRoot.rightEdge = chosenEdge

            if (d.musicBarContent) shellRoot.musicBarContent = d.musicBarContent
            if (d.leftAlign) shellRoot.leftAlign = d.leftAlign
            if (d.centerAlign) shellRoot.centerAlign = d.centerAlign
            if (d.rightAlign) shellRoot.rightAlign = d.rightAlign

            if (d.pillHeight !== undefined) shellRoot.basePillHeight = parseInt(d.pillHeight) || 36
            if (d.notchHeight !== undefined) shellRoot.baseNotchHeight = parseInt(d.notchHeight) || 34
            if (d.notchEarRadius !== undefined) shellRoot.baseNotchEarRadius = parseInt(d.notchEarRadius) || 10
            if (d.notchBottomRadius !== undefined) shellRoot.baseNotchBottomRadius = parseInt(d.notchBottomRadius) || 14
            if (d.appGap !== undefined) shellRoot.baseAppGap = (!isNaN(parseInt(d.appGap))) ? parseInt(d.appGap) : 8
            if (d.pillAppGap !== undefined) shellRoot.pillAppGap = (!isNaN(parseInt(d.pillAppGap))) ? Math.round(parseInt(d.pillAppGap) * shellRoot.shellScale) : shellRoot.appGap
            else shellRoot.pillAppGap = shellRoot.appGap
            if (d.notchAppGap !== undefined) shellRoot.notchAppGap = (!isNaN(parseInt(d.notchAppGap))) ? Math.round(parseInt(d.notchAppGap) * shellRoot.shellScale) : shellRoot.appGap
            else shellRoot.notchAppGap = shellRoot.appGap

            if (d.scale !== undefined) {
                var s = Math.max(0.75, Math.min(1.5, parseFloat(d.scale) || 1.0))
                shellRoot.shellScale = s
                if (CarbonCore.theme) {
                    CarbonCore.theme.shellScale = s
                    CarbonCore.theme.fontScale = s
                }
            }

            if (d.shellOpacity !== undefined) {
                shellRoot.shellOpacity = Math.max(0.10, Math.min(1.0, parseFloat(d.shellOpacity) || 0.85))
                shellRoot.pillOpacity = shellRoot.shellOpacity
                shellRoot.notchOpacity = shellRoot.shellOpacity
                shellRoot.minimalOpacity = shellRoot.shellOpacity
                CarbonCore.theme.shellOpacity = shellRoot.shellOpacity
            } else {
                if (d.pillOpacity !== undefined) shellRoot.pillOpacity = parseFloat(d.pillOpacity) || 0.85
                if (d.notchOpacity !== undefined) shellRoot.notchOpacity = parseFloat(d.notchOpacity) || 0.90
                if (d.minimalOpacity !== undefined) shellRoot.minimalOpacity = parseFloat(d.minimalOpacity) || 0.90
            }

            if (d.shellBlur !== undefined) {
                shellRoot.shellBlur = !!d.shellBlur
                shellRoot.pillBlur = shellRoot.shellBlur
                shellRoot.notchBlur = shellRoot.shellBlur
                shellRoot.minimalBlur = shellRoot.shellBlur
            } else {
                if (d.pillBlur !== undefined) shellRoot.pillBlur = !!d.pillBlur
                if (d.notchBlur !== undefined) shellRoot.notchBlur = !!d.notchBlur
                if (d.minimalBlur !== undefined) shellRoot.minimalBlur = !!d.minimalBlur
            }

            if (d.showVinylDisc !== undefined) shellRoot.showVinylDisc = Boolean(d.showVinylDisc)
            if (d.showEqualizer !== undefined) shellRoot.showEqualizer = Boolean(d.showEqualizer)
            if (d.autoExpandOnTrack !== undefined) shellRoot.autoExpandOnTrack = Boolean(d.autoExpandOnTrack)

            shellRoot.barHeight = (shellRoot.barMode === "notch" ? shellRoot.notchHeight : shellRoot.pillHeight)
        } catch (e) {}
    }

    Component.onCompleted: {
        reloadBarMode()
        applyBarPos(barPosFile.text())
        reloadControlCenterConfig()
        var _initLyrics = CarbonCore.lyricsService.hasTrack
    }

    property real volumeStepVal: 0.05
    property real brightnessStepVal: 0.05
    property bool showBatteryPercent: true

    FileView {
        id: controlCenterConfigFile
        path: shellRoot.carbonConfigDir + "/carbon-control-center.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: shellRoot.reloadControlCenterConfig()
        onFileChanged: shellRoot.reloadControlCenterConfig()
    }

    FileView {
        id: hyprControlCenterConfigFile
        path: shellRoot.home + "/.config/hypr/carbon-control-center.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: shellRoot.reloadControlCenterConfig()
        onFileChanged: shellRoot.reloadControlCenterConfig()
    }

    function reloadControlCenterConfig() {
        try {
            var txt = controlCenterConfigFile.text()
            if (!txt || txt.trim().length === 0) txt = hyprControlCenterConfigFile.text()
            if (!txt || txt.trim().length === 0) return
            var d = JSON.parse(txt)
            if (d.volumeStep !== undefined) shellRoot.volumeStepVal = Math.max(0.01, Math.min(0.20, (parseFloat(d.volumeStep) || 5) / 100.0))
            if (d.brightnessStep !== undefined) shellRoot.brightnessStepVal = Math.max(0.01, Math.min(0.20, (parseFloat(d.brightnessStep) || 5) / 100.0))
            if (d.showBatteryPercent !== undefined) shellRoot.showBatteryPercent = Boolean(d.showBatteryPercent)
        } catch (e) {}
    }

    /* MPRIS */
    readonly property var mprisPlayers: Mpris.players.values !== undefined ? Mpris.players.values : Mpris.players
    readonly property var bgLyricsService: CarbonCore.lyricsService
    readonly property var activeMprisPlayer: CarbonCore.lyricsService.activePlayer
    function resolveActiveMprisPlayer() { return CarbonCore.lyricsService.resolveActivePlayer() }

    readonly property string mprisTrackTitle: activeMprisPlayer ? (activeMprisPlayer.trackTitle || "") : ""
    readonly property string mprisTrackArtist: activeMprisPlayer ? (activeMprisPlayer.trackArtist || "") : ""
    readonly property string mprisArtUrl: activeMprisPlayer ? (activeMprisPlayer.trackArtUrl || "") : ""
    readonly property bool mprisHasTrack: shellRoot.activeMprisPlayer !== null && shellRoot.mprisTrackTitle.trim().length > 0

    /* Quick-settings panel: hover the top-right hot corner to summon it, and
     * keep it while the pointer is over the panel (or the corner). */
    property bool controlsVisible: false
    property bool controlsHovered: false
    property bool controlsPinned: false

    function openControls() {
        if (shellRoot.barMode === "nucleus") return
        shellRoot.closeAllPopupsExcept("centerDashboard")
        if (shellRoot.notchCenterItem) shellRoot.notchCenterItem.notchPage = -1
        shellRoot.openCenterDashboard(true)
    }
    function openControlsHover() {
        shellRoot.openControls()
    }
    function closeControls() { shellRoot.closeCenterDashboard() }
    function toggleControls() {
        if (shellRoot.centerDashboardOpen && shellRoot.notchCenterItem && shellRoot.notchCenterItem.notchPage === -1) {
            shellRoot.closeCenterDashboard()
        } else {
            if (shellRoot.notchCenterItem) shellRoot.notchCenterItem.notchPage = -1
            shellRoot.openCenterDashboard(true)
        }
    }

    Timer {
        id: controlsLeaveTimer
        interval: 450
        onTriggered: {
            if (!shellRoot.controlsPinned && !shellRoot.controlsHovered) shellRoot.closeControls()
        }
    }

    /* Notification daemon: claims org.freedesktop.Notifications (swaync is
     * disabled in Hyprland) and feeds the top-right bar. Exactly one. */
    NotificationServer {
        id: notificationServer
        actionsSupported: true
        bodySupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        onNotification: notification => {
            notification.tracked = true
            CarbonCore.notificationService.addNotification(notification)
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") {
                if (!CarbonCore.notificationService.dnd && !CarbonCore.globalState.doNotDisturb) {
                    shellRoot.showTideNotificationAll(notification.appName || "Notification", notification.summary || "", notification.body || "")
                }
            }
        }
    }

    Binding {
        target: CarbonCore.notificationService
        property: "server"
        value: notificationServer
    }

    Binding {
        target: CarbonCore.lyricsService
        property: "enabled"
        value: true
    }

    Binding {
        target: CarbonCore.hudService
        property: "enabled"
        value: (shellRoot.barMode !== "minimal" && shellRoot.barMode !== "minimal_notch")
    }

    /* External trigger (keybinds): Super+W brokered to the launcher in
     * wallpaper mode by carbon-ipc.sh over this unix socket. */
    SocketServer {
        id: cmdSocketServer
        path: "/tmp/carbon-shell.sock"
        active: true
        handler: Component {
            Socket {
                parser: SplitParser {
                splitMarker: "\n"
                onRead: function (message) {
                    try {
                        var cmd = (message || "").trim()
                        if (!cmd) return
                        console.log("[IPC RECEIVED] " + cmd)
                    if (cmd === "wallpaper" || cmd === "wallpaper-local") {
                        shellRoot.wallpaperSource = "local"
                        if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem && shellRoot.nucleusHubItem.hubOpen) {
                            shellRoot.nucleusHubItem.close()
                        }
                        shellRoot.toggleWallpaperPicker()
                    }
                    else if (cmd === "wallpaper-live") {
                        shellRoot.wallpaperSource = "live"
                        if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem && shellRoot.nucleusHubItem.hubOpen) {
                            shellRoot.nucleusHubItem.close()
                        }
                        shellRoot.openWallpaperPicker()
                    }
                    else if (cmd === "wallpaper-online") {
                        shellRoot.wallpaperSource = "wallhaven"
                        if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem && shellRoot.nucleusHubItem.hubOpen) {
                            shellRoot.nucleusHubItem.close()
                        }
                        shellRoot.openWallpaperPicker()
                    }
                    else if (cmd === "close-wallpaper") {
                        shellRoot.closeWallpaperPicker()
                    }
                    else if (cmd === "settings" || cmd === "toggle-settings" || cmd === "open-settings") {
                        shellRoot.toggleSettingsHub()
                    }
                    else if (cmd.startsWith("settings-tab ")) {
                        var tabName = cmd.replace(/^settings-tab\s+/, "").trim()
                        if (tabName.length > 0) shellRoot.settingsHubActiveTab = tabName.toLowerCase()
                        shellRoot.openSettingsHub()
                    }
                    else if (cmd === "close-settings") {
                        shellRoot.closeSettingsHub()
                    }
                    else if (cmd === "reload-blank-tile") {
                        if (shellRoot.nucleusHubItem && shellRoot.nucleusHubItem.reloadBlankTileConfig) {
                            shellRoot.nucleusHubItem.reloadBlankTileConfig()
                        }
                    }
                    else if (cmd.startsWith("freeze-start ")) {
                        var fpath = cmd.replace(/^freeze-start\s+/, "").trim()
                        shellRoot.screenshotFreezePath = fpath
                        shellRoot.screenshotFreezeActive = true
                    }
                    else if (cmd === "freeze-stop") {
                        shellRoot.screenshotFreezeActive = false
                        shellRoot.screenshotFreezePath = ""
                    }
                    else if (cmd.startsWith("apply-wallpaper ") || cmd.startsWith("set-wallpaper ") || (cmd.startsWith("wallpaper ") && cmd !== "wallpaper live" && cmd !== "wallpaper local" && cmd !== "wallpaper online")) {
                        var wpPath = cmd.replace(/^(apply-wallpaper|set-wallpaper|wallpaper)\s+/, "").trim()
                        if (wpPath.length > 0) {
                            if (shellRoot.wallpaperModItem) shellRoot.wallpaperModItem.applyNewWallpaper(wpPath)
                        }
                    }
                    else if (cmd === "launcher" || cmd === "toggle-launcher") {
                        if (shellRoot.barMode === "nucleus") {
                            if (cmd === "toggle-launcher") {
                                if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.toggle()
                            } else {
                                if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.toggleLauncher()
                            }
                        } else {
                            shellRoot.toggleDefaultLauncher()
                        }
                    }
                    else if (cmd === "close-launcher") {
                        if (shellRoot.barMode === "nucleus") {
                            if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.close()
                        } else {
                            shellRoot.closeLauncher()
                            shellRoot.closeSpotlight()
                        }
                    }
                    else if (cmd === "spotlight" || cmd === "toggle-spotlight") {
                        if (shellRoot.nucleusHubItem && shellRoot.nucleusHubItem.hubOpen) {
                            shellRoot.nucleusHubItem.close()
                        }
                        shellRoot.toggleDefaultLauncher()
                    }
                    else if (cmd === "open-spotlight") {
                        if (shellRoot.nucleusHubItem && shellRoot.nucleusHubItem.hubOpen) {
                            shellRoot.nucleusHubItem.close()
                        }
                        if (shellRoot.launcherStyle === "launcher") shellRoot.openLauncher()
                        else shellRoot.openSpotlight()
                    }
                    else if (cmd === "close-spotlight") {
                        shellRoot.closeSpotlight()
                        shellRoot.closeLauncher()
                    }
                    else if (cmd.startsWith("focus-lobe ")) {
                        var lobeTarget = cmd.replace(/^focus-lobe\s+/, "").trim()
                        if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.focusLobe(lobeTarget)
                    }
                    else if (cmd === "toggle-resting-atom" || cmd === "nucleus toggle-resting-atom" || cmd === "toggle-resting") {
                        shellRoot.setRestingAtomVisible(!shellRoot.nucleusRestingVisible)
                    }
                    else if (cmd === "show-resting-atom" || cmd === "nucleus show-resting-atom") {
                        shellRoot.setRestingAtomVisible(true)
                    }
                    else if (cmd === "hide-resting-atom" || cmd === "remove-resting-atom" || cmd === "nucleus hide-resting-atom") {
                        shellRoot.setRestingAtomVisible(false)
                    }
                    else if (cmd === "test-hud-vol")
                        CarbonCore.hudService.trigger("volume", 0.72, "72%", "Volume", "", false, "volume_up", "", 2500)
                    else if (cmd === "test-hud-bright")
                        CarbonCore.hudService.trigger("brightness", 0.85, "85%", "Brightness", "", false, "light_mode", "", 2500)
                    else if (cmd === "test-hud-track")
                        CarbonCore.hudService.trigger("track", 1.0, "Now Playing", "Do I Wanna Know?", "Arctic Monkeys", false, "music_note", "", 3500)
                    else if (cmd === "test-wp-transition")
                        shellRoot.startWallpaperTransition("Testing")
                    else if (cmd === "test-wp-finish")
                        shellRoot.finishWallpaperTransition()
                    else if (cmd === "focus" || cmd === "focus-hud" || cmd === "toggle-focus" || cmd === "toggle-focus-hud") {
                        shellRoot.toggleFocusHud()
                    }
                    else if (cmd === "open-focus" || cmd === "open-focus-hud") {
                        shellRoot.openFocusHud()
                    }
                    else if (cmd === "close-focus" || cmd === "close-focus-hud") {
                        shellRoot.closeFocusHud()
                    }
                    else if (cmd === "command-center" || cmd === "toggle-command-center" || cmd === "notch-command-center" || cmd === "radar" || cmd === "panel" || cmd === "toggle-panel") {
                        shellRoot.toggleCommandCenter()
                    }
                    else if (cmd === "open-command-center" || cmd === "open-radar" || cmd === "open-panel") {
                        shellRoot.openCommandCenter()
                    }
                    else if (cmd === "close-command-center" || cmd === "close-radar" || cmd === "close-panel") {
                        shellRoot.closeCommandCenter()
                    }
                    else if (cmd === "command-center-overview" || cmd === "radar-overview") {
                        shellRoot.openCommandCenter()
                        shellRoot.pendingCommandChannel = "overview"
        shellRoot.pendingCommandTelemetryMode = ""
        if (shellRoot.commandCenterItem) shellRoot.commandCenterItem.currentChannel = "overview"
                    }
                    else if (cmd === "github-uplink" || cmd === "github") {
                        shellRoot.openCommandCenter()
                        shellRoot.pendingCommandChannel = "github"; if (shellRoot.commandCenterItem) shellRoot.commandCenterItem.currentChannel = "github"
                    }
                    else if (cmd === "command-center-telemetry" || cmd === "telemetry" || cmd === "system-telemetry") {
                        shellRoot.openCommandCenter()
                        shellRoot.pendingCommandChannel = "telemetry"; if (shellRoot.commandCenterItem) shellRoot.commandCenterItem.currentChannel = "telemetry"
                    }
                    else if (cmd === "telemetry-ram" || cmd === "telemetry-swap") {
                        shellRoot.openCommandCenter()
                        shellRoot.pendingCommandChannel = "telemetry"; shellRoot.pendingCommandTelemetryMode = "ram"
                        if (shellRoot.commandCenterItem) {
                            shellRoot.commandCenterItem.currentChannel = "telemetry"
                            shellRoot.commandCenterItem.telemetrySubMode = "ram"
                        }
                    }
                    else if (cmd === "telemetry-cpu") {
                        shellRoot.openCommandCenter()
                        shellRoot.pendingCommandChannel = "telemetry"; shellRoot.pendingCommandTelemetryMode = "cpu"
                        if (shellRoot.commandCenterItem) {
                            shellRoot.commandCenterItem.currentChannel = "telemetry"
                            shellRoot.commandCenterItem.telemetrySubMode = "cpu"
                        }
                    }
                    else if (cmd === "spatial-canvas" || cmd === "toggle-spatial-canvas" || cmd === "spatial-overview" || cmd === "overview" || cmd === "toggle-overview") {
                        shellRoot.toggleSpatialCanvas()
                    }
                    else if (cmd === "open-spatial-canvas") {
                        shellRoot.openSpatialCanvas()
                    }
                    else if (cmd === "close-spatial-canvas" || cmd === "close-overview") {
                        shellRoot.closeSpatialCanvas()
                    }
                    else if (cmd === "spatial-wifi" || cmd === "spatial-bluetooth" || cmd === "spatial-network" || cmd === "spatial-connectivity") {
                        shellRoot.openSpatialCanvasNode(-1, 0)
                    }
                    else if (cmd === "spatial-files" || cmd === "spatial-file-browser") {
                        shellRoot.openSpatialCanvasNode(0, -1)
                    }
                    else if (cmd === "spatial-workspace" || cmd === "workspaces" || cmd === "workspace-blueprint") {
                        shellRoot.openSpatialCanvasNode(0, 0)
                    }
                    else if (cmd === "spatial-engine" || cmd === "spatial-wallpapers" || cmd === "spatial-settings" || cmd === "settings-node") {
                        shellRoot.openSpatialCanvasNode(1, 0)
                    }
                    else if (cmd === "spatial-media" || cmd === "spatial-session" || cmd === "spatial-power" || cmd === "spatial-notifications" || cmd === "notifications") {
                        shellRoot.openSpatialCanvasNode(0, 1)
                    }
                    else if (cmd.indexOf("spatial-node ") === 0) {
                        var parts = cmd.trim().split(/\s+/);
                        if (parts.length >= 3) {
                            var nx = parseInt(parts[1]);
                            var ny = parseInt(parts[2]);
                            shellRoot.openSpatialCanvasNode(nx, ny);
                        }
                    }
                    else if (cmd === "mixer")
                        shellRoot.toggleMixer()
                    else if (cmd === "brightness")
                        shellRoot.toggleBrightness()
                    else if (cmd === "battery")
                        shellRoot.toggleBattery()
                    else if (cmd === "wifi" || cmd === "connect open wifi") {
                        if (shellRoot.barMode === "nucleus") {
                            if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.openWifiMode()
                        } else {
                            shellRoot.toggleWifi()
                        }
                    }
                    else if (cmd === "bt" || cmd === "bluetooth" || cmd === "connect open bluetooth") {
                        if (shellRoot.barMode === "nucleus") {
                            if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.openBluetoothMode()
                        } else {
                            shellRoot.toggleBt()
                        }
                    }
                    else if (cmd === "connect close") {
                        if (shellRoot.barMode === "nucleus") {
                            if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.closeConnectivityPicker()
                        }
                    }
                    else if (cmd === "tray")
                        shellRoot.toggleTray()
                    else if (cmd === "calendar")
                        shellRoot.toggleCalendar()
                    else if (cmd === "dashboard" || cmd === "center-dashboard")
                        shellRoot.toggleCenterDashboard()
                    else if (cmd === "open-dashboard" || cmd === "open-center-dashboard")
                        shellRoot.openCenterDashboard(true)
                    else if (cmd === "close-dashboard" || cmd === "close-center-dashboard")
                        shellRoot.closeCenterDashboard()
                    else if (cmd === "small-music")
                        shellRoot.toggleSmallMusic()
                    else if (cmd === "controls")
                        shellRoot.toggleControls()
                    else if (cmd === "notch-left" || cmd === "controls-prev") {
                        if (shellRoot.notchCenterItem) shellRoot.notchCenterItem.previousPage()
                    }
                    else if (cmd === "notch-right" || cmd === "controls-next") {
                        if (shellRoot.notchCenterItem) shellRoot.notchCenterItem.nextPage()
                    }
                    else if (cmd.indexOf("notch-page ") === 0) {
                        var pNum = parseInt(cmd.substring(11).trim())
                        if (!isNaN(pNum) && shellRoot.notchCenterItem) shellRoot.notchCenterItem.notchPage = pNum
                    }
                    else if (cmd === "controls wifi") {
                        shellRoot.openControls()
                        if (controlsItem) controlsItem.openWifiDetails()
                    }
                    else if (cmd === "controls bt" || cmd === "controls bluetooth") {
                        shellRoot.openControls()
                        if (controlsItem) controlsItem.openBtDetails()
                    }
                    else if (cmd === "controls audio" || cmd === "controls sound") {
                        shellRoot.openControls()
                        if (controlsItem) controlsItem.openAudioDetails()
                    }
                    else if (cmd === "controls-weather" || cmd === "weather") {
                        shellRoot.toggleControls()
                        if (controlsItem) {
                            controlsItem.mode = 2
                            controlsItem.weatherSubTab = 0
                        }
                    }
                    else if (cmd === "controls-forecast" || cmd === "forecast") {
                        shellRoot.toggleControls()
                        if (controlsItem) {
                            controlsItem.mode = 2
                            controlsItem.weatherSubTab = 1
                        }
                    }
                    else if (cmd === "controls-pomodoro" || cmd === "pomodoro") {
                        shellRoot.toggleControls()
                        if (controlsItem) {
                            controlsItem.mode = 1
                        }
                    }
                    else if (cmd === "controls volume up") {
                        if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) {
                            shellRoot.nucleusHubItem.volumeAction("up")
                        } else {
                            if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
                                try {
                                    var s = Pipewire.defaultAudioSink.audio;
                                    s.muted = false;
                                    s.volume = Math.min(1.5, Math.round((s.volume + shellRoot.volumeStepVal) * 100) / 100);
                                } catch (e) {}
                            }
                            CarbonCore.sysBackend.refreshVolume();
                        }
                    }
                    else if (cmd === "controls volume down") {
                        if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) {
                            shellRoot.nucleusHubItem.volumeAction("down")
                        } else {
                            if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
                                try {
                                    var s = Pipewire.defaultAudioSink.audio;
                                    s.volume = Math.max(0.0, Math.round((s.volume - shellRoot.volumeStepVal) * 100) / 100);
                                } catch (e) {}
                            }
                            CarbonCore.sysBackend.refreshVolume();
                        }
                    }
                    else if (cmd === "controls volume toggle-mute") {
                        if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) {
                            shellRoot.nucleusHubItem.volumeAction("toggle-mute")
                        } else {
                            if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.audio) {
                                try {
                                    Pipewire.defaultAudioSink.audio.muted = !Pipewire.defaultAudioSink.audio.muted;
                                } catch (e) {}
                            }
                            CarbonCore.sysBackend.refreshVolume();
                        }
                    }
                    else if (cmd === "controls volume open") {
                        if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.volumeAction("open")
                    }
                    else if (cmd === "controls brightness up") {
                        if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.brightnessAction("up")
                    }
                    else if (cmd === "controls brightness down") {
                        if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.brightnessAction("down")
                    }
                    else if (cmd === "controls brightness open") {
                        if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.brightnessAction("open")
                    }
                    else if (cmd.startsWith("set-bar-mode ")) {
                        const m = cmd.substring(13).trim()
                        if (m) shellRoot.switchBarMode(m)
                    }
                    else if (cmd.startsWith("set-opacity ")) {
                        const val = parseFloat(cmd.substring(12))
                        if (!isNaN(val)) {
                            shellRoot.shellOpacity = Math.max(0.10, Math.min(1.0, val))
                            shellRoot.pillOpacity = shellRoot.shellOpacity
                            shellRoot.notchOpacity = shellRoot.shellOpacity
                            shellRoot.minimalOpacity = shellRoot.shellOpacity
                            CarbonCore.theme.shellOpacity = shellRoot.shellOpacity
                            CarbonCore.theme.reload()
                        }
                    }
                    else if (cmd.startsWith("set-blur ")) {
                        const val = parseInt(cmd.substring(9))
                        shellRoot.shellBlur = (val === 1)
                        shellRoot.pillBlur = shellRoot.shellBlur
                        shellRoot.notchBlur = shellRoot.shellBlur
                        shellRoot.minimalBlur = shellRoot.shellBlur
                    }
                    else if (cmd === "reload-config" || cmd === "apply-settings" || cmd === "reload-lock-config") {
                        shellRoot.applyBarPos(barPosFile.text())
                        shellRoot.reloadBarMode()
                        CarbonCore.theme.reloadShellOpacity()
                        shellRoot.reloadLauncherConfig()
                        CarbonCore.lockState.reloadConfig()
                    }
                    else if (cmd.startsWith("set-cairo-mode ") || cmd.startsWith("cairo-mode ")) {
                        var cairoArg = cmd.replace(/^(set-cairo-mode|cairo-mode)\s+/, "").trim().toLowerCase()
                        var cairoEn = (cairoArg === "true" || cairoArg === "1" || cairoArg === "on")
                        CarbonCore.lockState.cairoModeEnabled = cairoEn
                        console.log("[IPC] cairoModeEnabled updated to: " + CarbonCore.lockState.cairoModeEnabled)
                    }
                    else if (cmd.startsWith("set-cairo-romanize ") || cmd.startsWith("cairo-romanize ")) {
                        var romArg = cmd.replace(/^(set-cairo-romanize|cairo-romanize)\s+/, "").trim().toLowerCase()
                        var romEn = (romArg === "true" || romArg === "1" || romArg === "on")
                        CarbonCore.lockState.cairoRomanizeLyrics = romEn
                        console.log("[IPC] cairoRomanizeLyrics updated to: " + CarbonCore.lockState.cairoRomanizeLyrics)
                        if (CarbonCore.cairoLyricsService && CarbonCore.cairoLyricsService.reloadLyrics) {
                            CarbonCore.cairoLyricsService.reloadLyrics()
                        }
                    }
                    else if (cmd === "reload-cairo-lyrics" || cmd === "cairo-reload-lyrics") {
                        if (CarbonCore.cairoLyricsService && CarbonCore.cairoLyricsService.reloadLyrics) {
                            CarbonCore.cairoLyricsService.reloadLyrics()
                        }
                    }
                    else if (cmd === "controls-mode-todo" || cmd === "controls-mode-pomodoro" || cmd === "controls-pomodoro" || cmd === "pomodoro") {
                        shellRoot.controlsPinned = true
                        shellRoot.controlsVisible = true
                        controlsItem.mode = 1
                    } else if (cmd === "controls-mode-timer" || cmd === "controls-mode-weather" || cmd === "controls-weather" || cmd === "weather") {
                        shellRoot.controlsPinned = true
                        shellRoot.controlsVisible = true
                        controlsItem.mode = 2
                    } else if (cmd === "controls-mode-quick" || cmd === "controls-mode-controls") {
                        shellRoot.controlsPinned = true
                        shellRoot.controlsVisible = true
                        controlsItem.mode = 0
                    } else if (cmd === "controls-wifi") {
                        shellRoot.controlsPinned = true
                        shellRoot.controlsVisible = true
                        controlsItem.mode = 0
                        controlsItem.wifiPopupOpen = !controlsItem.wifiPopupOpen
                        if (controlsItem.wifiPopupOpen) controlsItem.btPopupOpen = false
                    } else if (cmd === "controls-bt") {
                        shellRoot.controlsPinned = true
                        shellRoot.controlsVisible = true
                        controlsItem.mode = 0
                        controlsItem.btPopupOpen = !controlsItem.btPopupOpen
                        if (controlsItem.btPopupOpen) controlsItem.wifiPopupOpen = false
                    } else if (cmd === "controls-notifs") {
                        shellRoot.controlsPinned = true
                        shellRoot.controlsVisible = true
                        controlsItem.mode = 0
                        controlsItem.scrollToNotifs()
                    } else if (cmd === "controls-notif-next") {
                        controlsItem.selectNextNotif()
                    } else if (cmd === "controls-notif-prev") {
                        controlsItem.selectPrevNotif()
                    } else if (cmd === "controls-notif-enter") {
                        controlsItem.activateSelectedNotif()
                    } else if (cmd === "controls-mode-timer" || cmd === "timer") {
                        shellRoot.controlsPinned = true
                        shellRoot.controlsVisible = true
                        controlsItem.mode = 2
                    }
                    else if (cmd === "battery")
                        shellRoot.toggleBattery()
                    else if (cmd === "mixer")
                        shellRoot.toggleMixer()
                    else if (cmd === "brightness")
                        shellRoot.toggleBrightness()
                    else if (cmd === "wifi")
                        shellRoot.toggleWifi()
                    else if (cmd === "bt" || cmd === "bluetooth")
                        shellRoot.toggleBt()
                    else if (cmd === "power" || cmd === "powermenu" || cmd.startsWith("power ")) {
                        const parts = cmd.split(/\s+/)
                        const sub = parts[1] || "open"
                        const hasConfirm = parts.includes("--confirm")
                        console.log("[IPC power] sub=" + sub + " confirm=" + hasConfirm + " barMode=" + shellRoot.barMode)
                        if (sub === "open") {
                            if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) {
                                shellRoot.nucleusHubItem.openPowerMode()
                            } else {
                                shellRoot.openPower()
                            }
                        } else if (sub === "close") {
                            if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) {
                                shellRoot.nucleusHubItem.close()
                            } else {
                                shellRoot.closePower()
                            }
                        } else if (sub === "lock") {
                            if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) {
                                shellRoot.nucleusHubItem.triggerPowerAction("lock")
                            } else {
                                shellRoot.closePower()
                                sessionLock.lock()
                            }
                        } else if (sub === "sleep") {
                            if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) {
                                shellRoot.nucleusHubItem.triggerPowerAction("sleep")
                            } else {
                                shellRoot.closePower()
                                Quickshell.execDetached(["systemctl", "suspend"])
                            }
                        } else if (sub === "restart" || sub === "reboot") {
                            if (hasConfirm) {
                                if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) {
                                    shellRoot.nucleusHubItem.triggerPowerAction("restart")
                                } else {
                                    shellRoot.closePower()
                                    Quickshell.execDetached(["systemctl", "reboot"])
                                }
                            } else {
                                console.log("[IPC power restart] requires --confirm")
                                if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) {
                                    shellRoot.nucleusHubItem.openPowerMode()
                                }
                            }
                        } else if (sub === "shutdown" || sub === "poweroff") {
                            if (hasConfirm) {
                                if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) {
                                    shellRoot.nucleusHubItem.triggerPowerAction("shutdown")
                                } else {
                                    shellRoot.closePower()
                                    Quickshell.execDetached(["systemctl", "poweroff"])
                                }
                            } else {
                                console.log("[IPC power shutdown] requires --confirm")
                                if (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem) {
                                    shellRoot.nucleusHubItem.openPowerMode()
                                }
                            }
                        }
                    }
                    else if (cmd === "tray" || cmd === "toggle-tray")
                        shellRoot.toggleTray()
                    else if (cmd === "close-power")
                        shellRoot.closePower()
                    else if (cmd === "lock") {
                        shellRoot.closePower()
                        sessionLock.lock()
                    }
                    else if (cmd === "lock-test") {
                        shellRoot.closePower()
                        CarbonCore.lockTransition.testLock()
                    }
                    else if (cmd === "unlock") {
                        sessionLock.unlock()
                    }
                    else if (cmd === "unlock-test") {
                        CarbonCore.lockTransition.testUnlock()
                    }
                    else if (cmd === "notifications" || cmd === "notif")
                        shellRoot.toggleNotif()
                    else if (cmd === "toggle-dnd" || cmd === "dnd" || cmd === "dnd-toggle")
                        CarbonCore.notificationService.toggleDnd()
                    else if (cmd === "dnd-on" || cmd === "focus-dnd-on")
                        CarbonCore.notificationService.dnd = true
                    else if (cmd === "dnd-off" || cmd === "focus-dnd-off")
                        CarbonCore.notificationService.dnd = false
                    else if (cmd === "overview" || cmd === "toggle-overview")
                        shellRoot.toggleOverview()
                    else if (cmd === "close-overview")
                        shellRoot.closeOverview()
                    else if (cmd === "theme-reload" || cmd === "reload-theme")
                        CarbonCore.theme.reload(true)
                    else if (cmd === "toggle-dark" || cmd === "toggle-theme" || cmd === "theme-toggle") {
                        var nextMode = CarbonCore.theme.isDark ? "light" : "dark"
                        Quickshell.execDetached(["python3", (Quickshell.env("HOME") || "") + "/.config/carbon/scripts/theme-mk.py", "--mode", nextMode])
                    }
                    else if (cmd === "dark-mode" || cmd === "mode-dark") {
                        Quickshell.execDetached(["python3", (Quickshell.env("HOME") || "") + "/.config/carbon/scripts/theme-mk.py", "--mode", "dark"])
                    }
                    else if (cmd === "light-mode" || cmd === "mode-light") {
                        Quickshell.execDetached(["python3", (Quickshell.env("HOME") || "") + "/.config/carbon/scripts/theme-mk.py", "--mode", "light"])
                    }
                    else if (cmd === "atomic" || cmd === "mode-atomic" || cmd === "toggle-atomic") {
                        if (shellRoot.barMode === "atomic") shellRoot.switchBarMode("notch")
                        else shellRoot.switchBarMode("atomic")
                    }
                    else if (cmd === "shard" || cmd === "mode-shard" || cmd === "toggle-shard") {
                        if (shellRoot.barMode === "shard") shellRoot.switchBarMode("notch")
                        else shellRoot.switchBarMode("shard")
                    }
                    else if (cmd === "bloom" || cmd === "mode-bloom" || cmd === "toggle-bloom") {
                        if (shellRoot.barMode === "bloom") shellRoot.switchBarMode("notch")
                        else shellRoot.switchBarMode("bloom")
                    }
                    else if (cmd === "nucleus transition" || cmd === "vanish-transition" || cmd === "transition-vanish" || cmd === "woosh") {
                        shellRoot.startNucleusTransition(true)
                    }
                    else if (cmd === "nucleus" || cmd === "mode-nucleus" || cmd === "toggle-nucleus") {
                        if (shellRoot.barMode === "nucleus") shellRoot.switchBarMode("notch")
                        else shellRoot.switchBarMode("nucleus")
                    }
                    else if (cmd === "nucleus toggle") {
                        if (shellRoot.barMode !== "nucleus") shellRoot.switchBarMode("nucleus")
                        if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.toggle()
                    }
                    else if (cmd.startsWith("nucleus focus ")) {
                        if (shellRoot.barMode !== "nucleus") shellRoot.switchBarMode("nucleus")
                        var lobeTarget = cmd.substring("nucleus focus ".length).trim()
                        if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.focusLobe(lobeTarget)
                    }
                    else if (cmd === "nucleus wallpapers") {
                        shellRoot.wallpaperSource = "local"
                        shellRoot.toggleWallpaperPicker()
                    }
                    else if (cmd === "nucleus launcher") {
                        if (shellRoot.barMode !== "nucleus") shellRoot.switchBarMode("nucleus")
                        if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.toggleLauncher()
                    }
                    else if (cmd === "nucleus lyrics" || cmd === "nucleus lyrics toggle" || cmd === "nucleus toggle-lyrics") {
                        if (shellRoot.barMode !== "nucleus") shellRoot.switchBarMode("nucleus")
                        if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.toggleLyrics()
                    }
                    else if (cmd === "nucleus wifi" || cmd === "nucleus wifi toggle") {
                        if (shellRoot.barMode !== "nucleus") shellRoot.switchBarMode("nucleus")
                        if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.openWifiMode()
                    }
                    else if (cmd === "nucleus bluetooth" || cmd === "nucleus bt" || cmd === "nucleus bluetooth toggle") {
                        if (shellRoot.barMode !== "nucleus") shellRoot.switchBarMode("nucleus")
                        if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.openBluetoothMode()
                    }
                    else if (cmd === "nucleus notif" || cmd === "nucleus notifications" || cmd === "nucleus toggle-notif" || cmd === "nucleus alert" || cmd === "nucleus alerts") {
                        if (shellRoot.barMode !== "nucleus") shellRoot.switchBarMode("nucleus")
                        if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.openNotificationPanel()
                    }
                    else if (cmd === "nucleus notif-clear" || cmd === "nucleus clear-notif" || cmd === "nucleus clear-all") {
                        if (shellRoot.barMode !== "nucleus") shellRoot.switchBarMode("nucleus")
                        if (shellRoot.nucleusHubItem && shellRoot.nucleusHubItem.clearNotifications) {
                            shellRoot.nucleusHubItem.clearNotifications()
                        }
                    }
                    else if (cmd.startsWith("nucleus notif-tab ") || cmd.startsWith("nucleus tab ")) {
                        var tIdx = parseInt(cmd.replace(/^(nucleus notif-tab|nucleus tab)\s+/, "").trim(), 10)
                        if (!isNaN(tIdx) && shellRoot.nucleusHubItem && shellRoot.nucleusHubItem.setNotificationTab) {
                            shellRoot.nucleusHubItem.setNotificationTab(tIdx)
                        }
                    }
                    else if (cmd === "calendar" || cmd === "center-dashboard" || cmd === "center" || cmd === "time-weather" || cmd === "toggle-dashboard" || cmd === "dashboard")
                        shellRoot.toggleCenterDashboard()
                    else if (cmd === "calendar-events") {
                        shellRoot.closeAllPopupsExcept("centerDashboard")
                        shellRoot.centerDashboardPinned = true
                        shellRoot.centerDashboardOpen = true
                        if (centerDashboardItem) {
                            centerDashboardItem.calendarViewMode = "events"
                            centerDashboardItem.selectedDay = 14
                        }
                    }
                    else if (cmd === "calendar-form") {
                        shellRoot.closeAllPopupsExcept("centerDashboard")
                        shellRoot.centerDashboardPinned = true
                        shellRoot.centerDashboardOpen = true
                        if (centerDashboardItem) {
                            centerDashboardItem.calendarViewMode = "events"
                            centerDashboardItem.selectedDay = 14
                            centerDashboardItem.eventFormMode = true
                        }
                    }
                    else if (cmd === "lyrics" || cmd === "toggle-lyrics") {
                        shellRoot.closeAllPopupsExcept("centerDashboard")
                        shellRoot.centerDashboardPinned = true
                        shellRoot.centerDashboardOpen = true
                        if (centerDashboardItem && centerDashboardItem.rightColItem) {
                            centerDashboardItem.rightColItem.viewMode = (centerDashboardItem.rightColItem.viewMode === "lyrics" ? "weather" : "lyrics")
                        }
                    }
                    else if (cmd === "music" || cmd === "music-toggle")
                        shellRoot.toggleMusic()
                    else if (cmd === "music-open") {
                        shellRoot.musicPinned = true
                        shellRoot.openMusic()
                    }
                    else if (cmd === "music-close") {
                        shellRoot.musicPinned = false
                        shellRoot.closeMusic()
                    }
                    else if (cmd === "toggle-small-music" || cmd === "music-small") {
                        shellRoot.toggleSmallMusic()
                    }
                    else if (cmd === "close-small-music") {
                        shellRoot.smallMusicOpen = false
                    }
                    else if (cmd.startsWith("bar-mode ") || cmd.startsWith("set-bar-mode ") || cmd.startsWith("mode ") || cmd.startsWith("switch-mode ") || cmd.startsWith("bar_mode ") || cmd.startsWith("set_bar_mode ")) {
                        var m = cmd.replace(/^(bar-mode|set-bar-mode|mode|switch-mode|bar_mode|set_bar_mode)\s+/, "").trim().toLowerCase()
                        shellRoot.switchBarMode(m)
                    }
                    else if (cmd === "notch" || cmd === "pill" || cmd === "minimal" || cmd === "minimal_notch" || cmd === "vanish" || cmd === "mode-notch" || cmd === "mode-pill" || cmd === "mode-minimal" || cmd === "mode-minimal_notch") {
                        var m = cmd.replace(/^mode-/, "")
                        if (m === "minimal") m = "minimal_notch"
                        shellRoot.switchBarMode(m)
                    }
                    else if (cmd.startsWith("island-style ")) {
                        var is = cmd.substring(13).trim()
                        shellRoot.switchIslandStyle(is)
                    }
                    else if (cmd.startsWith("island-persistent ")) {
                        var ip = cmd.substring(18).trim().toLowerCase()
                        shellRoot.switchIslandPersistent(ip === "true" || ip === "1")
                    }
                    else if (cmd.startsWith("island-page ")) {
                        var pg = parseInt(cmd.substring(12).trim(), 10)
                        if (!isNaN(pg)) shellRoot.islandPage = pg
                    }
                    else if (cmd === "island-next-page") {
                        shellRoot.islandPage = (shellRoot.islandPage + 1) % 3
                    }
                    else if (cmd === "island-prev-page") {
                        shellRoot.islandPage = (shellRoot.islandPage - 1 + 3) % 3
                    }
                    else if (cmd === "reload-bar-mode")
                        shellRoot.reloadBarMode()
                    else if (cmd === "reload-bar-pos") {
                        barPosFile.reload()
                        shellRoot.applyBarPos(barPosFile.text())
                    }
                    else if (cmd === "lock") {
                        sessionLock.lock()
                    }
                    else if (cmd === "lock-test") {
                        CarbonCore.lockTransition.testLock()
                    }
                    else if (cmd === "unlock") {
                        sessionLock.unlock()
                    }
                    else if (cmd === "unlock-test") {
                        CarbonCore.lockTransition.testUnlock()
                    }
                    else if (cmd === "lock-test-notif") {
                        sessionLock.testNotif()
                    }
                    else if (cmd === "lock-test-notif-center") {
                        sessionLock.testNotifCenter()
                    }
                    else if (cmd === "lock-test-notif-clear") {
                        sessionLock.testNotifClear()
                    }
                    else if (cmd === "desktop-notif-clear") {
                        if (notificationServer && notificationServer.trackedNotifications && notificationServer.trackedNotifications.values) {
                            const list = [...notificationServer.trackedNotifications.values]
                            for (let i = 0; i < list.length; i++) {
                                if (list[i] && typeof list[i].dismiss === "function") list[i].dismiss()
                            }
                        }
                    }
                    else if (cmd.startsWith("tide ")) {
                        var tcmd = cmd.substring(5).trim()
                        if (tcmd === "showClock") shellRoot.forFocusedTideWindow((w) => w.showClockWindow())
                        else if (tcmd === "showTimer") shellRoot.forFocusedTideWindow((w) => w.showTimerWindow())
                        else if (tcmd === "showCustom") shellRoot.forFocusedTideWindow((w) => w.showCustomInfoWindow())
                        else if (tcmd === "showLyrics") shellRoot.forFocusedTideWindow((w) => w.showLyricsWindow())
                        else if (tcmd === "swipeRight") shellRoot.forFocusedTideWindow((w) => w.swipeRightWindow())
                        else if (tcmd === "swipeLeft") shellRoot.forFocusedTideWindow((w) => w.swipeLeftWindow())
                        else if (tcmd === "togglePlayer") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => w.togglePlayerWindow())
                            else
                                shellRoot.toggleMusic()
                        }
                        else if (tcmd === "toggleControlCenter") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => w.toggleControlCenterWindow())
                            else
                                shellRoot.toggleControls()
                        }
                        else if (tcmd === "togglePowerMenu") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => w.togglePowerMenuWindow())
                            else
                                shellRoot.openPower()
                        }
                        else if (tcmd === "toggleNotificationCenter") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => w.toggleNotificationCenterWindow())
                            else
                                shellRoot.toggleNotif()
                        }
                        else if (tcmd === "toggleWallpaperPicker") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => w.toggleWallpaperPickerWindow())
                            else
                                shellRoot.toggleWallpaperPicker()
                        }
                        else if (tcmd === "toggleApplicationLauncher") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => w.toggleApplicationLauncherWindow())
                            else
                                shellRoot.toggleDefaultLauncher()
                        }
                        else if (tcmd === "toggleClipboard" || tcmd === "openClipboard" || tcmd === "showClipboard") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => tcmd === "toggleClipboard" ? w.toggleClipboardWindow() : w.showClipboardWindow())
                        }
                        else if (tcmd === "closeClipboard") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => w.closeClipboardWindow())
                        }
                        else if (tcmd === "toggleWeather" || tcmd === "openWeather" || tcmd === "showWeather") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => tcmd === "toggleWeather" ? w.toggleWeatherWindow() : w.showWeatherWindow())
                        }
                        else if (tcmd === "closeWeather") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => w.closeWeatherWindow())
                        }
                        else if (tcmd === "toggleCalendar" || tcmd === "openCalendar" || tcmd === "showCalendar") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => tcmd === "toggleCalendar" ? w.toggleCalendarWindow() : w.showCalendarWindow())
                        }
                        else if (tcmd === "closeCalendar") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => w.closeCalendarWindow())
                        }
                        else if (tcmd === "toggleFileShelf" || tcmd === "openFileShelf" || tcmd === "showFileShelf") {
                            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                                shellRoot.forFocusedTideWindow((w) => tcmd === "toggleFileShelf" ? w.toggleFileShelfWindow() : w.showFileShelfWindow())
                        }
                        else if (tcmd === "reveal") {
                            shellRoot.showIslandAll()
                        }
                    }
                    else if (cmd.startsWith("island ")) {
                        var icmd = cmd.substring(7).trim()
                        if (icmd === "toggle") shellRoot.toggleIslandAll()
                        else if (icmd === "show" || icmd === "open" || icmd === "reveal") shellRoot.showIslandAll()
                        else if (icmd === "hide") shellRoot.hideIslandAll()
                    }
                } catch (e) {
                    console.warn("[IPC ERROR] Exception in command handler:", e)
                }
            }
        }
    }
}
}

    /* Tide Island IPC */
    IpcHandler {
        target: "overview"

        function toggle() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.toggleOverviewAll();
            else
                shellRoot.toggleOverview();
        }

        function open() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.openOverviewAll();
            else
                shellRoot.openOverview();
        }

        function close() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.closeOverviewAll();
            else
                shellRoot.closeOverview();
        }

        function refreshWallpaperCache() {
            shellRoot.refreshOverviewWallpaperCaches();
        }
    }

    IpcHandler {
        target: "island"

        function show() {
            shellRoot.showIslandAll();
        }

        function open() {
            shellRoot.showIslandAll();
        }

        function reveal() {
            shellRoot.showIslandAll();
        }

        function hide() {
            shellRoot.hideIslandAll();
        }

        function toggle() {
            shellRoot.toggleIslandAll();
        }

        function enableAutoHide() {
            shellRoot.islandAutoHideRuntimeEnabled = true;
            shellRoot.refreshIslandAutoHideAll();
        }

        function disableAutoHide() {
            shellRoot.islandAutoHideRuntimeEnabled = false;
            shellRoot.showIslandAll();
        }

        function toggleNotch() {
            shellRoot.toggleNotchAll();
        }

        function enableNotch() {
            shellRoot.setNotchModeAll(true);
        }

        function disableNotch() {
            shellRoot.setNotchModeAll(false);
        }

        function reloadConfig() {
            shellRoot.forEachTideWindow((w) => {
                if (w && w.reloadExtraConfig)
                    w.reloadExtraConfig();
            });
        }
    }

    IpcHandler {
        target: "tide"

        function toggle() {
            shellRoot.toggleIslandAll();
        }

        function toggleIsland() {
            shellRoot.toggleIslandAll();
        }

        function hide() {
            shellRoot.hideIslandAll();
        }

        function show() {
            shellRoot.showIslandAll();
        }

        function showClock() {
            shellRoot.forFocusedTideWindow((w) => w.showClockWindow());
        }

        function showTimer() {
            shellRoot.forFocusedTideWindow((w) => w.showTimerWindow());
        }

        function showCustom() {
            shellRoot.forFocusedTideWindow((w) => w.showCustomInfoWindow());
        }

        function showLyrics() {
            shellRoot.forFocusedTideWindow((w) => w.showLyricsWindow());
        }

        function swipeRight() {
            shellRoot.forFocusedTideWindow((w) => w.swipeRightWindow());
        }

        function swipeLeft() {
            shellRoot.forFocusedTideWindow((w) => w.swipeLeftWindow());
        }

        function togglePlayer() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.togglePlayerWindow());
            else
                shellRoot.toggleMusic();
        }

        function toggleControlCenter() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.toggleControlCenterWindow());
            else
                shellRoot.toggleControls();
        }

        function togglePowerMenu() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.togglePowerMenuWindow());
            else
                shellRoot.openPower();
        }

        function toggleNotificationCenter() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.toggleNotificationCenterWindow());
            else
                shellRoot.toggleNotif();
        }

        function toggleWallpaperPicker() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.toggleWallpaperPickerWindow());
            else
                shellRoot.toggleWallpaperPicker();
        }

        function toggleApplicationLauncher() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.toggleApplicationLauncherWindow());
            else
                shellRoot.toggleDefaultLauncher();
        }

        function toggleFileShelf() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.toggleFileShelfWindow());
        }

        function showFileShelf() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.showFileShelfWindow());
        }

        function toggleClipboard() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.toggleClipboardWindow());
        }

        function showClipboard() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.showClipboardWindow());
        }

        function openClipboard() {
            showClipboard();
        }

        function closeClipboard() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.closeClipboardWindow());
        }

        function toggleWeather() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.toggleWeatherWindow());
        }

        function showWeather() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.showWeatherWindow());
        }

        function openWeather() {
            showWeather();
        }

        function closeWeather() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.closeWeatherWindow());
        }

        function toggleCalendar() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.toggleCalendarWindow());
        }

        function showCalendar() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.showCalendarWindow());
        }

        function openCalendar() {
            showCalendar();
        }

        function closeCalendar() {
            if (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch")
                shellRoot.forFocusedTideWindow((w) => w.closeCalendarWindow());
        }

        function reveal() {
            shellRoot.showIslandAll();
        }
    }

    /* Focus HUD (Hyper-Tunnel) IPC */
    IpcHandler {
        target: "focus"

        function toggle() {
            shellRoot.toggleFocusHud();
        }

        function open() {
            shellRoot.openFocusHud();
        }
        function close() {
            shellRoot.closeFocusHud();
        }

        function reveal() {
            if (shellRoot.focusHudItem) shellRoot.focusHudItem.isRevealed = true;
        }

        function conceal() {
            if (shellRoot.focusHudItem) shellRoot.focusHudItem.isRevealed = false;
        }
    }

    IpcHandler {
        target: "focus-hud"

        function toggle() {
            shellRoot.toggleFocusHud();
        }

        function open() {
            shellRoot.openFocusHud();
        }

        function close() {
            shellRoot.closeFocusHud();
        }
    }

    /* Lock Screen (Zero startup compile; lazy-loaded only when locking) */
    QtObject {
        id: sessionLock
        readonly property bool locked: sessionLockLoader.item ? sessionLockLoader.item.locked : false
        property bool pendingLock: false
        function lock() {
            if (CarbonCore.lockState.cairoModeEnabled) { CarbonCore.lockState.lock(); return }
            if (sessionLockLoader.item) sessionLockLoader.item.lock()
            else { sessionLock.pendingLock = true; shellRoot.lockScreenLoaded = true }
        }
        function unlock() { if (sessionLockLoader.item) sessionLockLoader.item.unlock() }
        function testNotif() { if (sessionLockLoader.item) sessionLockLoader.item.testNotif() }
        function testNotifCenter() { if (sessionLockLoader.item) sessionLockLoader.item.testNotifCenter() }
        function testNotifClear() { if (sessionLockLoader.item) sessionLockLoader.item.testNotifClear() }
    }
    Loader {
        id: sessionLockLoader
        active: shellRoot.lockScreenLoaded || CarbonCore.lockState.isLocked || CarbonCore.lockTransition.phase !== "idle"
        source: active ? "LockScreen.qml" : ""
        onLoaded: {
            item.notificationServer = notificationServer
            if (sessionLock.pendingLock) {
                sessionLock.pendingLock = false
                item.lock()
            }
        }
    }
    Connections {
        target: sessionLockLoader.item
        function onLockedChanged() {
            if (sessionLockLoader.item && !sessionLockLoader.item.locked && CarbonCore.lockTransition.phase === "idle" && !CarbonCore.lockState.isLocked) {
                lockUnloadTimer.restart()
            } else {
                lockUnloadTimer.stop()
            }
        }
    }
    Timer {
        id: lockUnloadTimer
        interval: 900
        onTriggered: {
            if ((!sessionLockLoader.item || !sessionLockLoader.item.locked) && CarbonCore.lockTransition.phase === "idle" && !CarbonCore.lockState.isLocked) {
                shellRoot.lockScreenLoaded = false
                CarbonCore.scheduleGc()
            }
        }
    }

    GlobalShortcut {
        name: "lock"
        onPressed: sessionLock.lock()
    }

    /* Lock Transition (Lazy) */
    Variants {
        model: CarbonCore.lockTransition.phase !== "idle" ? Quickshell.screens : []
        Loader {
            required property var modelData
            active: CarbonCore.lockTransition.phase !== "idle"
            source: active ? "LockTransitionOverlay.qml" : ""
            onLoaded: {
                if ("screen" in item) item.screen = modelData
            }
        }
    }


    /* Cairo Mode */
    Variants {
        model: (CarbonCore.lockState.isLocked && CarbonCore.shellConfig.cairoModeEnabled) ? Quickshell.screens : []

        PanelWindow {
            id: cairoLockWindow
            required property var modelData

            screen: modelData
            color: "#000000"
            WlrLayershell.namespace: "carbon-cairo-lock"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: (CarbonCore.lockState.isLocked && CarbonCore.shellConfig.cairoModeEnabled) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            aboveWindows: true
            anchors { top: true; bottom: true; left: true; right: true }

            visible: CarbonCore.lockState.isLocked && CarbonCore.shellConfig.cairoModeEnabled

            Item {
                anchors.fill: parent
                focus: true

                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        if (cairoStageLoader.item && typeof cairoStageLoader.item.triggerUnlock === "function") {
                            event.accepted = true
                            cairoStageLoader.item.triggerUnlock()
                        }
                    }
                }

                // Zero-RAM Lazy Mounting: destroyed completely when unlocked or disabled
                Loader {
                    id: cairoStageLoader
                    anchors.fill: parent
                    active: CarbonCore.lockState.isLocked && CarbonCore.shellConfig.cairoModeEnabled
                    asynchronous: true
                    focus: true
                    source: active ? "CairoStage.qml" : ""
                    onLoaded: {
                        if (item) item.forceActiveFocus()
                    }
                }
            }
        }
    }

    /* Wallpaper: bottom-most fullscreen image, updated live by WallpaperMod */
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: wallpaperWindow
            required property var modelData

            screen: modelData
            color: "#000000"
            WlrLayershell.namespace: "carbon-wallpaper"
            WlrLayershell.layer: WlrLayer.Background
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; left: true; right: true; bottom: true }

            WallpaperMod {
                id: wpInstance
                width: wallpaperWindow.width
                height: wallpaperWindow.height
                anchors.fill: parent

                Component.onCompleted: {
                    if (!shellRoot.wallpaperModItem) shellRoot.wallpaperModItem = wpInstance
                }

                Connections {
                    target: shellRoot
                    function onTriggerWallpaperTransition() {
                        wpInstance.retriggerTransition()
                    }
                }
            }
        }
    }

    /* Audio Border Daemon */
    Connections {
        target: shellRoot
        Component.onCompleted: shellRoot._syncShellLyricsClient()
        function onBarModeChanged() {
            if (shellRoot.barMode !== "nucleus" && shellRoot.barMode !== "vanish") {
                nucleusHubUnloadTimer.stop()
                shellRoot.nucleusHubLoaded = false
            }
            shellRoot._syncShellLyricsClient()
        }
        function onCenterDashboardOpenChanged() { shellRoot._syncShellLyricsClient() }
        function onMusicOpenChanged() { shellRoot._syncShellLyricsClient() }
        function onSmallMusicOpenChanged() { shellRoot._syncShellLyricsClient() }
    }
    Connections {
        target: shellRoot.nucleusHubItem
        function onHubOpenChanged() { shellRoot._syncShellLyricsClient() }
    }
    function _syncShellLyricsClient() {
        var needed = shellRoot.centerDashboardOpen || shellRoot.musicOpen || shellRoot.smallMusicOpen
            || (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem.hubOpen)
        if (CarbonCore.sysBackend && CarbonCore.sysBackend.setLyricsClientActive) {
            CarbonCore.sysBackend.setLyricsClientActive("shell-non-minimal", needed)
        }
    }

    Process {
        id: audioBorderDaemon
        command: ["python3", shellRoot.carbonConfigDir + "/scripts/audio-border.py"]
        running: shellRoot.audioBorderEnabled && (shellRoot.barMode !== "minimal" && shellRoot.barMode !== "minimal_notch") && CarbonCore.lyricsService.isPlaying
    }

    /* Edge Reservation */
    readonly property bool hasTopReserve: false
    readonly property bool hasBottomReserve: (shellRoot.barMode === "notch" || shellRoot.barMode === "atomic" || shellRoot.barMode === "shard" || shellRoot.barMode === "bloom" || shellRoot.barMode === "nucleus" || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") ? false :
        (shellRoot.barMode === "pill" ? (shellRoot.mainBarEdge === "bottom") : (shellRoot.mainBarEdge === "bottom" || shellRoot.musicBarEdge === "bottom"))
    readonly property bool hasLeftReserve: false
    readonly property bool hasRightReserve: false

    readonly property int topReserveHeight: 0
    readonly property int bottomReserveHeight: shellRoot.hasBottomReserve ? (shellRoot.barHeight + (shellRoot.barMode === "pill" ? 10 : (shellRoot.islandStyle === "notch" ? 4 : 8))) : 0
    readonly property int leftReserveWidth: shellRoot.hasLeftReserve ? 38 : 0
    readonly property int rightReserveWidth: shellRoot.hasRightReserve ? 38 : 0

    /* Top Edge Reserve */
    Variants {
        model: shellRoot.hasTopReserve ? Quickshell.screens : []

        PanelWindow {
            id: reserveTopWindow
            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.namespace: "carbon-reserve-top"
            WlrLayershell.layer: WlrLayer.Bottom
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: shellRoot.topReserveHeight
            anchors { top: true; left: true; right: true }
            implicitHeight: shellRoot.topReserveHeight
            visible: shellRoot.hasTopReserve

            mask: Region {}
        }
    }

    /* Bottom Edge Reserve */
    Variants {
        model: shellRoot.hasBottomReserve ? Quickshell.screens : []

        PanelWindow {
            id: reserveBottomWindow
            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.namespace: "carbon-reserve-bottom"
            WlrLayershell.layer: WlrLayer.Bottom
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: shellRoot.bottomReserveHeight
            anchors { bottom: true; left: true; right: true }
            implicitHeight: shellRoot.bottomReserveHeight
            visible: shellRoot.hasBottomReserve

            mask: Region {}
        }
    }

    /* Left Edge Reserve */
    Variants {
        model: shellRoot.hasLeftReserve ? Quickshell.screens : []

        PanelWindow {
            id: reserveLeftWindow
            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.namespace: "carbon-reserve-left"
            WlrLayershell.layer: WlrLayer.Bottom
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: shellRoot.leftReserveWidth
            anchors { left: true; top: true; bottom: true }
            implicitWidth: shellRoot.leftReserveWidth
            visible: shellRoot.hasLeftReserve

            mask: Region {}
        }
    }

    /* Right Edge Reserve */
    Variants {
        model: shellRoot.hasRightReserve ? Quickshell.screens : []

        PanelWindow {
            id: reserveRightWindow
            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.namespace: "carbon-reserve-right"
            WlrLayershell.layer: WlrLayer.Bottom
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: shellRoot.rightReserveWidth
            anchors { right: true; top: true; bottom: true }
            implicitWidth: shellRoot.rightReserveWidth
            visible: shellRoot.hasRightReserve

            mask: Region {}
        }
    }

    // Removed decommissioned section: /* Pill Mode */


    // Removed decommissioned section: /* Pill Mode Vertical */


    // Removed decommissioned section: /* Minimal Mode */


    /* Minimal Notch Mode (Tide — Lazy) */
    Variants {
        id: tideIslandVariants
        model: (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") ? Quickshell.screens : []
        Loader {
            id: tideLoader
            required property var modelData
            active: shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch"
            source: active ? "TideIslandWindow.qml" : ""
            onLoaded: {
                item.screen = modelData
                item.shellRootController = shellRoot
            }
        }
    }


    /* Small Music Overlay (Lazy) */
    Variants {
        model: (shellRoot.smallMusicLoaded && (shellRoot.barMode === "notch" || shellRoot.barMode === "pill")) ? Quickshell.screens : []
        PanelWindow {
            id: smallMusicWindow
            required property var modelData
            screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-music-small"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore; aboveWindows: true
            anchors { top: shellRoot.musicBarEdge !== "bottom"; bottom: shellRoot.musicBarEdge === "bottom" }
            margins { top: shellRoot.musicBarEdge !== "bottom" ? (shellRoot.barMode === "notch" ? 36 : 48) : 0; bottom: shellRoot.musicBarEdge === "bottom" ? (shellRoot.barMode === "notch" ? 36 : 48) : 0 }
            implicitWidth: 380; implicitHeight: 210
            visible: shellRoot.smallMusicOpen || (smLoader.item && smLoader.item.animatingOut)
            mask: Region { item: shellRoot.smallMusicOpen && smLoader.item ? smLoader.item.cardItem : null }
            MouseArea { anchors.fill: parent; enabled: shellRoot.smallMusicOpen; onClicked: shellRoot.closeSmallMusic() }
            Loader {
                id: smLoader
                anchors.centerIn: parent
                active: shellRoot.smallMusicLoaded
                source: active ? "SmallMusicOverlay.qml" : ""
                onLoaded: {
                    shellRoot.smallMusicItem = item
                    item.attachedBottom = Qt.binding(() => shellRoot.musicBarEdge === "bottom")
                    item.externalOpen = Qt.binding(() => shellRoot.smallMusicOpen)
                    item.panelHoverChanged.connect((hovered) => {
                        shellRoot.smallMusicHovered = hovered
                        if (hovered) smallMusicLeaveTimer.stop(); else smallMusicLeaveTimer.restart()
                    })
                }
            }
        }
    }




    /* Music Island (Lazy) */
    Variants {
        model: (shellRoot.musicLoaded && (shellRoot.barMode === "notch" || shellRoot.barMode === "pill" || shellRoot.barMode === "bar")) ? Quickshell.screens : []
        PanelWindow {
            id: musicWindow
            required property var modelData
            screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-music"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore; aboveWindows: true
            anchors { top: shellRoot.musicBarEdge !== "bottom"; bottom: shellRoot.musicBarEdge === "bottom" }
            margins { top: shellRoot.musicBarEdge !== "bottom" ? (shellRoot.barMode === "notch" ? 36 : 48) : 0; bottom: shellRoot.musicBarEdge === "bottom" ? (shellRoot.barMode === "notch" ? 36 : 48) : 0 }
            implicitWidth: 600; implicitHeight: 360
            visible: !shellRoot.musicHidden || (musicLoader.item && musicLoader.item.animatingOut)
            mask: Region { item: shellRoot.musicOpen && musicLoader.item ? musicLoader.item.cardItem : null }
            Loader {
                id: musicLoader
                anchors.centerIn: parent
                active: shellRoot.musicLoaded
                source: active ? "MusicMod.qml" : ""
                onLoaded: {
                    item.attachedBottom = Qt.binding(() => shellRoot.musicBarEdge === "bottom")
                    item.barMode = Qt.binding(() => shellRoot.barMode)
                    item.pinned = Qt.binding(() => shellRoot.musicPinned)
                    item.externalOpen = Qt.binding(() => shellRoot.musicOpen)
                    item.panelHoverChanged.connect((hovered) => {
                        shellRoot.musicHovered = hovered
                        if (hovered) musicLeaveTimer.stop(); else musicLeaveTimer.restart()
                    })
                }
            }
        }
    }


    /* Notch Dashboard Scrim */
    Variants {
        model: (shellRoot.barMode === "notch" && shellRoot.centerDashboardOpen) ? Quickshell.screens : []

        PanelWindow {
            id: centerDashboardScrimWindow
            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.namespace: "carbon-center-dashboard-scrim"
            WlrLayershell.layer: WlrLayer.Top
            exclusionMode: ExclusionMode.Ignore
            aboveWindows: true
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            visible: shellRoot.barMode === "notch" && shellRoot.centerDashboardOpen

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    console.log("[scrim] Outside click detected - closing center dashboard")
                    shellRoot.closeCenterDashboard()
                }
            }
        }
    }

    /* Notch Mode */
    Variants {
        model: shellRoot.barMode === "notch" ? Quickshell.screens : []

        PanelWindow {
            id: notchBarWindow
            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.namespace: "carbon-bar-notch"
            WlrLayershell.layer: shellRoot.centerDashboardOpen ? WlrLayer.Overlay : WlrLayer.Top
            exclusionMode: shellRoot.barMode === "notch" ? ExclusionMode.Normal : ExclusionMode.Ignore
            exclusiveZone: shellRoot.barMode === "notch" ? Math.max(0, shellRoot.notchHeight + shellRoot.notchAppGap) : 0
            aboveWindows: true
            anchors {
                top: shellRoot.mainBarEdge !== "bottom"
                bottom: shellRoot.mainBarEdge === "bottom"
                left: true
                right: true
            }
            margins {
                top: 0
                bottom: 0
            }

            implicitHeight: 370
            WlrLayershell.keyboardFocus: shellRoot.centerDashboardOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            visible: (shellRoot.barMode === "notch") && !CarbonCore.globalState.isFocusActive

            Item {
                id: notchKeyHandler
                anchors.fill: parent
                focus: shellRoot.centerDashboardOpen
                Keys.enabled: shellRoot.centerDashboardOpen
                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Escape) {
                        console.log("[notchBarWindow] ESCAPE PRESSED - closing center dashboard")
                        shellRoot.closeCenterDashboard()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Left) {
                        if (notchBarWindow.notchCenterItem) notchBarWindow.notchCenterItem.previousPage()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Right) {
                        if (notchBarWindow.notchCenterItem) notchBarWindow.notchCenterItem.nextPage()
                        event.accepted = true
                    }
                }
                Keys.onEscapePressed: (event) => {
                    console.log("[notchBarWindow] onEscapePressed - closing center dashboard")
                    shellRoot.closeCenterDashboard()
                    event.accepted = true
                }
            }

            mask: (shellRoot.barMode === "notch" && notchBarWindow.visible && !CarbonCore.globalState.isCommandCenterOpen) ? notchMask : null
            Region {
                id: notchMask
                Region {
                    x: notchBarWindow.notchLeftItem ? notchBarWindow.notchLeftItem.x : 0
                    y: shellRoot.mainBarEdge === "bottom" ? (notchBarWindow.height - (notchBarWindow.notchLeftItem ? notchBarWindow.notchLeftItem.height : 0)) : 0
                    width: (notchBarWindow.notchLeftItem && notchBarWindow.notchLeftItem.visible) ? notchBarWindow.notchLeftItem.width : 0
                    height: (notchBarWindow.notchLeftItem && notchBarWindow.notchLeftItem.visible) ? notchBarWindow.notchLeftItem.height : 0
                }
                Region {
                    x: notchBarWindow.notchCenterItem ? notchBarWindow.notchCenterItem.x : 0
                    y: shellRoot.mainBarEdge === "bottom" ? (notchBarWindow.height - (notchBarWindow.notchCenterItem ? notchBarWindow.notchCenterItem.height : 0)) : 0
                    width: (notchBarWindow.notchCenterItem && shellRoot.musicBarEdge === shellRoot.mainBarEdge) ? notchBarWindow.notchCenterItem.width : 0
                    height: (notchBarWindow.notchCenterItem && shellRoot.musicBarEdge === shellRoot.mainBarEdge) ? notchBarWindow.notchCenterItem.height : 0
                }
                Region {
                    x: notchBarWindow.notchRightItem ? notchBarWindow.notchRightItem.x : 0
                    y: shellRoot.mainBarEdge === "bottom" ? (notchBarWindow.height - (notchBarWindow.notchRightItem ? notchBarWindow.notchRightItem.height : 0)) : 0
                    width: notchBarWindow.notchRightItem ? notchBarWindow.notchRightItem.width : 0
                    height: notchBarWindow.notchRightItem ? notchBarWindow.notchRightItem.height : 0
                }
            }
            readonly property var notchLeftItem: notchBarContentLoader.item ? notchBarContentLoader.item.notchLeftItem : null
            readonly property var notchCenterItem: notchBarContentLoader.item ? notchBarContentLoader.item.notchCenterItem : null
            readonly property var notchRightItem: notchBarContentLoader.item ? notchBarContentLoader.item.notchRightItem : null

            Loader {
                id: notchBarContentLoader
                anchors.fill: parent
                readonly property bool wantActive: shellRoot.barMode === "notch"
                function syncSource() {
                    if (wantActive && status === Loader.Null) {
                        setSource("NotchBarContent.qml", {
                            "shellRoot": shellRoot,
                            "windowRef": notchBarWindow,
                            "mixerLeaveTimer": mixerLeaveTimer,
                            "brightnessLeaveTimer": brightnessLeaveTimer,
                            "batteryLeaveTimer": batteryLeaveTimer,
                            "trayLeaveTimer": trayLeaveTimer
                        })
                    } else if (!wantActive && status !== Loader.Null) {
                        source = ""
                    }
                }
                onWantActiveChanged: syncSource()
                Component.onCompleted: syncSource()
            }
        }
    }

    /* Shard Mode (Lazy) */
    Variants {
        model: shellRoot.barMode === "shard" ? Quickshell.screens : []
        PanelWindow {
            required property var modelData
            screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-kinetic-shard"
            WlrLayershell.layer: WlrLayer.Top
            exclusionMode: ExclusionMode.Ignore
            aboveWindows: true
            anchors { top: true }
            margins { top: 8 }
            implicitWidth: 720; implicitHeight: 46
            visible: shellRoot.barMode === "shard"
            Loader {
                anchors.centerIn: parent
                active: shellRoot.barMode === "shard"
                source: active ? "KineticShardBar.qml" : ""
                onLoaded: {
                    item.openLauncher.connect(() => shellRoot.openLauncher())
                    item.toggleCenterDashboard.connect(() => shellRoot.toggleCenterDashboard())
                    item.openCenterDashboard.connect(() => shellRoot.openCenterDashboard())
                    item.toggleControls.connect(() => shellRoot.toggleControls())
                    item.openMixer.connect(() => shellRoot.openMixer())
                    item.toggleMixer.connect(() => shellRoot.toggleMixer())
                    item.openWifi.connect(() => shellRoot.openWifi())
                    item.toggleWifi.connect(() => shellRoot.toggleWifi())
                    item.openBattery.connect(() => shellRoot.openBattery())
                    item.toggleBattery.connect(() => shellRoot.toggleBattery())
                    item.openPower.connect(() => shellRoot.openPower())
                }
            }
        }
    }


    /* Nucleus Mode */
    readonly property QtObject nucleusHubItem: QtObject {
        property bool hubOpen: false
        property bool isClosing: false
        property bool notifPanelOpen: false
        property string activeMode: "hub"
        property bool showRestingAtom: shellRoot.nucleusRestingVisible
        property string _pendingCmd: ""
        property var _pendingArg: null
        property bool _pendingArg2: false
        signal toggleRequested()
        signal openRequested()
        signal closeRequested()
        signal focusLobeRequested(string lobe)
        signal wallpaperModeRequested()
        signal launcherModeRequested()
        signal wifiModeRequested()
        signal bluetoothModeRequested()
        signal calendarModeRequested()
        signal toggleLyricsRequested()
        signal powerModeRequested()
        signal powerActionRequested(string action)
        signal volumeActionRequested(string action, bool wasClosed)
        signal brightnessActionRequested(string action, bool wasClosed)
        signal notifPanelRequested()
        signal notifTabRequested(int tabIdx)

        function _runItemCmd(inst, cmd, arg, arg2) {
            if (!inst) return
            if (cmd === "open") inst.open()
            else if (cmd === "focusLobe") inst.focusLobe(arg)
            else if (cmd === "wallpaper") inst.openWallpaperMode()
            else if (cmd === "launcher") inst.openLauncherMode()
            else if (cmd === "lyrics") { if (!inst.hubOpen) inst.open(); inst.toggleLyrics() }
            else if (cmd === "wifi") inst.openWifiMode()
            else if (cmd === "bt") inst.openBluetoothMode()
            else if (cmd === "calendar") inst.openCalendarMode()
            else if (cmd === "power") inst.openPowerMode()
            else if (cmd === "powerAction") inst.triggerPowerAction(arg)
            else if (cmd === "vol") {
                if (arg2 && arg !== "open") inst.osdOpenedHub = true
                if (arg === "up") inst.stepVolume(shellRoot.volumeStepVal)
                else if (arg === "down") inst.stepVolume(-shellRoot.volumeStepVal)
                else if (arg === "toggle-mute") inst.toggleVolumeMute()
                else if (arg === "open") inst.openVolumeMode()
            } else if (cmd === "bright") {
                if (arg2 && arg !== "open") inst.osdOpenedHub = true
                if (arg === "up") inst.stepBrightness(shellRoot.brightnessStepVal)
                else if (arg === "down") inst.stepBrightness(-shellRoot.brightnessStepVal)
                else if (arg === "open") inst.openBrightnessMode()
            } else if (cmd === "notif") {
                inst.openNotificationPanel()
            } else if (cmd === "notifTab") {
                inst.setNotificationTab(arg)
            }
        }
        function _dispatchOrQueue(cmd, arg, arg2) {
            nucleusHubUnloadTimer.stop()
            var ldr = shellRoot._activeNucleusHubLoader
            if (ldr && ldr.item) {
                _runItemCmd(ldr.item, cmd, arg, Boolean(arg2))
            } else {
                _pendingCmd = cmd
                _pendingArg = arg
                _pendingArg2 = Boolean(arg2)
                shellRoot.nucleusHubLoaded = true
            }
        }
        function _flushPending(inst) {
            if (!inst || _pendingCmd === "") return
            var c = _pendingCmd; var a = _pendingArg; var a2 = _pendingArg2
            _pendingCmd = ""; _pendingArg = null; _pendingArg2 = false
            Qt.callLater(() => _runItemCmd(inst, c, a, a2))
        }

        property real lastToggleTime: 0
        function toggle() {
            var now = Date.now()
            if (now - lastToggleTime < 350) return
            lastToggleTime = now
            if (!hubOpen || isClosing) {
                isClosing = false; hubOpen = true; _dispatchOrQueue("open", null, false)
            } else {
                close()
            }
        }
        function open() { isClosing = false; hubOpen = true; _dispatchOrQueue("open", null, false) }
        function close() {
            var ldr = shellRoot._activeNucleusHubLoader
            if (hubOpen && !isClosing) {
                isClosing = true
                if (ldr && ldr.item) ldr.item.close()
                else { hubOpen = false; isClosing = false; _pendingCmd = "" }
            }
        }
        function focusLobe(l) { isClosing = false; hubOpen = true; _dispatchOrQueue("focusLobe", l, false) }
        function openWallpaperMode() { isClosing = false; hubOpen = true; _dispatchOrQueue("wallpaper", null, false) }
        function openLauncherMode() { isClosing = false; hubOpen = true; _dispatchOrQueue("launcher", null, false) }
        function toggleLauncher() {
            if (!hubOpen || isClosing) { isClosing = false; hubOpen = true; _dispatchOrQueue("launcher", null, false) }
            else close()
        }
        function toggleLyrics() { isClosing = false; hubOpen = true; _dispatchOrQueue("lyrics", null, false) }
        function openWifiMode() { isClosing = false; hubOpen = true; _dispatchOrQueue("wifi", null, false) }
        function openBluetoothMode() { isClosing = false; hubOpen = true; _dispatchOrQueue("bt", null, false) }
        function openCalendarMode() { isClosing = false; hubOpen = true; activeMode = "calendar"; _dispatchOrQueue("calendar", null, false) }
        function openPowerMode() { isClosing = false; hubOpen = true; activeMode = "power"; _dispatchOrQueue("power", null, false) }
        function triggerPowerAction(action) { isClosing = false; hubOpen = true; _dispatchOrQueue("powerAction", action, false) }
        function volumeAction(action) {
            var wasClosed = (!hubOpen || isClosing)
            if (wasClosed) { isClosing = false; hubOpen = true }
            _dispatchOrQueue("vol", action, wasClosed)
        }
        function brightnessAction(action) {
            var wasClosed = (!hubOpen || isClosing)
            if (wasClosed) { isClosing = false; hubOpen = true }
            _dispatchOrQueue("bright", action, wasClosed)
        }
        function openNotificationPanel() { isClosing = false; hubOpen = true; _dispatchOrQueue("notif", null, false) }
        function setNotificationTab(tabIdx) { _dispatchOrQueue("notifTab", tabIdx, false) }
    }

    Variants {
        model: (shellRoot.barMode === "nucleus" || shellRoot.barMode === "vanish") ? Quickshell.screens : []

        // 1. Resting Dot (Sits on desktop below windows, never blocks apps)
        PanelWindow {
            id: nucleusRestingWindow
            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.namespace: "carbon-nucleus-resting"
            WlrLayershell.layer: WlrLayer.Bottom
            exclusionMode: ExclusionMode.Ignore
            anchors {}
            implicitWidth: 80
            implicitHeight: 80

            visible: shellRoot.barMode === "nucleus" && !shellRoot.nucleusHubItem.hubOpen && shellRoot.nucleusRestingVisible

            mask: Region {
                item: nucleusRestingCenterDot
            }

            Item {
                id: nucleusRestingCenterDot
                anchors.centerIn: parent
                width: 80
                height: 80
                opacity: shellRoot.workspaceOsdActive ? 0.0 : 1.0
                visible: opacity > 0.002
                Behavior on opacity {
                    NumberAnimation { duration: 140 }
                }

                property bool restingPressing: false
                property real restingHoldProgress: 0.0
                property bool justTriggeredPower: false
                readonly property bool shouldSpin: {
                    if (!nucleusRestingWindow.visible || !nucleusRestingCenterDot.visible) return false
                    if (shellRoot.nucleusRestingSpin === "never" || shellRoot.nucleusRestingSpin === false) return false
                    if (shellRoot.nucleusRestingSpin === "always" || shellRoot.nucleusRestingSpin === true) return true
                    return (restingMouseArea && restingMouseArea.containsMouse) || restingPressing
                }

                FrameAnimation {
                    running: nucleusRestingCenterDot.shouldSpin
                    onTriggered: {
                        var dt = frameTime > 0.0 ? Math.min(0.05, frameTime) : 0.016
                        ring1Orbit.rotation = (ring1Orbit.rotation + (20.0 * dt)) % 360
                        ring2Orbit.rotation = (ring2Orbit.rotation - ((360.0 / 28.0) * dt)) % 360
                    }
                }

                // Ring 1 (Inner, 2 electrons)
                Rectangle {
                    anchors.centerIn: parent
                    width: 40; height: 40; radius: 20
                    color: "transparent"
                    border.color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.22)
                    border.width: 1

                    Item {
                        id: ring1Orbit
                        anchors.centerIn: parent
                        width: parent.width; height: parent.height
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: -3.5; width: 6; height: 6; radius: 3; color: CarbonCore.theme.accent
                        }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height - 2.5; width: 6; height: 6; radius: 3; color: CarbonCore.theme.accent
                        }
                    }
                }

                // Ring 2 (Outer, 4 electrons)
                Rectangle {
                    anchors.centerIn: parent
                    width: 72; height: 72; radius: 36
                    color: "transparent"
                    border.color: Qt.rgba(CarbonCore.theme.accent.r, CarbonCore.theme.accent.g, CarbonCore.theme.accent.b, 0.16)
                    border.width: 1

                    Item {
                        id: ring2Orbit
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
                                    y: -3.5; width: 6; height: 6; radius: 3; color: CarbonCore.theme.accent
                                }
                            }
                        }
                    }
                }

                // 16px center nucleus dot
                Rectangle {
                    anchors.centerIn: parent
                    width: 16; height: 16; radius: 8
                    color: CarbonCore.theme.accent
                    border.color: "#FFFFFF"
                    border.width: 1.0
                }

                // Clockwise Halo Ring (radius 27px, fills white clockwise over 600ms on hold)
                Shape {
                    id: restingHoldRingShape
                    anchors.centerIn: parent
                    width: 54
                    height: 54
                    visible: nucleusRestingCenterDot.restingHoldProgress > 0.001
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
                            sweepAngle: Math.max(0.1, Math.min(359.9, nucleusRestingCenterDot.restingHoldProgress * 360.0))
                        }
                    }
                }

                FrameAnimation {
                    running: nucleusRestingCenterDot.restingPressing || nucleusRestingCenterDot.restingHoldProgress > 0.0
                    onTriggered: {
                        var dt = frameTime * 1000.0
                        if (nucleusRestingCenterDot.restingPressing) {
                            nucleusRestingCenterDot.restingHoldProgress = Math.min(1.0, nucleusRestingCenterDot.restingHoldProgress + dt / 600.0)
                            if (nucleusRestingCenterDot.restingHoldProgress >= 1.0) {
                                nucleusRestingCenterDot.restingHoldProgress = 0.0
                                nucleusRestingCenterDot.restingPressing = false
                                nucleusRestingCenterDot.justTriggeredPower = true
                                if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.openPowerMode()
                            }
                        } else if (nucleusRestingCenterDot.restingHoldProgress > 0.0) {
                            nucleusRestingCenterDot.restingHoldProgress = Math.max(0.0, nucleusRestingCenterDot.restingHoldProgress - dt * 0.004)
                        }
                    }
                }

                MouseArea {
                    id: restingMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton
                    onPressed: {
                        nucleusRestingCenterDot.justTriggeredPower = false
                        nucleusRestingCenterDot.restingPressing = true
                    }
                    onReleased: nucleusRestingCenterDot.restingPressing = false
                    onCanceled: nucleusRestingCenterDot.restingPressing = false
                    onClicked: {
                        nucleusRestingCenterDot.restingPressing = false
                        if (nucleusRestingCenterDot.justTriggeredPower) {
                            nucleusRestingCenterDot.justTriggeredPower = false
                            return
                        }
                        if (nucleusRestingCenterDot.restingHoldProgress < 0.99) {
                            if (shellRoot.nucleusHubItem) shellRoot.nucleusHubItem.open()
                        }
                    }
                }
            }
        }
    }

    Variants {
        model: (shellRoot.barMode === "nucleus" || shellRoot.barMode === "vanish") ? Quickshell.screens : []

        // 2. Opened Radial Hub (Always on overlay layer, appears above all windows when active)
        PanelWindow {
            id: nucleusHubWindow
            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.namespace: "carbon-nucleus-hub"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: (shellRoot.barMode === "nucleus" && shellRoot.nucleusHubItem.hubOpen && !shellRoot.nucleusHubItem.isClosing) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            aboveWindows: true
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            visible: shellRoot.barMode === "nucleus" && (shellRoot.nucleusHubItem.hubOpen || shellRoot.nucleusHubItem.isClosing)

            Loader {
                id: nucleusHubLoader
                anchors.fill: parent
                active: (shellRoot.barMode === "nucleus" || shellRoot.barMode === "vanish") && (shellRoot.nucleusHubLoaded || shellRoot.nucleusHubItem.hubOpen || shellRoot.nucleusHubItem.isClosing)
                source: active ? "NucleusHub.qml" : ""
                onLoaded: {
                    shellRoot._activeNucleusHubLoader = nucleusHubLoader
                    item.showRestingAtom = Qt.binding(() => shellRoot.nucleusRestingVisible)
                    item.openLauncher.connect(() => shellRoot.openLauncher())
                    item.openWallpapers.connect(() => shellRoot.openWallpaperPicker())
                    item.openPower.connect(() => shellRoot.openPower())
                    item.requestLock.connect(() => sessionLock.lock())
                    item.closingStarted.connect(() => { shellRoot.nucleusHubItem.isClosing = true })
                    item.closeRequested.connect(() => {
                        shellRoot.nucleusHubItem.hubOpen = false
                        shellRoot.nucleusHubItem.isClosing = false
                        shellRoot.nucleusHubItem.notifPanelOpen = false
                        shellRoot.nucleusHubItem.activeMode = "hub"
                        nucleusHubUnloadTimer.restart()
                    })
                    item.activeModeChanged.connect(() => { shellRoot.nucleusHubItem.activeMode = item.activeMode })
                    item.notifPanelOpenChanged.connect(() => { shellRoot.nucleusHubItem.notifPanelOpen = item.notifPanelOpen })
                    shellRoot.nucleusHubItem._flushPending(item)
                }
                Component.onDestruction: {
                    if (shellRoot._activeNucleusHubLoader === nucleusHubLoader) shellRoot._activeNucleusHubLoader = null
                }
            }
        }
    }

    /* Nucleus Transition */
    Variants {
        model: shellRoot.nucleusTransitionActive ? Quickshell.screens : []

        PanelWindow {
            id: nucleusTransitionWindow
            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.namespace: "carbon-nucleus-transition"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            aboveWindows: true
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            visible: true

            Loader {
                id: transitionOverlayLoader
                anchors.fill: parent
                active: shellRoot.nucleusTransitionActive
                source: active ? "NucleusTransitionOverlay.qml" : ""
                onLoaded: {
                    item.isPrimaryScreen = (modelData === Quickshell.screens[0])
                    item.transitionWord = Qt.binding(() => shellRoot.nucleusTransitionWord)
                    item.transitionEnabled = Qt.binding(() => shellRoot.nucleusTransitionEnabled)
                    item.transitionAnimation = Qt.binding(() => shellRoot.nucleusTransitionAnimation)
                    item.transitionFinished.connect(() => { shellRoot.finishNucleusTransition() })
                    item.play()
                }
            }
        }
    }

    /* Notch Center Island */
    Variants {
        model: (shellRoot.barMode === "notch" && (shellRoot.musicBarEdge !== shellRoot.mainBarEdge || shellRoot.mainBarEdge === "left" || shellRoot.mainBarEdge === "right")) ? Quickshell.screens : []

        PanelWindow {
            id: notchCenterWindow
            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.namespace: "carbon-bar-notch-center"
            WlrLayershell.layer: WlrLayer.Top
            exclusionMode: ExclusionMode.Ignore
            aboveWindows: true
            anchors {
                top: shellRoot.musicBarEdge !== "bottom"
                bottom: shellRoot.musicBarEdge === "bottom"
            }
            readonly property var separateNotchCenter: notchCenterLoader.item ? notchCenterLoader.item.separateNotchCenter : null
            implicitHeight: (separateNotchCenter && (separateNotchCenter.dragActive || separateNotchCenter.isUploading)) ? Math.round(48 * shellRoot.shellScale) : 34
            implicitWidth: separateNotchCenter ? separateNotchCenter.implicitWidth : 1
            visible: shellRoot.barMode === "notch" && (shellRoot.musicBarEdge !== shellRoot.mainBarEdge || shellRoot.mainBarEdge === "left" || shellRoot.mainBarEdge === "right") && !CarbonCore.globalState.isFocusActive

            Loader {
                id: notchCenterLoader
                anchors.fill: parent
                readonly property bool wantActive: shellRoot.barMode === "notch"
                function syncSource() {
                    if (wantActive && status === Loader.Null) {
                        setSource("NotchCenterContent.qml", {
                            "shellRoot": shellRoot,
                            "centerDashboardLeaveTimer": centerDashboardLeaveTimer
                        })
                    } else if (!wantActive && status !== Loader.Null) {
                        source = ""
                    }
                }
                onWantActiveChanged: syncSource()
                Component.onCompleted: syncSource()
            }
        }
    }

    /* Launcher popup (Lazy) */
    Variants {
        model: shellRoot.launcherLoaded ? Quickshell.screens : []
        PanelWindow {
            required property var modelData
            screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-launcher"; WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: shellRoot.launcherOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore; aboveWindows: true
            anchors { top: true; left: true; right: true; bottom: true }
            visible: shellRoot.launcherOpen || (launcherLoader.item && launcherLoader.item.animatingOut)
            MouseArea {
                anchors.fill: parent; enabled: shellRoot.launcherOpen
                onClicked: (mouse) => {
                    if (!launcherLoader.item) return
                    var l = launcherLoader.item
                    if (mouse.x < l.x || mouse.x > l.x + l.width || mouse.y < l.y || mouse.y > l.y + l.height) shellRoot.closeLauncher()
                }
            }
            Loader {
                id: launcherLoader
                active: shellRoot.launcherLoaded
                source: active ? "LauncherMod.qml" : ""
                onLoaded: {
                    item.open = Qt.binding(() => shellRoot.launcherOpen)
                    item.barEdge = Qt.binding(() => shellRoot.mainBarEdge)
                    item.closeRequested.connect(() => shellRoot.closeLauncher())
                }
            }
        }
    }


    /* Spotlight Command Palette (Lazy) */
    Variants {
        model: shellRoot.spotlightLoaded ? Quickshell.screens : []
        PanelWindow {
            required property var modelData
            screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-spotlight"; WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: shellRoot.spotlightOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore; aboveWindows: true
            anchors { top: true; left: true; right: true; bottom: true }
            visible: shellRoot.spotlightOpen || (spotlightLoader.item && spotlightLoader.item.animatingOut)
            MouseArea {
                anchors.fill: parent; enabled: shellRoot.spotlightOpen
                onClicked: (mouse) => {
                    if (!spotlightLoader.item) return
                    var s = spotlightLoader.item
                    if (mouse.x < s.x || mouse.x > s.x + s.width || mouse.y < s.y || mouse.y > s.y + s.height) shellRoot.closeSpotlight()
                }
            }
            Loader {
                id: spotlightLoader
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -40
                active: shellRoot.spotlightLoaded
                source: active ? "SpotlightModal.qml" : ""
                onLoaded: {
                    shellRoot.spotlightItem = item
                    item.barMode = Qt.binding(() => shellRoot.barMode)
                    item.open = Qt.binding(() => shellRoot.spotlightOpen)
                    item.shellOpacity = Qt.binding(() => shellRoot.shellOpacity)
                    item.closeRequested.connect(() => shellRoot.closeSpotlight())
                }
            }
        }
    }


    /* Wallpaper Picker (Lazy) */
    Variants {
        model: shellRoot.wallpaperPickerLoaded ? Quickshell.screens : []
        PanelWindow {
            required property var modelData
            screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-wallpaper-picker"; WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: shellRoot.wallpaperPickerOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore; aboveWindows: true
            anchors { top: true; left: true; right: true; bottom: true }
            visible: shellRoot.wallpaperPickerOpen || (wpPickerLoader.item && wpPickerLoader.item.animatingOut)
            MouseArea { anchors.fill: parent; enabled: shellRoot.wallpaperPickerOpen; onClicked: shellRoot.closeWallpaperPicker() }
            Loader {
                id: wpPickerLoader
                anchors.fill: parent
                active: shellRoot.wallpaperPickerLoaded
                source: active ? "WallpaperPicker.qml" : ""
                onLoaded: {
                    item.open = Qt.binding(() => shellRoot.wallpaperPickerOpen)
                    item.activeSource = Qt.binding(() => shellRoot.wallpaperSource)
                    item.closeRequested.connect(() => shellRoot.closeWallpaperPicker())
                    item.wallpaperApplyStarted.connect((name) => shellRoot.startWallpaperTransition(name))
                    item.wallpaperApplyFinished.connect(() => shellRoot.finishWallpaperTransition())
                }
            }
        }
    }


    /* Carbon Settings Hub Overlay (Lazy) */
    Variants {
        model: shellRoot.settingsHubLoaded ? Quickshell.screens : []
        PanelWindow {
            required property var modelData
            screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-settings-hub"; WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: shellRoot.settingsHubOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore; aboveWindows: true
            anchors { top: true; left: true; right: true; bottom: true }
            visible: shellRoot.settingsHubOpen
            Loader {
                id: settingsLoader
                anchors.fill: parent
                active: shellRoot.settingsHubLoaded
                source: active ? "SettingsHub.qml" : ""
                onLoaded: {
                    item.open = Qt.binding(() => shellRoot.settingsHubOpen)
                    item.currentSection = shellRoot.settingsHubActiveTab
                    item.currentSectionChanged.connect(() => {
                        if (item && shellRoot.settingsHubActiveTab !== item.currentSection) shellRoot.settingsHubActiveTab = item.currentSection
                    })
                    item.closeRequested.connect(() => shellRoot.closeSettingsHub())
                }
                Connections {
                    target: shellRoot
                    function onSettingsHubActiveTabChanged() {
                        if (settingsLoader.item && settingsLoader.item.currentSection !== shellRoot.settingsHubActiveTab) {
                            settingsLoader.item.currentSection = shellRoot.settingsHubActiveTab
                        }
                    }
                }
            }
        }
    }


    /* Focus HUD Background (Lazy) */
    Variants {
        model: shellRoot.focusHudLoaded ? Quickshell.screens : []
        Loader {
            required property var modelData
            active: shellRoot.focusHudLoaded
            source: active ? "FocusHUDBackground.qml" : ""
            onLoaded: {
                if ("modelData" in item) item.modelData = modelData
                item.screen = modelData
                item.visible = Qt.binding(() => shellRoot.focusHudOpen && (!shellRoot.focusHudItem || shellRoot.focusHudItem.backdropEnabled))
            }
        }
    }


    /* Focus HUD (Hyper-Tunnel) Side Bar (Lazy) */
    Variants {
        model: shellRoot.focusHudLoaded ? Quickshell.screens : []
        Loader {
            required property var modelData
            active: shellRoot.focusHudLoaded
            source: active ? "FocusHUD.qml" : ""
            onLoaded: {
                if ("modelData" in item) item.modelData = modelData
                item.screen = modelData
                item.visible = Qt.binding(() => shellRoot.focusHudOpen)
                item.closeRequested.connect(() => shellRoot.closeFocusHud())
                shellRoot.focusHudItem = item
                if (shellRoot.focusHudOpen) item.isRevealed = true
            }
        }
    }


    /* Notch Command Center (Lazy) */
    Variants {
        model: shellRoot.commandCenterLoaded ? Quickshell.screens : []
        Loader {
            id: ccWinLoader
            required property var modelData
            active: shellRoot.commandCenterLoaded
            source: active ? "CommandCenter.qml" : ""
            onLoaded: {
                if ("modelData" in item) item.modelData = modelData
                item.screen = modelData
                item.barEdge = Qt.binding(() => shellRoot.mainBarEdge)
                item.barMode = Qt.binding(() => shellRoot.barMode)
                item.visible = Qt.binding(() => shellRoot.commandCenterOpen || shellRoot.commandCenterAnimatingOut || (ccWinLoader.item ? ccWinLoader.item.animatingOut : false))
                item.isOpen = Qt.binding(() => shellRoot.commandCenterOpen)
                item.closeRequested.connect(() => shellRoot.closeCommandCenter())
                item.animationFinished.connect(() => { shellRoot.commandCenterAnimatingOut = false })
                shellRoot.commandCenterItem = item
                if (shellRoot.pendingCommandChannel) item.currentChannel = shellRoot.pendingCommandChannel
                if (shellRoot.pendingCommandTelemetryMode) item.telemetrySubMode = shellRoot.pendingCommandTelemetryMode
            }
        }
    }


    /* 3x3 Spatial Canvas (Lazy) */
    Variants {
        model: shellRoot.spatialCanvasLoaded ? Quickshell.screens : []
        Loader {
            id: scWinLoader
            required property var modelData
            active: shellRoot.spatialCanvasLoaded
            source: active ? "SpatialCanvas.qml" : ""
            onLoaded: {
                if ("modelData" in item) item.modelData = modelData
                item.screen = modelData
                item.barEdge = Qt.binding(() => shellRoot.mainBarEdge)
                item.barMode = Qt.binding(() => shellRoot.barMode)
                item.visible = Qt.binding(() => shellRoot.spatialCanvasOpen || shellRoot.spatialCanvasAnimatingOut || (scWinLoader.item ? scWinLoader.item.animatingOut : false))
                item.isOpen = Qt.binding(() => shellRoot.spatialCanvasOpen)
                item.closeRequested.connect(() => shellRoot.closeSpatialCanvas())
                item.animationFinished.connect(() => { shellRoot.spatialCanvasAnimatingOut = false })
                shellRoot.spatialCanvasItem = item
                if (shellRoot.pendingCanvasNode) item.zoomToNode(shellRoot.pendingCanvasNode.gx, shellRoot.pendingCanvasNode.gy)
            }
        }
    }


    /* Wallpaper Transition Overlay (Lazy) */
    Variants {
        model: (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch" || !shellRoot.wallpaperTransitionOpen) ? [] : Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-wallpaper-transition"; WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore; aboveWindows: true
            anchors { top: true; left: true; right: true; bottom: true }
            visible: shellRoot.wallpaperTransitionOpen
            Loader {
                anchors.fill: parent
                active: shellRoot.wallpaperTransitionOpen
                source: active ? "WallpaperTransition.qml" : ""
                onLoaded: {
                    item.active = Qt.binding(() => shellRoot.wallpaperTransitionOpen)
                    item.pendingFinish = Qt.binding(() => shellRoot.wallpaperTransitionPendingFinish)
                    item.statusText = Qt.binding(() => shellRoot.wallpaperTransitionText)
                    item.finished.connect(() => { shellRoot.wallpaperTransitionOpen = false })
                }
            }
        }
    }


    /* Mixer popup (Lazy) */
    Variants {
        model: (!shellRoot.mixerLoaded || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-mixer"; WlrLayershell.layer: WlrLayer.Overlay; exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            visible: (shellRoot.mixerOpen || (mixerLoader.item && mixerLoader.item.animatingOut)) && shellRoot.mainBarEdge !== "left"
            MouseArea { anchors.fill: parent; enabled: shellRoot.mixerOpen; onClicked: shellRoot.closeMixer() }
            Loader {
                id: mixerLoader
                x: Math.max(8, Math.round(parent.width - width - 16))
                y: shellRoot.mainBarEdge === "bottom" ? Math.round(parent.height - height - shellRoot.popupBottomMargin) : shellRoot.popupTopMargin
                active: shellRoot.mixerLoaded
                source: active ? "MixerMod.qml" : ""
                onLoaded: {
                    item.barEdge = Qt.binding(() => shellRoot.mainBarEdge); item.open = Qt.binding(() => shellRoot.mixerOpen)
                    item.closeRequested.connect(() => shellRoot.closeMixer())
                    item.anyHoverChanged.connect(() => { shellRoot.mixerHovered = item.anyHover; if (shellRoot.mixerHovered) mixerLeaveTimer.stop(); else mixerLeaveTimer.restart() })
                }
            }
        }
    }


    /* Brightness popup (Lazy) */
    Variants {
        model: (!shellRoot.brightnessLoaded || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-brightness"; WlrLayershell.layer: WlrLayer.Overlay; exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            visible: (shellRoot.brightnessOpen || (brightLoader.item && brightLoader.item.animatingOut)) && shellRoot.mainBarEdge !== "left"
            MouseArea { anchors.fill: parent; enabled: shellRoot.brightnessOpen; onClicked: shellRoot.closeBrightness() }
            Loader {
                id: brightLoader
                x: Math.max(8, Math.round(parent.width - width - 16))
                y: shellRoot.mainBarEdge === "bottom" ? Math.round(parent.height - height - shellRoot.popupBottomMargin) : shellRoot.popupTopMargin
                active: shellRoot.brightnessLoaded
                source: active ? "BrightnessPopup.qml" : ""
                onLoaded: {
                    item.barEdge = Qt.binding(() => shellRoot.mainBarEdge); item.open = Qt.binding(() => shellRoot.brightnessOpen)
                    item.closeRequested.connect(() => shellRoot.closeBrightness())
                    item.anyHoverChanged.connect(() => { shellRoot.brightnessHovered = item.anyHover; if (shellRoot.brightnessHovered) brightnessLeaveTimer.stop(); else brightnessLeaveTimer.restart() })
                }
            }
        }
    }


    /* Battery popup (Lazy) */
    Variants {
        model: (!shellRoot.batteryLoaded || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-battery"; WlrLayershell.layer: WlrLayer.Overlay; exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            visible: (shellRoot.batteryOpen || (batLoader.item && batLoader.item.animatingOut)) && shellRoot.mainBarEdge !== "left"
            MouseArea { anchors.fill: parent; enabled: shellRoot.batteryOpen; onClicked: shellRoot.closeBattery() }
            Loader {
                id: batLoader
                x: Math.max(8, Math.round(parent.width - width - 16))
                y: shellRoot.mainBarEdge === "bottom" ? Math.round(parent.height - height - shellRoot.popupBottomMargin) : shellRoot.popupTopMargin
                active: shellRoot.batteryLoaded
                source: active ? "BatteryPopup.qml" : ""
                onLoaded: {
                    item.barEdge = Qt.binding(() => shellRoot.mainBarEdge); item.open = Qt.binding(() => shellRoot.batteryOpen)
                    item.hoveredChanged.connect(() => { shellRoot.batteryHovered = item.hovered; if (shellRoot.batteryHovered) batteryLeaveTimer.stop(); else batteryLeaveTimer.restart() })
                }
            }
        }
    }


    /* Wifi popup (Lazy) */
    Variants {
        model: (!shellRoot.wifiLoaded || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-wifi"; WlrLayershell.layer: WlrLayer.Overlay; exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            visible: shellRoot.wifiOpen || (wifiLoader.item && wifiLoader.item.animatingOut)
            MouseArea { anchors.fill: parent; enabled: shellRoot.wifiOpen; onClicked: shellRoot.closeWifi() }
            Loader {
                id: wifiLoader
                x: Math.max(8, Math.round(parent.width - width - 16))
                y: shellRoot.mainBarEdge === "bottom" ? Math.round(parent.height - height - shellRoot.popupBottomMargin) : shellRoot.popupTopMargin
                active: shellRoot.wifiLoaded
                source: active ? "WifiPopup.qml" : ""
                onLoaded: {
                    item.barEdge = Qt.binding(() => shellRoot.mainBarEdge); item.open = Qt.binding(() => shellRoot.wifiOpen)
                    item.requestedClose.connect(() => shellRoot.closeWifi())
                }
                HoverHandler {
                    onHoveredChanged: {
                        shellRoot.wifiHovered = hovered
                        if (hovered) wifiLeaveTimer.stop(); else wifiLeaveTimer.restart()
                    }
                }
            }
        }
    }


    /* Bluetooth popup (Lazy) */
    Variants {
        model: (!shellRoot.btLoaded || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-bt"; WlrLayershell.layer: WlrLayer.Overlay; exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            visible: shellRoot.btOpen || (btLoader.item && btLoader.item.animatingOut)
            MouseArea { anchors.fill: parent; enabled: shellRoot.btOpen; onClicked: shellRoot.closeBt() }
            Loader {
                id: btLoader
                x: Math.max(8, Math.round(parent.width - width - 16))
                y: shellRoot.mainBarEdge === "bottom" ? Math.round(parent.height - height - shellRoot.popupBottomMargin) : shellRoot.popupTopMargin
                active: shellRoot.btLoaded
                source: active ? "BtPopup.qml" : ""
                onLoaded: {
                    item.barEdge = Qt.binding(() => shellRoot.mainBarEdge); item.open = Qt.binding(() => shellRoot.btOpen)
                    item.requestedClose.connect(() => shellRoot.closeBt())
                }
                HoverHandler {
                    onHoveredChanged: {
                        shellRoot.btHovered = hovered
                        if (hovered) btLeaveTimer.stop(); else btLeaveTimer.restart()
                    }
                }
            }
        }
    }


    /* Tray overflow popup (Lazy) */
    Variants {
        model: (!shellRoot.trayLoaded || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-tray"; WlrLayershell.layer: WlrLayer.Overlay; exclusionMode: ExclusionMode.Ignore
            anchors { top: shellRoot.mainBarEdge !== "bottom" && shellRoot.mainBarEdge !== "right"; bottom: shellRoot.mainBarEdge === "bottom" || shellRoot.mainBarEdge === "right"; right: shellRoot.barMode !== "minimal" }
            margins { top: shellRoot.barMode === "notch" ? 38 : shellRoot.popupTopMargin; bottom: shellRoot.popupBottomMargin; right: shellRoot.popupRightMargin }
            implicitWidth: trayLoader.item ? trayLoader.item.implicitWidth : 1; implicitHeight: trayLoader.item ? trayLoader.item.implicitHeight : 1
            visible: (shellRoot.trayOpen || (trayLoader.item && trayLoader.item.animatingOut)) && shellRoot.mainBarEdge !== "left"
            Loader {
                id: trayLoader
                active: shellRoot.trayLoaded
                source: active ? "TrayPopup.qml" : ""
                onLoaded: {
                    item.barMode = Qt.binding(() => shellRoot.barMode); item.barEdge = Qt.binding(() => shellRoot.mainBarEdge); item.open = Qt.binding(() => shellRoot.trayOpen)
                    item.hoveredChanged.connect(() => { shellRoot.trayHovered = item.hovered; if (shellRoot.trayHovered) trayLeaveTimer.stop(); else trayLeaveTimer.restart() })
                    item.requestedClose.connect(() => shellRoot.closeTray())
                }
            }
        }
    }


    // Removed decommissioned section: /* Notification popup */


    /* Calendar popup (Lazy) */
    Variants {
        model: (!shellRoot.calendarOpen || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-calendar"; WlrLayershell.layer: WlrLayer.Overlay; exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            visible: shellRoot.calendarOpen || (calLoader.item && calLoader.item.animatingOut)
            MouseArea { anchors.fill: parent; enabled: shellRoot.calendarOpen; onClicked: shellRoot.closeCalendar() }
            Loader {
                id: calLoader
                anchors.horizontalCenter: parent.horizontalCenter
                y: shellRoot.mainBarEdge === "bottom" ? Math.round(parent.height - height - shellRoot.popupBottomMargin) : shellRoot.popupTopMargin
                active: shellRoot.calendarOpen
                source: active ? "CalendarPopup.qml" : ""
                onLoaded: {
                    item.barEdge = Qt.binding(() => shellRoot.mainBarEdge); item.open = Qt.binding(() => shellRoot.calendarOpen)
                    item.closeRequested.connect(() => shellRoot.closeCalendar())
                    item.anyHoverChanged.connect(() => { shellRoot.calendarHovered = item.anyHover; if (shellRoot.calendarHovered) calendarLeaveTimer.stop(); else calendarLeaveTimer.restart() })
                }
            }
        }
    }


    /* Center Dashboard (only fallback non-notch mode; lazy) */
    Variants {
        model: (!shellRoot.centerDashboardOpen || shellRoot.barMode === "notch" || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-center-dashboard"; WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: shellRoot.centerDashboardOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore; aboveWindows: true
            anchors { top: true; bottom: true; left: true; right: true }
            visible: shellRoot.centerDashboardOpen
            MouseArea { anchors.fill: parent; onClicked: shellRoot.closeCenterDashboard() }
            Loader {
                anchors.top: shellRoot.mainBarEdge !== "bottom" ? parent.top : undefined
                anchors.bottom: shellRoot.mainBarEdge === "bottom" ? parent.bottom : undefined
                anchors.topMargin: shellRoot.mainBarEdge !== "bottom" ? shellRoot.popupTopMargin : 0
                anchors.bottomMargin: shellRoot.mainBarEdge === "bottom" ? shellRoot.popupBottomMargin : 0
                anchors.horizontalCenter: parent.horizontalCenter
                active: shellRoot.centerDashboardOpen
                source: active ? "CenterDashboard.qml" : ""
                onLoaded: {
                    item.open = Qt.binding(() => shellRoot.centerDashboardOpen)
                    item.minimalCalendarOnly = Qt.binding(() => shellRoot.barMode === "minimal")
                    item.attachedBottom = Qt.binding(() => shellRoot.mainBarEdge === "bottom")
                    item.closeRequested.connect(() => shellRoot.closeCenterDashboard())
                }
            }
        }
    }


    /* Left Edge Popups (Lazy) */
    Variants {
        model: (!shellRoot.mixerLoaded || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch" || shellRoot.mainBarEdge !== "left") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-mixer-left"; WlrLayershell.layer: WlrLayer.Overlay; exclusionMode: ExclusionMode.Ignore
            anchors { bottom: true; left: true }
            margins { bottom: 14; left: shellRoot.barMode === "notch" ? 38 : 54 }
            implicitWidth: mxL.item ? mxL.item.implicitWidth : 1; implicitHeight: mxL.item ? mxL.item.implicitHeight + 20 : 1
            visible: (shellRoot.mixerOpen || (mxL.item && mxL.item.animatingOut)) && shellRoot.mainBarEdge === "left"
            Loader { id: mxL; active: shellRoot.mixerLoaded; source: active ? "MixerMod.qml" : ""; onLoaded: { item.barEdge = "left"; item.open = Qt.binding(() => shellRoot.mixerOpen); item.closeRequested.connect(() => shellRoot.closeMixer()); item.anyHoverChanged.connect(() => { shellRoot.mixerHovered = item.anyHover; if (shellRoot.mixerHovered) mixerLeaveTimer.stop(); else mixerLeaveTimer.restart() }) } }
        }
    }
    Variants {
        model: (!shellRoot.brightnessLoaded || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch" || shellRoot.mainBarEdge !== "left") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-brightness-left"; WlrLayershell.layer: WlrLayer.Overlay; exclusionMode: ExclusionMode.Ignore
            anchors { bottom: true; left: true }
            margins { bottom: 14; left: shellRoot.barMode === "notch" ? 38 : 54 }
            implicitWidth: brL.item ? brL.item.implicitWidth : 1; implicitHeight: brL.item ? brL.item.implicitHeight + 20 : 1
            visible: (shellRoot.brightnessOpen || (brL.item && brL.item.animatingOut)) && shellRoot.mainBarEdge === "left"
            Loader { id: brL; active: shellRoot.brightnessLoaded; source: active ? "BrightnessPopup.qml" : ""; onLoaded: { item.barEdge = "left"; item.open = Qt.binding(() => shellRoot.brightnessOpen); item.closeRequested.connect(() => shellRoot.closeBrightness()); item.anyHoverChanged.connect(() => { shellRoot.brightnessHovered = item.anyHover; if (shellRoot.brightnessHovered) brightnessLeaveTimer.stop(); else brightnessLeaveTimer.restart() }) } }
        }
    }
    Variants {
        model: (!shellRoot.batteryLoaded || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch" || shellRoot.mainBarEdge !== "left") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-battery-left"; WlrLayershell.layer: WlrLayer.Overlay; exclusionMode: ExclusionMode.Ignore
            anchors { bottom: true; left: true }
            margins { bottom: 14; left: shellRoot.barMode === "notch" ? 38 : 54 }
            implicitWidth: baL.item ? baL.item.implicitWidth : 1; implicitHeight: baL.item ? baL.item.implicitHeight + 20 : 1
            visible: (shellRoot.batteryOpen || (baL.item && baL.item.animatingOut)) && shellRoot.mainBarEdge === "left"
            Loader { id: baL; active: shellRoot.batteryLoaded; source: active ? "BatteryPopup.qml" : ""; onLoaded: { item.barEdge = "left"; item.open = Qt.binding(() => shellRoot.batteryOpen); item.hoveredChanged.connect(() => { shellRoot.batteryHovered = item.hovered; if (shellRoot.batteryHovered) batteryLeaveTimer.stop(); else batteryLeaveTimer.restart() }) } }
        }
    }
    Variants {
        model: (!shellRoot.trayLoaded || shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch" || shellRoot.mainBarEdge !== "left") ? [] : (Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : [])
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-tray-left"; WlrLayershell.layer: WlrLayer.Overlay; exclusionMode: ExclusionMode.Ignore
            anchors { bottom: true; left: true }
            margins { bottom: 14; left: shellRoot.barMode === "notch" ? 38 : 54 }
            implicitWidth: trL.item ? trL.item.implicitWidth : 1; implicitHeight: trL.item ? trL.item.implicitHeight + 20 : 1
            visible: (shellRoot.trayOpen || (trL.item && trL.item.animatingOut)) && shellRoot.mainBarEdge === "left"
            Loader { id: trL; active: shellRoot.trayLoaded; source: active ? "TrayPopup.qml" : ""; onLoaded: { item.barEdge = "left"; item.open = Qt.binding(() => shellRoot.trayOpen); item.hoveredChanged.connect(() => { shellRoot.trayHovered = item.hovered; if (shellRoot.trayHovered) trayLeaveTimer.stop(); else trayLeaveTimer.restart() }); item.requestedClose.connect(() => shellRoot.closeTray()) } }
        }
    }
    /* Power menu (Lazy) */
    Variants {
        model: (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch" || !shellRoot.powerLoaded) ? [] : Quickshell.screens
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-power"; WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: shellRoot.powerOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore; aboveWindows: true
            anchors { top: true; left: true; right: true; bottom: true }
            visible: shellRoot.powerOpen
            Loader {
                anchors.fill: parent
                active: shellRoot.powerLoaded
                source: active ? "PowerMenu.qml" : ""
                onLoaded: {
                    item.open = Qt.binding(() => shellRoot.powerOpen)
                    item.requestClose.connect(() => shellRoot.closePower())
                    item.requestLock.connect(() => { shellRoot.closePower(); sessionLock.lock() })
                }
            }
        }
    }


    /* Workspaces Overview (Lazy) */
    Variants {
        model: (shellRoot.barMode === "minimal" || shellRoot.barMode === "minimal_notch" || !shellRoot.overviewLoaded) ? [] : Quickshell.screens
        PanelWindow {
            required property var modelData; screen: modelData; color: "transparent"
            WlrLayershell.namespace: "carbon-overview"; WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: shellRoot.overviewOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore; aboveWindows: true
            anchors { top: true; left: true; right: true; bottom: true }
            visible: shellRoot.overviewOpen
            Loader {
                anchors.fill: parent
                active: shellRoot.overviewLoaded
                source: active ? "OverviewMod.qml" : ""
                onLoaded: {
                    item.open = Qt.binding(() => shellRoot.overviewOpen)
                    item.requestClose.connect(() => shellRoot.closeOverview())
                }
            }
        }
    }



    // Removed decommissioned section: /* Quick-settings panel: DECOMMISSIONED - folded into Center Notch Settings Mode (notchPage == -1) */


    // Removed decommissioned section: /* Hot Corner Trigger for ControlHub - DECOMMISSIONED */



    /* Vanish Workspace OSD */
    Variants {
        model: (shellRoot.barMode === "nucleus" || shellRoot.barMode === "vanish") ? Quickshell.screens : []

        PanelWindow {
            id: workspaceOsdWindow
            required property var modelData

            screen: modelData
            color: "transparent"
            WlrLayershell.namespace: "carbon-workspace-osd"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore

            anchors {
                top: true
            }
            margins {
                top: 16
            }
            implicitWidth: 96
            implicitHeight: 72

            visible: (shellRoot.barMode === "nucleus" || shellRoot.barMode === "vanish") && ((wsOsdLoader.item && wsOsdLoader.item.active) || (wsOsdLoader.item ? wsOsdLoader.item.opacity : 0) > 0.002)

            // Empty region mask ensures 100% mouse click & touch pass-through to underlying windows!
            mask: Region {}

            Loader {
                id: wsOsdLoader
                anchors.centerIn: parent
                active: shellRoot.barMode === "nucleus" || shellRoot.barMode === "vanish"
                source: active ? "WorkspaceOsd.qml" : ""
                onLoaded: {
                    item.barMode = Qt.binding(() => shellRoot.barMode)
                    item.showWorkspaceOsd = Qt.binding(() => shellRoot.showWorkspaceOsd)
                    item.activeChanged.connect(() => { shellRoot.workspaceOsdActive = item.active })
                }
            }
        }
    }

    // Removed decommissioned section: /* Notification Toast (Disabled: Replaced by Center Notch ticker & Spatial Canvas log) */


    /* Screenshot Freeze Overlay */
    Variants {
        model: (shellRoot.screenshotFreezeActive && shellRoot.screenshotFreezePath.length > 0) ? Quickshell.screens : []

        PanelWindow {
            id: screenshotFreezeWindow
            required property var modelData
            screen: modelData
            color: "#000000"
            visible: shellRoot.screenshotFreezeActive && shellRoot.screenshotFreezePath.length > 0
            WlrLayershell.namespace: "carbon-screenshot-freeze"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            aboveWindows: true
            anchors { top: true; bottom: true; left: true; right: true }

            Image {
                anchors.fill: parent
                source: (shellRoot.screenshotFreezeActive && shellRoot.screenshotFreezePath.length > 0) ? ("file://" + shellRoot.screenshotFreezePath) : ""
                fillMode: Image.PreserveAspectFit
                cache: false
                asynchronous: false
            }
        }
    }
}
