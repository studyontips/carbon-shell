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
    id: notchBarContent
    property var shellRoot: null
    property var windowRef: null
    property var mixerLeaveTimer: null
    property var brightnessLeaveTimer: null
    property var batteryLeaveTimer: null
    property var trayLeaveTimer: null
    readonly property alias notchLeftItem: notchLeftItem
    readonly property alias notchCenterItem: notchCenterItem
    readonly property alias notchRightItem: notchRightItem
    anchors.fill: parent
    opacity: !CarbonCore.globalState.isCommandCenterOpen ? 1.0 : 0.0
    visible: opacity > 0.005
    Behavior on opacity {
        NumberAnimation { duration: 200 }
    }

    NotchBar.NotchBarLeft {
        id: notchLeftItem
        visible: true
        notchOpacity: shellRoot.notchOpacity
        filletRadius: shellRoot.notchEarRadius
        bottomRadius: shellRoot.sideNotchBottomRadius
        height: shellRoot.notchHeight
        implicitHeight: shellRoot.notchHeight
        attachedBottom: shellRoot.mainBarEdge === "bottom"
        y: shellRoot.mainBarEdge === "bottom" ? ((windowRef ? windowRef.height : 370) - height) : 0
        anchors.left: parent.left
        leftFillet: false
        rightFillet: true
        onToggleSpotlight: shellRoot.toggleDefaultLauncher()
        onOpenSpotlight: shellRoot.toggleDefaultLauncher()
    }

    NotchBar.NotchBarCenter {
        id: notchCenterItem
        z: shellRoot.centerDashboardOpen ? 100 : 1
        notchOpacity: shellRoot.notchOpacity
        filletRadius: shellRoot.notchEarRadius
        bottomRadius: shellRoot.centerDashboardOpen ? 20 : shellRoot.notchBottomRadius
        isExpanded: shellRoot.centerDashboardOpen
        visible: shellRoot.musicBarEdge === shellRoot.mainBarEdge
        barContent: shellRoot.musicBarContent
        showVinylDisc: shellRoot.showVinylDisc
        showEqualizer: shellRoot.showEqualizer
        attachedBottom: shellRoot.mainBarEdge === "bottom"
        hasAttachedPopup: (shellRoot.calendarOpen || shellRoot.smallMusicOpen) && !shellRoot.centerDashboardOpen
        height: isExpanded ? (notchCenterItem.dashImplicitHeight || 270) : ((notchCenterItem.dragActive || notchCenterItem.isUploading) ? Math.round(48 * shellRoot.shellScale) : shellRoot.notchHeight)
        implicitHeight: isExpanded ? (notchCenterItem.dashImplicitHeight || 270) : ((notchCenterItem.dragActive || notchCenterItem.isUploading) ? Math.round(48 * shellRoot.shellScale) : shellRoot.notchHeight)
        y: shellRoot.mainBarEdge === "bottom" ? ((windowRef ? windowRef.height : 370) - height) : 0
        anchors.horizontalCenter: parent.horizontalCenter
        leftFillet: true
        rightFillet: true
        onToggleCenterDashboard: shellRoot.toggleCenterDashboard()
        onCloseCenterDashboard: shellRoot.closeCenterDashboard()
        onToggleMusic: shellRoot.toggleCenterDashboard()
        onOpenMusic: shellRoot.openCenterDashboard()
        onToggleControls: shellRoot.toggleCenterDashboard()
        onOpenSpatialCanvasNode: (gx, gy) => shellRoot.openSpatialCanvasNode(gx, gy)
        onOpenNotifications: shellRoot.openSpatialCanvasNode(0, 1)
        Component.onCompleted: shellRoot.notchCenterItem = notchCenterItem
    }

    NotchBar.NotchBarRight {
        id: notchRightItem
        z: 1
        notchOpacity: shellRoot.notchOpacity
        filletRadius: shellRoot.notchEarRadius
        bottomRadius: shellRoot.sideNotchBottomRadius
        height: shellRoot.notchHeight
        implicitHeight: shellRoot.notchHeight
        attachedBottom: shellRoot.mainBarEdge === "bottom"
        hasAttachedPopup: false
        y: shellRoot.mainBarEdge === "bottom" ? ((windowRef ? windowRef.height : 370) - height) : 0
        anchors.right: parent.right
        leftFillet: true
        rightFillet: false
        onOpenMixer: shellRoot.openMixer()
        onCloseMixer: if (notchBarContent.mixerLeaveTimer) notchBarContent.mixerLeaveTimer.restart()
        onToggleMixer: shellRoot.toggleMixer()
        onOpenBrightness: shellRoot.openBrightness()
        onCloseBrightness: if (notchBarContent.brightnessLeaveTimer) notchBarContent.brightnessLeaveTimer.restart()
        onToggleBrightness: shellRoot.toggleBrightness()
        onOpenBattery: shellRoot.openBattery()
        onCloseBattery: if (notchBarContent.batteryLeaveTimer) notchBarContent.batteryLeaveTimer.restart()
        onToggleBattery: shellRoot.toggleBattery()
        onOpenTray: shellRoot.openTray()
        onCloseTray: if (notchBarContent.trayLeaveTimer) notchBarContent.trayLeaveTimer.restart()
        onToggleTray: shellRoot.toggleTray()
        onOpenWifi: shellRoot.openWifi()
        onToggleWifi: shellRoot.toggleWifi()
        onOpenPower: shellRoot.openPower()
    }
}
