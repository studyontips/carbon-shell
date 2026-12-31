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

Item {
    id: root

    visible: false
    width: 0
    height: 0

    property bool active: false
    property string wallpaperPath: ""
    property var hyprMonitor: null
    property var screenObject: null

    readonly property real wallpaperScale: 0.18
    readonly property real cacheScaleMultiplier: 1.0
    readonly property bool ready: cacheLoader.item
        ? (cacheLoader.item.cacheAvailable || !cacheLoader.item.busy)
        : false
    readonly property string effectiveSource: cacheLoader.item
        ? cacheLoader.item.effectiveSource
        : wallpaperPath
    readonly property int targetWidth: {
        const screenWidth = hyprMonitor ? hyprMonitor.width : (screenObject ? screenObject.width : 1920);
        const monitorScale = hyprMonitor && hyprMonitor.scale ? hyprMonitor.scale : 1;
        const workspaceWidth = Math.max(180, screenWidth * wallpaperScale / monitorScale);
        return Math.max(1, Math.round(workspaceWidth * cacheScaleMultiplier));
    }
    readonly property int targetHeight: {
        const screenHeight = hyprMonitor ? hyprMonitor.height : (screenObject ? screenObject.height : 1080);
        const monitorScale = hyprMonitor && hyprMonitor.scale ? hyprMonitor.scale : 1;
        const workspaceHeight = Math.max(120, screenHeight * wallpaperScale / monitorScale);
        return Math.max(1, Math.round(workspaceHeight * cacheScaleMultiplier));
    }

    property bool refreshPending: false
    property bool cacheBusy: false

    function prewarm() {
        refreshPending = true;
        keepAliveTimer.restart();

        if (cacheLoader.item) {
            cacheLoader.item.refreshNow();
            refreshPending = false;
        }
    }

    Timer {
        id: keepAliveTimer

        interval: 3000
        repeat: false
    }

    Loader {
        id: cacheLoader

        active: root.active || keepAliveTimer.running || root.cacheBusy
        asynchronous: false
        visible: false

        onLoaded: {
            if (root.refreshPending && item) {
                item.refreshNow();
                root.refreshPending = false;
            }
        }

        sourceComponent: Component {
            WallpaperThumbnailCache {
                sourcePath: root.wallpaperPath
                targetWidth: root.targetWidth
                targetHeight: root.targetHeight

                onBusyChanged: root.cacheBusy = busy
                Component.onCompleted: root.cacheBusy = busy
                Component.onDestruction: root.cacheBusy = false
            }
        }
    }



    // === modules/tide/qml/common/WallpaperThumbnailCache.qml ===
    component WallpaperThumbnailCache: Item {
        id: root

        visible: false
        width: 0
        height: 0

        property string sourcePath: ""
        property int targetWidth: 960
        property int targetHeight: 540
        property int quality: 86
        property int refreshDebounceInterval: 140
        property int retryBackoffInterval: 1500
        property int maxFailureRetries: 2

        readonly property string normalizedSourcePath: localPath(sourcePath)
        readonly property string cacheDir: localPath(StandardPaths.writableLocation(StandardPaths.GenericCacheLocation))
            + "/quickshell/dynamic_island/workspace-overview"
        readonly property string cacheFileName: "wallpaper-"
            + hashString(normalizedSourcePath + "|" + targetWidth + "x" + targetHeight)
            + ".jpg"
        readonly property string cacheRelativePath: "quickshell/dynamic_island/workspace-overview/" + cacheFileName
        readonly property string cachePath: cacheDir + "/" + cacheFileName
        readonly property string effectiveSource: cacheAvailable
            ? (toFileUrl(cachePath) + "?v=" + cacheRevision)
            : (normalizedSourcePath === "" ? "" : (toFileUrl(normalizedSourcePath) + "?v=source-" + sourceRevision))

        property bool cacheAvailable: false
        property int cacheRevision: 0
        property bool refreshPending: false
        property bool thumbnailRequestActive: false
        property string inFlightCachePath: ""
        property string inFlightSourcePath: ""
        property int consecutiveFailureCount: 0
        property int sourceRevision: 0
        readonly property bool busy: refreshPending || refreshDebounceTimer.running || thumbnailRequestActive

        function localPath(value) {
            if (value === undefined || value === null)
                return "";
            if (value.toLocalFile)
                return value.toLocalFile();

            const text = String(value);
            return text.startsWith("file://") ? text.substring(7) : text;
        }

        function toFileUrl(localFile) {
            return localFile === "" ? "" : ("file://" + encodeURI(localFile));
        }

        function hashString(value) {
            let hash = 2166136261;
            const text = String(value || "");

            for (let index = 0; index < text.length; index++) {
                hash ^= text.charCodeAt(index);
                hash += (hash << 1) + (hash << 4) + (hash << 7) + (hash << 8) + (hash << 24);
            }

            return (hash >>> 0).toString(16);
        }

        function hasCacheOnDisk() {
            return localPath(StandardPaths.locate(StandardPaths.GenericCacheLocation, cacheRelativePath)) !== "";
        }

        function scheduleRefresh() {
            consecutiveFailureCount = 0;
            refreshPending = true;
            refreshDebounceTimer.interval = refreshDebounceInterval;
            refreshDebounceTimer.restart();
        }

        function refreshNow() {
            consecutiveFailureCount = 0;
            refreshPending = true;
            refreshDebounceTimer.interval = refreshDebounceInterval;
            refreshDebounceTimer.stop();
            refreshCache();
        }

        function refreshCache() {
            if (!refreshPending || thumbnailRequestActive)
                return;

            refreshPending = false;

            if (normalizedSourcePath === "")
                return;

            inFlightCachePath = cachePath;
            inFlightSourcePath = normalizedSourcePath;
            thumbnailRequestActive = true;
            CarbonCore.systemServices.generateWallpaperThumbnail(
                normalizedSourcePath,
                cachePath,
                cacheDir,
                targetWidth,
                targetHeight,
                quality
            );
        }

        onCachePathChanged: {
            cacheAvailable = hasCacheOnDisk();
            sourceRevision += 1;
            if (!cacheAvailable)
                scheduleRefresh();
        }

        Component.onCompleted: {
            cacheAvailable = hasCacheOnDisk();
            if (!cacheAvailable)
                scheduleRefresh();
        }
        Component.onDestruction: {
            refreshDebounceTimer.stop();
            refreshPending = false;
        }

        Timer {
            id: refreshDebounceTimer

            interval: root.refreshDebounceInterval
            repeat: false

            onTriggered: root.refreshCache()
        }

        FileView {
            id: sourceWatcher

            path: root.normalizedSourcePath
            watchChanges: true
            preload: false
            printErrors: false

            onFileChanged: {
                root.sourceRevision += 1;
                root.cacheAvailable = false;
                root.scheduleRefresh();
            }
        }

        Connections {
            target: CarbonCore.systemServices

            function onWallpaperThumbnailFinished(sourcePath, finishedCachePath, cacheAvailable, updated, errorString) {
                if (finishedCachePath !== root.inFlightCachePath || sourcePath !== root.inFlightSourcePath)
                    return;

                root.thumbnailRequestActive = false;

                const targetStillCurrent = root.inFlightCachePath === root.cachePath
                    && root.inFlightSourcePath === root.normalizedSourcePath;

                if (targetStillCurrent) {
                    root.cacheAvailable = cacheAvailable || root.hasCacheOnDisk();
                    if (errorString === "") {
                        root.consecutiveFailureCount = 0;
                        refreshDebounceTimer.interval = root.refreshDebounceInterval;
                    } else {
                        root.consecutiveFailureCount += 1;
                    }

                    if (errorString === ""
                            && root.cacheAvailable
                            && updated) {
                        root.cacheRevision += 1;
                    }
                }

                if (!targetStillCurrent) {
                    root.consecutiveFailureCount = 0;
                    refreshDebounceTimer.interval = root.refreshDebounceInterval;
                    refreshDebounceTimer.restart();
                    return;
                }

                if (root.refreshPending) {
                    if (root.consecutiveFailureCount <= root.maxFailureRetries) {
                        refreshDebounceTimer.interval = root.consecutiveFailureCount > 0
                            ? root.retryBackoffInterval
                            : root.refreshDebounceInterval;
                        refreshDebounceTimer.restart();
                    } else {
                        root.refreshPending = false;
                        refreshDebounceTimer.stop();
                        refreshDebounceTimer.interval = root.refreshDebounceInterval;
                    }
                }
            }
        }
    }
}
