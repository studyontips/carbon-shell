import QtQuick
import Quickshell
import Quickshell.Wayland

/**
 * FocusHUDBackground:
 * Renders a distraction-blocking obsidian canvas + subtle blueprint grid
 * on Wayland Layer Bottom (above wallpaper, behind application windows).
 */
PanelWindow {
    id: focusHudBg

    WlrLayershell.namespace: "carbon-focus-bg"
    WlrLayershell.layer: WlrLayer.Bottom
    exclusiveZone: 0
    anchors { top: true; bottom: true; left: true; right: true }
    color: "#06080a"

    property var modelData: null
    screen: modelData

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string configDir: Quickshell.env("CARBON_CONFIG_DIR") || (homeDir + "/.config/carbon")
    readonly property string gridSource: configDir + "/assets/blueprint-grid.svg"

    mask: Region {}

    Image {
        anchors.fill: parent
        source: focusHudBg.gridSource
        fillMode: Image.Tile
        opacity: 0.18
        horizontalAlignment: Image.AlignLeft
        verticalAlignment: Image.AlignTop
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.32) }
            GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0.0) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.38) }
        }
    }
}
