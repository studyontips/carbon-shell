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

PanelWindow {
    id: root
    visible: (shellRootController ? (shellRootController.barMode === "minimal" || shellRootController.barMode === "minimal_notch") : false) && !CarbonCore.globalState.isFocusActive
    property var shellRootController: null
    property string overviewPhase: "closed"
    property bool overviewPreloading: false
    readonly property bool overviewPreparing: overviewPhase === "preparing"
    readonly property bool overviewVisible: overviewPhase === "preparing" || overviewPhase === "opening" || overviewPhase === "open"
    readonly property bool overviewMounted: overviewPhase !== "closed" || overviewPreloading
    readonly property bool overviewLoaderActive: !compositorIsNiri
        && (root.visible || overviewMounted || overviewUnloadGraceTimer.running)
    readonly property bool overviewDataReady: overviewLoader.item
        ? !!overviewLoader.item.overviewDataReady
        : false
    property bool overviewWallpaperPrewarming: false
    readonly property bool overviewWallpaperReady: overviewWallpaperCacheLoader.item ? overviewWallpaperCacheLoader.item.ready : false
    readonly property bool overviewVisualReady: overviewDataReady && overviewWallpaperReady
    readonly property bool overviewContentVisible: (overviewPhase === "opening" || overviewPhase === "open")
        && overviewVisualReady
    readonly property bool compositorIsNiri: CarbonCore.compositorBackend.compositor === "niri"
    readonly property int compositorRevision: CarbonCore.compositorBackend.revision
    readonly property string screenOutputName: screen && screen.name !== undefined ? String(screen.name) : ""
    readonly property var hyprlandIntegration: hyprlandIntegrationLoader.item
    readonly property var hyprMonitor: hyprlandIntegration ? hyprlandIntegration.monitor : null
    readonly property string hyprMonitorName: hyprlandIntegration ? hyprlandIntegration.monitorName : ""
    readonly property string compositorOutputName: compositorIsNiri ? screenOutputName : hyprMonitorName
    readonly property bool monitorFocused: {
        compositorRevision;
        return compositorIsNiri
            ? CarbonCore.compositorBackend.isOutputFocused(screenOutputName)
            : (hyprlandIntegration ? hyprlandIntegration.monitorFocused : false);
    }
    readonly property bool connectivityPromptActive: controlCenterLoader.item
        ? controlCenterLoader.item.hasConnectivityPrompt
        : false
    readonly property var controlCenterRef: controlCenterLoader.item
    readonly property int currentMonitorWorkspaceId: {
        compositorRevision;
        return compositorIsNiri
            ? CarbonCore.compositorBackend.activeWorkspaceIndexForOutput(screenOutputName)
            : (hyprlandIntegration ? hyprlandIntegration.workspaceId : 1);
    }
    readonly property bool screenRecordingActive: shellRootController
        && shellRootController.screenRecordingActive !== undefined
        ? !!shellRootController.screenRecordingActive
        : false
    property bool autoHideVisible: false
    property bool autoHidePointerInside: false
    property bool autoHideForcedHidden: false
    property string autoHideRevealSource: "none"

    readonly property var userConfig: CarbonCore.userConfig
    TideWeatherService {
        id: localWeatherService
        weatherEnabled: (!root.shellRootController || !root.shellRootController.weatherService)
            && (root.userConfig ? root.userConfig.weatherEnabled : true)
    }
    readonly property var weatherService: (root.shellRootController && root.shellRootController.weatherService)
        ? root.shellRootController.weatherService
        : localWeatherService

    Process {
        id: cliphistWatchProcess
        running: true
        command: [
            "bash",
            Qt.resolvedUrl("scripts/cliphist-helper.sh").toString().startsWith("file://")
                ? decodeURIComponent(Qt.resolvedUrl("scripts/cliphist-helper.sh").toString().substring(7))
                : "/home/reduct/.local/share/quickshell/carbon/scripts/cliphist-helper.sh",
            "watch"
        ]
    }
    property real customIslandOpacity: -1
    readonly property real effectiveIslandOpacity: customIslandOpacity >= 0 ? customIslandOpacity : (userConfig && userConfig.islandBackgroundOpacity !== undefined ? userConfig.islandBackgroundOpacity / 100.0 : CarbonCore.theme.shellOpacity)
    readonly property color baseCapsuleColor: Qt.rgba(CarbonCore.theme.bg.r, CarbonCore.theme.bg.g, CarbonCore.theme.bg.b, (root.shellBlurEnabled || root.customIslandOpacity >= 0 || root.overviewContentVisible) ? effectiveIslandOpacity : 1.0)

    property var customNotchMode: null
    readonly property bool isNotchMode: customNotchMode !== null
        ? !!customNotchMode
        : (shellRootController ? (shellRootController.barMode === "minimal_notch" || shellRootController.barMode === "notch") : true)
    property real notchEarRadius: shellRootController ? shellRootController.notchEarRadius : 0
    property int notchBackgroundOpacity: 100
    property bool shellBlurEnabled: false
    property int shellBlurSize: 3
    property int shellBlurPasses: 1

    property real customIslandHeight: -1
    property real customIslandWidth: -1
    property real customIslandTopMargin: -1
    readonly property real effectiveIslandHeight: customIslandHeight > 0 ? customIslandHeight : userConfig.islandHeight
    readonly property real effectiveIslandWidth: customIslandWidth > 0 ? customIslandWidth : userConfig.islandWidth
    readonly property real effectiveIslandTopMargin: customIslandTopMargin >= 0 ? customIslandTopMargin : userConfig.islandTopMargin
    readonly property real effectiveTopMargin: isNotchMode ? 0 : effectiveIslandTopMargin

    FileView {
        id: extraConfigFileWatcher
        path: userConfig.userConfigPath
        watchChanges: true
        blockLoading: true
        printErrors: false
        onLoaded: root.reloadExtraConfig()
        onFileChanged: {
            reload();
            root.reloadExtraConfig();
        }
    }

    function reloadExtraConfig() {
        if (extraConfigFileWatcher && extraConfigFileWatcher.text && extraConfigFileWatcher.text().trim().length > 0) {
            root.parseConfigJson(extraConfigFileWatcher.text());
        }
    }

    function parseConfigJson(raw) {
        try {
            if (raw && raw.trim().length > 0) {
                const data = JSON.parse(raw);
                if (data.notchMode !== undefined)
                    root.customNotchMode = !!data.notchMode;
                if (data.notchEarRadius !== undefined)
                    root.notchEarRadius = Number(data.notchEarRadius);
                if (data.islandHeight !== undefined)
                    root.customIslandHeight = Number(data.islandHeight);
                if (data.islandWidth !== undefined)
                    root.customIslandWidth = Number(data.islandWidth);
                if (data.islandTopMargin !== undefined)
                    root.customIslandTopMargin = Number(data.islandTopMargin);
                if (data.islandBackgroundOpacity !== undefined)
                    root.customIslandOpacity = Number(data.islandBackgroundOpacity) / (Number(data.islandBackgroundOpacity) > 1 ? 100.0 : 1.0);
                if (data.islandBlurEnabled !== undefined)
                    root.shellBlurEnabled = !!data.islandBlurEnabled;
                else if (data.shellBlurEnabled !== undefined)
                    root.shellBlurEnabled = !!data.shellBlurEnabled;
                if (data.shellBlurSize !== undefined)
                    root.shellBlurSize = Number(data.shellBlurSize);
                if (data.shellBlurPasses !== undefined)
                    root.shellBlurPasses = Number(data.shellBlurPasses);
            }
        } catch (e) {
        }
    }

    Connections {
        target: userConfig
        function onIslandBackgroundOpacityChanged() { root.reloadExtraConfig(); }
        function onIslandWidthChanged() { root.reloadExtraConfig(); }
        function onIslandHeightChanged() { root.reloadExtraConfig(); }
        function onIslandTopMarginChanged() { root.reloadExtraConfig(); }
        function onClockFormatChanged() { root.reloadExtraConfig(); }
        function onWallpaperPathChanged() { root.reloadExtraConfig(); }
    }


    Process {
        id: notchToggleProcess
        command: ["python3", "-c", "import json, os; p = os.path.expanduser('~/.config/tide-island/userconfig.json'); d = json.load(open(p)); d['notchMode'] = not d.get('notchMode', False); json.dump(d, open(p, 'w'), indent=4)"]
        running: false
    }

    Process {
        id: notchEnableProcess
        command: ["python3", "-c", "import json, os; p = os.path.expanduser('~/.config/tide-island/userconfig.json'); d = json.load(open(p)); d['notchMode'] = True; json.dump(d, open(p, 'w'), indent=4)"]
        running: false
    }

    Process {
        id: hyprlandBlurUpdater
        property bool blurEnabled: root.shellBlurEnabled
        property int blurSize: root.shellBlurSize
        property int blurPasses: root.shellBlurPasses

        command: [
            "/usr/share/tide-island/bin/update-hypr-blur",
            blurEnabled ? "true" : "false",
            String(blurSize),
            String(blurPasses)
        ]
        running: false
    }

    Process {
        id: notchDisableProcess
        command: ["python3", "-c", "import json, os; p = os.path.expanduser('~/.config/tide-island/userconfig.json'); d = json.load(open(p)); d['notchMode'] = False; json.dump(d, open(p, 'w'), indent=4)"]
        running: false
    }

    function toggleNotchMode() {
        notchToggleProcess.running = true;
    }

    function setNotchMode(enabled) {
        root.customNotchMode = enabled;
        if (enabled)
            notchEnableProcess.running = true;
        else
            notchDisableProcess.running = true;
    }

    Loader {
        id: hyprlandIntegrationLoader

        active: !root.compositorIsNiri
        asynchronous: false
        sourceComponent: active ? compHyprlandWindowIntegration : null
    }

    Binding {
        target: hyprlandIntegrationLoader.item
        property: "screenObject"
        value: root.screen
        when: hyprlandIntegrationLoader.item !== null
    }

    color: CarbonCore.styleTokens.transparent
    readonly property bool isAttachedBottom: shellRootController ? (shellRootController.mainBarEdge === "bottom") : false
    anchors {
        top: !root.isAttachedBottom
        bottom: root.isAttachedBottom
        left: true
        right: true
    }
    mask: Region {
        // Input is the union of the island's visible surfaces plus a compact top
        // gesture strip. The gesture strip must not grow with expanded content.
        Region {
            x: Math.floor(root.topGestureInputX)
            y: root.isAttachedBottom ? Math.floor(root.height - root.topGestureInputHeight) : 0
            width: Math.ceil(root.topGestureInputWidth)
            height: Math.ceil(root.topGestureInputHeight)
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(mainCapsule.x - root.notchEarRadius)
            y: Math.floor(mainCapsule.y)
            width: Math.ceil(mainCapsule.width + 2 * root.notchEarRadius)
            height: Math.ceil(Math.max(mainCapsule.height, root.notchEarRadius))
        }
        
        Region {
            intersection: Intersection.Combine
            x: timerBubbleLoader.item ? Math.floor(timerBubbleLoader.item.bubbleX) : 0
            y: timerBubbleLoader.item ? Math.floor(timerBubbleLoader.item.bubbleY) : 0
            width: (timerBubbleLoader.item && timerBubbleLoader.item.bubbleVisible) ? Math.ceil(timerBubbleLoader.item.bubbleWidth) : 0
            height: (timerBubbleLoader.item && timerBubbleLoader.item.bubbleVisible) ? Math.ceil(timerBubbleLoader.item.bubbleHeight) : 0
        }

        // Add lazy detail shells
        Region {
            intersection: Intersection.Combine
            x: wifiConnectivityDetailLoader.item ? Math.floor(wifiConnectivityDetailLoader.item.x) : 0
            y: wifiConnectivityDetailLoader.item ? Math.floor(wifiConnectivityDetailLoader.item.y) : 0
            width: (wifiConnectivityDetailLoader.item && wifiConnectivityDetailLoader.item.visible) ? Math.ceil(wifiConnectivityDetailLoader.item.width) : 0
            height: (wifiConnectivityDetailLoader.item && wifiConnectivityDetailLoader.item.visible) ? Math.ceil(wifiConnectivityDetailLoader.item.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: bluetoothConnectivityDetailLoader.item ? Math.floor(bluetoothConnectivityDetailLoader.item.x) : 0
            y: bluetoothConnectivityDetailLoader.item ? Math.floor(bluetoothConnectivityDetailLoader.item.y) : 0
            width: (bluetoothConnectivityDetailLoader.item && bluetoothConnectivityDetailLoader.item.visible) ? Math.ceil(bluetoothConnectivityDetailLoader.item.width) : 0
            height: (bluetoothConnectivityDetailLoader.item && bluetoothConnectivityDetailLoader.item.visible) ? Math.ceil(bluetoothConnectivityDetailLoader.item.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: powerConnectivityDetailLoader.item ? Math.floor(powerConnectivityDetailLoader.item.x) : 0
            y: powerConnectivityDetailLoader.item ? Math.floor(powerConnectivityDetailLoader.item.y) : 0
            width: (powerConnectivityDetailLoader.item && powerConnectivityDetailLoader.item.visible) ? Math.ceil(powerConnectivityDetailLoader.item.width) : 0
            height: (powerConnectivityDetailLoader.item && powerConnectivityDetailLoader.item.visible) ? Math.ceil(powerConnectivityDetailLoader.item.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(fileShelfBubble.x)
            y: Math.floor(fileShelfBubble.y)
            width: fileShelfBubble.visible ? Math.ceil(fileShelfBubble.width) : 0
            height: fileShelfBubble.visible ? Math.ceil(fileShelfBubble.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(calendarNoteShell.x)
            y: Math.floor(calendarNoteShell.y)
            width: calendarNoteShell.visible ? Math.ceil(calendarNoteShell.width) : 0
            height: calendarNoteShell.visible ? Math.ceil(calendarNoteShell.height) : 0
        }
    }
    Region {
        id: nativeBlurRegion

        InsetBlurRegion {
            surface: mainCapsule
            roundTopCorners: !root.isNotchMode
            surfaceRadius: mainCapsule.radius
            active: root.autoHideProgress > 0.01 && mainCapsule.width > 2 && mainCapsule.height > 2
            transformDependencies: [
                mainCapsule.x,
                mainCapsule.y,
                mainCapsule.width,
                mainCapsule.height,
                mainCapsule.radius,
                mainCapsule.scale,
                root.autoHideProgress,
                root.overviewVisible,
                root.isNotchMode
            ]
        }

        InsetBlurRegion {
            intersection: Intersection.Combine
            surface: fileShelfBubble
            surfaceRadius: fileShelfBubble.width / 2
            active: fileShelfBubble.visible && fileShelfBubble.opacity > 0.01
            transformDependencies: [
                fileShelfBubble.x,
                fileShelfBubble.y,
                fileShelfBubble.width,
                fileShelfBubble.height,
                fileShelfBubble.scale
            ]
        }

        InsetBlurRegion {
            intersection: Intersection.Combine
            surface: wifiConnectivityDetailLoader.item ? wifiConnectivityDetailLoader.item.surfaceItem : null
            surfaceRadius: 28
            active: root.wifiConnectivityDetailMounted
                && wifiConnectivityDetailLoader.item !== null
                && wifiConnectivityDetailLoader.item.visible
                && wifiConnectivityDetailLoader.item.opacity > 0.01
            transformDependencies: [
                wifiConnectivityDetailLoader.item ? wifiConnectivityDetailLoader.item.x : 0,
                wifiConnectivityDetailLoader.item ? wifiConnectivityDetailLoader.item.y : 0,
                wifiConnectivityDetailLoader.item ? wifiConnectivityDetailLoader.item.panelScale : 1
            ]
        }

        InsetBlurRegion {
            intersection: Intersection.Combine
            surface: bluetoothConnectivityDetailLoader.item ? bluetoothConnectivityDetailLoader.item.surfaceItem : null
            surfaceRadius: 28
            active: root.bluetoothConnectivityDetailMounted
                && bluetoothConnectivityDetailLoader.item !== null
                && bluetoothConnectivityDetailLoader.item.visible
                && bluetoothConnectivityDetailLoader.item.opacity > 0.01
            transformDependencies: [
                bluetoothConnectivityDetailLoader.item ? bluetoothConnectivityDetailLoader.item.x : 0,
                bluetoothConnectivityDetailLoader.item ? bluetoothConnectivityDetailLoader.item.y : 0,
                bluetoothConnectivityDetailLoader.item ? bluetoothConnectivityDetailLoader.item.panelScale : 1
            ]
        }

        InsetBlurRegion {
            intersection: Intersection.Combine
            surface: powerConnectivityDetailLoader.item ? powerConnectivityDetailLoader.item.surfaceItem : null
            surfaceRadius: 28
            active: root.powerConnectivityDetailMounted
                && powerConnectivityDetailLoader.item !== null
                && powerConnectivityDetailLoader.item.visible
                && powerConnectivityDetailLoader.item.opacity > 0.01
            transformDependencies: [
                powerConnectivityDetailLoader.item ? powerConnectivityDetailLoader.item.x : 0,
                powerConnectivityDetailLoader.item ? powerConnectivityDetailLoader.item.y : 0,
                powerConnectivityDetailLoader.item ? powerConnectivityDetailLoader.item.panelScale : 1
            ]
        }

        InsetBlurRegion {
            intersection: Intersection.Combine
            surface: calendarNoteShell.surfaceItem
            surfaceRadius: 28
            active: calendarNoteShell.visible && calendarNoteShell.opacity > 0.01
            transformDependencies: [
                calendarNoteShell.x,
                calendarNoteShell.y,
                calendarNoteShell.panelScale
            ]
        }
    }
    BackgroundEffect.blurRegion: (root.shellBlurEnabled || (userConfig && userConfig.islandBlurEnabled)) ? nativeBlurRegion : null
    readonly property real capsuleWindowHeight: Math.ceil(
        root.effectiveTopMargin + Math.max(mainCapsule.targetHeight + 12, root.effectiveIslandHeight + root.notchEarRadius + 8, 40)
    )
    readonly property real connectivityDetailWindowHeight: root.anyConnectivityDetailMounted
        ? Math.ceil(root.effectiveTopMargin + root.connectivityDetailHeight + 12)
        : 0
    readonly property real overviewWindowHeight: root.overviewVisible
        ? Math.ceil(root.effectiveTopMargin + root.overviewCapsuleHeight + 8)
        : 0
    readonly property real requestedWindowHeight: Math.max(
        root.notificationCenterWindowHeight,
        root.capsuleWindowHeight,
        root.connectivityDetailWindowHeight,
        root.overviewWindowHeight,
        Math.ceil(root.controlCenterWindowHeight)
    )
    // Grow the layer surface immediately, but keep the old extent while the
    // capsule finishes its collapse animation. A later expansion interrupts
    // the pending shrink instead of letting a stale timer clip new content.
    property real retainedWindowHeight: 0
    implicitHeight: Math.max(root.requestedWindowHeight, root.retainedWindowHeight)

    function reconcileWindowHeight() {
        if (root.requestedWindowHeight >= root.retainedWindowHeight) {
            windowShrinkTimer.stop();
            root.retainedWindowHeight = root.requestedWindowHeight;
            return;
        }

        windowShrinkTimer.restart();
    }

    onRequestedWindowHeightChanged: root.reconcileWindowHeight()

    Component.onCompleted: {
        root.reloadExtraConfig();
        root.retainedWindowHeight = root.requestedWindowHeight;
        console.log("[TIDE-DEBUG] screen=" + (root.screen ? root.screen.name : "null") +
                    " visible=" + root.visible +
                    " barMode=" + (shellRootController ? shellRootController.barMode : "null") +
                    " isNotchMode=" + root.isNotchMode +
                    " autoHideProgress=" + root.autoHideProgress +
                    " mainCapsule x=" + mainCapsule.x + " y=" + mainCapsule.y +
                    " w=" + mainCapsule.width + " h=" + mainCapsule.height +
                    " op=" + mainCapsule.opacity +
                    " baseColor=" + root.baseCapsuleColor);
    }
    exclusiveZone: Math.ceil(root.baseExclusiveZone * root.exclusiveZoneProgress)
    aboveWindows: true
    WlrLayershell.namespace: "tide-island"
    WlrLayershell.layer: islandContainer.wallpaperPickerLayerVisible
        || islandContainer.applicationLauncherLayerVisible
        || islandContainer.controlCenterLayerVisible
        || islandContainer.notificationCenterLayerVisible
        || islandContainer.fileShelfLayerVisible
        || islandContainer.clipboardLayerVisible
        || islandContainer.weatherLayerVisible
        || islandContainer.calendarLayerVisible
        ? WlrLayer.Overlay
        : WlrLayer.Top
    WlrLayershell.keyboardFocus: {
        if (islandContainer.controlCenterLayerVisible
                || islandContainer.notificationCenterLayerVisible
                || islandContainer.wallpaperPickerLayerVisible
                || islandContainer.applicationLauncherLayerVisible
                || islandContainer.fileShelfLayerVisible
                || islandContainer.clipboardLayerVisible
                || islandContainer.weatherLayerVisible
                || islandContainer.calendarLayerVisible)
            return WlrKeyboardFocus.Exclusive;
        // Keep keyboard focus on the overview until an overview action closes it.
        // Click-to-focus closes the overview before focusing the selected client.
        if (root.monitorFocused && root.overviewVisible)
            return WlrKeyboardFocus.Exclusive;
        if (islandContainer.expandedPlayerKeyboardFocusRequested)
            return WlrKeyboardFocus.Exclusive;
        if (root.monitorFocused && root.connectivityPromptActive)
            return WlrKeyboardFocus.OnDemand;
        return WlrKeyboardFocus.None;
    }
    readonly property string iconFontFamily: userConfig.iconFontFamily
    readonly property string textFontFamily: userConfig.textFontFamily
    readonly property string heroFontFamily: userConfig.heroFontFamily
    readonly property string timeFontFamily: userConfig.timeFontFamily
    readonly property int bodyFontSize: userConfig.bodyFontSize
    readonly property int titleFontSize: userConfig.titleFontSize
    readonly property int iconFontSize: userConfig.iconFontSize
    readonly property string defaultSplitIcon: "\ud83c\udfa7"
    readonly property string notificationStatusIcon: "\uf0f3"
    readonly property real overviewWindowCornerRadius: 12
    readonly property int dynamicIslandAcceptedButtons: userConfig.mouseButtonsMask([
        1,
        userConfig.dynamicIslandPrimaryButton,
        userConfig.dynamicIslandSecondaryButton
    ])
    readonly property int configuredHoverExpandAction: {
        const action = Number(userConfig.hoverExpandAction);
        return isNaN(action) ? 0 : Math.max(0, Math.min(2, Math.round(action)));
    }
    readonly property real baseExclusiveZone: userConfig.islandExclusiveZone > 0 ? userConfig.islandExclusiveZone : (root.autoHideEnabled ? 0 : (root.effectiveIslandHeight + root.effectiveIslandTopMargin))
    readonly property bool hoverExpandEnabled: configuredHoverExpandAction > 0
    readonly property bool topGestureInputActive: !root.overviewVisible && islandContainer.canShowSideSwipe
    readonly property bool autoHideRuntimeEnabled: !shellRootController
        || shellRootController.islandAutoHideRuntimeEnabled === undefined
        || !!shellRootController.islandAutoHideRuntimeEnabled
    readonly property bool autoHideEnabled: userConfig.islandAutoHideEnabled && autoHideRuntimeEnabled
    readonly property bool autoHideRestingState: islandContainer.islandState === "normal"
        || islandContainer.islandState === "custom"
        || islandContainer.islandState === "lyrics"
    readonly property bool autoHideCanHideNow: autoHideEnabled
        && autoHideRestingState
        && !root.overviewVisible
        && !root.connectivityPromptActive
        && !root.anyConnectivityDetailMounted
    readonly property bool autoHideMustShow: !autoHideRestingState
        || root.overviewVisible
        || root.connectivityPromptActive
        || root.anyConnectivityDetailMounted
    readonly property bool autoHideTargetVisible: autoHideMustShow
        || (!autoHideForcedHidden && (!autoHideEnabled || autoHideVisible))
    readonly property bool autoHideSuppressesTransientReveal: (autoHideEnabled || autoHideForcedHidden)
        && !autoHideTargetVisible
    property real autoHideProgress: autoHideTargetVisible ? 1 : 0
    readonly property bool exclusiveZoneTargetActive: (!autoHideEnabled && autoHideTargetVisible)
        || (autoHideRevealSource === "edge" && autoHideTargetVisible)
        || islandContainer.notificationLayerVisible
    property real exclusiveZoneProgress: exclusiveZoneTargetActive ? 1 : 0
    readonly property real autoHideRevealWidth: Math.min(root.width, Math.max(userConfig.islandWidth + 120, 240))
    readonly property real autoHideRevealHeight: autoHideEnabled ? 10 : 0
    readonly property real autoHideRevealX: Math.max(
        0,
        Math.min(root.width - autoHideRevealWidth, root.width * userConfig.islandPositionX / 100 - autoHideRevealWidth / 2)
    )
    readonly property real topGestureInputX: autoHideEnabled ? autoHideRevealX : 0
    readonly property real topGestureInputWidth: topGestureInputActive
        ? (autoHideEnabled ? autoHideRevealWidth : root.width)
        : 0
    readonly property real topGestureInputHeight: topGestureInputActive
        ? (autoHideEnabled ? autoHideRevealHeight : root.baseExclusiveZone)
        : 0
    readonly property real overviewCapsuleWidth: islandContainer.overviewView ? islandContainer.overviewView.width : 760
    readonly property real overviewCapsuleHeight: islandContainer.overviewView ? islandContainer.overviewView.height : 308
    readonly property real overviewCapsuleRadius: islandContainer.overviewView
        ? islandContainer.overviewView.largeWorkspaceRadius + islandContainer.overviewView.outerPadding
        : 44
    readonly property color overviewCapsuleColor: islandContainer.overviewView
        ? islandContainer.overviewView.cardColor
        : CarbonCore.styleTokens.overviewCard
    readonly property color overviewCapsuleBorderColor: islandContainer.overviewView
        ? islandContainer.overviewView.cardBorderColor
        : CarbonCore.styleTokens.overviewBorder
    property bool wifiConnectivityDetailOpen: false
    property bool wifiConnectivityDetailMounted: false
    property bool bluetoothConnectivityDetailOpen: false
    property bool bluetoothConnectivityDetailMounted: false
    property bool powerConnectivityDetailOpen: false
    property bool powerConnectivityDetailMounted: false
    readonly property bool anyConnectivityDetailMounted: wifiConnectivityDetailMounted || bluetoothConnectivityDetailMounted || powerConnectivityDetailMounted
    readonly property real connectivityDetailHeight: 404
    readonly property real connectivityDetailWidth: 318
    readonly property real controlCenterMaximumExtraHeight: controlCenterLoader.item
        ? controlCenterLoader.item.controlCenterMaximumExtraHeight
        : 120
    readonly property real controlCenterWindowHeight: islandContainer.controlCenterLayerVisible
        ? root.effectiveTopMargin + 320 + root.controlCenterMaximumExtraHeight + 12
        : 0

    readonly property real notificationCenterWindowHeight: islandContainer.notificationCenterLayerVisible
        ? root.effectiveTopMargin + (notificationCenterLoader.item ? notificationCenterLoader.item.contentHeight : 400) + 6
        : 0
    readonly property real connectivityDetailGap: 16
    readonly property int connectivityDetailAnimationDuration: 360
    readonly property string overviewWallpaperSource: overviewWallpaperCacheLoader.item ? overviewWallpaperCacheLoader.item.effectiveSource : (userConfig.wallpaperCustomCommandEnabled === true && root.wallpaperPickerActiveWallpaper !== "" ? root.wallpaperPickerActiveWallpaper : userConfig.wallpaperPath)
    property string wallpaperPickerActiveWallpaper: userConfig.wallpaperPath

    Behavior on autoHideProgress {
        NumberAnimation {
            duration: root.autoHideTargetVisible ? 120 : 300
            easing.type: root.autoHideTargetVisible ? Easing.OutCubic : Easing.InCubic
        }
    }

    Behavior on exclusiveZoneProgress {
        NumberAnimation {
            duration: root.exclusiveZoneTargetActive ? 120 : 300
            easing.type: root.exclusiveZoneTargetActive ? Easing.OutCubic : Easing.InCubic
        }
    }

    function setAutoHideRevealSource(source) {
        if (source === undefined || source === null)
            return;

        const nextSource = String(source);
        autoHideRevealSource = nextSource === "edge" || nextSource === "state" || nextSource === "manual"
            ? nextSource
            : "manual";
    }

    function showAutoHiddenIsland(source) {
        setAutoHideRevealSource(source);
        autoHideForcedHidden = false;
        if (!autoHideEnabled) {
            autoHideHideTimer.stop();
            autoHideVisible = true;
            return;
        }

        autoHideHideTimer.stop();
        autoHideVisible = true;
    }

    function scheduleAutoHide() {
        if (!autoHideEnabled) {
            autoHideHideTimer.stop();
            autoHideVisible = true;
            return;
        }

        if (!autoHideCanHideNow) {
            autoHideHideTimer.stop();
            showAutoHiddenIsland("state");
            return;
        }

        if (autoHidePointerInside) {
            autoHideHideTimer.stop();
            return;
        }

        autoHideHideTimer.interval = Math.max(100, Math.min(10000, userConfig.islandAutoHideDelayMs));
        autoHideHideTimer.restart();
    }

    function hideAutoHiddenIsland(force) {
        if (force === undefined) force = false;
        if (!autoHideEnabled) {
            autoHideHideTimer.stop();
            if (!force && autoHideMustShow)
                return;
            autoHideForcedHidden = true;
            autoHideRevealSource = "none";
            autoHideVisible = false;
            return;
        }

        if (!force && (!autoHideCanHideNow || autoHidePointerInside))
            return;

        autoHideHideTimer.stop();
        autoHideForcedHidden = false;
        autoHideRevealSource = "none";
        autoHideVisible = false;
    }

    function toggleAutoHiddenIsland() {
        if (autoHideTargetVisible)
            hideAutoHiddenIsland(true);
        else
            showAutoHiddenIsland("manual");
    }

    function showIslandWindow() {
        showAutoHiddenIsland("manual");
    }

    function hideIslandWindow() {
        autoHidePointerInside = false;
        hideAutoHiddenIsland(true);
    }

    function toggleIslandWindow() {
        toggleAutoHiddenIsland();
    }

    function refreshAutoHideWindow() {
        if (autoHideEnabled)
            scheduleAutoHide();
        else
            showAutoHiddenIsland("manual");
    }

    function beginOverviewOpening() {
        if (!overviewPreparing) return;
        if (overviewLoader.status !== Loader.Ready || !overviewVisualReady) return;
        overviewPreloading = false;
        overviewPhase = "opening";
        overviewRevealTimer.restart();
    }

    function prepareOverview() {
        if (compositorIsNiri) return;
        if (overviewPhase !== "closed") return;
        overviewUnloadGraceTimer.stop();
        overviewPreloading = true;
        overviewPreloadExpireTimer.restart();
    }

    function cancelPreparedOverview() {
        if (compositorIsNiri) return;
        if (overviewPhase !== "closed") return;
        overviewPreloadExpireTimer.stop();
        overviewPreloading = false;
    }

    function openOverview() {
        if (compositorIsNiri)
            return;
        if (overviewPhase !== "closed") return;
        overviewUnloadGraceTimer.stop();
        overviewPreloadExpireTimer.stop();
        overviewPreloading = true;
        overviewPhase = "preparing";
        if (overviewLoader.status === Loader.Ready) {
            beginOverviewOpening();
        }
    }

    function closeOverview() {
        if (compositorIsNiri)
            return;
        if (!overviewMounted) return;
        if (overviewLoader.status === Loader.Ready)
            overviewUnloadGraceTimer.restart();
        overviewRevealTimer.stop();
        overviewPreloadExpireTimer.stop();
        islandContainer.restoreRestingCapsule(true);
        overviewPreloading = false;
        overviewPhase = "closed";
    }

    function closeOverviewEverywhere() {
        if (shellRootController && shellRootController.closeOverviewAll) {
            shellRootController.closeOverviewAll();
            return;
        }

        closeOverview();
    }

    function setConnectivityDetailVisible(kind, open) {
        const nextOpen = !!open;

        if (kind === "wifi") {
            if (nextOpen) {
                wifiConnectivityDetailCleanupTimer.stop();
                wifiConnectivityDetailMounted = true;
                wifiConnectivityDetailOpen = true;
            } else {
                if (!wifiConnectivityDetailMounted && !wifiConnectivityDetailOpen)
                    return;
                wifiConnectivityDetailOpen = false;
                wifiConnectivityDetailCleanupTimer.restart();
            }
            return;
        }

        if (kind === "power") {
            if (nextOpen) {
                powerConnectivityDetailCleanupTimer.stop();
                powerConnectivityDetailMounted = true;
                powerConnectivityDetailOpen = true;
            } else {
                if (!powerConnectivityDetailMounted && !powerConnectivityDetailOpen)
                    return;
                powerConnectivityDetailOpen = false;
                powerConnectivityDetailCleanupTimer.restart();
            }
            return;
        }

        if (kind === "bluetooth") {
            if (nextOpen) {
                bluetoothConnectivityDetailCleanupTimer.stop();
                bluetoothConnectivityDetailMounted = true;
                bluetoothConnectivityDetailOpen = true;
            } else {
                if (!bluetoothConnectivityDetailMounted && !bluetoothConnectivityDetailOpen)
                    return;
                bluetoothConnectivityDetailOpen = false;
                bluetoothConnectivityDetailCleanupTimer.restart();
            }
        }
    }

    function closeAllConnectivityDetails() {
        setConnectivityDetailVisible("wifi", false);
        setConnectivityDetailVisible("bluetooth", false);
        setConnectivityDetailVisible("power", false);
    }

    function openOverviewEverywhere() {
        if (shellRootController && shellRootController.openOverviewAll) {
            shellRootController.openOverviewAll();
            return;
        }

        openOverview();
    }

    function prepareOverviewEverywhere() {
        if (shellRootController && shellRootController.prepareOverviewAll) {
            shellRootController.prepareOverviewAll();
            return;
        }

        prepareOverview();
    }

    function cancelPreparedOverviewEverywhere() {
        if (shellRootController && shellRootController.cancelPreparedOverviewAll) {
            shellRootController.cancelPreparedOverviewAll();
            return;
        }

        cancelPreparedOverview();
    }

    function toggleOverviewEverywhere() {
        if (compositorIsNiri)
            return;

        if (shellRootController && shellRootController.toggleOverviewAll) {
            shellRootController.toggleOverviewAll();
            return;
        }

        if (overviewMounted)
            closeOverviewEverywhere();
        else
            openOverviewEverywhere();
    }

    function prewarmWallpaperCache() {
        root.overviewWallpaperPrewarming = true;
        overviewPrewarmHoldTimer.restart();
        if (overviewWallpaperCacheLoader.item) overviewWallpaperCacheLoader.item.prewarm();
    }

    Process {
        id: islandWallpaperApplyProcess
        property string wallpaperPath: ""
        command: [
            "bash", "-c",
            "WP=\"$1\"\n" +
            "if [ -z \"$WP\" ]; then exit 1; fi\n" +
            "APPLY_SCRIPT=\"$HOME/.config/carbon/scripts/wp-apply.sh\"\n" +
            "[ -f \"$APPLY_SCRIPT\" ] || APPLY_SCRIPT=\"$HOME/.config/hypr/scripts/wp-apply.sh\"\n" +
            "[ -f \"$APPLY_SCRIPT\" ] || APPLY_SCRIPT=\"$(cat \"$HOME/.config/carbon/repo_path\" 2>/dev/null)/hypr/scripts/wp-apply.sh\"\n" +
            "if [ -f \"$APPLY_SCRIPT\" ]; then\n" +
            "    exec bash \"$APPLY_SCRIPT\" \"$WP\"\n" +
            "else\n" +
            "    echo \"wp-apply.sh not found\" >&2\n" +
            "    exit 1\n" +
            "fi\n",
            "wp-apply-runner",
            wallpaperPath
        ]
        stdout: StdioCollector {
            onTextChanged: if (text.trim().length > 0) console.log("[IslandWallpaper] stdout:", text.trim())
        }
        stderr: StdioCollector {
            onTextChanged: if (text.trim().length > 0) console.error("[IslandWallpaper] stderr:", text.trim())
        }
        onExited: function(exitCode) {
            running = false;
            if (exitCode === 0) {
                console.log("[IslandWallpaper] Successfully applied wallpaper:", wallpaperPath);
                root.handleWallpaperApplySucceeded(wallpaperPath);
            } else {
                console.error("[IslandWallpaper] wp-apply failed with exitCode:", exitCode);
            }
            if (root.pendingWallpaperApplyPath !== "") {
                wallpaperApplyDebounceTimer.restart();
            }
        }
    }

    property string pendingWallpaperApplyPath: ""

    Timer {
        id: wallpaperApplyDebounceTimer
        interval: 40
        repeat: false
        onTriggered: root._executeNextWallpaperApply()
    }

    function applyWallpaperGlobally(filePath) {
        if (!filePath) return;
        console.log("[IslandWallpaper] applyWallpaperGlobally requested for:", filePath);
        pendingWallpaperApplyPath = filePath;
        if (!islandWallpaperApplyProcess.running) {
            _executeNextWallpaperApply();
        }
    }

    function _executeNextWallpaperApply() {
        if (!pendingWallpaperApplyPath || islandWallpaperApplyProcess.running) return;
        const targetPath = pendingWallpaperApplyPath;
        pendingWallpaperApplyPath = "";
        islandWallpaperApplyProcess.wallpaperPath = targetPath;
        islandWallpaperApplyProcess.running = true;
    }

    function handleWallpaperApplySucceeded(filePath) {
        wallpaperPickerActiveWallpaper = filePath;
        if (shellRootController && shellRootController.refreshOverviewWallpaperCaches)
            shellRootController.refreshOverviewWallpaperCaches(filePath);
        else
            prewarmWallpaperCache();
    }

    function showNotification(appName, summary, body) {
        islandContainer.showNotificationCapsule(appName, summary, body);
    }

    function showClockWindow() {
        islandContainer.showTimeCapsule();
        showAutoHiddenIsland("manual");
        scheduleAutoHide();
    }
    function showCustomInfoWindow() {
        islandContainer.showCustomCapsule();
        showAutoHiddenIsland("manual");
        scheduleAutoHide();
    }
    function showLyricsWindow() {
        islandContainer.showLyricsCapsule();
        showAutoHiddenIsland("manual");
        scheduleAutoHide();
    }

    function swipeRightWindow() {
        if (islandContainer.restingState === "lyrics")
            islandContainer.showTimeCapsule();
        else if (islandContainer.restingState === "normal") {
            if (islandContainer.hasCustomLeftItems)
                islandContainer.showCustomCapsule();
            else
                islandContainer.showLyricsCapsule();
        }
        else
            islandContainer.showLyricsCapsule();

        showAutoHiddenIsland("manual");
        scheduleAutoHide();
    }

    function swipeLeftWindow() {
        if (islandContainer.restingState === "custom")
            islandContainer.showTimeCapsule();
        else if (islandContainer.restingState === "normal")
            islandContainer.showLyricsCapsule();
        else if (islandContainer.hasCustomLeftItems)
            islandContainer.showCustomCapsule();
        else
            islandContainer.showTimeCapsule();

        showAutoHiddenIsland("manual");
        scheduleAutoHide();
    }

    function togglePlayerWindow() {
        if (islandContainer.islandState === "expanded")
            islandContainer.smartRestoreState();
        else
            islandContainer.showExpandedPlayer(false);
    }

    function showTimerWindow() {
        islandContainer.showExpandedTimerPage();
    }

    function toggleControlCenterWindow() {
        if (islandContainer.islandState === "control_center")
            islandContainer.smartRestoreState();
        else {
            islandContainer.showControlCenter();
            if (controlCenterLoader.item)
                controlCenterLoader.item.powerViewActive = false;
        }
    }

    function togglePowerMenuWindow() {
        if (islandContainer.islandState === "control_center"
                && controlCenterLoader.item
                && controlCenterLoader.item.powerViewActive) {
            islandContainer.smartRestoreState();
            return;
        }

        islandContainer.showControlCenter();
        if (controlCenterLoader.item)
            controlCenterLoader.item.powerViewActive = true;
    }

    function toggleNotificationCenterWindow() {
        if (islandContainer.islandState === "notification_center")
            islandContainer.smartRestoreState();
        else
            islandContainer.showNotificationCenter();
    }

    function toggleWallpaperPickerWindow() {
        if (islandContainer.islandState === "wallpaper_picker")
            islandContainer.smartRestoreState();
        else
            islandContainer.showWallpaperPicker();
    }

    function toggleApplicationLauncherWindow() {
        if (islandContainer.islandState === "application_launcher")
            islandContainer.smartRestoreState();
        else
            islandContainer.showApplicationLauncher();
    }

    function toggleFileShelfWindow() {
        if (islandContainer.islandState === "file_shelf")
            islandContainer.smartRestoreState();
        else {
            islandContainer.showFileShelf(true);
            showAutoHiddenIsland("manual");
        }
    }

    function showFileShelfWindow() {
        islandContainer.showFileShelf(true);
        showAutoHiddenIsland("manual");
    }

    function toggleClipboardWindow() {
        if (islandContainer.islandState === "clipboard")
            islandContainer.smartRestoreState();
        else {
            islandContainer.showClipboard();
            showAutoHiddenIsland("manual");
        }
    }

    function showClipboardWindow() {
        islandContainer.showClipboard();
        showAutoHiddenIsland("manual");
    }

    function closeClipboardWindow() {
        if (islandContainer.islandState === "clipboard")
            islandContainer.smartRestoreState();
    }

    function toggleWeatherWindow() {
        if (islandContainer.islandState === "weather")
            islandContainer.smartRestoreState();
        else {
            islandContainer.showWeather();
            showAutoHiddenIsland("manual");
        }
    }

    function showWeatherWindow() {
        islandContainer.showWeather();
        showAutoHiddenIsland("manual");
    }

    function closeWeatherWindow() {
        if (islandContainer.islandState === "weather")
            islandContainer.smartRestoreState();
    }

    function toggleCalendarWindow() {
        if (islandContainer.islandState === "calendar")
            islandContainer.smartRestoreState();
        else {
            islandContainer.showCalendar();
            showAutoHiddenIsland("manual");
        }
    }

    function showCalendarWindow() {
        islandContainer.showCalendar();
        showAutoHiddenIsland("manual");
    }

    function closeCalendarWindow() {
        if (islandContainer.islandState === "calendar")
            islandContainer.smartRestoreState();
    }

    onOverviewVisibleChanged: {
        if (overviewVisible && monitorFocused) overviewFocusTimer.restart();
        if (overviewVisible)
            showAutoHiddenIsland("state");
        else
            scheduleAutoHide();
    }
    onConnectivityPromptActiveChanged: {
        if (connectivityPromptActive && monitorFocused)
            connectivityPromptFocusTimer.restart();
        if (connectivityPromptActive)
            showAutoHiddenIsland("state");
        else
            scheduleAutoHide();
    }
    onAutoHideEnabledChanged: {
        if (autoHideEnabled)
            scheduleAutoHide();
        else
            showAutoHiddenIsland("manual");
    }
    onAutoHideCanHideNowChanged: {
        if (autoHideCanHideNow)
            scheduleAutoHide();
        else
            showAutoHiddenIsland("state");
    }
    onOverviewVisualReadyChanged: {
        if (overviewVisualReady) beginOverviewOpening();
    }
    onOverviewContentVisibleChanged: {
        if (overviewContentVisible && monitorFocused)
            overviewFocusTimer.restart();
    }
    onMonitorFocusedChanged: {
        if (overviewVisible && monitorFocused) overviewFocusTimer.restart();
        if (connectivityPromptActive && monitorFocused) connectivityPromptFocusTimer.restart();
    }

    Timer {
        id: overviewFocusTimer
        interval: 0
        repeat: false
        onTriggered: root.focusOverview()
    }

    Timer {
        id: connectivityPromptFocusTimer
        interval: 0
        repeat: false
        onTriggered: islandContainer.forceActiveFocus()
    }

    Timer {
        id: expandedPlayerFocusTimer
        interval: 0
        repeat: false
        onTriggered: root.focusExpandedPlayer()
    }

    Timer {
        id: windowShrinkTimer
        interval: 1000
        repeat: false
        onTriggered: root.retainedWindowHeight = root.requestedWindowHeight
    }

    Timer {
        id: autoHideHideTimer
        interval: Math.max(100, Math.min(10000, userConfig.islandAutoHideDelayMs))
        repeat: false
        onTriggered: root.hideAutoHiddenIsland(false)
    }

    function focusWallpaperPicker() {
        islandContainer.forceActiveFocus();
        if (wallpaperPickerLoader.item && wallpaperPickerLoader.item.grabKeyboardFocus)
            wallpaperPickerLoader.item.grabKeyboardFocus();
    }

    function focusOverview() {
        islandContainer.forceActiveFocus();
        const view = islandContainer.overviewView;
        if (view && view.grabKeyboardFocus)
            view.grabKeyboardFocus();
    }

    function focusExpandedPlayer() {
        islandContainer.requestExpandedPlayerKeyboardFocus();
        if (expandedPlayerLoader.item && expandedPlayerLoader.item.grabKeyboardFocus)
            expandedPlayerLoader.item.grabKeyboardFocus();
    }

    function focusApplicationLauncher() {
        islandContainer.forceActiveFocus();
        if (applicationLauncherLoader.item && applicationLauncherLoader.item.grabKeyboardFocus)
            applicationLauncherLoader.item.grabKeyboardFocus();
    }

    function focusFileShelf() {
        islandContainer.forceActiveFocus();
        if (fileShelfLoader.item && fileShelfLoader.item.grabKeyboardFocus)
            fileShelfLoader.item.grabKeyboardFocus();
    }

    function focusClipboard() {
        islandContainer.forceActiveFocus();
        if (clipboardLoader.item && clipboardLoader.item.grabKeyboardFocus)
            clipboardLoader.item.grabKeyboardFocus();
    }

    Timer {
        id: overviewRevealTimer
        interval: 0
        repeat: false
        onTriggered: {
            if (root.overviewPhase === "opening") root.overviewPhase = "open";
        }
    }

    Timer {
        id: overviewPreloadExpireTimer
        interval: 1200
        repeat: false
        onTriggered: {
            if (root.overviewPhase === "closed")
                root.overviewPreloading = false;
        }
    }

    Timer {
        id: overviewUnloadGraceTimer
        interval: 260
        repeat: false
    }

    Timer {
        id: wifiConnectivityDetailCleanupTimer
        interval: root.connectivityDetailAnimationDuration
        repeat: false
        onTriggered: root.wifiConnectivityDetailMounted = false
    }

    Timer {
        id: bluetoothConnectivityDetailCleanupTimer
        interval: root.connectivityDetailAnimationDuration
        repeat: false
        onTriggered: root.bluetoothConnectivityDetailMounted = false
    }

    Timer {
        id: powerConnectivityDetailCleanupTimer
        interval: root.connectivityDetailAnimationDuration
        repeat: false
        onTriggered: root.powerConnectivityDetailMounted = false
    }

    Timer {
        id: overviewPrewarmHoldTimer
        interval: 4000
        repeat: false
        onTriggered: root.overviewWallpaperPrewarming = false
    }

    Loader {
        id: overviewWallpaperCacheLoader
        active: root.overviewLoaderActive || root.overviewWallpaperPrewarming
        asynchronous: false
        visible: false
        source: active ? "TideOverviewWallpaperCache.qml" : ""
        onLoaded: {
            item.active = Qt.binding(() => root.overviewLoaderActive);
            item.wallpaperPath = Qt.binding(() => userConfig.wallpaperCustomCommandEnabled === true && root.wallpaperPickerActiveWallpaper !== ""
                ? root.wallpaperPickerActiveWallpaper
                : userConfig.wallpaperPath);
            item.hyprMonitor = Qt.binding(() => root.hyprMonitor);
            item.screenObject = Qt.binding(() => root.screen);
            if (root.overviewWallpaperPrewarming) item.prewarm();
        }
    }

    IslandClock {
        id: timeObj
        clockFormat: userConfig.clockFormat
    }

    // --- 灵动岛主容器与全局状态 ---
    FocusScope {
        id: islandContainer
        anchors.fill: parent
        focus: controlCenterLayerVisible
            || notificationCenterLayerVisible
            || wallpaperPickerLayerVisible
            || applicationLauncherLayerVisible
            || fileShelfLayerVisible
            || clipboardLayerVisible
            || weatherLayerVisible
            || calendarLayerVisible
            || expandedPlayerKeyboardFocusRequested
            || (root.monitorFocused && (root.overviewVisible || root.connectivityPromptActive))

        property string islandState: "normal"
        property string splitIcon: root.defaultSplitIcon
        property real osdProgress: -1.0
        property bool osdProgressAnimationEnabled: true
        property string osdCustomText: ""
        property int currentWs: root.currentMonitorWorkspaceId > 0 ? root.currentMonitorWorkspaceId : 1
        readonly property int batteryCapacity: systemState.batteryCapacity
        readonly property bool isCharging: systemState.isCharging
        readonly property real currentVolume: systemState.currentVolume
        readonly property bool isMuted: systemState.isMuted
        readonly property real currentBrightness: systemState.currentBrightness
        readonly property real currentCpuUsage: systemState.currentCpuUsage
        readonly property real currentRamUsage: systemState.currentRamUsage
        property string notificationAppName: ""
        property string notificationSummary: ""
        property string notificationBody: ""
        property bool notificationExpanded: false
        property var bluetoothExpandedDevice: null
        property var notificationHistoryModel: ListModel {}
        readonly property var cavaLevels: systemState.cavaLevels
        property real swipeTransitionProgress: 0
        property string workspaceOriginSide: "none"
        property string splitOriginSide: "none"
        property string restingState: "normal"
        property bool expandedByPlayerAutoOpen: false
        property bool fileShelfOpenedManually: false
        property real customCapsuleWidth: 220
        property real lyricsCapsuleWidth: 220
        property bool sideSwipeSettling: false
        property bool hoverExpandedActive: false
        property bool expandedPlayerKeyboardFocusRequested: false
        property bool openTimerPageWhenExpanded: false
        property int timerSelectedHours: 0
        property int timerSelectedMinutes: 5
        property int timerTotalSeconds: 300
        property int timerRemainingSeconds: 0
        property bool timerRunning: false
        property bool timerActive: false
        property bool timerCompletionAnimating: false
        property real timerCompletionPulse: 0
        property real timerCompletionFlash: 0
        readonly property int defaultAutoHideInterval: 1250
        readonly property int notificationAutoHideInterval: 4200
        readonly property int bluetoothExpandedAutoHideInterval: 2500
        readonly property int swipeAnimationDuration: 220
        readonly property real timerProgress: timerActive && timerTotalSeconds > 0
            ? Math.max(0, Math.min(1, timerRemainingSeconds / timerTotalSeconds))
            : 0
        readonly property bool timerBubbleWanted: (timerActive && timerRemainingSeconds > 0 || timerCompletionAnimating)
            && !root.overviewVisible
            && (islandState === "normal" || islandState === "lyrics" || islandState === "custom")
        readonly property bool blocksTransientSplit: islandState === "expanded"
            || islandState === "bluetooth_expanded"
            || islandState === "control_center"
            || islandState === "notification"
            || islandState === "wallpaper_picker"
            || islandState === "application_launcher"
            || islandState === "file_shelf"
            || islandState === "clipboard"
            || islandState === "weather"
            || islandState === "calendar"
        readonly property bool splitShowsProgress: islandState === "split" && osdProgress >= 0
        readonly property bool splitShowsText: islandState === "split" && osdProgress < 0 && osdCustomText !== ""
        readonly property bool splitShowsIconOnly: islandState === "split" && osdProgress < 0 && osdCustomText === ""
        readonly property bool splitUsesExtendedLayout: splitShowsProgress || splitShowsText
        readonly property real splitCapsuleWidth: splitShowsProgress ? 248 : (splitShowsText ? 220 : userConfig.islandWidth)
        readonly property bool canShowSideSwipe: islandState === "normal"
            || islandState === "custom"
            || islandState === "lyrics"
            || (islandState === "long_capsule" && workspaceOriginSide === "none")
        readonly property real rightSwipeProgress: Math.max(0, swipeTransitionProgress)
        readonly property var customLeftItems: systemState.customLeftItems
        readonly property bool hasCustomLeftItems: systemState.hasCustomLeftItems
        readonly property bool customSwipeVisible: !root.overviewVisible
            && hasCustomLeftItems
            && (
                capsuleMouseArea.sideSwipeInteractive
                ? swipeTransitionProgress < 0
                : (
                    islandState === "custom"
                    || (islandState === "normal" && swipeTransitionProgress < 0)
                    || (islandState === "split" && splitOriginSide === "left")
                    || (islandState === "long_capsule"
                        && (workspaceOriginSide === "left" || swipeTransitionProgress < 0))
                )
            )
        property bool timerBubbleMounted: false
        onTimerBubbleWantedChanged: { if (timerBubbleWanted) timerBubbleMounted = true; }
        readonly property bool lyricsSwipeVisible: !root.overviewVisible && (
            capsuleMouseArea.sideSwipeInteractive
            ? swipeTransitionProgress >= 0
            : (
                islandState === "lyrics"
                || (islandState === "normal" && swipeTransitionProgress > 0.001)
                || (islandState === "split" && splitOriginSide === "right")
                || (islandState === "long_capsule"
                    && (workspaceOriginSide === "right" || swipeTransitionProgress > 0))
            )
        )
        readonly property bool expandedLayerVisible: !root.overviewVisible && islandState === "expanded"
        readonly property bool bluetoothExpandedLayerVisible: !root.overviewVisible && islandState === "bluetooth_expanded"
        readonly property bool notificationLayerVisible: !root.overviewVisible && islandState === "notification"
        readonly property bool controlCenterLayerVisible: !root.overviewVisible && islandState === "control_center"
        readonly property bool notificationCenterLayerVisible: !root.overviewVisible && islandState === "notification_center"
        readonly property bool wallpaperPickerLayerVisible: !root.overviewVisible && islandState === "wallpaper_picker"
        readonly property bool applicationLauncherLayerVisible: !root.overviewVisible && islandState === "application_launcher"
        readonly property bool fileShelfLayerVisible: !root.overviewVisible && islandState === "file_shelf"
        readonly property bool clipboardLayerVisible: !root.overviewVisible && islandState === "clipboard"
        readonly property bool weatherLayerVisible: !root.overviewVisible && islandState === "weather"
        readonly property bool calendarLayerVisible: !root.overviewVisible && islandState === "calendar"
        readonly property bool fileShelfBubbleWanted: CarbonCore.fileShelf.count > 0
            && !root.overviewVisible
            && !fileShelfLayerVisible
            && !controlCenterLayerVisible
            && !notificationCenterLayerVisible
            && !wallpaperPickerLayerVisible
            && !applicationLauncherLayerVisible
            && !clipboardLayerVisible
            && !weatherLayerVisible
            && !calendarLayerVisible
        readonly property var activePlayer: mediaController.activePlayer
        readonly property string lyricsDisplayText: mediaController.displayText
        readonly property string currentTrack: mediaController.currentTrack
        readonly property string currentArtist: mediaController.currentArtist
        readonly property string currentArtUrl: mediaController.currentArtUrl
        readonly property real trackProgress: mediaController.trackProgress
        readonly property string timePlayed: mediaController.timePlayed
        readonly property string timeTotal: mediaController.timeTotal
        readonly property bool screenRecordingActive: root.screenRecordingActive
        readonly property var bluetoothDevices: bluetoothConnectionTracker.devices
        readonly property var overviewView: overviewLoader.item && overviewLoader.item.overviewView
            ? overviewLoader.item.overviewView
            : null

        onExpandedLayerVisibleChanged: {
            if (expandedLayerVisible)
                requestExpandedPlayerKeyboardFocus();
            else
                expandedPlayerKeyboardFocusRequested = false;
        }

        onControlCenterLayerVisibleChanged: {
            if (!controlCenterLayerVisible) {
                if (controlCenterLoader.item)
                    controlCenterLoader.item.closeConnectivityPanels();
                else
                    root.closeAllConnectivityDetails();
            }
        }

        onFileShelfLayerVisibleChanged: {
            if (!fileShelfLayerVisible)
                fileShelfOpenedManually = false;
        }

        onCustomLeftItemsChanged: {
            if (restingState === "custom" && !hasCustomLeftItems) {
                restingState = "normal";

                if (islandState === "custom"
                        || (islandState === "split" && splitOriginSide === "left")
                        || (islandState === "long_capsule" && workspaceOriginSide === "left")) {
                    restoreRestingCapsule(true);
                } else {
                    applyRestingVisuals();
                }
            } else if (restingState === "custom") {
                syncCustomCapsuleWidth();
            }
        }

        IslandMprisController {
            id: mediaController

            expanded: islandContainer.islandState === "expanded"
            lyricsActive: islandContainer.expandedLayerVisible || (islandContainer.lyricsSwipeVisible && islandContainer.rightSwipeProgress > 0.001)
            clientId: "island-mpris-" + root.screenOutputName
        }

        BluetoothConnectionTracker {
            id: bluetoothConnectionTracker

            onAdapterChanged: islandContainer.bluetoothExpandedDevice = null

            onNewConnection: function(device) {
                islandContainer.showBluetoothExpanded(device);
            }
        }

        IslandSystemState {
            id: systemState

            configuredLeftSwipeItems: userConfig.dynamicIslandLeftSwipeItems
            timeText: timeObj.currentTime
            dateText: timeObj.currentDateLabel
            currentTrack: islandContainer.currentTrack
            currentArtUrl: islandContainer.currentArtUrl
            currentWorkspace: islandContainer.currentWs
            weatherService: root.weatherService
            customSwipeActive: customSwipeLoader.active
            lyricsCavaActive: islandContainer.lyricsSwipeVisible
                && islandContainer.rightSwipeProgress > 0.001

            onTransientRequested: function(icon, progress, text) {
                islandContainer.showTransientCapsule(icon, progress, text);
            }
        }

        CompositorWorkspaceTracker {
            id: workspaceTracker

            compositor: CarbonCore.compositorBackend.compositor
            hyprMonitor: root.hyprMonitor
            hyprMonitorName: root.hyprMonitorName
            outputName: root.compositorOutputName
            monitorFocused: root.monitorFocused

            onWorkspaceSynced: function(workspaceId) {
                islandContainer.currentWs = workspaceId;
            }

            onWorkspaceActivated: function(workspaceId) {
                if(userConfig.islandShowWorkspaceOnAutoHide){
                    root.showAutoHiddenIsland();
                }

                if (userConfig.showWorkspaceCapsule) {
                    islandContainer.showWorkspaceCapsule(workspaceId);
                }
            }
        }

        Behavior on osdProgress {
            enabled: islandContainer.osdProgressAnimationEnabled

            SmoothedAnimation { velocity: 1.2; duration: 180; easing.type: Easing.InOutQuad }
        }
        Behavior on swipeTransitionProgress {
            NumberAnimation {
                duration: capsuleMouseArea.sideSwipeInteractive ? 0 : islandContainer.swipeAnimationDuration
                easing.type: Easing.OutCubic
            }
        }

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                if (root.overviewVisible) {
                    root.closeOverviewEverywhere();
                    event.accepted = true;
                    return;
                }

                if (islandContainer.notificationCenterLayerVisible) {
                    islandContainer.smartRestoreState();
                    event.accepted = true;
                    return;
                }

                if (islandContainer.expandedLayerVisible) {
                    islandContainer.smartRestoreState();
                    event.accepted = true;
                    return;
                }

                if (islandContainer.controlCenterLayerVisible) {
                    islandContainer.smartRestoreState();
                    event.accepted = true;
                    return;
                }

                if (islandContainer.fileShelfLayerVisible
                        || islandContainer.clipboardLayerVisible
                        || islandContainer.weatherLayerVisible) {
                    islandContainer.smartRestoreState();
                    event.accepted = true;
                    return;
                }

                if (islandContainer.calendarLayerVisible) {
                    if (calendarLoader.item && calendarLoader.item.noteOpen && calendarLoader.item.closeNote)
                        calendarLoader.item.closeNote();
                    else
                        islandContainer.smartRestoreState();
                    event.accepted = true;
                    return;
                }
            }

            if (!root.overviewVisible) return;

            const view = islandContainer.overviewView;
            if (event.key === Qt.Key_H) {
                if (view)
                    view.focusAdjacentWorkspace(0, -1);
                event.accepted = true;
            } else if (event.key === Qt.Key_J) {
                if (view)
                    view.focusAdjacentWorkspace(1, 0);
                event.accepted = true;
            } else if (event.key === Qt.Key_K) {
                if (view)
                    view.focusAdjacentWorkspace(-1, 0);
                event.accepted = true;
            } else if (event.key === Qt.Key_L) {
                if (view)
                    view.focusAdjacentWorkspace(0, 1);
                event.accepted = true;
            } else if ((event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier)) || event.key === Qt.Key_Backtab) {
                if (root.hyprlandIntegration)
                    root.hyprlandIntegration.focusWorkspace("r-1");
                event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                if (root.hyprlandIntegration)
                    root.hyprlandIntegration.focusWorkspace("r+1");
                event.accepted = true;
            }
        }

        function handleConfiguredClickAction(actionName) {
            switch (actionName) {
            case "":
            case "none":
                return;
            case "toggleExpandedPlayer":
                if (islandState === "expanded") {
                    autoHideTimer.stop();
                    smartRestoreState();
                } else {
                    showExpandedPlayer(false);
                }
                return;
            case "openExpandedPlayer":
                showExpandedPlayer(false);
                return;
            case "closeExpandedPlayer":
                if (islandState === "expanded")
                    smartRestoreState();
                return;
            case "toggleNotificationCenter":
                if (islandState === "notification_center")
                    smartRestoreState();
                else
                    showNotificationCenter();
                return;
            case "openNotificationCenter":
                showNotificationCenter();
                return;
            case "closeNotificationCenter":
                if (islandState === "notification_center")
                    smartRestoreState();
                return;
            case "toggleControlCenter":
                if (islandState === "control_center")
                    smartRestoreState();
                else
                    showControlCenter();
                return;
            case "openControlCenter":
                showControlCenter();
                return;
            case "closeControlCenter":
                if (islandState === "control_center")
                    smartRestoreState();
                return;
            case "toggleOverview":
                root.toggleOverviewEverywhere();
                return;
            case "openOverview":
                root.openOverviewEverywhere();
                return;
            case "closeOverview":
                root.closeOverviewEverywhere();
                return;
            case "toggleLyrics":
                if (restingState === "lyrics")
                    showTimeCapsule();
                else
                    showLyricsCapsule();
                return;
            case "showLyrics":
                showLyricsCapsule();
                return;
            case "showTime":
                showTimeCapsule();
                return;
            case "restoreRestingCapsule":
                smartRestoreState();
                return;
            case "toggleClipboard":
                if (islandState === "clipboard") smartRestoreState();
                else showClipboard();
                return;
            case "openClipboard":
                showClipboard();
                return;
            case "closeClipboard":
                if (islandState === "clipboard") smartRestoreState();
                return;
            case "toggleWeather":
                if (islandState === "weather") smartRestoreState();
                else showWeather();
                return;
            case "openWeather":
                showWeather();
                return;
            case "closeWeather":
                if (islandState === "weather") smartRestoreState();
                return;
            case "toggleCalendar":
                if (islandState === "calendar") smartRestoreState();
                else showCalendar();
                return;
            case "openCalendar":
                showCalendar();
                return;
            case "closeCalendar":
                if (islandState === "calendar") smartRestoreState();
                return;
            case "toggleFileShelf":
                if (islandState === "file_shelf") smartRestoreState();
                else showFileShelf(true);
                return;
            case "openFileShelf":
                showFileShelf(true);
                return;
            case "closeFileShelf":
                if (islandState === "file_shelf") smartRestoreState();
                return;
            default:
            }
        }

        function clamp01(value) {
            return Math.max(0, Math.min(1, value));
        }

        function normalizeRestingState(nextState) {
            if (nextState === "lyrics") return "lyrics";
            if (nextState === "custom" && hasCustomLeftItems) return "custom";
            return "normal";
        }

        function restingStateProgress(nextState) {
            switch (normalizeRestingState(nextState)) {
            case "custom":
                return -1;
            case "lyrics":
                return 1;
            default:
                return 0;
            }
        }

        function restingStateSide(nextState) {
            switch (normalizeRestingState(nextState)) {
            case "custom":
                return "left";
            case "lyrics":
                return "right";
            default:
                return "none";
            }
        }

        function swipeRestProgressForState() {
            switch (islandState) {
            case "custom":
                return -1;
            case "lyrics":
                return 1;
            default:
                return 0;
            }
        }

        function currentTransientOriginSide() {
            switch (islandState) {
            case "custom":
                return "left";
            case "lyrics":
                return "right";
            case "long_capsule":
                return workspaceOriginSide;
            case "split":
                return splitOriginSide;
            default:
                return "none";
            }
        }

        function setOsdProgress(nextProgress, animate) {
            osdProgressAnimationReset.stop();
            osdProgressAnimationEnabled = animate;
            osdProgress = nextProgress;
            if (!animate) osdProgressAnimationReset.restart();
        }

        function abortSideTransientMode() {
            sideTransientRestoreTimer.stop();
            workspaceOriginSide = "none";
            splitOriginSide = "none";
        }

        function clearTransientCapsule() {
            setOsdProgress(-1.0, false);
            osdCustomText = "";
            notificationAppName = "";
            notificationSummary = "";
            notificationBody = "";
            notificationExpanded = false;
            bluetoothExpandedDevice = null;
        }

        function cleanNotificationText(text) {
            return String(text === undefined || text === null ? "" : text)
                .replace(/<[^>]*>/g, " ")
                .replace(/&nbsp;/g, " ")
                .replace(/&amp;/g, "&")
                .replace(/&quot;/g, "\"")
                .replace(/&lt;/g, "<")
                .replace(/&gt;/g, ">")
                .replace(/\s+/g, " ")
                .trim();
        }

        function prepareRestingCapsuleGeometry() {
            if (restingState === "custom")
                syncCustomCapsuleWidth();
            if (restingState === "lyrics")
                syncLyricsCapsuleWidth();
        }

        function applyRestingVisuals() {
            prepareRestingCapsuleGeometry();
            swipeTransitionProgress = restingStateProgress(restingState);
        }

        function sideSwipeRestProgressForProgress(progressValue) {
            if (progressValue <= -0.5) return -1;
            if (progressValue >= 0.5) return 1;
            return 0;
        }

        function sideSwipeRestWidthForProgress(progressValue) {
            if (progressValue <= -0.5) return customCapsuleWidth;
            if (progressValue >= 0.5) return lyricsCapsuleWidth;
            return userConfig.islandWidth;
        }

        function customSideSwipeDragDistance() {
            const view = customSwipeLoader.item;
            if (view && view.dragDistance > 0) return view.dragDistance;
            return Math.max(userConfig.islandWidth, customCapsuleWidth + 4);
        }

        function lyricsSideSwipeDragDistance() {
            const view = lyricsSwipeLoader.item;
            if (view && view.dragDistance > 0) return view.dragDistance;
            return Math.max(userConfig.islandWidth, lyricsCapsuleWidth + 2);
        }

        function sideSwipeDragDistanceForDirection(direction) {
            if (direction === "left") return customSideSwipeDragDistance();
            if (direction === "right") return lyricsSideSwipeDragDistance();
            return userConfig.islandWidth;
        }

        function advanceSideSwipeProgress(currentProgress, deltaX) {
            const minProgress = -1;
            let nextProgress = Math.max(minProgress, Math.min(1, currentProgress));
            let remainingDelta = deltaX;

            if (remainingDelta > 0) {
                if (nextProgress < 0) {
                    const leftDistance = Math.max(1, sideSwipeDragDistanceForDirection("left"));
                    const progressToCenter = Math.min(-nextProgress, remainingDelta / leftDistance);
                    nextProgress += progressToCenter;
                    remainingDelta -= progressToCenter * leftDistance;
                }

                if (remainingDelta > 0 && nextProgress < 1) {
                    const rightDistance = Math.max(1, sideSwipeDragDistanceForDirection("right"));
                    nextProgress = Math.min(1, nextProgress + remainingDelta / rightDistance);
                }
            } else if (remainingDelta < 0) {
                if (nextProgress > 0) {
                    const rightDistance = Math.max(1, sideSwipeDragDistanceForDirection("right"));
                    const progressToCenter = Math.min(nextProgress, -remainingDelta / rightDistance);
                    nextProgress -= progressToCenter;
                    remainingDelta += progressToCenter * rightDistance;
                }

                if (remainingDelta < 0 && nextProgress > minProgress) {
                    const leftDistance = Math.max(1, sideSwipeDragDistanceForDirection("left"));
                    nextProgress = Math.max(minProgress, nextProgress + remainingDelta / leftDistance);
                }
            }

            return Math.max(minProgress, Math.min(1, nextProgress));
        }

        function resolveSideSwipeSettle(startProgress, finalProgress) {
            let settleAction = "";
            let settleProgress = sideSwipeRestProgressForProgress(startProgress);
            let settleWidth = sideSwipeRestWidthForProgress(startProgress);

            if (finalProgress >= 0.56) {
                settleAction = "lyrics";
                settleProgress = 1;
                settleWidth = lyricsCapsuleWidth;
            } else if (hasCustomLeftItems && finalProgress <= -0.56) {
                settleAction = "custom";
                settleProgress = -1;
                settleWidth = customCapsuleWidth;
            } else if (startProgress <= -0.5) {
                if (finalProgress >= -0.44) {
                    settleAction = "time";
                    settleProgress = 0;
                    settleWidth = userConfig.islandWidth;
                }
            } else if (startProgress >= 0.5) {
                if (finalProgress <= 0.44) {
                    settleAction = "time";
                    settleProgress = 0;
                    settleWidth = userConfig.islandWidth;
                }
            } else {
                settleAction = "time";
                settleProgress = 0;
                settleWidth = userConfig.islandWidth;
            }

            return {
                action: settleAction,
                progress: settleProgress,
                width: settleWidth
            };
        }

        function beginSideSwipeSettle(targetWidth) {
            sideSwipeSettling = true;
            mainCapsule.displayedWidth = targetWidth;
            sideSwipeSettleReset.restart();
        }

        function cancelSideSwipeSettle() {
            sideSwipeSettleReset.stop();
            sideSwipeSettling = false;
        }

        function finishSideSwipeSettle() {
            sideSwipeSettling = false;
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
        }

        function restartAutoHideTimer(duration) {
            autoHideTimer.interval = duration === undefined ? defaultAutoHideInterval : duration;
            autoHideTimer.restart();
        }

        function stopAutoHideTimer() {
            autoHideTimer.stop();
            autoHideTimer.interval = defaultAutoHideInterval;
        }

        function requestExpandedPlayerKeyboardFocus() {
            const shouldGrabFocus = !expandedPlayerKeyboardFocusRequested;
            expandedPlayerKeyboardFocusRequested = true;
            if (shouldGrabFocus)
                expandedPlayerFocusTimer.restart();
        }

        function releaseExpandedPlayerKeyboardFocus() {
            expandedPlayerKeyboardFocusRequested = false;
        }

        function clampTimerInput(value, minValue, maxValue) {
            const parsed = parseInt(value, 10);
            if (isNaN(parsed)) return minValue;
            return Math.max(minValue, Math.min(maxValue, parsed));
        }

        function syncTimerDuration(hours, minutes) {
            cancelTimerCompletionAnimation();
            timerSelectedHours = clampTimerInput(hours, 0, 23);
            timerSelectedMinutes = clampTimerInput(minutes, 0, 59);
            timerTotalSeconds = timerSelectedHours * 3600 + timerSelectedMinutes * 60;
            timerRemainingSeconds = 0;
            timerRunning = false;
            timerActive = false;
        }

        function toggleTimer(hours, minutes) {
            if (timerCompletionAnimating)
                cancelTimerCompletionAnimation();

            if (timerRunning) {
                timerRunning = false;
                return;
            }

            if (!timerActive || timerRemainingSeconds <= 0) {
                syncTimerDuration(hours, minutes);
                timerRemainingSeconds = timerTotalSeconds;
                timerActive = timerRemainingSeconds > 0;
            }

            if (timerRemainingSeconds > 0)
                timerRunning = true;
        }

        function resetTimer() {
            cancelTimerCompletionAnimation();
            timerRemainingSeconds = 0;
            timerRunning = false;
            timerActive = false;
        }

        function startTimerCompletionAnimation() {
            timerCompletionPulse = 0;
            timerCompletionFlash = 0;
            timerCompletionAnimating = true;
        }

        function cancelTimerCompletionAnimation() {
            timerCompletionAnimating = false;
            timerCompletionPulse = 0;
            timerCompletionFlash = 0;
        }

        function showExpandedTimerPage() {
            openTimerPageWhenExpanded = true;
            showExpandedPlayer(false);
            if (expandedPlayerLoader.item && expandedPlayerLoader.item.openTimerPage) {
                expandedPlayerLoader.item.openTimerPage();
                openTimerPageWhenExpanded = false;
            }
        }

        function showTransientCapsule(icon, progress, customText) {
            if (progress === undefined)    progress = -1.0;
            if (customText === undefined)  customText = "";

            if (root.autoHideSuppressesTransientReveal) return;
            if (blocksTransientSplit) return;

            const nextProgress = progress >= 0 ? progress : -1.0;
            const animateProgress = islandState === "split" && osdProgress >= 0 && nextProgress >= 0;
            const animateFromSide = currentTransientOriginSide();

            abortSideTransientMode();
            splitIcon = icon;
            osdCustomText = customText;
            setOsdProgress(nextProgress, animateProgress);
            splitOriginSide = animateFromSide;
            islandState = "split";
            swipeTransitionProgress = 0;
            restartAutoHideTimer();
        }

        function showNotificationCapsule(appName, summary, body) {
            const isDndActive = (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.dnd)
                || (typeof CarbonCore.notificationService !== "undefined" && CarbonCore.notificationService.dnd)
                || (root.shellRootController && (root.shellRootController.focusEnabled || root.shellRootController.tideFocusEnabled));

            const cleanedAppName = cleanNotificationText(appName);
            const cleanedSummary = cleanNotificationText(summary);
            const cleanedBody = cleanNotificationText(body);
            const resolvedSummary = cleanedSummary !== ""
                ? cleanedSummary
                : (cleanedBody !== "" ? cleanedBody : "New notification");

            // Store in notification history
            if (notificationHistoryModel) {
                notificationHistoryModel.insert(0, {
                    appName: cleanedAppName !== "" ? cleanedAppName : "Notification",
                    summary: resolvedSummary,
                    body: cleanedSummary !== "" ? cleanedBody : "",
                    timestamp: new Date()
                });
                if (notificationHistoryModel.count > 50)
                    notificationHistoryModel.remove(50, notificationHistoryModel.count - 50);
            }

            if (userConfig && userConfig.islandNotificationsEnabled === false) return;
            if (isDndActive || root.overviewVisible || islandState === "control_center"
                    || islandState === "expanded" || islandState === "file_shelf"
                    || islandState === "clipboard" || islandState === "weather"
                    || islandState === "calendar") return;

            abortSideTransientMode();
            clearTransientCapsule();
            notificationAppName = cleanedAppName !== "" ? cleanedAppName : "Notification";
            notificationSummary = resolvedSummary;
            notificationBody = cleanedSummary !== "" ? cleanedBody : "";
            notificationExpanded = false;
            islandState = "notification";
            restartAutoHideTimer(notificationAutoHideInterval);
        }

        function toggleNotificationExpansionIfNeeded() {
            if (islandState !== "notification" || !notificationLoader.item || !notificationLoader.item.hasOverflowContent)
                return false;

            if (notificationExpanded) {
                smartRestoreState();
                return true;
            }

            notificationExpanded = true;
            stopAutoHideTimer();
            return true;
        }

        function suppressCapsuleClick(cancelPreparedOverview) {
            if (cancelPreparedOverview === undefined) cancelPreparedOverview = false;
            if (cancelPreparedOverview && capsuleMouseArea.preparedOverviewOnPress) {
                root.cancelPreparedOverviewEverywhere();
                capsuleMouseArea.preparedOverviewOnPress = false;
            }
            capsuleMouseArea.suppressNextClick = true;
            swipeSuppressReset.restart();
        }

        function restoreRestingCapsule(forceImmediate) {
            if (forceImmediate === undefined) forceImmediate = false;
            const normalizedRestingState = normalizeRestingState(restingState);
            const targetSide = restingStateSide(normalizedRestingState);
            const shouldAnimateToSide = targetSide !== "none"
                && ((islandState === "long_capsule" && workspaceOriginSide === targetSide)
                    || (islandState === "split" && splitOriginSide === targetSide));

            if (!forceImmediate && shouldAnimateToSide) {
                expandedByPlayerAutoOpen = false;
                prepareRestingCapsuleGeometry();
                swipeTransitionProgress = restingStateProgress(normalizedRestingState);
                stopAutoHideTimer();
                sideTransientRestoreTimer.restart();
                return;
            }

            abortSideTransientMode();
            prepareRestingCapsuleGeometry();
            islandState = normalizedRestingState;
            clearTransientCapsule();
            applyRestingVisuals();
            expandedByPlayerAutoOpen = false;
            stopAutoHideTimer();
        }

        function setRestingState(nextState) {
            restingState = normalizeRestingState(nextState);
        }

        function smartRestoreState() {
            restoreRestingCapsule();
        }

        function showRestingCapsule(nextState) {
            setRestingState(nextState);
            restoreRestingCapsule();
            stopAutoHideTimer();
        }

        function showExpandedPlayer(autoOpened) {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "expanded";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            expandedByPlayerAutoOpen = autoOpened;
            if (autoOpened) restartAutoHideTimer();
            else stopAutoHideTimer();
        }

        function showBluetoothExpanded(device) {
            if (!device || root.overviewVisible || islandState === "control_center"
                    || islandState === "notification" || islandState === "file_shelf")
                return;

            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            bluetoothExpandedDevice = device;
            islandState = "bluetooth_expanded";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            expandedByPlayerAutoOpen = false;
            restartAutoHideTimer(bluetoothExpandedAutoHideInterval);
        }

        function showControlCenter() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "control_center";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showNotificationCenter() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "notification_center";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }


        function showWallpaperPicker() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "wallpaper_picker";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showApplicationLauncher() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "application_launcher";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showFileShelf(manual) {
            if (manual === undefined) manual = true;
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            fileShelfOpenedManually = !!manual;
            islandState = "file_shelf";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showClipboard() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "clipboard";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showWeather() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "weather";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showCalendar() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "calendar";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showCustomCapsule() {
            if (!hasCustomLeftItems) {
                showTimeCapsule();
                return;
            }

            systemState.refreshMissingValues();
            showRestingCapsule("custom");
        }

        function showLyricsCapsule() {
            showRestingCapsule("lyrics");
        }

        function showTimeCapsule() {
            showRestingCapsule("normal");
        }

        function showWorkspaceCapsule(wsId) {
            currentWs = wsId;
            if (root.autoHideSuppressesTransientReveal) return;
            if (islandState === "control_center" || islandState === "notification") return;
            const animateFromSide = currentTransientOriginSide();
            clearTransientCapsule();
            sideTransientRestoreTimer.stop();
            workspaceOriginSide = animateFromSide;
            splitOriginSide = "none";
            islandState = "long_capsule";
            swipeTransitionProgress = 0;
            restartAutoHideTimer();
        }

        Timer { id: autoHideTimer; interval: islandContainer.defaultAutoHideInterval; onTriggered: islandContainer.smartRestoreState() }
        Timer {
            id: islandTimerTick
            interval: 1000
            repeat: true
            running: islandContainer.timerRunning
            onTriggered: {
                const nextRemainingSeconds = Math.max(0, islandContainer.timerRemainingSeconds - 1);
                if (nextRemainingSeconds <= 0) {
                    islandContainer.startTimerCompletionAnimation();
                    islandContainer.timerRemainingSeconds = 0;
                    islandContainer.timerRunning = false;
                    islandContainer.timerActive = false;
                } else {
                    islandContainer.timerRemainingSeconds = nextRemainingSeconds;
                }
            }
        }
        Timer {
            id: osdProgressAnimationReset
            interval: 0
            onTriggered: islandContainer.osdProgressAnimationEnabled = true
        }
        Timer {
            id: sideTransientRestoreTimer
            interval: islandContainer.swipeAnimationDuration
            onTriggered: {
                islandContainer.workspaceOriginSide = "none";
                islandContainer.splitOriginSide = "none";
                islandContainer.prepareRestingCapsuleGeometry();
                islandContainer.islandState = islandContainer.normalizeRestingState(islandContainer.restingState);
                islandContainer.clearTransientCapsule();
                islandContainer.applyRestingVisuals();
                islandContainer.expandedByPlayerAutoOpen = false;
            }
        }
        Timer {
            id: sideSwipeSettleReset
            interval: mainCapsule.morphDuration
            onTriggered: islandContainer.finishSideSwipeSettle()
        }
        Timer {
            id: hoverExpandDelayTimer
            interval: 350
            repeat: false
            onTriggered: {
                if (!capsuleMouseArea.containsMouse) return;
                if (!root.hoverExpandEnabled) return;

                const current = islandContainer.islandState;
                const target = root.configuredHoverExpandAction === 2 ? "control_center" : "expanded";
                if (current === target) return;
                if (current !== "normal" && current !== "custom" && current !== "lyrics")
                    return;

                islandContainer.hoverExpandedActive = true;
                if (root.configuredHoverExpandAction === 2)
                    islandContainer.showControlCenter();
                else
                    islandContainer.showExpandedPlayer(false);
            }
        }
        Timer {
            id: hoverCollapseDelayTimer
            interval: 250
            repeat: false
            onTriggered: {
                if (capsuleMouseArea.containsMouse) return;
                if (!islandContainer.hoverExpandedActive) return;
                islandContainer.hoverExpandedActive = false;
                islandContainer.smartRestoreState();
            }
        }

        function syncCustomCapsuleWidth() {
            const view = customSwipeLoader.item;
            if (!view) return;
            customCapsuleWidth = Math.max(220, Math.min(root.width - 48, view.preferredWidth));
        }

        function syncLyricsCapsuleWidth() {
            const view = lyricsSwipeLoader.item;
            if (!view) return;
            lyricsCapsuleWidth = Math.max(220, Math.min(root.width - 48, view.preferredWidth));
        }

        onCurrentTrackChanged: {
            if (userConfig.disableAutoExpandOnTrackChange) return;
            if (currentTrack !== ""
                    && islandState !== "control_center"
                    && islandState !== "notification"
                    && islandState !== "bluetooth_expanded"
                    && islandState !== "file_shelf") {
                if (root.autoHideSuppressesTransientReveal) return;
                if (islandState === "expanded" && !expandedByPlayerAutoOpen) return;
                showExpandedPlayer(true);
            }
        }

        // --- UI 渲染：灵动岛主干 ---
        Rectangle {
            id: mainCapsule
            z: 5
            property var notchRoot: mainCapsule
            property bool dragActive: false
            property bool isUploading: false
            property int morphDuration: root.overviewVisible ? 200 : 400
            readonly property bool notificationHistorySurface: islandContainer.islandState === "notification_center"
            readonly property bool glassSurfaceActive: !root.isNotchMode && !root.overviewContentVisible && (root.shellBlurEnabled || (userConfig && userConfig.islandBlurEnabled))
            property real outlineWidth: (root.overviewContentVisible || notificationHistorySurface || mainCapsule.dragActive || mainCapsule.isUploading || islandContainer.timerCompletionAnimating || mainCapsule.glassSurfaceActive) ? 1 : ((!root.isNotchMode && !CarbonCore.theme.isDark) ? 1 : 0)
            property color outlineColor: root.overviewContentVisible
                ? root.overviewCapsuleBorderColor
                : (mainCapsule.isUploading
                    ? "#f5b86e"
                    : (mainCapsule.dragActive
                        ? "#8ee8a8"
                        : (notificationHistorySurface
                            ? "#1affffff"
                            : (mainCapsule.glassSurfaceActive
                                ? CarbonCore.styleTokens.surfaceBorder
                                : (!CarbonCore.theme.isDark ? CarbonCore.theme.outline : CarbonCore.styleTokens.clearBlack)))))
            property real displayedWidth: baseTargetWidth
            readonly property real baseTargetWidth: {
                if (root.overviewVisible) return root.overviewCapsuleWidth;
                if (sideTransientRestoreTimer.running) {
                    if (islandContainer.restingState === "lyrics"
                            && ((islandContainer.islandState === "split" && islandContainer.splitOriginSide === "right")
                                || (islandContainer.islandState === "long_capsule" && islandContainer.workspaceOriginSide === "right"))) {
                        return islandContainer.lyricsCapsuleWidth;
                    }

                    if (islandContainer.restingState === "custom"
                            && ((islandContainer.islandState === "split" && islandContainer.splitOriginSide === "left")
                                || (islandContainer.islandState === "long_capsule" && islandContainer.workspaceOriginSide === "left"))) {
                        return islandContainer.customCapsuleWidth;
                    }
                }

                switch (islandContainer.islandState) {
                case "split":
                    return islandContainer.splitCapsuleWidth;
                case "long_capsule":
                    return 220;
                case "custom":
                    return islandContainer.customCapsuleWidth;
                case "lyrics":
                    return islandContainer.lyricsCapsuleWidth;
                case "control_center":
                    return 440;
                case "notification_center":
                    return 440;
                case "wallpaper_picker":
                case "application_launcher":
                    return 1100;
                case "file_shelf":
                    return Math.min(root.width - 32, 1100);
                case "clipboard":
                case "weather":
                case "calendar":
                    return 440;
                case "expanded":
                case "bluetooth_expanded":
                    return 410;
                case "notification":
                    if (!notificationLoader.item) return 272;
                    return Math.max(
                        notificationLoader.item.minimumWidth,
                        Math.min(root.width - 48, notificationLoader.item.maximumWidth, notificationLoader.item.preferredWidth)
                    );
                default:
                    return root.effectiveIslandWidth;
                }
            }
            readonly property real targetHeight: {
                if (mainCapsule.dragActive || mainCapsule.isUploading) return 48;
                if (root.overviewVisible) return root.overviewCapsuleHeight;

                switch (islandContainer.islandState) {
                case "control_center":
                    return controlCenterLoader.item && controlCenterLoader.item.powerViewActive
                        ? 150
                        : (280 + (controlCenterLoader.item ? controlCenterLoader.item.controlCenterExtraHeight : 0));
                case "notification_center":
                    return notificationCenterLoader.item ? notificationCenterLoader.item.contentHeight : 280;
                case "clipboard":
                    return clipboardLoader.item && clipboardLoader.item.imgFullPreview ? 400 : 350;
                case "weather":
                    return 316;
                case "calendar":
                    return 336;
                case "wallpaper_picker":
                case "application_launcher":
                case "file_shelf":
                    return 260;
                case "expanded":
                case "bluetooth_expanded":
                    return 165;
                case "notification":
                    return notificationLoader.item
                        ? Math.max(56, notificationLoader.item.preferredHeight)
                        : 56;
                default:
                    return root.effectiveIslandHeight;
                }
            }
            readonly property real targetRadius: {
                if (root.overviewVisible) return root.overviewCapsuleRadius;

                switch (islandContainer.islandState) {
                case "control_center":
                    return 34;
                case "notification_center":
                    return 34;
                case "wallpaper_picker":
                case "application_launcher":
                case "file_shelf":
                case "clipboard":
                case "weather":
                case "calendar":
                    return 34;
                case "expanded":
                case "bluetooth_expanded":
                    return 40;
                case "notification":
                    return islandContainer.notificationExpanded ? 28 : mainCapsule.targetHeight / 2;
                default:
                    return root.effectiveIslandHeight / 2;
                }
            }
            function sideSwipeWidthForProgress(progressValue) {
                if (progressValue < 0)
                    return root.effectiveIslandWidth + (islandContainer.customCapsuleWidth - root.effectiveIslandWidth)
                        * islandContainer.clamp01(-progressValue);
                if (progressValue > 0)
                    return root.effectiveIslandWidth + (islandContainer.lyricsCapsuleWidth - root.effectiveIslandWidth)
                        * islandContainer.clamp01(progressValue);
                return root.effectiveIslandWidth;
            }
            readonly property real sideSwipePreviewWidth: mainCapsule.sideSwipeWidthForProgress(
                islandContainer.swipeTransitionProgress
            )
            readonly property color baseCapsuleColor: root.overviewContentVisible
                ? root.overviewCapsuleColor
                : root.baseCapsuleColor
            color: root.isNotchMode ? "transparent" : mainCapsule.baseCapsuleColor
            y: root.isAttachedBottom
                ? Math.round(root.height - targetHeight - root.effectiveTopMargin + (1 - root.autoHideProgress) * (targetHeight + root.effectiveTopMargin + 8))
                : Math.round(root.effectiveTopMargin
                    - (1 - root.autoHideProgress) * (targetHeight + root.effectiveTopMargin + 8))
            x: Math.round(((parent && parent.width > 0) ? parent.width : root.width) * userConfig.islandPositionX / 100 - width / 2)
            clip: true
            width: Math.round(displayedWidth)
            height: Math.round(targetHeight)
            radius: targetRadius
            opacity: root.autoHideProgress
            scale: 0.96 + root.autoHideProgress * 0.04
            transformOrigin: root.isAttachedBottom ? Item.Bottom : Item.Top
            layer.enabled: false

            onBaseTargetWidthChanged: {
                if (!capsuleMouseArea.sideSwipeInteractive && !islandContainer.sideSwipeSettling)
                    displayedWidth = baseTargetWidth;
            }

            Behavior on displayedWidth  {
                NumberAnimation {
                    duration: capsuleMouseArea.sideSwipeInteractive ? 0 : mainCapsule.morphDuration
                    easing.type: Easing.OutQuint
                }
            }
            Behavior on height {
                enabled: !(controlCenterLoader.item && controlCenterLoader.item.batteryDrawerMoving)

                NumberAnimation {
                    duration: mainCapsule.morphDuration
                    easing.type: Easing.OutQuint
                }
            }
            Behavior on radius { NumberAnimation { duration: mainCapsule.morphDuration; easing.type: Easing.OutQuint } }
            Behavior on color { ColorAnimation { duration: 280; easing.type: Easing.InOutQuad } }
            Behavior on outlineWidth { NumberAnimation { duration: 260; easing.type: Easing.InOutQuad } }
            Behavior on outlineColor { ColorAnimation { duration: 260; easing.type: Easing.InOutQuad } }
            border.width: root.isNotchMode ? 0 : outlineWidth
            border.color: root.isNotchMode ? "transparent" : outlineColor

            // Notch background: top corners outside clip (square), bottom corners rounded in lockstep with mainCapsule.radius
            Rectangle {
                id: notchBackground
                visible: root.isNotchMode
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.top: parent.top
                anchors.topMargin: root.isAttachedBottom ? 0 : -mainCapsule.radius
                anchors.bottomMargin: root.isAttachedBottom ? -mainCapsule.radius : 0
                radius: mainCapsule.radius
                color: mainCapsule.baseCapsuleColor
                z: -0.5
                border.width: (mainCapsule.dragActive || mainCapsule.isUploading) ? 2 : 0
                border.color: mainCapsule.isUploading ? "#f5b86e" : (mainCapsule.dragActive ? "#8ee8a8" : "transparent")

                Behavior on border.width { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                Behavior on border.color { ColorAnimation { duration: 200; easing.type: Easing.OutQuad } }
                Behavior on color { ColorAnimation { duration: 280; easing.type: Easing.InOutQuad } }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: Math.max(parent.radius - 1, 0)
                color: CarbonCore.styleTokens.transparent
                border.width: 1
                border.color: CarbonCore.styleTokens.overviewInnerBorder
                opacity: root.overviewContentVisible ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: root.overviewContentVisible ? 260 : 140
                        easing.type: Easing.InOutQuad
                    }
                }
            }

            Rectangle {
                id: capsuleGlassSpecular
                anchors.fill: parent
                anchors.margins: 1
                radius: Math.max(parent.radius - 1, 0)
                visible: mainCapsule.glassSurfaceActive
                z: 0
                gradient: Gradient {
                    GradientStop { position: 0; color: "#0cffffff" }
                    GradientStop { position: 0.45; color: "#02ffffff" }
                    GradientStop { position: 1; color: "#04000000" }
                }
            }

            Component {
                id: compDropUploadProc
                Process {
                    id: uploadProc
                    running: false
                    command: []
                    stdout: StdioCollector { id: uploadStdout; waitForEnd: true }
                    onExited: (exitCode) => {
                        let out = uploadStdout.text ? uploadStdout.text.trim() : "";
                        let url = "";
                        try {
                            let lines = out.split("\n");
                            for (let i = lines.length - 1; i >= 0; i--) {
                                let l = lines[i].trim();
                                if (!l) continue;
                                try {
                                    let msg = JSON.parse(l);
                                    if (msg && msg.url) { url = msg.url; break; }
                                } catch(e) {}
                                if (l.startsWith("http://") || l.startsWith("https://")) { url = l; break; }
                            }
                        } catch(e) {}
                        if (url && url.length > 0) Quickshell.execDetached(["wl-copy", url]);
                        mainCapsule.isUploading = false;
                        uploadProc.destroy();
                    }
                }
            }

            DropArea {
                id: mainCapsuleDropArea
                anchors.fill: parent
                z: 10
                onEntered: (drag) => { if (drag.hasUrls) { drag.accept(Qt.CopyAction); mainCapsule.dragActive = true; } }
                onPositionChanged: (drag) => { if (drag.hasUrls) drag.accept(Qt.CopyAction); }
                onExited: { mainCapsule.dragActive = false; }
                onDropped: (drop) => {
                    mainCapsule.dragActive = false;
                    if (!drop.hasUrls || drop.urls.length === 0) return;
                    drop.acceptProposedAction();
                    if (islandContainer.fileShelfLayerVisible) {
                        CarbonCore.fileShelf.addUrls(drop.urls);
                        return;
                    }
                    let rawUrl = drop.urls[0].toString();
                    let cleanPath = decodeURIComponent(rawUrl.replace(/^file:\/\//, ""));
                    if (!cleanPath || cleanPath.length === 0) return;
                    mainCapsule.isUploading = true;
                    let dropBin = Quickshell.env("CARBON_DROP_ENGINE") || ((Quickshell.env("HOME") || "") + "/.local/bin/carbon-drop-engine");
                    let p = compDropUploadProc.createObject(mainCapsule, { "command": [dropBin, "Buzzheavier (10GB+)", cleanPath] });
                    if (p) p.running = true; else mainCapsule.isUploading = false;
                }
            }

            MouseArea {
                id: capsuleMouseArea
                anchors.fill: parent
                z: 1
                cursorShape: Qt.PointingHandCursor
                enabled: !root.overviewVisible && twoFingerTouchArea.touchPoints.length < 2
                acceptedButtons: root.dynamicIslandAcceptedButtons
                preventStealing: true
                hoverEnabled: root.hoverExpandEnabled || root.autoHideEnabled
                property real swipeStartX: 0
                property real swipeStartY: 0
                property real swipeStartProgress: 0
                property real swipeLastX: 0
                readonly property real sideSwipeVerticalTolerance: 24
                property bool swipeArmed: false
                property bool swipeMoved: false
                property bool sideSwipeInteractive: false
                property bool suppressNextClick: false
                property bool preparedOverviewOnPress: false

                Timer {
                    id: swipeSuppressReset
                    interval: 180
                    repeat: false
                    onTriggered: capsuleMouseArea.suppressNextClick = false
                }

                onEntered: {
                    if (root.autoHideEnabled) {
                        root.autoHidePointerInside = true;
                        root.showAutoHiddenIsland();
                    }
                    if (root.hoverExpandEnabled) {
                        hoverCollapseDelayTimer.stop();
                        hoverExpandDelayTimer.restart();
                    }
                }

                onExited: {
                    if (root.autoHideEnabled) {
                        root.autoHidePointerInside = false;
                        root.scheduleAutoHide();
                    }
                    if (root.hoverExpandEnabled)
                        hoverCollapseDelayTimer.restart();
                }

                onPressed: (mouse) => {
                    const mappedPoint = capsuleMouseArea.mapToItem(islandContainer, mouse.x, mouse.y);
                    swipeStartX = mappedPoint.x;
                    swipeStartY = mappedPoint.y;
                    islandContainer.cancelSideSwipeSettle();
                    swipeArmed = mouse.button === Qt.LeftButton
                        && islandContainer.canShowSideSwipe;
                    swipeStartProgress = islandContainer.swipeTransitionProgress;
                    swipeLastX = mappedPoint.x;
                    swipeMoved = false;
                    sideSwipeInteractive = swipeArmed;
                    islandContainer.swipeTransitionProgress = swipeStartProgress;

                    let pressedAction = "";
                    if (mouse.button === userConfig.mouseButton(userConfig.dynamicIslandPrimaryButton) || mouse.button === Qt.LeftButton) {
                        pressedAction = userConfig.dynamicIslandPrimaryAction || "toggleControlCenter";
                    } else if (mouse.button === userConfig.mouseButton(userConfig.dynamicIslandSecondaryButton) || mouse.button === Qt.RightButton) {
                        pressedAction = userConfig.dynamicIslandSecondaryAction || "toggleExpandedPlayer";
                    } else if (mouse.button === userConfig.mouseButton(userConfig.dynamicIslandMiddleButton)) {
                        pressedAction = userConfig.dynamicIslandMiddleAction || "none";
                    }

                    preparedOverviewOnPress = pressedAction === "openOverview"
                        || (pressedAction === "toggleOverview" && root.overviewPhase === "closed");
                    if (preparedOverviewOnPress)
                        root.prepareOverviewEverywhere();
                }

                onPositionChanged: (mouse) => {
                    if (!pressed || !swipeArmed || suppressNextClick || twoFingerTouchArea.touchPoints.length >= 2) return;

                    const mappedPoint = capsuleMouseArea.mapToItem(islandContainer, mouse.x, mouse.y);
                    const deltaX = mappedPoint.x - swipeLastX;
                    const deltaY = Math.abs(mappedPoint.y - swipeStartY);
                    const adjustedDeltaX = deltaY < sideSwipeVerticalTolerance ? deltaX : 0;
                    const nextProgress = islandContainer.advanceSideSwipeProgress(
                        islandContainer.swipeTransitionProgress,
                        adjustedDeltaX
                    );

                    swipeMoved = swipeMoved || Math.abs(nextProgress - swipeStartProgress) > 0.03 || deltaY > 6;
                    swipeLastX = mappedPoint.x;
                    islandContainer.swipeTransitionProgress = nextProgress;
                    mainCapsule.displayedWidth = mainCapsule.sideSwipePreviewWidth;
                }

                onReleased: {
                    if (swipeMoved) {
                        if (preparedOverviewOnPress)
                            root.cancelPreparedOverviewEverywhere();
                        preparedOverviewOnPress = false;
                        suppressNextClick = true;
                        swipeSuppressReset.restart();
                    }
                    let settleResult = {
                        action: "",
                        progress: islandContainer.sideSwipeRestProgressForProgress(swipeStartProgress),
                        width: islandContainer.sideSwipeRestWidthForProgress(swipeStartProgress)
                    };

                    if (swipeArmed)
                        settleResult = islandContainer.resolveSideSwipeSettle(
                            swipeStartProgress,
                            islandContainer.swipeTransitionProgress
                        );

                    sideSwipeInteractive = false;

                    if (swipeArmed)
                        islandContainer.beginSideSwipeSettle(settleResult.width);
                    else
                        mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;

                    if (swipeArmed) {
                        switch (settleResult.action) {
                        case "time":
                            islandContainer.showTimeCapsule();
                            break;
                        case "custom":
                            islandContainer.showCustomCapsule();
                            break;
                        case "lyrics":
                            islandContainer.showLyricsCapsule();
                            break;
                        default:
                            islandContainer.swipeTransitionProgress = settleResult.progress;
                        }
                    } else {
                        islandContainer.swipeTransitionProgress = settleResult.progress;
                    }
                    swipeArmed = false;
                    swipeMoved = false;
                }

                onCanceled: {
                    if (preparedOverviewOnPress)
                        root.cancelPreparedOverviewEverywhere();
                    swipeArmed = false;
                    swipeMoved = false;
                    sideSwipeInteractive = false;
                    suppressNextClick = false;
                    preparedOverviewOnPress = false;
                    swipeSuppressReset.stop();
                    mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
                    islandContainer.swipeTransitionProgress = islandContainer.swipeRestProgressForState();
                }

                onClicked: (mouse) => {
                    islandContainer.hoverExpandedActive = false;
                    hoverExpandDelayTimer.stop();
                    hoverCollapseDelayTimer.stop();

                    if (suppressNextClick) {
                        swipeSuppressReset.stop();
                        suppressNextClick = false;
                        preparedOverviewOnPress = false;
                        return;
                    }

                    if (mouse.button === userConfig.mouseButton(userConfig.dynamicIslandPrimaryButton) || mouse.button === Qt.LeftButton) {
                        if (islandContainer.toggleNotificationExpansionIfNeeded()) {
                            if (preparedOverviewOnPress)
                                root.cancelPreparedOverviewEverywhere();
                            preparedOverviewOnPress = false;
                            return;
                        }

                        preparedOverviewOnPress = false;
                        islandContainer.handleConfiguredClickAction(userConfig.dynamicIslandPrimaryAction || "toggleControlCenter");
                        return;
                    }

                    if (mouse.button === userConfig.mouseButton(userConfig.dynamicIslandSecondaryButton) || mouse.button === Qt.RightButton) {
                        preparedOverviewOnPress = false;
                        islandContainer.handleConfiguredClickAction(userConfig.dynamicIslandSecondaryAction || "toggleExpandedPlayer");
                        return;
                    }

                    if (mouse.button === userConfig.mouseButton(userConfig.dynamicIslandMiddleButton)) {
                        preparedOverviewOnPress = false;
                        islandContainer.handleConfiguredClickAction(userConfig.dynamicIslandMiddleAction || "none");
                    }
                }
            }

            MultiPointTouchArea {
                id: twoFingerTouchArea
                anchors.fill: parent
                z: 0
                enabled: !root.overviewVisible
                mouseEnabled: false
                minimumTouchPoints: 2
                maximumTouchPoints: 2

                property real swipeStartX: 0
                property real swipeStartProgress: 0
                property bool swipeMoved: false

                onPressed: (touchPoints) => {
                    const centerPoint = islandContainer.mapFromItem(twoFingerTouchArea, 
                        (touchPoints[0].x + touchPoints[1].x) / 2,
                        (touchPoints[0].y + touchPoints[1].y) / 2);
                    swipeStartX = centerPoint.x;
                    swipeStartProgress = islandContainer.swipeTransitionProgress;
                    swipeMoved = false;
                    islandContainer.cancelSideSwipeSettle();
                }

                onUpdated: (touchPoints) => {
                    const centerPoint = islandContainer.mapFromItem(twoFingerTouchArea, 
                        (touchPoints[0].x + touchPoints[1].x) / 2,
                        (touchPoints[0].y + touchPoints[1].y) / 2);
                    
                    const deltaX = centerPoint.x - swipeStartX;
                    const nextProgress = islandContainer.advanceSideSwipeProgress(
                        swipeStartProgress,
                        deltaX
                    );

                    if (Math.abs(nextProgress - swipeStartProgress) > 0.03) {
                        swipeMoved = true;
                    }

                    islandContainer.swipeTransitionProgress = nextProgress;
                    mainCapsule.displayedWidth = mainCapsule.sideSwipePreviewWidth;
                }

                onReleased: {
                    if (swipeMoved) {
                        const settleResult = islandContainer.resolveSideSwipeSettle(
                            swipeStartProgress,
                            islandContainer.swipeTransitionProgress
                        );

                        islandContainer.beginSideSwipeSettle(settleResult.width);

                        switch (settleResult.action) {
                        case "time":
                            islandContainer.showTimeCapsule();
                            break;
                        case "custom":
                            islandContainer.showCustomCapsule();
                            break;
                        case "lyrics":
                            islandContainer.showLyricsCapsule();
                            break;
                        default:
                            islandContainer.swipeTransitionProgress = settleResult.progress;
                        }
                    } else {
                        islandContainer.swipeTransitionProgress = islandContainer.sideSwipeRestProgressForProgress(swipeStartProgress);
                    }
                    swipeMoved = false;
                }
            }



            Item {
                id: restingClockBox
                anchors.fill: parent
                visible: !root.overviewVisible
                    && islandContainer.islandState === "normal"
                    && !lyricsSwipeLoader.active
                    && !customSwipeLoader.active
                    && Math.abs(islandContainer.swipeTransitionProgress) < 0.001

                Text {
                    id: restingClockText
                    anchors.centerIn: parent
                    width: Math.max(0, parent.width - 12)
                    text: timeObj.currentTime
                    color: CarbonCore.theme.fg
                    font.pixelSize: parent.height > 0 && parent.height <= 26 ? Math.max(10, CarbonCore.theme.fontPx(11)) : CarbonCore.userConfig.titleFontSize
                    font.family: root.timeFontFamily
                    font.weight: Font.DemiBold
                    font.letterSpacing: -0.25
                    font.hintingPreference: Font.PreferFullHinting
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                }

                Loader {
                    id: restingRecLoader
                    active: restingClockBox.visible && islandContainer.screenRecordingActive
                    asynchronous: false
                    visible: active
                    x: Math.max(4, (parent.width - restingClockText.paintedWidth) / 2 - 12 - width)
                    anchors.verticalCenter: parent.verticalCenter
                    source: active ? "RecordingIndicator.qml" : ""
                    onLoaded: item.active = Qt.binding(() => islandContainer.screenRecordingActive)
                }
            }

            Loader {
                id: datePreviewSwipeLoader
                anchors.fill: parent
                active: !root.overviewVisible
                    && !islandContainer.hasCustomLeftItems
                    && (islandContainer.islandState === "normal" || islandContainer.islandState === "custom")
                    && islandContainer.swipeTransitionProgress < -0.001
                asynchronous: false
                visible: active
                source: active ? "TideSwipeDatePreviewLayer.qml" : ""
                onLoaded: {
                    item.leadingText = Qt.binding(() => timeObj.currentDateLabel);
                    item.trailingText = Qt.binding(() => timeObj.currentTime);
                    item.transitionProgress = Qt.binding(() => Math.max(0, -islandContainer.swipeTransitionProgress));
                    item.textPixelSize = Qt.binding(() => root.titleFontSize);
                    item.showCondition = true;
                }
            }

            Loader {
                id: customSwipeLoader
                anchors.fill: parent
                active: islandContainer.customSwipeVisible
                asynchronous: false
                visible: active
                source: active ? "TideSwipeCustomInfoLayer.qml" : ""
                onLoaded: {
                    item.items = Qt.binding(() => islandContainer.customLeftItems);
                    item.cavaLevels = Qt.binding(() => islandContainer.cavaLevels);
                    item.timeText = Qt.binding(() => timeObj.currentTime);
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.heroFontFamily);
                    item.timeFontFamily = Qt.binding(() => root.heroFontFamily);
                    item.textPixelSize = Qt.binding(() => root.bodyFontSize);
                    item.iconPixelSize = Qt.binding(() => root.iconFontSize);
                    item.minimumWidth = 220;
                    item.maximumWidth = Qt.binding(() => Math.max(220, root.width - 48));
                    item.transitionProgress = Qt.binding(() => islandContainer.swipeTransitionProgress);
                    item.recordingActive = Qt.binding(() => islandContainer.screenRecordingActive);
                    item.showSecondaryText = Qt.binding(() => islandContainer.workspaceOriginSide !== "left" && islandContainer.splitOriginSide !== "left");
                    item.showCondition = Qt.binding(() => mainCapsule.height <= (root.effectiveIslandHeight + 10));
                    item.preferredWidthChanged.connect(() => islandContainer.syncCustomCapsuleWidth());
                    islandContainer.syncCustomCapsuleWidth();
                }
            }

            Loader {
                id: lyricsSwipeLoader
                anchors.fill: parent
                active: islandContainer.lyricsSwipeVisible
                asynchronous: false
                visible: active
                source: active ? "TideSwipeLyricsLayer.qml" : ""
                onLoaded: {
                    item.lyricText = Qt.binding(() => islandContainer.lyricsDisplayText);
                    item.currentArtUrl = Qt.binding(() => islandContainer.currentArtUrl);
                    item.cavaLevels = Qt.binding(() => islandContainer.cavaLevels);
                    item.timeText = Qt.binding(() => timeObj.currentTime);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.timeFontFamily = Qt.binding(() => root.timeFontFamily);
                    item.textPixelSize = Qt.binding(() => root.bodyFontSize);
                    item.minimumWidth = 220;
                    item.maximumWidth = Qt.binding(() => Math.max(220, root.width - 48));
                    item.transitionProgress = Qt.binding(() => islandContainer.rightSwipeProgress);
                    item.recordingActive = Qt.binding(() => islandContainer.screenRecordingActive);
                    item.showSecondaryText = Qt.binding(() => islandContainer.workspaceOriginSide !== "right" && islandContainer.splitOriginSide !== "right");
                    item.showCondition = Qt.binding(() => mainCapsule.height <= (root.effectiveIslandHeight + 10));
                    item.preferredWidthChanged.connect(() => islandContainer.syncLyricsCapsuleWidth());
                    islandContainer.syncLyricsCapsuleWidth();
                }
            }

            Loader {
                id: splitIconLoader
                anchors.fill: parent
                active: !root.overviewVisible && islandContainer.splitShowsIconOnly
                asynchronous: false
                visible: active
                source: active ? "TideSplitIconLayer.qml" : ""
                onLoaded: {
                    item.iconText = Qt.binding(() => islandContainer.splitIcon);
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.transitionProgress = Qt.binding(() => islandContainer.swipeTransitionProgress);
                    item.slideDirection = Qt.binding(() => islandContainer.splitOriginSide);
                    item.showCondition = true;
                }
            }

            Loader {
                id: osdLayerLoader
                anchors.fill: parent
                active: !root.overviewVisible && islandContainer.splitUsesExtendedLayout
                asynchronous: false
                visible: active
                source: active ? "TideOsdLayer.qml" : ""
                onLoaded: {
                    item.iconText = Qt.binding(() => islandContainer.splitIcon);
                    item.progress = Qt.binding(() => islandContainer.osdProgress);
                    item.customText = Qt.binding(() => islandContainer.osdCustomText);
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.heroFontFamily = Qt.binding(() => root.heroFontFamily);
                    item.transitionProgress = Qt.binding(() => islandContainer.swipeTransitionProgress);
                    item.slideDirection = Qt.binding(() => islandContainer.splitOriginSide);
                    item.showCondition = true;
                }
            }

            Loader {
                id: workspaceLayerLoader
                anchors.fill: parent
                active: !root.overviewVisible
                    && islandContainer.islandState === "long_capsule"
                    && (islandContainer.workspaceOriginSide !== "none"
                        || Math.abs(islandContainer.swipeTransitionProgress) < 0.001)
                asynchronous: false
                visible: active
                source: active ? "TideWorkspaceLayer.qml" : ""
                onLoaded: {
                    item.workspaceId = Qt.binding(() => islandContainer.currentWs);
                    item.displayText = Qt.binding(() => "Workspace " + islandContainer.currentWs);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.textPixelSize = Qt.binding(() => root.bodyFontSize);
                    item.animateVisibility = Qt.binding(() => islandContainer.restingState === "normal");
                    item.transitionProgress = Qt.binding(() => islandContainer.swipeTransitionProgress);
                    item.showCondition = true;
                    item.slideDirection = Qt.binding(() => islandContainer.workspaceOriginSide);
                }
            }

            Loader {
                id: expandedPlayerLoader
                anchors.fill: parent
                z: 2
                active: islandContainer.expandedLayerVisible
                asynchronous: false
                visible: active
                source: active ? "TideExpandedPlayer.qml" : ""
                onActiveChanged: if (!active) CarbonCore.scheduleGc()
                onLoaded: {
                    item.currentArtUrl = Qt.binding(() => islandContainer.currentArtUrl);
                    item.currentTrack = Qt.binding(() => islandContainer.currentTrack);
                    item.currentArtist = Qt.binding(() => islandContainer.currentArtist);
                    item.timePlayed = Qt.binding(() => islandContainer.timePlayed);
                    item.timeTotal = Qt.binding(() => islandContainer.timeTotal);
                    item.trackProgress = Qt.binding(() => islandContainer.trackProgress);
                    item.activePlayer = Qt.binding(() => islandContainer.activePlayer);
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.timerSelectedHours = Qt.binding(() => islandContainer.timerSelectedHours);
                    item.timerSelectedMinutes = Qt.binding(() => islandContainer.timerSelectedMinutes);
                    item.timerTotalSeconds = Qt.binding(() => islandContainer.timerTotalSeconds);
                    item.timerRemainingSeconds = Qt.binding(() => islandContainer.timerRemainingSeconds);
                    item.timerRunning = Qt.binding(() => islandContainer.timerRunning);
                    item.timerActive = Qt.binding(() => islandContainer.timerActive);
                    item.showCondition = Qt.binding(() => islandContainer.expandedLayerVisible);
                    item.controlPressed.connect(() => islandContainer.suppressCapsuleClick());
                    item.backgroundClicked.connect(() => islandContainer.smartRestoreState());
                    item.closeRequested.connect(() => islandContainer.smartRestoreState());
                    item.keyboardFocusRequested.connect(() => islandContainer.requestExpandedPlayerKeyboardFocus());
                    item.keyboardFocusReleased.connect(() => islandContainer.releaseExpandedPlayerKeyboardFocus());
                    item.previousRequested.connect(() => mediaController.previous());
                    item.timerToggleRequested.connect((hours, minutes) => islandContainer.toggleTimer(hours, minutes));
                    item.timerResetRequested.connect(() => islandContainer.resetTimer());
                    item.timerDurationRequested.connect((hours, minutes) => { if (!islandContainer.timerActive) islandContainer.syncTimerDuration(hours, minutes); });
                    if (islandContainer.openTimerPageWhenExpanded && item.openTimerPage) {
                        item.openTimerPage();
                        islandContainer.openTimerPageWhenExpanded = false;
                    }
                    root.focusExpandedPlayer();
                }
            }

            Loader {
                id: bluetoothExpandedLoader
                anchors.fill: parent
                active: islandContainer.bluetoothExpandedLayerVisible
                asynchronous: false
                visible: active
                source: active ? "TideBluetoothExpandedLayer.qml" : ""
                onLoaded: {
                    item.device = Qt.binding(() => islandContainer.bluetoothExpandedDevice);
                    item.volumeLevel = Qt.binding(() => islandContainer.currentVolume);
                    item.iconText = "";
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.showCondition = Qt.binding(() => islandContainer.bluetoothExpandedLayerVisible);
                }
            }

            Loader {
                id: notificationLoader
                anchors.fill: parent
                active: islandContainer.notificationLayerVisible
                asynchronous: false
                visible: active
                source: active ? "TideNotificationLayer.qml" : ""
                onLoaded: {
                    item.appName = Qt.binding(() => islandContainer.notificationAppName);
                    item.summary = Qt.binding(() => islandContainer.notificationSummary);
                    item.body = Qt.binding(() => islandContainer.notificationBody);
                    item.expanded = Qt.binding(() => islandContainer.notificationExpanded);
                    item.toggleButton = Qt.binding(() => userConfig.mouseButton(userConfig.dynamicIslandPrimaryButton));
                    item.iconText = Qt.binding(() => root.notificationStatusIcon);
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.heroFontFamily = Qt.binding(() => root.heroFontFamily);
                    item.showCondition = true;
                    item.expansionToggleRequested.connect(() => {
                        islandContainer.suppressCapsuleClick(true);
                        islandContainer.toggleNotificationExpansionIfNeeded();
                    });
                }
            }

            Loader {
                id: controlCenterLoader
                anchors.fill: parent
                z: 2
                active: islandContainer.controlCenterLayerVisible || root.anyConnectivityDetailMounted
                asynchronous: false
                visible: active
                source: active ? "TideControlCenter.qml" : ""
                onActiveChanged: if (!active) CarbonCore.scheduleGc()
                onLoaded: {
                    item.shellRootController = Qt.binding(() => root.shellRootController);
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.heroFontFamily = Qt.binding(() => root.heroFontFamily);
                    item.sliderIntroDelay = Qt.binding(() => mainCapsule.morphDuration);
                    item.currentTime = Qt.binding(() => timeObj.currentTime);
                    item.currentDateLabel = Qt.binding(() => timeObj.currentDateLabel);
                    item.batteryCapacity = Qt.binding(() => islandContainer.batteryCapacity);
                    item.isCharging = Qt.binding(() => islandContainer.isCharging);
                    item.volumeLevel = Qt.binding(() => islandContainer.currentVolume);
                    item.brightnessLevel = Qt.binding(() => islandContainer.currentBrightness);
                    item.currentWorkspace = Qt.binding(() => islandContainer.currentWs);
                    item.currentTrack = Qt.binding(() => islandContainer.currentTrack);
                    item.currentArtist = Qt.binding(() => islandContainer.currentArtist);
                    item.focusEnabled = Qt.binding(() => (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.dnd !== undefined) ? CarbonCore.theme.dnd : (root.shellRootController && root.shellRootController.focusEnabled !== undefined ? root.shellRootController.focusEnabled : false));
                    item.nightLightEnabled = Qt.binding(() => (root.shellRootController && root.shellRootController.nightLightEnabled !== undefined) ? root.shellRootController.nightLightEnabled : false);
                    item.showCondition = Qt.binding(() => islandContainer.controlCenterLayerVisible);
                    item.notificationModel = Qt.binding(() => islandContainer.notificationHistoryModel);
                    item.openNotificationCenterRequested.connect(() => islandContainer.showNotificationCenter());
                    item.focusModeChanged.connect((enabled) => {
                        if (root.shellRootController && root.shellRootController.focusEnabled !== undefined) root.shellRootController.focusEnabled = enabled;
                        if (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.dnd !== undefined) CarbonCore.theme.dnd = enabled;
                        if (typeof CarbonCore.notificationService !== "undefined" && CarbonCore.notificationService.dnd !== undefined) CarbonCore.notificationService.dnd = enabled;
                    });
                    item.nightLightModeChanged.connect((enabled) => {
                        if (root.shellRootController && root.shellRootController.nightLightEnabled !== undefined) root.shellRootController.nightLightEnabled = enabled;
                    });
                    item.requestNotification.connect((appName, summary, body) => islandContainer.showNotificationCapsule(appName, summary, body));
                    item.connectivityPanelRequested.connect((kind, open) => root.setConnectivityDetailVisible(kind, open));
                    item.weatherService = Qt.binding(() => root.weatherService);
                    item.weatherRequested.connect(() => islandContainer.showWeather());
                    item.calendarRequested.connect(() => islandContainer.showCalendar());
                    item.clipboardRequested.connect(() => islandContainer.showClipboard());
                    item.fileShelfRequested.connect(() => islandContainer.showFileShelf(true));
                }
            }

            Loader {
                id: notificationCenterLoader
                anchors.fill: parent
                z: 2
                active: islandContainer.notificationCenterLayerVisible
                asynchronous: false
                visible: active
                source: active ? "TideNotificationCenter.qml" : ""
                onActiveChanged: if (!active) CarbonCore.scheduleGc()
                onLoaded: {
                    item.notificationModel = Qt.binding(() => islandContainer.notificationHistoryModel);
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.heroFontFamily = Qt.binding(() => root.heroFontFamily);
                    item.closeRequested.connect(() => islandContainer.smartRestoreState());
                    item.clearAllRequested.connect(() => islandContainer.notificationHistoryModel.clear());
                    islandContainer.forceActiveFocus();
                }
            }

            Loader {
                id: wallpaperPickerLoader
                anchors.fill: parent
                z: 2
                active: islandContainer.wallpaperPickerLayerVisible
                asynchronous: false
                visible: islandContainer.wallpaperPickerLayerVisible
                source: active ? "TideWallpaperPicker.qml" : ""
                onActiveChanged: if (!active) CarbonCore.scheduleGc()
                onLoaded: {
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.activeWallpaper = Qt.binding(() => root.wallpaperPickerActiveWallpaper);
                    item.showCondition = Qt.binding(() => islandContainer.wallpaperPickerLayerVisible);
                    item.wallpaperApplied.connect((filePath) => { root.wallpaperPickerActiveWallpaper = filePath; root.applyWallpaperGlobally(filePath); });
                    item.wallpaperApplySucceeded.connect((filePath) => root.handleWallpaperApplySucceeded(filePath));
                    item.closeRequested.connect(() => islandContainer.smartRestoreState());
                    root.focusWallpaperPicker();
                }
            }

            Loader {
                id: applicationLauncherLoader
                anchors.fill: parent
                z: 2
                active: islandContainer.applicationLauncherLayerVisible
                asynchronous: false
                visible: islandContainer.applicationLauncherLayerVisible
                source: active ? "TideLauncher.qml" : ""
                onActiveChanged: if (!active) CarbonCore.scheduleGc()
                onLoaded: {
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.showCondition = Qt.binding(() => islandContainer.applicationLauncherLayerVisible);
                    item.closeRequested.connect(() => islandContainer.smartRestoreState());
                    root.focusApplicationLauncher();
                }
            }

            Loader {
                id: fileShelfLoader
                anchors.fill: parent
                z: 2
                active: islandContainer.fileShelfLayerVisible
                asynchronous: false
                visible: islandContainer.fileShelfLayerVisible
                source: active ? "TideFileShelfLayer.qml" : ""
                onActiveChanged: if (!active) CarbonCore.scheduleGc()
                onLoaded: {
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.showCondition = Qt.binding(() => islandContainer.fileShelfLayerVisible);
                    item.dropPreviewOnly = Qt.binding(() => !islandContainer.fileShelfOpenedManually);
                    item.closeRequested.connect(() => islandContainer.smartRestoreState());
                    if (islandContainer.fileShelfOpenedManually)
                        root.focusFileShelf();
                }
            }

            Loader {
                id: clipboardLoader
                anchors.fill: parent
                z: 2
                active: islandContainer.clipboardLayerVisible
                asynchronous: false
                visible: islandContainer.clipboardLayerVisible
                source: active ? "TideClipboardLayer.qml" : ""
                onActiveChanged: if (!active) CarbonCore.scheduleGc()
                onLoaded: {
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.showCondition = Qt.binding(() => islandContainer.clipboardLayerVisible);
                    item.closeRequested.connect(() => islandContainer.smartRestoreState());
                    root.focusClipboard();
                }
            }

            Loader {
                id: weatherLoader
                anchors.fill: parent
                z: 2
                active: islandContainer.weatherLayerVisible
                asynchronous: false
                visible: islandContainer.weatherLayerVisible
                source: active ? "TideWeatherLayer.qml" : ""
                onActiveChanged: if (!active) CarbonCore.scheduleGc()
                onLoaded: {
                    item.weatherService = Qt.binding(() => root.weatherService);
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.heroFontFamily = Qt.binding(() => root.heroFontFamily);
                    item.showCondition = Qt.binding(() => islandContainer.weatherLayerVisible);
                    item.closeRequested.connect(() => islandContainer.smartRestoreState());
                }
            }

            Loader {
                id: calendarLoader
                anchors.fill: parent
                z: 2
                active: islandContainer.calendarLayerVisible
                asynchronous: false
                visible: islandContainer.calendarLayerVisible
                source: active ? "TideCalendarLayer.qml" : ""
                onActiveChanged: if (!active) CarbonCore.scheduleGc()
                onLoaded: {
                    item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.heroFontFamily = Qt.binding(() => root.heroFontFamily);
                    item.showCondition = Qt.binding(() => islandContainer.calendarLayerVisible);
                    item.closeRequested.connect(() => islandContainer.smartRestoreState());
                }
            }

            Loader {
                id: overviewLoader
                anchors.fill: parent
                active: root.overviewLoaderActive
                asynchronous: false
                visible: root.overviewContentVisible
                source: active ? "TideOverview.qml" : ""
                onActiveChanged: if (!active) CarbonCore.scheduleGc()
                onLoaded: {
                    item.screen = Qt.binding(() => root.screen);
                    item.showCondition = Qt.binding(() => root.overviewVisible);
                    item.previewsEnabled = Qt.binding(() => root.overviewContentVisible);
                    item.textFontFamily = Qt.binding(() => root.textFontFamily);
                    item.heroFontFamily = Qt.binding(() => root.heroFontFamily);
                    item.wallpaperPath = Qt.binding(() => root.overviewWallpaperSource);
                    item.windowCornerRadius = Qt.binding(() => root.overviewWindowCornerRadius);
                    item.closeRequested.connect(() => root.closeOverviewEverywhere());
                    if (root.overviewPreparing) {
                        root.beginOverviewOpening();
                        root.focusOverview();
                    }
                }
                onStatusChanged: {
                    if (status === Loader.Ready && root.overviewPreparing) {
                        root.beginOverviewOpening();
                        root.focusOverview();
                    }
                }
            }

        }

        // Left Ear Fillet for Notch Mode (1:1 cached antialiased Canvas texture)
        Canvas {
            id: leftNotchEar
            visible: root.isNotchMode && root.notchEarRadius > 0 && root.autoHideProgress > 0
            x: Math.round(mainCapsule.x - width)
            y: mainCapsule.y
            width: Math.round(root.notchEarRadius)
            height: Math.round(root.notchEarRadius)
            z: mainCapsule.z
            opacity: mainCapsule.opacity
            smooth: true
            antialiasing: true
            property color fillColor: root.baseCapsuleColor
            property bool attachedBottom: root.isAttachedBottom
            onFillColorChanged: requestPaint()
            onAttachedBottomChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var w = width, h = height;
                if (w <= 0 || h <= 0) return;
                ctx.clearRect(0, 0, w, h);
                if (attachedBottom) {
                    ctx.translate(0, h);
                    ctx.scale(1, -1);
                }
                ctx.fillStyle = fillColor;
                ctx.beginPath();
                ctx.moveTo(0, 0);
                ctx.lineTo(w, 0);
                ctx.lineTo(w, h);
                ctx.arc(0, h, w, 0, -Math.PI / 2, true);
                ctx.closePath();
                ctx.fill();
            }
        }

        // Right Ear Fillet for Notch Mode (1:1 cached antialiased Canvas texture)
        Canvas {
            id: rightNotchEar
            visible: root.isNotchMode && root.notchEarRadius > 0 && root.autoHideProgress > 0
            x: Math.round(mainCapsule.x + mainCapsule.width)
            y: mainCapsule.y
            width: Math.round(root.notchEarRadius)
            height: Math.round(root.notchEarRadius)
            z: mainCapsule.z
            opacity: mainCapsule.opacity
            smooth: true
            antialiasing: true
            property color fillColor: root.baseCapsuleColor
            property bool attachedBottom: root.isAttachedBottom
            onFillColorChanged: requestPaint()
            onAttachedBottomChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                var w = width, h = height;
                if (w <= 0 || h <= 0) return;
                ctx.clearRect(0, 0, w, h);
                if (attachedBottom) {
                    ctx.translate(0, h);
                    ctx.scale(1, -1);
                }
                ctx.fillStyle = fillColor;
                ctx.beginPath();
                ctx.moveTo(w, 0);
                ctx.lineTo(0, 0);
                ctx.lineTo(0, h);
                ctx.arc(w, h, w, Math.PI, -Math.PI / 2, false);
                ctx.closePath();
                ctx.fill();
            }
        }

        Loader {
            id: timerBubbleLoader
            anchors.fill: parent
            z: 6
            active: islandContainer.timerBubbleMounted
            asynchronous: false
            visible: active
            source: active ? "TideTimerBubble.qml" : ""
            onLoaded: {
                item.ownerRoot = root;
                item.ownerIsland = islandContainer;
                item.mainCapsule = mainCapsule;
                item.unloaded.connect(() => { if (!islandContainer.timerBubbleWanted) islandContainer.timerBubbleMounted = false; });
            }
        }

        Loader {
            id: wifiConnectivityDetailLoader
            anchors.fill: parent
            z: 3
            active: root.wifiConnectivityDetailMounted
            asynchronous: false
            visible: active
            source: active ? "TideConnectivityDetailShell.qml" : ""
            onLoaded: {
                item.open = Qt.binding(() => root.wifiConnectivityDetailOpen);
                item.mounted = Qt.binding(() => root.wifiConnectivityDetailMounted);
                item.rightSide = false;
                item.panelKind = "wifi";
                item.provider = Qt.binding(() => controlCenterLoader.item);
                item.mainCapsule = mainCapsule;
                item.availableWidth = Qt.binding(() => root.width);
                item.detailWidth = Qt.binding(() => root.connectivityDetailWidth);
                item.detailHeight = Qt.binding(() => root.connectivityDetailHeight);
                item.detailGap = Qt.binding(() => root.connectivityDetailGap);
                item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                item.textFontFamily = Qt.binding(() => root.textFontFamily);
                item.heroFontFamily = Qt.binding(() => root.heroFontFamily);
                item.revealProgress = 0;
                if (root.wifiConnectivityDetailOpen) item.startPanelAnimation(true);
            }
        }

        Loader {
            id: bluetoothConnectivityDetailLoader
            anchors.fill: parent
            z: 3
            active: root.bluetoothConnectivityDetailMounted
            asynchronous: false
            visible: active
            source: active ? "TideConnectivityDetailShell.qml" : ""
            onLoaded: {
                item.open = Qt.binding(() => root.bluetoothConnectivityDetailOpen);
                item.mounted = Qt.binding(() => root.bluetoothConnectivityDetailMounted);
                item.rightSide = true;
                item.panelKind = "bluetooth";
                item.provider = Qt.binding(() => controlCenterLoader.item);
                item.mainCapsule = mainCapsule;
                item.availableWidth = Qt.binding(() => root.width);
                item.detailWidth = Qt.binding(() => root.connectivityDetailWidth);
                item.detailHeight = Qt.binding(() => root.connectivityDetailHeight);
                item.detailGap = Qt.binding(() => root.connectivityDetailGap);
                item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                item.textFontFamily = Qt.binding(() => root.textFontFamily);
                item.heroFontFamily = Qt.binding(() => root.heroFontFamily);
                item.revealProgress = 0;
                if (root.bluetoothConnectivityDetailOpen) item.startPanelAnimation(true);
            }
        }

        Loader {
            id: powerConnectivityDetailLoader
            anchors.fill: parent
            z: 3
            active: root.powerConnectivityDetailMounted
            asynchronous: false
            visible: active
            source: active ? "TideConnectivityDetailShell.qml" : ""
            onLoaded: {
                item.open = Qt.binding(() => root.powerConnectivityDetailOpen);
                item.mounted = Qt.binding(() => root.powerConnectivityDetailMounted);
                item.rightSide = true;
                item.panelKind = "power";
                item.provider = Qt.binding(() => controlCenterLoader.item);
                item.mainCapsule = mainCapsule;
                item.availableWidth = Qt.binding(() => root.width);
                item.detailWidth = 260;
                item.detailHeight = 88;
                item.detailGap = Qt.binding(() => root.connectivityDetailGap);
                item.iconFontFamily = Qt.binding(() => root.iconFontFamily);
                item.textFontFamily = Qt.binding(() => root.textFontFamily);
                item.heroFontFamily = Qt.binding(() => root.heroFontFamily);
                item.revealProgress = 0;
                if (root.powerConnectivityDetailOpen) item.startPanelAnimation(true);
            }
        }

        Rectangle {
            id: fileShelfBubble
            readonly property bool bubbleVisible: islandContainer.fileShelfBubbleWanted
            readonly property real bubbleGap: 10
            readonly property real leftCandidateX: Math.round(mainCapsule.x - width - bubbleGap)
            readonly property real rightCandidateX: Math.round(mainCapsule.x + mainCapsule.width + bubbleGap)
            readonly property bool placeRight: leftCandidateX < 12
            x: placeRight ? Math.min(root.width - width - 12, rightCandidateX) : leftCandidateX
            y: Math.round(mainCapsule.y + (mainCapsule.height - height) / 2)
            width: 36
            height: 36
            radius: 18
            z: 6
            visible: bubbleVisible && root.autoHideProgress > 0.01
            opacity: visible ? root.autoHideProgress : 0
            scale: fileShelfBubbleMouse.containsMouse || fileShelfBubbleDrop.containsDrag ? 1.06 : 1.0
            color: root.baseCapsuleColor
            border.width: 1
            border.color: fileShelfBubbleDrop.containsDrag
                ? "#8ee8a8"
                : CarbonCore.styleTokens.surfaceBorder

            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

            Row {
                anchors.centerIn: parent
                spacing: 2

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰉋"
                    font.family: root.iconFontFamily
                    font.pixelSize: 13
                    color: CarbonCore.styleTokens.accent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(CarbonCore.fileShelf.count)
                    font.family: root.textFontFamily
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    color: CarbonCore.styleTokens.textPrimary
                }
            }

            DropArea {
                id: fileShelfBubbleDrop
                anchors.fill: parent
                onEntered: (drag) => { if (drag.hasUrls) drag.accept(Qt.CopyAction); }
                onDropped: (drop) => {
                    if (!drop.hasUrls || drop.urls.length === 0) return;
                    drop.acceptProposedAction();
                    CarbonCore.fileShelf.addUrls(drop.urls);
                    islandContainer.showFileShelf(true);
                }
            }

            MouseArea {
                id: fileShelfBubbleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleFileShelfWindow()
            }
        }

        TideCalendarNoteShell {
            id: calendarNoteShell
            open: islandContainer.calendarLayerVisible
                && calendarLoader.item !== null
                && calendarLoader.item.noteOpen
            provider: calendarLoader.item
            mainCapsule: mainCapsule
            availableWidth: root.width
            textFontFamily: root.textFontFamily
            heroFontFamily: root.heroFontFamily
        }
    }

    MouseArea {
        id: autoHideRevealArea

        x: root.autoHideRevealX
        y: 0
        z: 20
        width: root.autoHideRevealWidth
        height: root.autoHideRevealHeight
        enabled: root.autoHideEnabled
        hoverEnabled: true
        acceptedButtons: Qt.NoButton

        onEntered: {
            root.autoHidePointerInside = true;
            root.showAutoHiddenIsland("edge");
        }

        onExited: {
            root.autoHidePointerInside = false;
            root.scheduleAutoHide();
        }
    }

    IslandRootGestureArea {
        anchors.fill: parent
        enabled: root.topGestureInputActive
        islandController: islandContainer
        capsule: mainCapsule
    }

    Component { id: compHyprlandWindowIntegration; HyprlandWindowIntegration {} }
    Component { id: compHyprlandWorkspaceTracker; HyprlandWorkspaceTracker {} }

    // === modules/tide/qml/island/BluetoothConnectionTracker.qml ===
    component BluetoothConnectionTracker: Item {
        id: root

        visible: false
        width: 0
        height: 0

        signal newConnection(var device)

        readonly property var adapter: Bluetooth.defaultAdapter
        readonly property var devices: adapter ? adapter.devices.values : []

        property string connectedSignature: ""
        property bool baselineReady: false
        property bool delayedSyncShowsConnection: false

        function scheduleSync(showNewConnection) {
            delayedSyncShowsConnection = delayedSyncShowsConnection || showNewConnection;
            delayedSyncTimer.restart();
        }

        function deviceText(value) {
            return String(value === undefined || value === null ? "" : value).trim();
        }

        function deviceName(device) {
            if (!device) return "Bluetooth device";

            const preferred = deviceText(device.deviceName);
            if (preferred.length > 0) return preferred;

            const alias = deviceText(device.name);
            if (alias.length > 0) return alias;

            const address = deviceText(device.address);
            return address.length > 0 ? address : "Bluetooth device";
        }

        function deviceKey(device) {
            if (!device) return "";

            const path = deviceText(device.dbusPath);
            if (path.length > 0) return path;

            const address = deviceText(device.address);
            if (address.length > 0) return address;

            return deviceName(device);
        }

        function connectedDevices() {
            const source = devices || [];
            const connected = [];

            for (let index = 0; index < source.length; index++) {
                const device = source[index];
                if (device && device.connected)
                    connected.push(device);
            }

            return connected;
        }

        function connectedDevicesSignature(sourceDevices) {
            const keys = [];

            for (let index = 0; index < sourceDevices.length; index++) {
                const key = deviceKey(sourceDevices[index]);
                if (key.length > 0)
                    keys.push(key);
            }

            keys.sort();
            return keys.join("\u001f");
        }

        function previousKeyMap() {
            const previousKeys = {};
            if (connectedSignature.length === 0)
                return previousKeys;

            const keys = connectedSignature.split("\u001f");
            for (let index = 0; index < keys.length; index++) {
                if (keys[index].length > 0)
                    previousKeys[keys[index]] = true;
            }

            return previousKeys;
        }

        function findNewDevice(sourceDevices) {
            const previousKeys = previousKeyMap();

            for (let index = 0; index < sourceDevices.length; index++) {
                const key = deviceKey(sourceDevices[index]);
                if (key.length > 0 && !previousKeys[key])
                    return sourceDevices[index];
            }

            return sourceDevices.length > 0 ? sourceDevices[0] : null;
        }

        function sync(showNewConnection) {
            const connected = connectedDevices();
            const nextSignature = connectedDevicesSignature(connected);

            if (!baselineReady || baselineTimer.running) {
                connectedSignature = nextSignature;
                return;
            }

            if (nextSignature === connectedSignature)
                return;

            const newDevice = findNewDevice(connected);
            connectedSignature = nextSignature;

            if (showNewConnection && newDevice && nextSignature.length > 0)
                root.newConnection(newDevice);
        }

        onAdapterChanged: {
            connectedSignature = "";
            baselineReady = false;
            baselineTimer.restart();
            sync(false);
        }

        onDevicesChanged: sync(true)

        Timer {
            id: baselineTimer

            interval: 1000
            repeat: false
            running: true

            onTriggered: {
                root.baselineReady = true;
                root.sync(false);
            }
        }

        Timer {
            id: delayedSyncTimer

            interval: 0
            repeat: false

            onTriggered: {
                const showNewConnection = root.delayedSyncShowsConnection;
                root.delayedSyncShowsConnection = false;
                root.sync(showNewConnection);
            }
        }

        Repeater {
            model: (root.adapter && root.adapter.enabled) ? root.devices : []

            delegate: Item {
                width: 0
                height: 0
                visible: false

                property var bluetoothDevice: modelData

                Component.onCompleted: root.sync(true)
                // Queue work on the long-lived tracker. A Qt.callLater closure made
                // by this delegate loses its QML context when the delegate dies.
                Component.onDestruction: root.scheduleSync(true)

                Connections {
                    target: bluetoothDevice
                    ignoreUnknownSignals: true

                    function onConnectedChanged() {
                        root.sync(true);
                    }
                }
            }
        }
    }
    // === modules/tide/qml/island/CompositorWorkspaceTracker.qml ===
    component CompositorWorkspaceTracker: Item {
        id: root

        visible: false
        width: 0
        height: 0

        property string compositor: "hyprland"
        property var hyprMonitor: null
        property string hyprMonitorName: ""
        property string outputName: ""
        property bool monitorFocused: false
        property int currentWorkspaceId: 1
        property bool niriStateReady: false

        signal workspaceSynced(int workspaceId)
        signal workspaceActivated(int workspaceId)

        readonly property int compositorRevision: CarbonCore.compositorBackend.revision

        onCompositorChanged: {
            niriStateReady = false;
            syncNiriWorkspace(false);
        }
        onOutputNameChanged: {
            niriStateReady = false;
            syncNiriWorkspace(false);
        }
        onCompositorRevisionChanged: syncNiriWorkspace(true)
        Component.onCompleted: syncNiriWorkspace(false)

        function syncNiriWorkspace(announceChange) {
            if (compositor !== "niri")
                return;

            const workspaceId = CarbonCore.compositorBackend.activeWorkspaceIndexForOutput(outputName);
            if (workspaceId < 1)
                return;

            const changed = niriStateReady && workspaceId !== currentWorkspaceId;
            currentWorkspaceId = workspaceId;
            niriStateReady = true;
            workspaceSynced(workspaceId);
            if (announceChange && changed && monitorFocused)
                workspaceActivated(workspaceId);
        }

        Loader {
            id: hyprlandTrackerLoader

            active: root.compositor !== "niri"
            asynchronous: false
            visible: false
            sourceComponent: active ? compHyprlandWorkspaceTracker : null
        }

        Binding {
            target: hyprlandTrackerLoader.item
            property: "hyprMonitor"
            value: root.hyprMonitor
            when: hyprlandTrackerLoader.item !== null
        }

        Binding {
            target: hyprlandTrackerLoader.item
            property: "monitorName"
            value: root.hyprMonitorName
            when: hyprlandTrackerLoader.item !== null
        }

        Binding {
            target: hyprlandTrackerLoader.item
            property: "monitorFocused"
            value: root.monitorFocused
            when: hyprlandTrackerLoader.item !== null
        }

        Connections {
            target: hyprlandTrackerLoader.item

            function onWorkspaceSynced(workspaceId) {
                root.currentWorkspaceId = workspaceId;
                root.workspaceSynced(workspaceId);
            }

            function onWorkspaceActivated(workspaceId) {
                root.currentWorkspaceId = workspaceId;
                root.workspaceActivated(workspaceId);
            }
        }
    }
    // === modules/tide/qml/island/HyprlandWindowIntegration.qml ===
    component HyprlandWindowIntegration: Item {
        id: root

        visible: false
        width: 0
        height: 0

        property var screenObject: null

        readonly property var monitor: screenObject
            ? Hyprland.monitorFor(screenObject)
            : Hyprland.focusedMonitor
        readonly property string monitorName: monitor && monitor.name ? String(monitor.name) : ""
        readonly property bool monitorFocused: monitor ? !!monitor.focused : false
        readonly property int workspaceId: monitor && monitor.activeWorkspace
            ? monitor.activeWorkspace.id
            : 1

        HyprlandDispatch {
            id: dispatch
        }

        function focusWorkspace(workspace) {
            return dispatch.focusWorkspace(workspace);
        }
    }
    // === modules/tide/qml/island/HyprlandWorkspaceTracker.qml ===
    component HyprlandWorkspaceTracker: Item {
        id: root

        visible: false
        width: 0
        height: 0

        property var hyprMonitor: null
        property string monitorName: ""
        property bool monitorFocused: false

        readonly property int monitorWorkspaceId: hyprMonitor && hyprMonitor.activeWorkspace
            ? hyprMonitor.activeWorkspace.id
            : 1
        property int currentWorkspaceId: monitorWorkspaceId > 0 ? monitorWorkspaceId : 1

        signal workspaceSynced(int workspaceId)
        signal workspaceActivated(int workspaceId)

        onMonitorWorkspaceIdChanged: syncWorkspaceState()
        Component.onCompleted: syncWorkspaceState()

        function normalizeWorkspaceId(rawValue) {
            const parsed = parseInt(String(rawValue === undefined || rawValue === null ? "" : rawValue), 10);
            return isNaN(parsed) ? -1 : parsed;
        }

        function syncWorkspaceState() {
            if (monitorWorkspaceId < 1)
                return;

            currentWorkspaceId = monitorWorkspaceId;
            workspaceSynced(monitorWorkspaceId);
        }

        function showWorkspaceForThisMonitor(workspaceId) {
            const targetWorkspaceId = normalizeWorkspaceId(workspaceId);
            if (targetWorkspaceId >= 1)
                workspaceActivated(targetWorkspaceId);
        }

        function handleWorkspaceEvent(event) {
            if (!event)
                return;
            if (monitorName === "")
                return;

            if (event.name === "workspacev2" || event.name === "workspace") {
                const args = event.parse(event.name === "workspacev2" ? 2 : 1);
                const targetWorkspaceId = normalizeWorkspaceId(args.length > 0 ? args[0] : "");
                if (targetWorkspaceId < 1)
                    return;

                Qt.callLater(() => {
                    const focusedWorkspace = Hyprland.focusedWorkspace;
                    if (!root.monitorFocused || !focusedWorkspace)
                        return;
                    if (focusedWorkspace.id !== targetWorkspaceId)
                        return;

                    root.showWorkspaceForThisMonitor(targetWorkspaceId);
                });
                return;
            }

            if (event.name === "focusedmonv2" || event.name === "focusedmon") {
                const args = event.parse(2);
                const targetMonitorName = args.length > 0 ? String(args[0]) : "";
                const targetWorkspaceId = normalizeWorkspaceId(args.length > 1 ? args[1] : "");
                if (targetWorkspaceId < 1)
                    return;
                if (monitorName !== "" && targetMonitorName !== monitorName)
                    return;

                showWorkspaceForThisMonitor(targetWorkspaceId);
            }
        }

        Connections {
            target: Hyprland

            function onRawEvent(event) {
                root.handleWorkspaceEvent(event);
            }
        }

        Connections {
            target: root.hyprMonitor

            function onActiveWorkspaceChanged() {
                root.syncWorkspaceState();
            }
        }
    }
    // === modules/tide/qml/island/IslandClock.qml ===
    component IslandClock: Item {
        id: root

        visible: false
        width: 0
        height: 0

        property string currentTime: "00:00"
        property string currentDateLabel: "Mon, Jan 01"
        property string clockFormat: "12"

        readonly property var monthNames: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        readonly property var dayNames: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

        function padTwoDigits(value) {
            return value < 10 ? "0" + value : String(value);
        }

        function formatDateLabel(now) {
            return dayNames[now.getDay()]
                + ", "
                + monthNames[now.getMonth()]
                + " "
                + padTwoDigits(now.getDate());
        }

        function updateClock() {
            const now = new Date();
            root.currentTime = Qt.formatTime(now, root.clockFormat === "24" ? "HH:mm" : "hh:mm ap");
            root.currentDateLabel = root.formatDateLabel(now);
        }

        onClockFormatChanged: updateClock()

        SystemClock {
            id: islandMinuteClock
            precision: SystemClock.Minutes
            onDateChanged: root.updateClock()
        }
        Component.onCompleted: root.updateClock()
    }
    // === modules/tide/qml/island/IslandMprisController.qml ===
    component IslandMprisController: Item {
        id: root

        visible: false
        width: 0
        height: 0

        property bool expanded: false
        property bool lyricsActive: expanded
        onLyricsActiveChanged: syncLyricsBackend()
        property string clientId: "island-mpris-default"
        property string registeredLyricsClientId: ""

        property string lastActivePlayerDbusName: ""
        property var playersList: Mpris.players.values !== undefined ? Mpris.players.values : Mpris.players
        property var activePlayer: resolveActivePlayer()

        readonly property string lyricsLookupTitle: activePlayer ? (activePlayer.trackTitle || activePlayer.title || "") : ""
        readonly property string lyricsLookupArtist: {
            if (!activePlayer) return "";
            let artist = activePlayer.artist;
            if (!artist && activePlayer.metadata) artist = activePlayer.metadata["xesam:artist"];
            if (artist) return Array.isArray(artist) ? artist.join(", ") : String(artist);
            return "";
        }
        readonly property string currentTrack: activePlayer ? (lyricsLookupTitle !== "" ? lyricsLookupTitle : "Unknown") : ""
        readonly property string currentArtist: {
            if (!activePlayer) return "";
            if (lyricsLookupArtist !== "") return lyricsLookupArtist;
            return "Unknown";
        }
        readonly property string currentArtUrl: activePlayer ? (activePlayer.trackArtUrl || activePlayer.artUrl || "") : ""
        readonly property string inlineLyricsRaw: {
            if (!activePlayer || !activePlayer.metadata) return "";
            let inlineLyrics = activePlayer.metadata["xesam:asText"];
            if (!inlineLyrics) inlineLyrics = activePlayer.metadata["xesam:comment"];
            if (Array.isArray(inlineLyrics)) return inlineLyrics.join("\n");
            return inlineLyrics ? String(inlineLyrics) : "";
        }
        readonly property string displayText: lyricsBridge.displayText

        property string plainLyric: ""
        property string _lastParsedInlineLyricsRaw: ""
        property real trackProgress: 0
        property string timePlayed: "0:00"
        property string timeTotal: "0:00"

        onActivePlayerChanged: {
            syncLyricsBackend();
            Qt.callLater(function() {
                const nextDbusName = root.activePlayer && root.activePlayer.dbusName
                    ? root.activePlayer.dbusName
                    : "";
                if (root.lastActivePlayerDbusName !== nextDbusName)
                    root.lastActivePlayerDbusName = nextDbusName;
            });
        }

        onInlineLyricsRawChanged: updatePlainLyric()
        onClientIdChanged: syncLyricsBackend()

        Component.onCompleted: {
            updatePlainLyric();
            syncLyricsBackend();
        }
        Component.onDestruction: {
            if (registeredLyricsClientId !== "")
                CarbonCore.sysBackend.setLyricsClientActive(registeredLyricsClientId, false);
        }

        function syncLyricsBackend() {
            const nextClientId = String(clientId || "island-mpris-default");
            if (registeredLyricsClientId !== "" && registeredLyricsClientId !== nextClientId)
                CarbonCore.sysBackend.setLyricsClientActive(registeredLyricsClientId, false);

            registeredLyricsClientId = nextClientId;
            CarbonCore.sysBackend.setLyricsClientActive(registeredLyricsClientId, root.lyricsActive && activePlayer !== null);
        }

        function formatTime(value) {
            const numberValue = Number(value);
            if (isNaN(numberValue) || numberValue <= 0) return "0:00";

            let totalSeconds = 0;
            if (numberValue < 10000) totalSeconds = Math.floor(numberValue);
            else if (numberValue < 100000000) totalSeconds = Math.floor(numberValue / 1000);
            else totalSeconds = Math.floor(numberValue / 1000000);

            const minutes = Math.floor(totalSeconds / 60);
            const seconds = Math.floor(totalSeconds % 60);
            return minutes + ":" + (seconds < 10 ? "0" : "") + seconds;
        }

        function cleanLyricLineText(text) {
            return String(text === undefined || text === null ? "" : text)
                .replace(/\s+/g, " ")
                .trim();
        }

        function extractFirstPlainLyric(rawLyrics) {
            const source = String(rawLyrics === undefined || rawLyrics === null ? "" : rawLyrics);
            let lineStart = 0;

            for (let index = 0; index <= source.length; index++) {
                if (index < source.length && source[index] !== "\n" && source[index] !== "\r")
                    continue;

                const row = source.slice(lineStart, index).trim();
                if (row !== "" && !/^\[[a-zA-Z]+:.*\]$/.test(row)) {
                    const lineText = cleanLyricLineText(row.replace(/\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]/g, ""));
                    if (lineText !== "")
                        return lineText;
                }

                if (source[index] === "\r" && source[index + 1] === "\n")
                    index++;

                lineStart = index + 1;
            }

            return "";
        }

        function updatePlainLyric() {
            if (inlineLyricsRaw === _lastParsedInlineLyricsRaw)
                return;

            _lastParsedInlineLyricsRaw = inlineLyricsRaw;
            plainLyric = extractFirstPlainLyric(inlineLyricsRaw);
        }

        function syncProgress(positionOverride) {
            let player = root.activePlayer;
            if (!player) {
                root.trackProgress = 0;
                root.timePlayed = "0:00";
                root.timeTotal = "0:00";
                return;
            }

            const currentPosition = positionOverride === undefined
                ? Number(player.position) || 0
                : Number(positionOverride) || 0;
            let totalLength = Number(player.length) || 0;
            if (totalLength <= 0 && player.metadata && player.metadata["mpris:length"])
                totalLength = Number(player.metadata["mpris:length"]);

            if (totalLength > 0) {
                root.trackProgress = Math.max(0, Math.min(1, currentPosition / totalLength));
                root.timePlayed = root.formatTime(currentPosition);
                root.timeTotal = root.formatTime(totalLength);
            } else {
                root.trackProgress = 0;
                root.timePlayed = root.formatTime(currentPosition);
                root.timeTotal = "0:00";
            }
        }

        function syncToTrackStart(player) {
            if (player && player.canSeek && player.positionSupported)
                player.position = 0;

            syncProgress(0);
        }

        function previous() {
            let player = root.activePlayer;
            if (!player) return;

            player.previous();
            syncToTrackStart(player);
        }

        function playerHasTrackInfo(player) {
            if (!player) return false;
            if ((player.trackTitle || player.title || "") !== "") return true;
            if (!player.metadata) return false;
            return Boolean(
                player.metadata["xesam:title"]
                || player.metadata["mpris:trackid"]
                || player.metadata["xesam:url"]
            );
        }

        function findPlayerByDbusName(dbusName) {
            if (!playersList || !dbusName) return null;
            for (let index = 0; index < playersList.length; index++) {
                if (playersList[index].dbusName === dbusName)
                    return playersList[index];
            }
            return null;
        }

        function resolveActivePlayer() {
            if (!playersList || playersList.length === 0) return null;

            for (let index = 0; index < playersList.length; index++) {
                if (playersList[index].playbackState === MprisPlaybackState.Playing)
                    return playersList[index];
            }

            const rememberedPlayer = findPlayerByDbusName(lastActivePlayerDbusName);
            if (rememberedPlayer && (playerHasTrackInfo(rememberedPlayer) || rememberedPlayer.canControl))
                return rememberedPlayer;

            for (let index = 0; index < playersList.length; index++) {
                if (playersList[index].playbackState === MprisPlaybackState.Paused && playerHasTrackInfo(playersList[index]))
                    return playersList[index];
            }

            for (let index = 0; index < playersList.length; index++) {
                if (playersList[index].canControl)
                    return playersList[index];
            }

            return playersList[0];
        }

        QtObject {
            id: lyricsBridge

            readonly property string title: root.currentTrack
            readonly property string currentLyric: CarbonCore.sysBackend && CarbonCore.sysBackend.lyricsCurrentLyric !== undefined
                ? CarbonCore.sysBackend.lyricsCurrentLyric
                : ""
            readonly property bool isSynced: CarbonCore.sysBackend && CarbonCore.sysBackend.lyricsIsSynced !== undefined
                ? CarbonCore.sysBackend.lyricsIsSynced
                : false
            readonly property string backendStatus: CarbonCore.sysBackend && CarbonCore.sysBackend.lyricsBackendStatus !== undefined
                ? CarbonCore.sysBackend.lyricsBackendStatus
                : "idle"
            readonly property string plainLyric: root.plainLyric
            readonly property string displayText: {
                if (title === "") return "No music playing";
                if (backendStatus === "missing" || backendStatus === "error") return "no lyrics";
                if (isSynced && currentLyric !== "") return currentLyric;
                if (plainLyric !== "") return plainLyric;
                return title;
            }
        }

        Timer {
            id: progressPoller

            interval: 500
            running: root.activePlayer !== null && root.expanded
            repeat: true

            onTriggered: root.syncProgress()
        }
    }
    // === modules/tide/qml/island/IslandRootGestureArea.qml ===
    component IslandRootGestureArea: MouseArea {
        id: root

        property var islandController: null
        property var capsule: null

        hoverEnabled: false
        acceptedButtons: Qt.NoButton

        property real accumulatedDelta: 0
        property real swipeStartProgress: 0
        property bool isSwiping: false

        onWheel: (wheel) => {
            if (!islandController || !capsule)
                return;

            if (!isSwiping) {
                isSwiping = true;
                swipeStartProgress = islandController.swipeTransitionProgress;
                accumulatedDelta = 0;
                islandController.cancelSideSwipeSettle();
            }

            const deltaX = wheel.pixelDelta.x !== 0 ? wheel.pixelDelta.x : wheel.angleDelta.x / 4;
            const deltaY = wheel.pixelDelta.y !== 0 ? wheel.pixelDelta.y : wheel.angleDelta.y / 4;
            const effectiveDelta = Math.abs(deltaX) > Math.abs(deltaY) ? deltaX : deltaY;

            accumulatedDelta += effectiveDelta * 0.8;

            const nextProgress = islandController.advanceSideSwipeProgress(swipeStartProgress, accumulatedDelta);
            islandController.swipeTransitionProgress = nextProgress;
            capsule.displayedWidth = capsule.sideSwipePreviewWidth;

            swipeSettleTimer.restart();
            wheel.accepted = false;
        }

        Timer {
            id: swipeSettleTimer

            interval: 150

            onTriggered: {
                if (!root.isSwiping || !root.islandController)
                    return;

                root.isSwiping = false;
                const settleResult = root.islandController.resolveSideSwipeSettle(
                    root.swipeStartProgress,
                    root.islandController.swipeTransitionProgress
                );
                root.islandController.beginSideSwipeSettle(settleResult.width);

                switch (settleResult.action) {
                case "time":
                    root.islandController.showTimeCapsule();
                    break;
                case "custom":
                    root.islandController.showCustomCapsule();
                    break;
                case "lyrics":
                    root.islandController.showLyricsCapsule();
                    break;
                default:
                    root.islandController.swipeTransitionProgress = settleResult.progress;
                }
            }
        }
    }
    // === modules/tide/qml/island/IslandSystemState.qml ===
    component IslandSystemState: Item {
        id: root

        visible: false
        width: 0
        height: 0

        signal transientRequested(string icon, real progress, string text)

        property var configuredLeftSwipeItems: []
        property string timeText: "00:00"
        property string dateText: "Mon, Jan 01"
        property string currentTrack: ""
        property string currentArtUrl: ""
        property int currentWorkspace: 1
        property bool customSwipeActive: false
        property bool lyricsCavaActive: false
        property var weatherService: null

        readonly property var configuredLeftSwipeIds: buildNormalizedSwipeItemIds(configuredLeftSwipeItems)
        readonly property bool usesSystemStatsModule: configuredLeftSwipeIds.indexOf("cpu") !== -1
            || configuredLeftSwipeIds.indexOf("ram") !== -1
        readonly property bool usesStorageModule: configuredLeftSwipeIds.indexOf("storage") !== -1
        readonly property bool usesCavaModule: configuredLeftSwipeIds.indexOf("cava") !== -1
        readonly property bool usesWeatherModule: configuredLeftSwipeIds.indexOf("weather") !== -1
        readonly property bool hasCustomLeftItems: customLeftItems.length > 0
        readonly property string systemServicesClientId: "island-system-state-" + Math.random().toString(36).slice(2)
        readonly property string defaultStatusIcon: "\ud83c\udfa7"
        readonly property string volumeStatusIcon: "\u{F057E}"
        readonly property string muteStatusIcon: "\u{F075F}"
        readonly property string brightnessLowStatusIcon: "\u{F00DE}"
        readonly property string brightnessMediumStatusIcon: "\u{F00DF}"
        readonly property string brightnessHighStatusIcon: "\u{F00E0}"
        readonly property string chargingStatusIcon: "\uf0e7"
        readonly property string dischargingStatusIcon: "\uf244"
        readonly property string cpuStatusIcon: "\u{F035B}"
        readonly property string ramStatusIcon: "\u{F061A}"
        readonly property string bluetoothStatusIcon: "\u{F02CB}"

        property int batteryCapacity: CarbonCore.sysBackend.batteryCapacity
        property bool isCharging: CarbonCore.sysBackend.batteryStatus === "Charging" || CarbonCore.sysBackend.batteryStatus === "Full"
        property real currentVolume: CarbonCore.sysBackend.currentVolume >= 0 ? CarbonCore.sysBackend.currentVolume : 0.24
        property bool isMuted: CarbonCore.sysBackend.isMuted
        property real currentBrightness: -1
        property real currentCpuUsage: -1
        property real currentRamUsage: -1
        property var cavaLevels: [0, 0, 0, 0, 0, 0, 0, 0]
        property real currentStorageUsage: -1
        readonly property string storageStatusIcon: "\u{F1C0}"
        property var customLeftItems: []

        property string _lastChargeStatus: CarbonCore.sysBackend.batteryStatus
        property string _pendingVolType: ""
        property real _pendingVolVal: 0.0
        property string _lastVolType: ""
        property real _lastVolVal: -1.0
        property bool _bluetoothVolumeSuppressed: false
        property real _pendingBrightnessValue: 0.0
        property string _customLeftItemsSignature: ""

        onConfiguredLeftSwipeIdsChanged: {
            syncCustomLeftItems();
            refreshMissingValues();
            updateCavaSubscription();
        }
        onUsesSystemStatsModuleChanged: refreshMissingValues()
        onUsesStorageModuleChanged: refreshMissingValues()
        onUsesCavaModuleChanged: updateCavaSubscription()
        onCustomSwipeActiveChanged: { refreshMissingValues(); updateCavaSubscription(); }
        onLyricsCavaActiveChanged: updateCavaSubscription()
        onBatteryCapacityChanged: syncCustomLeftItems()
        onIsChargingChanged: syncCustomLeftItems()
        onCurrentVolumeChanged: syncCustomLeftItems()
        onIsMutedChanged: syncCustomLeftItems()
        onCurrentBrightnessChanged: syncCustomLeftItems()
        onCurrentCpuUsageChanged: syncCustomLeftItems()
        onCurrentRamUsageChanged: syncCustomLeftItems()
        onCurrentStorageUsageChanged: syncCustomLeftItems()
        onCurrentWorkspaceChanged: syncCustomLeftItems()
        onTimeTextChanged: syncCustomLeftItems()
        onDateTextChanged: syncCustomLeftItems()
        onCurrentTrackChanged: syncCustomLeftItems()
        onCurrentArtUrlChanged: syncCustomLeftItems()
        Component.onCompleted: {
            syncCustomLeftItems();
            refreshMissingValues();
            updateCavaSubscription();
        }

        Component.onDestruction: {
            CarbonCore.systemServices.setCavaClientActive(systemServicesClientId, false);
        }

        function statusIcon(name) {
            switch (name) {
            case "default":
                return defaultStatusIcon;
            case "volume":
                return volumeStatusIcon;
            case "mute":
                return muteStatusIcon;
            case "brightnessLow":
                return brightnessLowStatusIcon;
            case "brightnessMedium":
                return brightnessMediumStatusIcon;
            case "brightnessHigh":
                return brightnessHighStatusIcon;
            case "charging":
                return chargingStatusIcon;
            case "discharging":
                return dischargingStatusIcon;
            case "cpu":
                return cpuStatusIcon;
            case "ram":
                return ramStatusIcon;
            case "bluetooth":
                return bluetoothStatusIcon;
            default:
                return "";
            }
        }

        function normalizeSwipeItemId(rawId) {
            return String(rawId === undefined || rawId === null ? "" : rawId).trim().toLowerCase();
        }

        function listValues(rawItems) {
            if (!rawItems)
                return [];
            if (Array.isArray(rawItems))
                return rawItems;

            const length = Number(rawItems.length);
            if (!isFinite(length) || length < 0)
                return [];

            const resolved = [];
            for (let index = 0; index < Math.floor(length); index++)
                resolved.push(rawItems[index]);
            return resolved;
        }

        function formatPercentText(value) {
            return Math.round(Math.max(0, value) * 100) + "%";
        }

        function clamp01(value) {
            return Math.max(0, Math.min(1, value));
        }

        function brightnessStatusIcon(value) {
            if (value < 0.3) return statusIcon("brightnessLow");
            if (value < 0.7) return statusIcon("brightnessMedium");
            return statusIcon("brightnessHigh");
        }

        function refreshMissingValues() {
            const needsBrightness = customSwipeActive && configuredLeftSwipeIds.indexOf("brightness") !== -1;
            const needsVolume = customSwipeActive && configuredLeftSwipeIds.indexOf("volume") !== -1;
            if (currentBrightness < 0 && needsBrightness)
                CarbonCore.systemServices.requestBrightness();
            if (currentVolume < 0 && needsVolume)
                CarbonCore.systemServices.requestVolume();
            if (usesSystemStatsModule && customSwipeActive)
                CarbonCore.systemServices.requestSystemStats();
            if (usesStorageModule && customSwipeActive)
                storagePollTimer.restart();
        }

        function updateCavaSubscription() {
            const active = (usesCavaModule && customSwipeActive) || lyricsCavaActive;
            CarbonCore.systemServices.setCavaClientActive(systemServicesClientId, active);
            if (active)
                cavaLevels = CarbonCore.systemServices.cavaLevels;
        }

        function buildNormalizedSwipeItemIds(rawItems) {
            const source = listValues(rawItems);
            const resolved = [];
            const seen = {};

            for (let index = 0; index < source.length; index++) {
                const itemId = normalizeSwipeItemId(source[index]);
                if (itemId === "" || seen[itemId]) continue;
                seen[itemId] = true;
                resolved.push(itemId);
            }

            return resolved;
        }

        function buildCustomSwipeItem(itemId) {
            switch (itemId) {
            case "time":
                return { id: itemId, icon: "", text: timeText };
            case "date":
                return { id: itemId, icon: "", text: dateText };
            case "battery":
                if (batteryCapacity < 0) return null;
                return {
                    id: itemId,
                    kind: "battery",
                    level: Math.max(0, Math.min(100, batteryCapacity)),
                    isCharging: isCharging,
                    icon: "",
                    text: Math.max(0, batteryCapacity) + "%"
                };
            case "volume":
                if (currentVolume < 0) return null;
                return {
                    id: itemId,
                    icon: isMuted ? statusIcon("mute") : statusIcon("volume"),
                    text: formatPercentText(currentVolume)
                };
            case "brightness":
                if (currentBrightness < 0) return null;
                return {
                    id: itemId,
                    icon: brightnessStatusIcon(currentBrightness),
                    text: formatPercentText(currentBrightness)
                };
            case "workspace":
                return { id: itemId, icon: "", text: "Workspace " + currentWorkspace };
            case "cpu":
                return {
                    id: itemId,
                    icon: statusIcon("cpu"),
                    text: currentCpuUsage >= 0 ? formatPercentText(currentCpuUsage) : "--%"
                };
            case "ram":
                return {
                    id: itemId,
                    icon: statusIcon("ram"),
                    text: currentRamUsage >= 0 ? formatPercentText(currentRamUsage) : "--%"
                };
            case "cava":
                return { id: itemId, kind: "cava" };
            case "albumcover":
                return {
                    id: itemId,
                    kind: "albumArt",
                    icon: "",
                    text: "",
                    artUrl: currentArtUrl
                };
            case "trackname":
                return {
                    id: itemId,
                    kind: "trackName",
                    icon: "",
                    text: currentTrack !== "" ? currentTrack : "No music playing"
                };
            case "storage":
                return {
                    id: itemId,
                    icon: storageStatusIcon,
                    text: currentStorageUsage >= 0 ? Math.round(currentStorageUsage) + "%" : "--%"
                };
            case "weather":
                return {
                    id: itemId,
                    kind: "weather",
                    icon: "",
                    weatherType: weatherService ? weatherService.weatherType : "sunny",
                    iconColor: weatherService ? weatherService.iconColor : "#f4c542",
                    iconGlyph: weatherService ? weatherService.iconGlyph : "\ue30d",
                    text: weatherService ? weatherService.tempString : "--"
                };
            default:
                return null;
            }
        }

        function buildCustomSwipeItems(itemIds) {
            const source = listValues(itemIds);
            const resolved = [];

            for (let index = 0; index < source.length; index++) {
                const itemId = String(source[index] || "");
                if (itemId === "") continue;

                const nextItem = buildCustomSwipeItem(itemId);
                if (nextItem) resolved.push(nextItem);
            }

            return resolved;
        }

        function customSwipeItemsSignature(items) {
            const source = listValues(items);
            let signature = "";

            for (let index = 0; index < source.length; index++) {
                const item = source[index] || {};
                signature += String(item.id || "")
                    + "\u001f" + String(item.kind || "")
                    + "\u001f" + String(item.icon || "")
                    + "\u001f" + String(item.text || "")
                    + "\u001f" + String(item.artUrl || "")
                    + "\u001f" + String(item.weatherType || "")
                    + "\u001f" + String(item.iconColor || "")
                    + "\u001f" + String(item.iconGlyph || "")
                    + "\u001f" + String(item.level === undefined ? "" : item.level)
                    + "\u001f" + String(item.isCharging === undefined ? "" : item.isCharging)
                    + "\u001e";
            }

            return signature;
        }

        Connections {
            target: root.weatherService
            ignoreUnknownSignals: true

            function onTempStringChanged() { root.syncCustomLeftItems(); }
            function onWeatherTypeChanged() { root.syncCustomLeftItems(); }
            function onIconGlyphChanged() { root.syncCustomLeftItems(); }
            function onIconColorChanged() { root.syncCustomLeftItems(); }
        }

        function syncCustomLeftItems() {
            const nextItems = buildCustomSwipeItems(configuredLeftSwipeIds);
            const nextSignature = customSwipeItemsSignature(nextItems);
            if (nextSignature === _customLeftItemsSignature)
                return;

            _customLeftItemsSignature = nextSignature;
            customLeftItems = nextItems;
        }

        Timer {
            id: bluetoothVolumeSuppressionTimer

            interval: 2000

            onTriggered: root._bluetoothVolumeSuppressed = false
        }

        Timer {
            id: volumeDebounce

            interval: 16

            onTriggered: {
                if (root._bluetoothVolumeSuppressed) return;
                if (root._pendingVolType !== root._lastVolType
                        || Math.abs(root._pendingVolVal - root._lastVolVal) > 0.001) {
                    root._lastVolType = root._pendingVolType;
                    root._lastVolVal = root._pendingVolVal;
                    root.transientRequested(
                        root._pendingVolType === "MUTE" ? root.statusIcon("mute") : root.statusIcon("volume"),
                        root._pendingVolVal,
                        ""
                    );
                }
            }
        }

        Timer {
            id: brightnessDebounce

            interval: 16

            onTriggered: root.transientRequested(
                root.brightnessStatusIcon(root._pendingBrightnessValue),
                root._pendingBrightnessValue,
                ""
            )
        }

        Timer {
            id: systemStatsPollTimer

            interval: 3000
            repeat: true
            running: root.usesSystemStatsModule && root.customSwipeActive
            triggeredOnStart: true

            onTriggered: CarbonCore.systemServices.requestSystemStats()
        }
        Process {
            id: storagePollProcess
            command: ["df", "--output=pcent", "/"]
            running: false

            stdout: SplitParser {
                onRead: function(line) {
                    const trimmed = line.trim();
                    if (trimmed === "" || trimmed.indexOf("Use%") >= 0)
                        return;
                    const pct = parseInt(trimmed.replace("%", ""));
                    if (!isNaN(pct))
                        root.currentStorageUsage = pct;
                }
            }
        }

        Timer {
            id: storagePollTimer

            interval: 10000
            repeat: true
            running: root.usesStorageModule && root.customSwipeActive
            triggeredOnStart: true

            onTriggered: storagePollProcess.running = true
        }


        Connections {
            target: CarbonCore.systemServices

            function onBrightnessSnapshotReady(value, errorString) {
                if (errorString === "" && value >= 0)
                    root.currentBrightness = root.clamp01(value);
            }

            function onVolumeSnapshotReady(value, muted, errorString) {
                if (errorString !== "" || value < 0)
                    return;
                root.currentVolume = root.clamp01(value);
                root.isMuted = muted;
            }

            function onSystemStatsReady(cpuUsage, ramUsage, errorString) {
                if (errorString !== "")
                    return;
                if (cpuUsage >= 0)
                    root.currentCpuUsage = root.clamp01(cpuUsage);
                if (ramUsage >= 0)
                    root.currentRamUsage = root.clamp01(ramUsage);
            }

            function onCavaLevelsChanged() {
                root.cavaLevels = CarbonCore.systemServices.cavaLevels;
            }
        }

        Connections {
            target: CarbonCore.sysBackend

            function onVolumeChanged(volPercentage, isMuted) {
                const nextVolType = isMuted ? "MUTE" : "VOL";
                const nextVolValue = root.clamp01(volPercentage / 100.0);
                const unchanged = root.isMuted === isMuted
                    && Math.abs(root.currentVolume - nextVolValue) <= 0.001
                    && root._pendingVolType === nextVolType
                    && Math.abs(root._pendingVolVal - nextVolValue) <= 0.001;

                if (unchanged)
                    return;

                root._pendingVolType = nextVolType;
                root._pendingVolVal = nextVolValue;
                root.currentVolume = nextVolValue;
                root.isMuted = isMuted;
                volumeDebounce.restart();
            }

            function onBatteryChanged(capacity, statusString) {
                root.batteryCapacity = capacity;
                root.isCharging = (statusString === "Charging" || statusString === "Full");
                if (root._lastChargeStatus !== "" && root._lastChargeStatus !== statusString) {
                    if (statusString === "Charging")
                        root.transientRequested(root.statusIcon("charging"), -1.0, "");
                    else if (statusString === "Discharging")
                        root.transientRequested(root.statusIcon("discharging"), -1.0, "");
                }
                root._lastChargeStatus = statusString;
            }

            function onBrightnessChanged(value) {
                root._pendingBrightnessValue = value;
                root.currentBrightness = value;
                brightnessDebounce.restart();
            }

            function onBluetoothChanged(isConnected) {
                root._bluetoothVolumeSuppressed = true;
                bluetoothVolumeSuppressionTimer.restart();
                if (isConnected)
                    return;

                root.transientRequested(root.statusIcon("bluetooth"), -1.0, "Disconnected");
            }
        }
    }
}
