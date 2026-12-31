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
    id: notchCenterHost
    property var shellRoot: null
    property var centerDashboardLeaveTimer: null
    readonly property alias separateNotchCenter: separateNotchCenter
    anchors.fill: parent

    NotchBar.NotchBarCenter {
id: separateNotchCenter
        barContent: shellRoot.musicBarContent
        showVinylDisc: shellRoot.showVinylDisc
        showEqualizer: shellRoot.showEqualizer
        attachedBottom: shellRoot.musicBarEdge === "bottom"
        hasAttachedPopup: shellRoot.centerDashboardOpen || shellRoot.calendarOpen || shellRoot.smallMusicOpen
        anchors.fill: parent
        onOpenMusicHover: shellRoot.openCenterDashboard()
        onCloseMusicHover: if (notchCenterHost.centerDashboardLeaveTimer) notchCenterHost.centerDashboardLeaveTimer.restart()
        onOpenCenterDashboard: shellRoot.openCenterDashboard()
        onCloseCenterDashboard: if (notchCenterHost.centerDashboardLeaveTimer) notchCenterHost.centerDashboardLeaveTimer.restart()
        onToggleCenterDashboard: shellRoot.toggleCenterDashboard()
        onToggleMusic: shellRoot.toggleCenterDashboard()
        onOpenMusic: shellRoot.openCenterDashboard()
        onToggleControls: shellRoot.toggleCenterDashboard()
        onOpenSpatialCanvasNode: (gx, gy) => shellRoot.openSpatialCanvasNode(gx, gy)
        onOpenNotifications: shellRoot.openSpatialCanvasNode(0, 1)
    }
}

