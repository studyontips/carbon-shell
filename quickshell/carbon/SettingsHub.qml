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

    property bool open: false
    signal closeRequested()

    property string currentSection: "Modes"

    // Backdrop dismissal
    MouseArea {
        anchors.fill: parent
        onClicked: root.closeRequested()
    }

    // Main Hub Window (Full-screen flush edge-to-edge layout separated by strict 1px hairlines)
    Rectangle {
        id: hubWindow
        anchors.fill: parent
        color: CarbonCore.theme.surface
        border.width: 0
        radius: 0
        clip: true
        focus: true

        Keys.onEscapePressed: root.closeRequested()

        // Stop propagation so clicking inside window doesn't close
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Header Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: CarbonCore.theme.px(52)
                color: Qt.rgba(0, 0, 0, 0.20)
                border.color: Qt.rgba(1, 1, 1, 0.08)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: CarbonCore.theme.px(20)
                    anchors.rightMargin: CarbonCore.theme.px(16)
                    spacing: CarbonCore.theme.px(12)

                    Text {
                        text: "CARBON // SETTINGS HUB"
                        font.family: CarbonCore.theme.font
                        font.pixelSize: CarbonCore.theme.fontPx(13)
                        font.weight: Font.Bold
                        color: CarbonCore.theme.primary
                    }

                    Item { Layout.fillWidth: true }

                    // Close Button
                    Rectangle {
                        Layout.preferredWidth: CarbonCore.theme.px(28)
                        Layout.preferredHeight: CarbonCore.theme.px(28)
                        radius: CarbonCore.theme.px(6)
                        color: closeMouse.pressed ? Qt.rgba(1, 1, 1, 0.15) : (closeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                        border.color: closeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.20) : "transparent"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.family: CarbonCore.theme.fontMono
                            font.pixelSize: CarbonCore.theme.fontPx(13)
                            color: Qt.rgba(1, 1, 1, 0.70)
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
            }

            // Body: Sidebar + Vertical Hairline + Main Tab Content
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // ==========================================
                // SIDEBAR with subtle tactile hardware pattern
                // ==========================================
                Item {
                    Layout.preferredWidth: CarbonCore.theme.px(210)
                    Layout.fillHeight: true

                    // Plain solid background
                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"
                    }

                    // Sidebar Navigation Items
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.topMargin: CarbonCore.theme.px(16)
                        anchors.leftMargin: CarbonCore.theme.px(12)
                        anchors.rightMargin: CarbonCore.theme.px(12)
                        spacing: CarbonCore.theme.px(4)

                        Repeater {
                            model: [
                                { name: "Appearance", glyph: "󰏘", badge: "M3" },
                                { name: "Modes", glyph: "󱐋", badge: "STUDIO" },
                                { name: "Panels & Canvas", glyph: "󰹑", badge: "PRO" },
                                { name: "Display", glyph: "󰍹", badge: "" },
                                { name: "Audio", glyph: "󰓃", badge: "" },
                                { name: "Network", glyph: "󰤨", badge: "" },
                                { name: "System", glyph: "󰘚", badge: "" }
                            ]

                            delegate: Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: CarbonCore.theme.px(38)
                                radius: CarbonCore.theme.px(6)
                                color: (root.currentSection.toLowerCase() === modelData.name.toLowerCase()) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.12) : (navMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent")
                                border.color: (root.currentSection.toLowerCase() === modelData.name.toLowerCase()) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40) : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: CarbonCore.theme.px(12)
                                    anchors.rightMargin: CarbonCore.theme.px(12)
                                    spacing: CarbonCore.theme.px(10)

                                    Text {
                                        text: modelData.glyph
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(15)
                                        color: (root.currentSection.toLowerCase() === modelData.name.toLowerCase()) ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.60)
                                    }

                                    Text {
                                        text: modelData.name
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(13)
                                        font.weight: (root.currentSection.toLowerCase() === modelData.name.toLowerCase()) ? Font.DemiBold : Font.Normal
                                        color: (root.currentSection.toLowerCase() === modelData.name.toLowerCase()) ? Qt.rgba(1, 1, 1, 0.95) : Qt.rgba(1, 1, 1, 0.65)
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        visible: modelData.badge.length > 0
                                        text: modelData.badge
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                        font.weight: Font.Bold
                                        color: CarbonCore.theme.primary
                                    }
                                }

                                MouseArea {
                                    id: navMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.currentSection = modelData.name
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        // Version info at bottom of sidebar
                        Text {
                            text: "CARBON // v2.6.4"
                            font.family: CarbonCore.theme.fontMono
                            font.pixelSize: CarbonCore.theme.fontPx(10)
                            color: Qt.rgba(1, 1, 1, 0.25)
                            Layout.alignment: Qt.AlignHCenter
                            Layout.bottomMargin: 12
                        }
                    }
                }

                // 1px Vertical Hairline Separating Sidebar & Content
                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    color: Qt.rgba(1, 1, 1, 0.08)
                }

                // Main Content View
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    AppearanceTab {
                        anchors.fill: parent
                        visible: root.currentSection.toLowerCase() === "appearance"
                    }

                    ModesTab {
                        anchors.fill: parent
                        visible: root.currentSection.toLowerCase() === "modes"
                    }

                    PanelsCanvasTab {
                        anchors.fill: parent
                        visible: root.currentSection.toLowerCase() === "panels & canvas" || root.currentSection.toLowerCase() === "panels"
                    }

                    DisplaysTab {
                        anchors.fill: parent
                        visible: root.currentSection.toLowerCase() === "display" || root.currentSection.toLowerCase() === "displays"
                    }

                    AudioTab {
                        anchors.fill: parent
                        visible: root.currentSection.toLowerCase() === "audio"
                    }

                    NetworkTab {
                        anchors.fill: parent
                        visible: root.currentSection.toLowerCase() === "network"
                    }

                    // Placeholder for other sections (e.g. System)
                    Item {
                        anchors.fill: parent
                        visible: root.currentSection.toLowerCase() === "system"

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                text: "SYSTEM TELEMETRY"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(14)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.50)
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: "Section under active development"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(12)
                                color: Qt.rgba(1, 1, 1, 0.30)
                                Layout.alignment: Qt.AlignHCenter
                            }
                        }
                    }
                }
            }
        }
    }



    // === modules/AppearanceTab.qml ===
    component AppearanceTab: Item {
        id: root

        implicitWidth: 800
        implicitHeight: 600

        readonly property string wallpaperDir: (Quickshell.env("HOME") || "") + "/Pictures/Wallpapers"
        readonly property string stateFile: (Quickshell.env("CARBON_CONFIG_DIR") || ((Quickshell.env("HOME") || "") + "/.config/carbon")) + "/current_wallpaper_path"
        readonly property string hyprStateFile: (Quickshell.env("HOME") || "") + "/.config/hypr/current_wallpaper_path"
        readonly property string ambientGlowFile: (Quickshell.env("CARBON_CONFIG_DIR") || ((Quickshell.env("HOME") || "") + "/.config/carbon")) + "/ambient_glow_state"

        property string currentWallpaperPath: ""
        property var localWallpapers: []
        property string activeScheme: "Tonal Spot"
        property bool liveBgPaused: false

        // Hyprland compositor options
        property real blurRadius: 5
        property real gapsOut: 6
        property real activeOpacity: 1.0
        property real inactiveOpacity: 1.0
        property real borderWidth: 1
        property bool windowShadows: true
        property bool ambientGlow: false
        property bool m3Transitions: false

        // -----------------------------------------------------------------------
        // RUST BACKEND IPC SOCKET CLIENT (/tmp/carbon-hub.sock)
        // -----------------------------------------------------------------------
        Socket {
            id: hubSocket
            path: "/tmp/carbon-hub.sock"
            connected: true

            onConnectedChanged: {
                if (connected) {
                    root.sendHub({ "module": "appearance", "action": "get_state" })
                }
            }

            parser: SplitParser {
                splitMarker: "\n"
                onRead: function(chunk) {
                    var raw = chunk.trim()
                    if (!raw) return
                    try {
                        var resp = JSON.parse(raw)
                        if (resp && resp.status === "ok" && resp.data) {
                            if (resp.action === "get_state") {
                                var d = resp.data
                                if (d.hypr) {
                                    if (d.hypr.blur !== undefined) root.blurRadius = d.hypr.blur
                                    if (d.hypr.gaps !== undefined) root.gapsOut = d.hypr.gaps
                                    if (d.hypr.active_opacity !== undefined) root.activeOpacity = d.hypr.active_opacity
                                    if (d.hypr.inactive_opacity !== undefined) root.inactiveOpacity = d.hypr.inactive_opacity
                                    if (d.hypr.border !== undefined) root.borderWidth = d.hypr.border
                                    if (d.hypr.shadow !== undefined) root.windowShadows = d.hypr.shadow
                                }
                                if (d.current_wallpaper) {
                                    root.currentWallpaperPath = d.current_wallpaper
                                }
                                if (d.wallpapers && Array.isArray(d.wallpapers) && d.wallpapers.length > 0) {
                                    root.localWallpapers = d.wallpapers
                                }
                            } else if (resp.action === "set_wallpaper" || resp.action === "shuffle_wallpaper") {
                                if (resp.data && resp.data.path) {
                                    root.currentWallpaperPath = resp.data.path
                                }
                            } else if (resp.action === "list_wallpapers") {
                                if (Array.isArray(resp.data)) {
                                    root.localWallpapers = resp.data
                                }
                            }
                        }
                    } catch (e) {
                        console.log("[AppearanceTab] Socket parse error:", e)
                    }
                }
            }
        }

        Timer {
            id: reconnectTimer
            interval: 1500
            repeat: true
            running: !hubSocket.connected
            onTriggered: {
                hubSocket.connected = true
            }
        }

        function sendHub(obj) {
            if (hubSocket.connected) {
                hubSocket.write(JSON.stringify(obj) + "\n")
                hubSocket.flush()
            }
        }

        // Debounce timers for 60fps real-time compositor sliders
        Timer {
            id: blurDebounce
            interval: 16
            repeat: false
            onTriggered: root.sendHub({ "module": "appearance", "action": "set_blur", "value": root.blurRadius })
        }
        function queueBlur(val) {
            root.blurRadius = val
            blurDebounce.restart()
        }

        Timer {
            id: gapsDebounce
            interval: 16
            repeat: false
            onTriggered: root.sendHub({ "module": "appearance", "action": "set_gaps", "value": root.gapsOut })
        }
        function queueGaps(val) {
            root.gapsOut = val
            gapsDebounce.restart()
        }

        Timer {
            id: activeOpacityDebounce
            interval: 16
            repeat: false
            onTriggered: root.sendHub({ "module": "appearance", "action": "set_active_opacity", "value": root.activeOpacity })
        }
        function queueActiveOpacity(val) {
            root.activeOpacity = val
            activeOpacityDebounce.restart()
        }

        Timer {
            id: inactiveOpacityDebounce
            interval: 16
            repeat: false
            onTriggered: root.sendHub({ "module": "appearance", "action": "set_inactive_opacity", "value": root.inactiveOpacity })
        }
        function queueInactiveOpacity(val) {
            root.inactiveOpacity = val
            inactiveOpacityDebounce.restart()
        }

        Timer {
            id: borderDebounce
            interval: 16
            repeat: false
            onTriggered: root.sendHub({ "module": "appearance", "action": "set_border", "value": root.borderWidth })
        }
        function queueBorder(val) {
            root.borderWidth = val
            borderDebounce.restart()
        }

        // FileView for live wallpaper state tracking (fallback/live sync across shell)
        FileView {
            id: wpLinkFile
            path: root.stateFile
            blockLoading: true
            watchChanges: true
            printErrors: false
            onLoaded: {
                var t = wpLinkFile.text().trim()
                if (t) root.currentWallpaperPath = t
            }
            onFileChanged: {
                reload()
                var t = wpLinkFile.text().trim()
                if (t) root.currentWallpaperPath = t
            }
        }

        FileView {
            id: hyprWpLinkFile
            path: root.hyprStateFile
            blockLoading: true
            watchChanges: true
            printErrors: false
            onLoaded: {
                var t = hyprWpLinkFile.text().trim()
                if (t && !root.currentWallpaperPath) root.currentWallpaperPath = t
            }
            onFileChanged: {
                reload()
                var t = hyprWpLinkFile.text().trim()
                if (t) root.currentWallpaperPath = t
            }
        }

        FileView {
            id: glowFile
            path: root.ambientGlowFile
            blockLoading: true
            watchChanges: true
            printErrors: false
            onLoaded: {
                var t = glowFile.text().trim()
                root.ambientGlow = (t === "1")
            }
            onFileChanged: {
                reload()
                var t = glowFile.text().trim()
                root.ambientGlow = (t === "1")
            }
        }

        Component.onCompleted: {
            root.sendHub({ "module": "appearance", "action": "get_state" })
        }

        // -----------------------------------------------------------------------
        // 2-COLUMN ASYMMETRIC SPLIT LAYOUT (Left: Gallery & Colors, Right: Compositor)
        // -----------------------------------------------------------------------
        RowLayout {
            anchors.fill: parent
            spacing: 0

            // ===================================================================
            // LEFT COLUMN: Wallpapers & Matugen Engine (58%)
            // ===================================================================
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: CarbonCore.theme.px(460)

                Flickable {
                    anchors.fill: parent
                    contentWidth: width
                    contentHeight: leftColContent.implicitHeight + CarbonCore.theme.px(40)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: leftColContent
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: CarbonCore.theme.px(20)
                        spacing: CarbonCore.theme.px(16)

                        // Section Header: Wallpaper Gallery
                        Text {
                            text: "WALLPAPER GALLERY"
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(11)
                            font.weight: Font.Bold
                            color: Qt.rgba(1, 1, 1, 0.45)
                        }

                        // Active Hero Wallpaper Preview (radius: Theme.px(10), clip: true, NO text overlay)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: CarbonCore.theme.px(280)
                            radius: CarbonCore.theme.px(10)
                            color: Qt.rgba(0, 0, 0, 0.40)
                            border.color: Qt.rgba(1, 1, 1, 0.12)
                            border.width: 1
                            clip: true

                            Image {
                                id: heroWpImage
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                source: root.currentWallpaperPath ? (root.currentWallpaperPath.startsWith("file://") ? root.currentWallpaperPath : ("file://" + root.currentWallpaperPath)) : ""
                                asynchronous: true
                                smooth: true
                                mipmap: true
                                sourceSize: Qt.size(1920, 1080)
                                cache: true

                                // Subtle loading / fallback placeholder
                                Rectangle {
                                    anchors.fill: parent
                                    color: Qt.rgba(0, 0, 0, 0.40)
                                    visible: heroWpImage.status !== Image.Ready
                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: CarbonCore.theme.px(8)
                                        Text {
                                            text: "󰸉"
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(22)
                                            color: Qt.rgba(1, 1, 1, 0.35)
                                        }
                                        Text {
                                            text: "Loading Wallpaper Preview..."
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(12)
                                            color: Qt.rgba(1, 1, 1, 0.45)
                                        }
                                    }
                                }
                            }
                        }

                        // Controls Row: [ ⤨ SHUFFLE RANDOM ] + Live BG Pause Badge
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(12)

                            // Flush Shuffle Random Button
                            Rectangle {
                                Layout.preferredWidth: shuffleText.implicitWidth + CarbonCore.theme.px(24)
                                Layout.preferredHeight: CarbonCore.theme.px(32)
                                radius: CarbonCore.theme.px(6)
                                color: shuffleMouse.pressed ? Qt.rgba(1, 1, 1, 0.14) : (shuffleMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))
                                border.color: Qt.rgba(1, 1, 1, 0.12)
                                border.width: 1

                                Text {
                                    id: shuffleText
                                    anchors.centerIn: parent
                                    text: "⤨  SHUFFLE RANDOM"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                    font.weight: Font.DemiBold
                                    color: Qt.rgba(1, 1, 1, 0.90)
                                }

                                MouseArea {
                                    id: shuffleMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.sendHub({ "module": "appearance", "action": "shuffle_wallpaper" })
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Live BG Pause Toggle Row
                            RowLayout {
                                spacing: CarbonCore.theme.px(8)
                                Text {
                                    text: "Live BG Pause"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(12)
                                    color: Qt.rgba(1, 1, 1, 0.70)
                                }

                                UiAtoms.TerminalStatusBadge {
                                    checked: root.liveBgPaused
                                    onClicked: {
                                        root.liveBgPaused = !root.liveBgPaused
                                        root.sendHub({ "module": "appearance", "action": "pause_live_bg", "value": root.liveBgPaused })
                                    }
                                }
                            }
                        }

                        // Horizontal Scrolling Thumbnails Carousel (140x80, radius 8, NO text overlays)
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: CarbonCore.theme.px(88)

                            ListView {
                                id: thumbList
                                anchors.fill: parent
                                orientation: ListView.Horizontal
                                spacing: CarbonCore.theme.px(12)
                                clip: true
                                model: root.localWallpapers

                                delegate: Rectangle {
                                    width: CarbonCore.theme.px(140)
                                    height: CarbonCore.theme.px(80)
                                    radius: CarbonCore.theme.px(8)
                                    clip: true
                                    color: Qt.rgba(0, 0, 0, 0.35)
                                    border.color: (modelData.path === root.currentWallpaperPath) ? CarbonCore.theme.primary : (thumbMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.10))
                                    border.width: (modelData.path === root.currentWallpaperPath) ? 2 : 1

                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: (modelData.path === root.currentWallpaperPath) ? CarbonCore.theme.px(2) : 0
                                        fillMode: Image.PreserveAspectCrop
                                        source: modelData.thumb ? (modelData.thumb.startsWith("file://") ? modelData.thumb : ("file://" + modelData.thumb)) : (modelData.path ? (modelData.path.startsWith("file://") ? modelData.path : ("file://" + modelData.path)) : "")
                                        asynchronous: true
                                        smooth: true
                                        mipmap: true
                                        sourceSize: Qt.size(280, 160)
                                        cache: true
                                    }

                                    MouseArea {
                                        id: thumbMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.currentWallpaperPath = modelData.path
                                            root.sendHub({ "module": "appearance", "action": "set_wallpaper", "path": modelData.path })
                                        }
                                    }
                                }
                            }
                        }

                        // Section Divider
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.08)
                        }

                        // =======================================================
                        // MATUGEN COLOR ENGINE
                        // =======================================================
                        Text {
                            text: "Matugen Color Scheme"
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(12)
                            font.weight: Font.Medium
                            color: Qt.rgba(1, 1, 1, 0.85)
                        }

                        // 5 Live Circular Color Chips (radius: Theme.px(12), 24px)
                        RowLayout {
                            spacing: CarbonCore.theme.px(14)

                            Repeater {
                                model: [
                                    { name: "Primary", col: CarbonCore.theme.primary },
                                    { name: "Secondary", col: CarbonCore.theme.secondary },
                                    { name: "Tertiary", col: CarbonCore.theme.tertiary },
                                    { name: "Surface", col: CarbonCore.theme.surface },
                                    { name: "Error", col: CarbonCore.theme.error }
                                ]

                                delegate: ColumnLayout {
                                    spacing: CarbonCore.theme.px(4)
                                    Layout.alignment: Qt.AlignHCenter

                                    Rectangle {
                                        width: CarbonCore.theme.px(24)
                                        height: CarbonCore.theme.px(24)
                                        radius: CarbonCore.theme.px(12)
                                        color: modelData.col
                                        border.color: Qt.rgba(1, 1, 1, 0.20)
                                        border.width: 1

                                        Behavior on color { ColorAnimation { duration: 250 } }
                                    }

                                    Text {
                                        text: modelData.name
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                        color: Qt.rgba(1, 1, 1, 0.40)
                                        Layout.alignment: Qt.AlignHCenter
                                    }
                                }
                            }
                        }

                        // Segmented Scheme Selector: Tonal Spot | Expressive | Fidelity | Monochrome
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Repeater {
                                model: ["Tonal Spot", "Expressive", "Fidelity", "Monochrome"]

                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: CarbonCore.theme.px(30)
                                    color: (root.activeScheme === modelData) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15) : (segMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.02))
                                    border.color: (root.activeScheme === modelData) ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.08)
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                        font.weight: (root.activeScheme === modelData) ? Font.DemiBold : Font.Normal
                                        color: (root.activeScheme === modelData) ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                    }

                                    MouseArea {
                                        id: segMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.activeScheme = modelData
                                            root.sendHub({ "module": "appearance", "action": "set_scheme", "scheme": modelData })
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ===================================================================
            // 1PX VERTICAL HAIRLINE SEPARATOR
            // ===================================================================
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            // ===================================================================
            // RIGHT COLUMN: Compositor & Window Rules (42%)
            // ===================================================================
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: CarbonCore.theme.px(340)

                Flickable {
                    anchors.fill: parent
                    contentWidth: width
                    contentHeight: rightColContent.implicitHeight + CarbonCore.theme.px(40)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: rightColContent
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: CarbonCore.theme.px(20)
                        spacing: CarbonCore.theme.px(16)

                        // Section Header: Hyprland Compositor Controls
                        Text {
                            text: "COMPOSITOR & EFFECTS"
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(11)
                            font.weight: Font.Bold
                            color: Qt.rgba(1, 1, 1, 0.45)
                        }

                        // 5 Razor Wire & Diamond Sliders with Debounced Realtime Dispatch
                        RichWidgets.RazorWireSlider {
                            Layout.fillWidth: true
                            label: "Blur Radius"
                            from: 0
                            to: 20
                            stepSize: 1
                            decimals: 0
                            unit: "px"
                            value: root.blurRadius
                            onMoved: (val) => root.queueBlur(val)
                        }

                        RichWidgets.RazorWireSlider {
                            Layout.fillWidth: true
                            label: "Gaps Out"
                            from: 0
                            to: 32
                            stepSize: 1
                            decimals: 0
                            unit: "px"
                            value: root.gapsOut
                            onMoved: (val) => root.queueGaps(val)
                        }

                        RichWidgets.RazorWireSlider {
                            Layout.fillWidth: true
                            label: "Active Opacity"
                            from: 0.20
                            to: 1.00
                            stepSize: 0.05
                            decimals: 2
                            value: root.activeOpacity
                            onMoved: (val) => root.queueActiveOpacity(val)
                        }

                        RichWidgets.RazorWireSlider {
                            Layout.fillWidth: true
                            label: "Inactive Opacity"
                            from: 0.20
                            to: 1.00
                            stepSize: 0.05
                            decimals: 2
                            value: root.inactiveOpacity
                            onMoved: (val) => root.queueInactiveOpacity(val)
                        }

                        RichWidgets.RazorWireSlider {
                            Layout.fillWidth: true
                            label: "Border Width"
                            from: 0
                            to: 8
                            stepSize: 1
                            decimals: 0
                            unit: "px"
                            value: root.borderWidth
                            onMoved: (val) => root.queueBorder(val)
                        }

                        // Structural Hairline
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Qt.rgba(1, 1, 1, 0.08)
                        }

                        // Feature Matrix Header
                        Text {
                            text: "FEATURE TOGGLE MATRIX"
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(11)
                            font.weight: Font.Bold
                            color: Qt.rgba(1, 1, 1, 0.45)
                        }

                        // Feature 1: Enable Window Shadows
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Enable Window Shadows"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(13)
                                font.weight: Font.Medium
                                color: Qt.rgba(1, 1, 1, 0.85)
                                Layout.fillWidth: true
                            }

                            UiAtoms.TerminalStatusBadge {
                                checked: root.windowShadows
                                onClicked: {
                                    root.windowShadows = !root.windowShadows
                                    root.sendHub({ "module": "appearance", "action": "set_shadow", "value": root.windowShadows })
                                }
                            }
                        }

                        // Feature 2: Ambient Glow (Audio Borders)
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: "Ambient Glow (Audio Borders)"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(13)
                                font.weight: Font.Medium
                                color: Qt.rgba(1, 1, 1, 0.85)
                                Layout.fillWidth: true
                            }

                            UiAtoms.TerminalStatusBadge {
                                checked: root.ambientGlow
                                onClicked: {
                                    root.ambientGlow = !root.ambientGlow
                                    root.sendHub({ "module": "appearance", "action": "set_ambient_glow", "value": root.ambientGlow })
                                }
                            }
                        }

                        // Feature 3: Material-3 Transitions (Dimmed Opacity 0.40 Placeholder)
                        RowLayout {
                            Layout.fillWidth: true
                            opacity: 0.40

                            Text {
                                text: "Material-3 Transitions"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(13)
                                font.weight: Font.Medium
                                color: Qt.rgba(1, 1, 1, 0.85)
                                Layout.fillWidth: true
                            }

                            UiAtoms.TerminalStatusBadge {
                                checked: false
                                interactive: false
                            }
                        }
                    }
                }
            }
        }
    }
    // === modules/ModesTab.qml ===
    /**
     * ModesTab.qml:
     * Carbon Shell // Modes Studio & Blueprint Customizer
     *
     * Implements:
     *   - ReactBits Rubber-Segment Category Pill (Screen Notch / Minimal Island / Vanish)
     *   - Fluid Blueprint Canvas with Dotted Pattern & Inset Curved Bezel
     *   - Draggable Notch Bars (Left, Center, Right) constrained strictly to Y-axis
     *   - Live interactive Notch components (workspaces, clock, music, pavilion expansion)
     *   - Two-Section Architecture: "Designs" & "Settings"
     *   - Live Design Switchers:
     *       1. Animated Center Chronometer / Clock (with expansion preview)
     *       2. Workspace Indicator Glyphs (Diamonds, Dots, Bars, Squares, Numerals, Roman)
     *       3. Distro / App Launcher Brand Logos (Arch, Carbon, Nix, Debian, Fedora, Apple, Rocket)
     *   - Live Notch Geometry & Atmosphere Sliders (Height, Ear Radius, Bottom Radius, Opacity, Blur)
     */
    component ModesTab: Item {
        id: root

        implicitWidth: 800
        implicitHeight: 600

        // Mode Selector: 0: Screen Notch, 1: Minimal Island, 2: Vanish
        property int currentMode: 0
        property string activeSubSection: "Designs" // "Designs" | "Settings"

        // ── Live Design Selection State ──────────────────────────────────────────
        property string selectedLogo: (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.distroIcon) ? CarbonCore.theme.distroIcon : "󰣇"
        property string selectedActiveGlyph: (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.workspaceActiveGlyph) ? CarbonCore.theme.workspaceActiveGlyph : "◆"
        property string selectedInactiveGlyph: (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.workspaceInactiveGlyph) ? CarbonCore.theme.workspaceInactiveGlyph : "◇"
        property string selectedClockDesign: "tactical_chrono"

        // ── Interactive Preview State ────────────────────────────────────────────
        property int activePreviewWorkspace: 1
        property bool centerExpanded: false

        // ── Draggable Y Position & Magnetic Docking Animation ────────────────────
        property real notchBarsY: 0
        property string notchDockPosition: "top" // "top" | "bottom"
        property bool isDraggingNotch: false
        readonly property real currentBarHeight: root.centerExpanded ? 240 : root.previewNotchHeight
        readonly property real notchMaxY: Math.max(0, (blueprintWorkspace ? blueprintWorkspace.height : 230) - currentBarHeight)

        Behavior on notchBarsY {
            enabled: !root.isDraggingNotch
            NumberAnimation {
                duration: 320
                easing.type: Easing.OutCubic
            }
        }

        onCenterExpandedChanged: {
            if (notchDockPosition === "bottom") {
                notchBarsY = notchMaxY
            }
        }

        function dockToTop() {
            root.isDraggingNotch = false
            root.notchDockPosition = "top"
            root.notchBarsY = 0
            topFlashAnim.start()
            root.saveBarEdgeConfig("top")
        }

        function dockToBottom() {
            root.isDraggingNotch = false
            root.notchDockPosition = "bottom"
            root.notchBarsY = root.notchMaxY
            bottomFlashAnim.start()
            root.saveBarEdgeConfig("bottom")
        }

        function toggleNotchDock() {
            if (root.notchDockPosition === "top") root.dockToBottom()
            else root.dockToTop()
        }

        function resetBarPositions() {
            dockToTop()
        }

        property string activeSystemMode: "notch"

        function activateMode(modeName) {
            root.activeSystemMode = modeName
            var script = "import json, os\n" +
                "dir = os.environ.get('CARBON_CONFIG_DIR', os.path.expanduser('~/.config/carbon'))\n" +
                "os.makedirs(dir, exist_ok=True)\n" +
                "p = os.path.join(dir, 'carbon-bar-mode.json')\n" +
                "d = json.load(open(p)) if os.path.exists(p) else {}\n" +
                "d['mode'] = '" + modeName + "'\n" +
                "json.dump(d, open(p, 'w'), indent=2)\n"
            Quickshell.execDetached(["python3", "-c", script])
        }

        function saveBarEdgeConfig(edge) {
            var script = "import json, os\n" +
                "dir = os.environ.get('CARBON_CONFIG_DIR', os.path.expanduser('~/.config/carbon'))\n" +
                "os.makedirs(dir, exist_ok=True)\n" +
                "p1 = os.path.join(dir, 'carbon-bar-position.json')\n" +
                "d1 = json.load(open(p1)) if os.path.exists(p1) else {}\n" +
                "d1['mainBarEdge'] = '" + edge + "'\n" +
                "d1['edge'] = '" + edge + "'\n" +
                "d1['barEdge'] = '" + edge + "'\n" +
                "d1['musicBarEdge'] = '" + edge + "'\n" +
                "d1['leftEdge'] = '" + edge + "'\n" +
                "d1['centerEdge'] = '" + edge + "'\n" +
                "d1['rightEdge'] = '" + edge + "'\n" +
                "json.dump(d1, open(p1, 'w'), indent=2)\n" +
                "p2 = os.path.join(dir, 'carbon-bar-mode.json')\n" +
                "d2 = json.load(open(p2)) if os.path.exists(p2) else {}\n" +
                "d2['mainBarEdge'] = '" + edge + "'\n" +
                "json.dump(d2, open(p2, 'w'), indent=2)\n"
            Quickshell.execDetached(["python3", "-c", script])
        }

        // Bottom Bar Configuration Properties
        property int previewBottomGap: 8
        property int previewBottomOffset: 0
        property bool previewBottomExclusiveZone: true
        property bool previewBottomAutohide: false

        function saveBottomSetting(key, val) {
            var script = "import json, os\n" +
                "dir = os.environ.get('CARBON_CONFIG_DIR', os.path.expanduser('~/.config/carbon'))\n" +
                "os.makedirs(dir, exist_ok=True)\n" +
                "p1 = os.path.join(dir, 'carbon-bar-position.json')\n" +
                "d1 = json.load(open(p1)) if os.path.exists(p1) else {}\n" +
                "d1['" + key + "'] = " + JSON.stringify(val) + "\n" +
                "json.dump(d1, open(p1, 'w'), indent=2)\n"
            Quickshell.execDetached(["python3", "-c", script])
        }

        // Geometry & Atmosphere Preview Settings
        property int previewNotchHeight: 34
        property int previewEarRadius: 10
        property int previewBottomRadius: 14
        property real previewNotchOpacity: 0.94
        property bool previewBlur: true
        property int previewAppGap: 6

        // ── Vanish Mode State & Configuration ────────────────────────────────────
        property bool vanishMediaPlaying: true
        property string vanishSubSection: "Designs" // "Designs" | "Settings"
        property bool vanishTransitionEnabled: false
        property string vanishTransitionWord: "Wooshh!!"
        property int vanishWallpaperDuration: 800
        property string vanishWallpaperAnimation: "cinematic"
        property bool vanishShowRestingAtom: false
        property string vanishRestingSpin: "hover"
        property string vanishMusicVisualizer: "liquidHalo"

        signal resetVanishOrbsRequested()
        function resetOrbPositions() {
            root.resetVanishOrbsRequested()
        }

        FileView {
            id: vanishConfigView
            path: (Quickshell.env("CARBON_CONFIG_DIR") || ((Quickshell.env("HOME") || "") + "/.config/carbon")) + "/carbon-bar-mode.json"
            watchChanges: true
            printErrors: false
            onLoaded: root.loadVanishConfig()
            onFileChanged: vanishConfigView.reload()
        }

        function loadVanishConfig() {
            try {
                const raw = vanishConfigView.text().trim()
                if (!raw) return
                const d = JSON.parse(raw)
                if (d.mode) {
                    var m = String(d.mode).toLowerCase()
                    root.activeSystemMode = m
                    if (m === "notch" || m === "pill") root.currentMode = 0
                    else if (m === "minimal" || m === "minimal_notch") root.currentMode = 1
                    else if (m === "nucleus" || m === "vanish") root.currentMode = 2
                }
                if (d.mainBarEdge === "bottom") {
                    root.notchDockPosition = "bottom"
                    root.notchBarsY = root.notchMaxY
                } else if (d.mainBarEdge === "top") {
                    root.notchDockPosition = "top"
                    root.notchBarsY = 0
                }
                if (d.wallpaperAnimation) root.vanishWallpaperAnimation = String(d.wallpaperAnimation)
                if (d.wallpaperDuration) root.vanishWallpaperDuration = Number(d.wallpaperDuration)
                if (d.musicVisualizer) root.vanishMusicVisualizer = String(d.musicVisualizer)
                if (d.nucleus) {
                    if (d.nucleus.transition !== undefined) root.vanishTransitionEnabled = Boolean(d.nucleus.transition)
                    if (d.nucleus.transitionWord) root.vanishTransitionWord = String(d.nucleus.transitionWord)
                    if (d.nucleus.showRestingAtom !== undefined) root.vanishShowRestingAtom = Boolean(d.nucleus.showRestingAtom)
                    if (d.nucleus.restingSpin) root.vanishRestingSpin = String(d.nucleus.restingSpin)
                }
            } catch (e) {
                console.warn("[ModesTab] Error loading carbon-bar-mode.json:", e)
            }
        }

        function saveVanishConfig(key, val) {
            var script = "import json, os\n" +
                "dir = os.environ.get('CARBON_CONFIG_DIR', os.path.expanduser('~/.config/carbon'))\n" +
                "os.makedirs(dir, exist_ok=True)\n" +
                "p = os.path.join(dir, 'carbon-bar-mode.json')\n" +
                "d = json.load(open(p)) if os.path.exists(p) else {}\n"
            if (key.indexOf("nucleus.") === 0) {
                var subKey = key.substring(8)
                script += "if 'nucleus' not in d: d['nucleus'] = {}\n"
                script += "d['nucleus']['" + subKey + "'] = " + JSON.stringify(val) + "\n"
            } else {
                script += "d['" + key + "'] = " + JSON.stringify(val) + "\n"
            }
            script += "json.dump(d, open(p, 'w'), indent=2)\n"
            Quickshell.execDetached(["python3", "-c", script])
        }

        // ── Minimal Island Mode State & Configuration ───────────────────────────
        property string minimalDockPosition: "top" // "top" | "bottom"
        property real minimalBarsY: 0
        property bool isDraggingMinimal: false
        property bool minimalCardExpanded: false
        property string minimalActiveView: "music" // "music" | "time"
        property string minimalSubSection: "Designs" // "Designs" | "Settings"
        property string selectedMinimalDesign: "minimal_digital" // "minimal_digital" | "valley_typo" | "tactical_capsule"
        property string minimalCapsuleStyle: "pill" // "pill" | "notch"

        property int previewIslandHeight: 28
        property int previewIslandWidth: 120
        property int previewIslandTopMargin: 8
        property int previewNotchEarRadius: 0
        property real previewIslandOpacity: 0.90
        property bool previewIslandBlur: false
        property int previewIslandBlurSize: 3
        property int previewIslandBlurPasses: 1
        property bool previewShowWorkspaceCapsule: true
        property bool previewIslandAutoHide: false
        property bool previewIslandSyncedLyrics: true

        readonly property real currentMinimalBarHeight: root.minimalCardExpanded ? (root.previewIslandHeight + 160) : root.previewIslandHeight
        readonly property real minimalMaxY: Math.max(0, 260 - currentMinimalBarHeight)

        Behavior on minimalBarsY {
            enabled: !root.isDraggingMinimal
            NumberAnimation {
                duration: 320
                easing.type: Easing.OutCubic
            }
        }

        function dockMinimalToTop() {
            root.isDraggingMinimal = false
            root.minimalDockPosition = "top"
            root.minimalBarsY = 0
            root.saveBarEdgeConfig("top")
        }

        function dockMinimalToBottom() {
            root.isDraggingMinimal = false
            root.minimalDockPosition = "bottom"
            root.minimalBarsY = root.minimalMaxY
            root.saveBarEdgeConfig("bottom")
        }

        FileView {
            id: tideUserConfigView
            path: (Quickshell.env("HOME") || "") + "/.config/tide-island/userconfig.json"
            watchChanges: true
            printErrors: false
            onLoaded: root.loadTideConfig()
            onFileChanged: tideUserConfigView.reload()
        }

        function loadTideConfig() {
            try {
                const raw = tideUserConfigView.text().trim()
                if (!raw) return
                const d = JSON.parse(raw)
                if (d.islandHeight !== undefined) root.previewIslandHeight = Number(d.islandHeight)
                if (d.islandWidth !== undefined) root.previewIslandWidth = Number(d.islandWidth)
                if (d.islandTopMargin !== undefined) root.previewIslandTopMargin = Number(d.islandTopMargin)
                if (d.notchMode !== undefined) root.minimalCapsuleStyle = d.notchMode ? "notch" : "pill"
                if (d.notchEarRadius !== undefined) root.previewNotchEarRadius = Number(d.notchEarRadius)
                if (d.islandBackgroundOpacity !== undefined) root.previewIslandOpacity = Number(d.islandBackgroundOpacity) / 100.0
                if (d.shellBlurEnabled !== undefined) root.previewIslandBlur = Boolean(d.shellBlurEnabled)
                if (d.shellBlurSize !== undefined) root.previewIslandBlurSize = Number(d.shellBlurSize)
                if (d.shellBlurPasses !== undefined) root.previewIslandBlurPasses = Number(d.shellBlurPasses)
                if (d.showWorkspaceCapsule !== undefined) root.previewShowWorkspaceCapsule = Boolean(d.showWorkspaceCapsule)
                if (d.islandAutoHideEnabled !== undefined) root.previewIslandAutoHide = Boolean(d.islandAutoHideEnabled)
            } catch (e) {
                console.warn("[ModesTab] Error loading tide-island/userconfig.json:", e)
            }
        }

        function saveTideConfig(key, val) {
            var script = "import json, os\n" +
                "home = os.environ.get('HOME', '')\n" +
                "p = os.path.join(home, '.config/tide-island/userconfig.json')\n" +
                "os.makedirs(os.path.dirname(p), exist_ok=True)\n" +
                "d = json.load(open(p)) if os.path.exists(p) else {}\n" +
                "d['" + key + "'] = " + JSON.stringify(val) + "\n" +
                "json.dump(d, open(p, 'w'), indent=2)\n" +
                "cdir = os.environ.get('CARBON_CONFIG_DIR', os.path.join(home, '.config/carbon'))\n" +
                "os.makedirs(cdir, exist_ok=True)\n" +
                "p2 = os.path.join(cdir, 'carbon-bar-position.json')\n" +
                "d2 = json.load(open(p2)) if os.path.exists(p2) else {}\n"
            if (key === "islandHeight") script += "d2['islandHeight'] = " + JSON.stringify(val) + "\n"
            else if (key === "islandWidth") script += "d2['islandWidth'] = " + JSON.stringify(val) + "\n"
            else if (key === "islandTopMargin") script += "d2['islandTopMargin'] = " + JSON.stringify(val) + "\n"
            else if (key === "notchEarRadius") script += "d2['notchEarRadius'] = " + JSON.stringify(val) + "\n"
            else if (key === "islandBackgroundOpacity") script += "d2['minimalOpacity'] = round(" + Number(val) + " / 100.0, 2)\n"
            else if (key === "shellBlurEnabled") script += "d2['minimalBlur'] = " + JSON.stringify(val) + "\n"
            script += "json.dump(d2, open(p2, 'w'), indent=2)\n"
            script += "p3 = os.path.join(home, '.config/hypr/carbon-bar-position.json')\n"
            script += "os.makedirs(os.path.dirname(p3), exist_ok=True)\n"
            script += "try:\n  json.dump(d2, open(p3, 'w'), indent=2)\nexcept Exception: pass\n"
            Quickshell.execDetached(["python3", "-c", script])
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // ===================================================================
            // 1. TOP HEADER: REACTBITS RUBBER-SEGMENT MODE SELECTOR
            // ===================================================================
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                Layout.topMargin: 8
                Layout.leftMargin: 16
                Layout.rightMargin: 16

                Rectangle {
                    id: modeTrack
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 24, 520)
                    height: 36
                    radius: 999
                    color: Qt.rgba(1, 1, 1, 0.05)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.12)

                    readonly property real segmentWidth: (width - 6) / 3

                    // Sliding Rubber Indicator Pill
                    Rectangle {
                        id: rubberPill
                        x: 3 + (root.currentMode * modeTrack.segmentWidth)
                        y: 3
                        width: modeTrack.segmentWidth
                        height: 30
                        radius: 999
                        color: CarbonCore.theme.primary
                        transformOrigin: Item.Center

                        Behavior on x {
                            NumberAnimation {
                                duration: 360
                                easing.type: Easing.OutBack
                                easing.overshoot: 1.15
                            }
                        }

                        // Rubber stretch & squash animation on mode switch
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
                            model: [
                                { name: "Screen Notch", glyph: "󰹑" },
                                { name: "Minimal Island", glyph: "󰝥" },
                                { name: "Vanish", glyph: "󱐋" }
                            ]

                            delegate: Item {
                                required property int index
                                required property var modelData

                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: modelData.glyph
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(13)
                                        color: root.currentMode === index ? (CarbonCore.theme.m3onPrimary || "#000000") : Qt.rgba(1, 1, 1, 0.65)
                                    }

                                    Text {
                                        text: modelData.name
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                        font.weight: root.currentMode === index ? Font.Bold : Font.Medium
                                        color: root.currentMode === index ? (CarbonCore.theme.m3onPrimary || "#000000") : Qt.rgba(1, 1, 1, 0.75)
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.currentMode !== index) {
                                            rubberAnim.restart()
                                            root.currentMode = index
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ===================================================================
            // 2. MAIN CONTENT STACK ACCORDING TO ACTIVE MODE
            // ===================================================================
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // ---------------------------------------------------------------
                // MODE 0: SCREEN NOTCH (Complete Blueprint & Configurator)
                // ---------------------------------------------------------------
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.currentMode === 0
                    spacing: 0

                    // ── 2a. Blueprint Canvas Preview Section ───────────────────
                    Item {
                        id: blueprintSection
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.centerExpanded ? 340 : 260
                        Layout.minimumHeight: 240
                        clip: true

                        Behavior on Layout.preferredHeight {
                            NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                        }

                        // Inset Rounded Card Container with 1px border
                        Rectangle {
                            id: blueprintCard
                            anchors.fill: parent
                            anchors.margins: 14
                            radius: 14
                            color: Qt.rgba(0, 0, 0, 0.40)
                            border.color: Qt.rgba(1, 1, 1, 0.12)
                            border.width: 1
                            clip: true

                            // ── Plain Dotted Matrix Canvas (Crisp 1.2px dots, 18px grid) ──
                            Canvas {
                                id: blueprintDots
                                anchors.fill: parent
                                opacity: 0.22
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.fillStyle = "#FFFFFF"
                                    var spacing = 18
                                    for (var x = spacing / 2; x < width; x += spacing) {
                                        for (var y = spacing / 2; y < height; y += spacing) {
                                            ctx.beginPath()
                                            ctx.arc(x, y, 1.2, 0, Math.PI * 2)
                                            ctx.fill()
                                        }
                                    }
                                }
                            }

                            // ── Rounded Mask for Workspace (Keeps bars cleanly inside card boundary) ──
                            Item {
                                id: blueprintMask
                                anchors.fill: blueprintWorkspace
                                visible: false
                                layer.enabled: true
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 13
                                    color: "#FFFFFFFF"
                                }
                            }

                            // ── Blueprint Screen Workspace (Connected to Card Borders, 1px Margin) ──
                            Item {
                                id: blueprintWorkspace
                                anchors.fill: parent
                                anchors.margins: 1
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: blueprintMask
                                }

                                // Top Border Snap Flash Effect
                                Rectangle {
                                    id: topSnapFlash
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 3
                                    color: CarbonCore.theme.primary
                                    opacity: 0.0
                                    z: 30

                                    SequentialAnimation {
                                        id: topFlashAnim
                                        NumberAnimation { target: topSnapFlash; property: "opacity"; to: 0.85; duration: 80; easing.type: Easing.OutQuad }
                                        NumberAnimation { target: topSnapFlash; property: "opacity"; to: 0.0; duration: 320; easing.type: Easing.OutQuad }
                                    }
                                }

                                // Bottom Border Snap Flash Effect
                                Rectangle {
                                    id: bottomSnapFlash
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 3
                                    color: CarbonCore.theme.primary
                                    opacity: 0.0
                                    z: 30

                                    SequentialAnimation {
                                        id: bottomFlashAnim
                                        NumberAnimation { target: bottomSnapFlash; property: "opacity"; to: 0.85; duration: 80; easing.type: Easing.OutQuad }
                                        NumberAnimation { target: bottomSnapFlash; property: "opacity"; to: 0.0; duration: 320; easing.type: Easing.OutQuad }
                                    }
                                }

                                // Top Dock Receiver Bay (Faint dashed bay shown while dragging)
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: root.previewNotchHeight
                                    color: root.notchBarsY < (root.notchMaxY * 0.35) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.08) : "transparent"
                                    border.color: root.notchBarsY < (root.notchMaxY * 0.35) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40) : Qt.rgba(1, 1, 1, 0.10)
                                    border.width: 1
                                    opacity: (root.isDraggingNotch && root.notchBarsY > 15) ? 1.0 : 0.0
                                    z: 1
                                    Behavior on opacity { NumberAnimation { duration: 180 } }
                                    Behavior on color { ColorAnimation { duration: 180 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "↑ RELEASE TO DOCK TO TOP BEZEL"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                        font.weight: Font.Bold
                                        color: CarbonCore.theme.primary
                                        visible: parent.opacity > 0.5
                                    }
                                }

                                // Bottom Dock Receiver Bay (Faint dashed bay shown while dragging)
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: root.previewNotchHeight
                                    color: root.notchBarsY > (root.notchMaxY * 0.65) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.08) : "transparent"
                                    border.color: root.notchBarsY > (root.notchMaxY * 0.65) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40) : Qt.rgba(1, 1, 1, 0.10)
                                    border.width: 1
                                    opacity: (root.isDraggingNotch && root.notchBarsY < (root.notchMaxY - 15)) ? 1.0 : 0.0
                                    z: 1
                                    Behavior on opacity { NumberAnimation { duration: 180 } }
                                    Behavior on color { ColorAnimation { duration: 180 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "↓ RELEASE TO DOCK TO BOTTOM BEZEL"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                        font.weight: Font.Bold
                                        color: CarbonCore.theme.primary
                                        visible: parent.opacity > 0.5
                                    }
                                }

                                // Drop / Rise Connection Traces Canvas (Vertical Guide Lines)
                                Canvas {
                                    id: notchTraceCanvas
                                    anchors.fill: parent
                                    visible: root.notchBarsY > 3 && root.notchBarsY < (root.notchMaxY - 3)
                                    z: 2

                                    Connections {
                                        target: root
                                        function onNotchBarsYChanged() {
                                            notchTraceCanvas.requestPaint()
                                        }
                                    }

                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)

                                        var inUpperHalf = root.notchBarsY <= (root.notchMaxY * 0.5)
                                        var yTarget = inUpperHalf ? 0 : height
                                        var yNotch = inUpperHalf ? root.notchBarsY : (root.notchBarsY + root.currentBarHeight)

                                        ctx.strokeStyle = Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.45)
                                        ctx.lineWidth = 1.0
                                        ctx.setLineDash([3, 3])

                                        // Left ear tip
                                        var leftEarX = Math.round(leftBarWrapper.x + leftBarWrapper.width)
                                        ctx.beginPath()
                                        ctx.moveTo(1, yTarget)
                                        ctx.lineTo(1, yNotch)
                                        ctx.moveTo(leftEarX, yTarget)
                                        ctx.lineTo(leftEarX, yNotch)
                                        ctx.stroke()

                                        // Center ear tips
                                        var centerLeftX = Math.round(centerBarWrapper.x)
                                        var centerRightX = Math.round(centerBarWrapper.x + centerBarWrapper.width)
                                        ctx.beginPath()
                                        ctx.moveTo(centerLeftX, yTarget)
                                        ctx.lineTo(centerLeftX, yNotch)
                                        ctx.moveTo(centerRightX, yTarget)
                                        ctx.lineTo(centerRightX, yNotch)
                                        ctx.stroke()

                                        // Right ear tips
                                        var rightEarX = Math.round(rightBarWrapper.x)
                                        var rightEdgeX = Math.round(width - 1)
                                        ctx.beginPath()
                                        ctx.moveTo(rightEarX, yTarget)
                                        ctx.lineTo(rightEarX, yNotch)
                                        ctx.moveTo(rightEdgeX, yTarget)
                                        ctx.lineTo(rightEdgeX, yNotch)
                                        ctx.stroke()
                                    }
                                }

                                // ── UNIFIED DRAGGABLE NOTCH CONTAINER (All bars move in unison) ──
                                Item {
                                    id: notchBarsContainer
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    y: root.notchBarsY
                                    height: root.currentBarHeight
                                    z: 10
                                    scale: root.isDraggingNotch ? 0.985 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                    MouseArea {
                                        id: notchUnifiedDragArea
                                        anchors.fill: parent
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                        property real startWorkspaceY: 0
                                        property real startNotchY: 0
                                        property bool movedBeyondThreshold: false

                                        onPressed: (mouse) => {
                                            var pt = mapToItem(blueprintWorkspace, mouse.x, mouse.y)
                                            startWorkspaceY = pt.y
                                            startNotchY = root.notchBarsY
                                            movedBeyondThreshold = false
                                            root.isDraggingNotch = true
                                        }

                                        onPositionChanged: (mouse) => {
                                            if (!pressed) return
                                            var pt = mapToItem(blueprintWorkspace, mouse.x, mouse.y)
                                            var delta = pt.y - startWorkspaceY
                                            if (Math.abs(delta) > 3) {
                                                movedBeyondThreshold = true
                                            }
                                            var newY = startNotchY + delta
                                            var maxY = root.notchMaxY
                                            root.notchBarsY = Math.max(0, Math.min(maxY, newY))

                                            // Realtime edge synchronization when dragging across midpoint
                                            if (root.notchBarsY > (maxY * 0.5) && root.notchDockPosition !== "bottom") {
                                                root.notchDockPosition = "bottom"
                                                root.saveBarEdgeConfig("bottom")
                                                bottomFlashAnim.restart()
                                            } else if (root.notchBarsY <= (maxY * 0.5) && root.notchDockPosition !== "top") {
                                                root.notchDockPosition = "top"
                                                root.saveBarEdgeConfig("top")
                                                topFlashAnim.restart()
                                            }
                                        }

                                        onReleased: (mouse) => {
                                            root.isDraggingNotch = false
                                            if (!movedBeyondThreshold) {
                                                // Click inside center bar region toggles expansion
                                                var localX = mouse.x
                                                if (localX >= centerBarWrapper.x && localX <= (centerBarWrapper.x + centerBarWrapper.width)) {
                                                    root.centerExpanded = !root.centerExpanded
                                                    return
                                                }
                                            }
                                            // Finished dragging: snap target docking border
                                            var maxY = root.notchMaxY
                                            if (root.notchBarsY > (maxY * 0.5)) {
                                                root.dockToBottom()
                                            } else {
                                                root.dockToTop()
                                            }
                                        }
                                    }

                                    // ── 1. LEFT NOTCH BAR (Flush Left Edge, Fillet on Right) ──
                                    Item {
                                        id: leftBarWrapper
                                        anchors.left: parent.left
                                        y: root.notchBarsY > (root.notchMaxY * 0.5) ? (parent.height - height) : 0
                                        width: leftNotchBar.width
                                        height: leftNotchBar.height
                                        z: 2

                                        UiAtoms.NotchContainer {
                                            id: leftNotchBar
                                            leftFillet: false
                                            rightFillet: true
                                            filletRadius: root.previewEarRadius
                                            bottomRadius: root.previewBottomRadius
                                            notchOpacity: root.previewNotchOpacity
                                            implicitHeight: root.previewNotchHeight
                                            height: root.previewNotchHeight
                                            attachedBottom: root.notchBarsY > (root.notchMaxY * 0.5)
                                            horizontalPadding: 10
                                            contentSpacing: 8
                                            mouseArea.enabled: false

                                            // Brand Logo Button
                                            Rectangle {
                                                z: 2
                                                width: 22
                                                height: 22
                                                radius: 6
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: logoBtnMouse.containsMouse ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : "transparent"
                                                border.color: logoBtnMouse.containsMouse ? CarbonCore.theme.primary : "transparent"
                                                border.width: 1

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: root.selectedLogo
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(14)
                                                    color: CarbonCore.theme.primary
                                                }

                                                MouseArea {
                                                    id: logoBtnMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {}
                                                }
                                            }

                                            // Workspace Switcher Pills (Interactive)
                                            Row {
                                                z: 2
                                                spacing: 4
                                                anchors.verticalCenter: parent.verticalCenter

                                                Repeater {
                                                    model: [1, 2, 3, 4]
                                                    delegate: Rectangle {
                                                        required property int modelData
                                                        readonly property bool isSelected: root.activePreviewWorkspace === modelData

                                                        width: isSelected ? 22 : 16
                                                        height: 18
                                                        radius: 5
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        color: isSelected ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.22) : (wsMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                                                        border.color: isSelected ? CarbonCore.theme.primary : "transparent"
                                                        border.width: 1

                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: isSelected ? root.selectedActiveGlyph : root.selectedInactiveGlyph
                                                            font.family: CarbonCore.theme.fontMono
                                                            font.pixelSize: CarbonCore.theme.fontPx(10)
                                                            color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.50)
                                                        }

                                                        MouseArea {
                                                            id: wsMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.activePreviewWorkspace = modelData
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // ── 2. CENTER NOTCH BAR (Fillets on Both Sides, Expandable) ──
                                    Item {
                                        id: centerBarWrapper
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: root.notchBarsY > (root.notchMaxY * 0.5) ? (parent.height - height) : 0
                                        width: centerNotchBar.width
                                        height: centerNotchBar.height
                                        z: root.centerExpanded ? 20 : 3

                                        UiAtoms.NotchContainer {
                                            id: centerNotchBar
                                            leftFillet: true
                                            rightFillet: true
                                            filletRadius: root.previewEarRadius
                                            bottomRadius: root.centerExpanded ? 18 : root.previewBottomRadius
                                            notchOpacity: root.previewNotchOpacity
                                            implicitHeight: root.centerExpanded ? 240 : root.previewNotchHeight
                                            implicitWidth: root.centerExpanded ? Math.min(blueprintCard.width - 40, 560) : (contentImplicitWidth + (leftFillet ? filletRadius : 0) + (rightFillet ? filletRadius : 0) + (horizontalPadding * 2))
                                            height: implicitHeight
                                            width: implicitWidth
                                            attachedBottom: root.notchBarsY > (root.notchMaxY * 0.5)
                                            horizontalPadding: 12
                                            contentSpacing: 8
                                            mouseArea.enabled: false

                                            // Compact Content (visible when not expanded)
                                            Row {
                                                id: centerBarContent
                                                spacing: 8
                                                height: parent.height
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: !root.centerExpanded

                                                // Titan Clock
                                                Text {
                                                    text: "10:19"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(12.5)
                                                    font.weight: Font.Bold
                                                    color: CarbonCore.theme.primary
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                // Separator
                                                Text {
                                                    text: "|"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                                    color: Qt.rgba(1, 1, 1, 0.25)
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                // Spinning Disc Glyph
                                                Text {
                                                    text: "󰝚"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(12)
                                                    color: CarbonCore.theme.primary
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                // Track title
                                                Text {
                                                    text: "Do I Wanna Know? • Arctic Monkeys"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                                    font.weight: Font.Medium
                                                    color: Qt.rgba(1, 1, 1, 0.85)
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }

                                            // Expanded Pavilion Content (reparented directly to centerNotchBar)
                                            ColumnLayout {
                                                id: centerExpandedContent
                                                parent: centerNotchBar
                                                anchors.fill: parent
                                                anchors.margins: 14
                                                anchors.leftMargin: root.previewEarRadius + 14
                                                anchors.rightMargin: root.previewEarRadius + 14
                                                visible: root.centerExpanded
                                                spacing: 10
                                                z: 5

                                                // Pavilion Header
                                                RowLayout {
                                                    Layout.fillWidth: true

                                                    Text {
                                                        text: "CENTER NOTCH PAVILION // PREVIEW"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                                        font.weight: Font.Bold
                                                        color: CarbonCore.theme.primary
                                                    }

                                                    Item { Layout.fillWidth: true }

                                                    Rectangle {
                                                        Layout.preferredWidth: 18
                                                        Layout.preferredHeight: 18
                                                        radius: 4
                                                        color: Qt.rgba(1, 1, 1, 0.10)

                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "✕"
                                                            font.pixelSize: 10
                                                            color: Qt.rgba(1, 1, 1, 0.70)
                                                        }

                                                        MouseArea {
                                                            anchors.fill: parent
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: root.centerExpanded = false
                                                        }
                                                    }
                                                }

                                                // 3-Column Architecture
                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    spacing: 12

                                                    // Column 1: Tactical Agenda Preview
                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        radius: 8
                                                        color: Qt.rgba(1, 1, 1, 0.03)
                                                        border.color: Qt.rgba(1, 1, 1, 0.06)
                                                        border.width: 1

                                                        ColumnLayout {
                                                            anchors.centerIn: parent
                                                            spacing: 4

                                                            Text {
                                                                text: "[ IN PROGRESS ]"
                                                                font.family: CarbonCore.theme.fontMono
                                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                                font.weight: Font.Bold
                                                                color: CarbonCore.theme.primary
                                                            }
                                                            Text {
                                                                text: "Design Sync @ 11:30"
                                                                font.family: CarbonCore.theme.font
                                                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                                                color: Qt.rgba(1, 1, 1, 0.80)
                                                            }
                                                        }
                                                    }

                                                    // Column 2: Animated Tactical Chronometer Preview
                                                    Rectangle {
                                                        Layout.preferredWidth: 180
                                                        Layout.fillHeight: true
                                                        radius: 10
                                                        color: Qt.rgba(0, 0, 0, 0.35)
                                                        border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.35)
                                                        border.width: 1
                                                        clip: true

                                                        RichWidgets.TacticalChronometer {
                                                            anchors.centerIn: parent
                                                            width: parent.width - 8
                                                            height: parent.height - 8
                                                        }
                                                    }

                                                    // Column 3: Lyrics Stream Preview
                                                    Rectangle {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true
                                                        radius: 8
                                                        color: Qt.rgba(1, 1, 1, 0.03)
                                                        border.color: Qt.rgba(1, 1, 1, 0.06)
                                                        border.width: 1

                                                        ColumnLayout {
                                                            anchors.centerIn: parent
                                                            spacing: 4

                                                            Text {
                                                                text: "CAIRO // LYRICS"
                                                                font.family: CarbonCore.theme.fontMono
                                                                font.pixelSize: CarbonCore.theme.fontPx(8)
                                                                color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.70)
                                                            }
                                                            Text {
                                                                text: "Crawlin' back to you..."
                                                                font.family: CarbonCore.theme.font
                                                                font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                                                font.weight: Font.DemiBold
                                                                color: CarbonCore.theme.primary
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // ── 3. RIGHT NOTCH BAR (Flush Right Edge, Fillet on Left) ──
                                    Item {
                                        id: rightBarWrapper
                                        anchors.right: parent.right
                                        y: root.notchBarsY > (root.notchMaxY * 0.5) ? (parent.height - height) : 0
                                        width: rightNotchBar.width
                                        height: rightNotchBar.height
                                        z: 2

                                        UiAtoms.NotchContainer {
                                            id: rightNotchBar
                                            leftFillet: true
                                            rightFillet: false
                                            filletRadius: root.previewEarRadius
                                            bottomRadius: root.previewBottomRadius
                                            notchOpacity: root.previewNotchOpacity
                                            implicitHeight: root.previewNotchHeight
                                            height: root.previewNotchHeight
                                            attachedBottom: root.notchBarsY > (root.notchMaxY * 0.5)
                                            horizontalPadding: 10
                                            contentSpacing: 8
                                            mouseArea.enabled: false

                                            Row {
                                                id: rightBarContent
                                                spacing: 8
                                                height: parent.height
                                                anchors.verticalCenter: parent.verticalCenter

                                                Text {
                                                    text: "󰕾"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(12)
                                                    color: Qt.rgba(1, 1, 1, 0.70)
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                Text {
                                                    text: "󰤨"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(12)
                                                    color: Qt.rgba(1, 1, 1, 0.70)
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                Text {
                                                    text: "󰁹 98%"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                                    font.weight: Font.DemiBold
                                                    color: CarbonCore.theme.primary
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                Rectangle {
                                                    width: 16
                                                    height: 16
                                                    radius: 4
                                                    color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20)
                                                    anchors.verticalCenter: parent.verticalCenter

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "󰐥"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: 10
                                                        color: CarbonCore.theme.primary
                                                    }
                                                }
                                            }
                                        }
                                    }
                                } // end notchBarsContainer
                            } // end blueprintWorkspace
                    } // end blueprintCard
                } // end blueprintSection

                    // ── 2b. Separator Hairline with Reset Bar Button ────────────
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Qt.rgba(1, 1, 1, 0.08)
                    }

                    // ── 2c. Sub-Section Switcher: "Designs" vs "Settings" ──────
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        Layout.leftMargin: 16
                        Layout.rightMargin: 16

                        RowLayout {
                            anchors.fill: parent

                            // Segmented Tab Switcher
                            Rectangle {
                                height: 30
                                width: 180
                                radius: 8
                                color: Qt.rgba(0, 0, 0, 0.25)
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 0

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 7
                                        color: root.activeSubSection === "Designs" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : "transparent"
                                        border.color: root.activeSubSection === "Designs" ? CarbonCore.theme.primary : "transparent"
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰙵  Designs"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: root.activeSubSection === "Designs" ? Font.Bold : Font.Normal
                                            color: root.activeSubSection === "Designs" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.activeSubSection = "Designs"
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 7
                                        color: root.activeSubSection === "Settings" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : "transparent"
                                        border.color: root.activeSubSection === "Settings" ? CarbonCore.theme.primary : "transparent"
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰒓  Settings"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: root.activeSubSection === "Settings" ? Font.Bold : Font.Normal
                                            color: root.activeSubSection === "Settings" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.activeSubSection = "Settings"
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Mode Enable / Disable Toggle Button
                            Rectangle {
                                readonly property bool isEnabled: root.activeSystemMode === "notch" || root.activeSystemMode === "pill"
                                height: 28
                                width: notchModeToggleRow.implicitWidth + 24
                                radius: 6
                                color: isEnabled 
                                    ? (notchModeToggleMouse.containsMouse ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.28) : Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18))
                                    : (notchModeToggleMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.25))
                                border.color: isEnabled ? CarbonCore.theme.primary : (notchModeToggleMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.12))
                                border.width: 1

                                RowLayout {
                                    id: notchModeToggleRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: parent.parent.isEnabled ? "󰄬" : "󰄱"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                        color: parent.parent.isEnabled ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.50)
                                    }

                                    Text {
                                        text: parent.parent.isEnabled ? "Notch Mode Enabled" : "Enable Notch Mode"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                        font.weight: Font.DemiBold
                                        color: parent.parent.isEnabled ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.85)
                                    }
                                }

                                MouseArea {
                                    id: notchModeToggleMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (parent.isEnabled) {
                                            root.activateMode("nucleus")
                                        } else {
                                            root.activateMode("notch")
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── 2d. Scrollable Controls Body ───────────────────────────
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Flickable {
                            id: controlsFlickable
                            anchors.fill: parent
                            contentWidth: width
                            contentHeight: controlsColumn.implicitHeight + 30
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: controlsColumn
                                width: controlsFlickable.width - 32
                                x: 16
                                y: 8
                                spacing: 14

                                // ===============================================
                                // SUB-SECTION 1: DESIGNS
                                // ===============================================
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: root.activeSubSection === "Designs"
                                    spacing: 14

                                    // ── Bottom Bar Active Quick Banner ───────────
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 38
                                        radius: 8
                                        color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.12)
                                        border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.35)
                                        border.width: 1
                                        visible: root.notchDockPosition === "bottom"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 10

                                            Text {
                                                text: "󰘕"
                                                font.family: CarbonCore.theme.fontMono
                                                font.pixelSize: CarbonCore.theme.fontPx(14)
                                                color: CarbonCore.theme.primary
                                            }

                                            Text {
                                                text: "Bottom Notch Bar Active — Bezel-docked geometry engaged."
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                                font.weight: Font.Medium
                                                color: Qt.rgba(1, 1, 1, 0.90)
                                            }

                                            Item { Layout.fillWidth: true }

                                            Rectangle {
                                                Layout.preferredHeight: 24
                                                Layout.preferredWidth: 154
                                                radius: 5
                                                color: CarbonCore.theme.primary

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "Configure Bottom Bar 󰄾"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                                    font.weight: Font.Bold
                                                    color: CarbonCore.theme.m3onPrimary || "#000000"
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.activeSubSection = "Settings"
                                                }
                                            }
                                        }
                                    }

                                    // ── 1. Animated Center Clock Customizer ────
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: clockSecCol.implicitHeight + 28
                                        radius: 12
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: clockSecCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: 10

                                            RowLayout {
                                                Layout.fillWidth: true

                                                ColumnLayout {
                                                    spacing: 2
                                                    Text {
                                                        text: "Animated Center Chronometer"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(13)
                                                        font.weight: Font.Bold
                                                        color: Qt.rgba(1, 1, 1, 0.95)
                                                    }
                                                    Text {
                                                        text: "Aesthetic animated clock displayed when the center notch pavilion opens."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                                        color: Qt.rgba(1, 1, 1, 0.50)
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    Layout.preferredWidth: 108
                                                    Layout.preferredHeight: 22
                                                    radius: 4
                                                    color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15)
                                                    border.color: CarbonCore.theme.primary
                                                    border.width: 1

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "CENTER PAVILION"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                        font.weight: Font.Bold
                                                        color: CarbonCore.theme.primary
                                                    }
                                                }
                                            }

                                            // Clock Design Cards
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 10

                                                // Design 1: Tactical Chronometer (Default)
                                                Rectangle {
                                                    Layout.preferredWidth: 190
                                                    Layout.preferredHeight: 88
                                                    radius: 8
                                                    color: root.selectedClockDesign === "tactical_chrono" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.12) : Qt.rgba(1, 1, 1, 0.03)
                                                    border.color: root.selectedClockDesign === "tactical_chrono" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.10)
                                                    border.width: root.selectedClockDesign === "tactical_chrono" ? 1.5 : 1

                                                    ColumnLayout {
                                                        anchors.fill: parent
                                                        anchors.margins: 10
                                                        spacing: 4

                                                        RowLayout {
                                                            Layout.fillWidth: true
                                                            Text {
                                                                text: "󰥔  Tactical Chrono"
                                                                font.family: CarbonCore.theme.font
                                                                font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                                font.weight: Font.Bold
                                                                color: CarbonCore.theme.primary
                                                            }
                                                            Item { Layout.fillWidth: true }
                                                            Text {
                                                                text: "ACTIVE"
                                                                font.family: CarbonCore.theme.fontMono
                                                                font.pixelSize: CarbonCore.theme.fontPx(8)
                                                                font.weight: Font.Bold
                                                                color: CarbonCore.theme.primary
                                                            }
                                                        }

                                                        Text {
                                                            text: "Dual-ring orbital chronometer with rotating reticle, pulsing seconds & date."
                                                            font.family: CarbonCore.theme.font
                                                            font.pixelSize: CarbonCore.theme.fontPx(9)
                                                            color: Qt.rgba(1, 1, 1, 0.60)
                                                            wrapMode: Text.WordWrap
                                                            Layout.fillWidth: true
                                                        }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.selectedClockDesign = "tactical_chrono"
                                                    }
                                                }

                                                // Design 2: Coming Soon Slot
                                                Rectangle {
                                                    Layout.preferredWidth: 170
                                                    Layout.preferredHeight: 88
                                                    radius: 8
                                                    color: Qt.rgba(1, 1, 1, 0.02)
                                                    border.color: Qt.rgba(1, 1, 1, 0.06)
                                                    border.width: 1

                                                    ColumnLayout {
                                                        anchors.centerIn: parent
                                                        spacing: 4

                                                        Text {
                                                            text: "+ DESIGN SLOT"
                                                            font.family: CarbonCore.theme.fontMono
                                                            font.pixelSize: CarbonCore.theme.fontPx(10)
                                                            font.weight: Font.Bold
                                                            color: Qt.rgba(1, 1, 1, 0.35)
                                                            Layout.alignment: Qt.AlignHCenter
                                                        }
                                                        Text {
                                                            text: "Coming soon"
                                                            font.family: CarbonCore.theme.font
                                                            font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                            color: Qt.rgba(1, 1, 1, 0.25)
                                                            Layout.alignment: Qt.AlignHCenter
                                                        }
                                                    }
                                                }

                                                // Design 3: Coming Soon Slot
                                                Rectangle {
                                                    Layout.preferredWidth: 170
                                                    Layout.preferredHeight: 88
                                                    radius: 8
                                                    color: Qt.rgba(1, 1, 1, 0.02)
                                                    border.color: Qt.rgba(1, 1, 1, 0.06)
                                                    border.width: 1

                                                    ColumnLayout {
                                                        anchors.centerIn: parent
                                                        spacing: 4

                                                        Text {
                                                            text: "+ DESIGN SLOT"
                                                            font.family: CarbonCore.theme.fontMono
                                                            font.pixelSize: CarbonCore.theme.fontPx(10)
                                                            font.weight: Font.Bold
                                                            color: Qt.rgba(1, 1, 1, 0.35)
                                                            Layout.alignment: Qt.AlignHCenter
                                                        }
                                                        Text {
                                                            text: "Coming soon"
                                                            font.family: CarbonCore.theme.font
                                                            font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                            color: Qt.rgba(1, 1, 1, 0.25)
                                                            Layout.alignment: Qt.AlignHCenter
                                                        }
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }
                                            }
                                        }
                                    }

                                    // ── 2. Workspace Indicator Glyphs Customizer ──
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: wsSecCol.implicitHeight + 28
                                        radius: 12
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: wsSecCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: 10

                                            ColumnLayout {
                                                spacing: 2
                                                Text {
                                                    text: "Workspace Indicator Glyphs"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(13)
                                                    font.weight: Font.Bold
                                                    color: Qt.rgba(1, 1, 1, 0.95)
                                                }
                                                Text {
                                                    text: "Iconography and glyph styling of active and inactive workspaces. Updates blueprint immediately."
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                                    color: Qt.rgba(1, 1, 1, 0.50)
                                                }
                                            }

                                            // Glyphs Grid
                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: 10

                                                Repeater {
                                                    model: [
                                                        { name: "Diamonds", active: "◆", inactive: "◇" },
                                                        { name: "Orbs / Dots", active: "●", inactive: "○" },
                                                        { name: "Tactile Bars", active: "━", inactive: "─" },
                                                        { name: "Cyber Squares", active: "■", inactive: "□" },
                                                        { name: "Numerals", active: "1", inactive: "•" },
                                                        { name: "Roman", active: "I", inactive: "•" }
                                                    ]

                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        readonly property bool isSelected: root.selectedActiveGlyph === modelData.active

                                                        width: 154
                                                        height: 52
                                                        radius: 8
                                                        color: isSelected ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.12) : (glyphMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, 0.02))
                                                        border.color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.08)
                                                        border.width: isSelected ? 1.5 : 1

                                                        RowLayout {
                                                            anchors.fill: parent
                                                            anchors.margins: 10
                                                            spacing: 8

                                                            ColumnLayout {
                                                                Layout.fillWidth: true
                                                                spacing: 2

                                                                Text {
                                                                    text: modelData.name
                                                                    font.family: CarbonCore.theme.font
                                                                    font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                                                    font.weight: isSelected ? Font.Bold : Font.Medium
                                                                    color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.85)
                                                                }

                                                                Text {
                                                                    text: modelData.active + "  " + modelData.inactive + "  " + modelData.inactive + "  " + modelData.inactive
                                                                    font.family: "JetBrainsMono Nerd Font"
                                                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                                                    color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.45)
                                                                }
                                                            }

                                                            Text {
                                                                visible: isSelected
                                                                text: "✓"
                                                                font.family: CarbonCore.theme.fontMono
                                                                font.pixelSize: CarbonCore.theme.fontPx(12)
                                                                color: CarbonCore.theme.primary
                                                            }
                                                        }

                                                        MouseArea {
                                                            id: glyphMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                root.selectedActiveGlyph = modelData.active
                                                                root.selectedInactiveGlyph = modelData.inactive
                                                                if (typeof CarbonCore.theme !== "undefined") {
                                                                    CarbonCore.theme.workspaceActiveGlyph = modelData.active
                                                                    CarbonCore.theme.workspaceInactiveGlyph = modelData.inactive
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // ── 3. Workspace Switcher Logo Customizer ──
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: logoSecCol.implicitHeight + 28
                                        radius: 12
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: logoSecCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: 10

                                            ColumnLayout {
                                                spacing: 2
                                                Text {
                                                    text: "Workspace Switcher Distro Logo"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(13)
                                                    font.weight: Font.Bold
                                                    color: Qt.rgba(1, 1, 1, 0.95)
                                                }
                                                Text {
                                                    text: "Choose the emblem displayed beside the workspaces in the left notch. Updates blueprint immediately."
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                                    color: Qt.rgba(1, 1, 1, 0.50)
                                                }
                                            }

                                            // Logos Grid
                                            Flow {
                                                Layout.fillWidth: true
                                                spacing: 10

                                                Repeater {
                                                    model: [
                                                        { name: "Arch Linux", icon: "󰣇" },
                                                        { name: "Carbon Shell", icon: "󰮔" },
                                                        { name: "NixOS", icon: "󰌽" },
                                                        { name: "Debian", icon: "󰊠" },
                                                        { name: "Fedora", icon: "󰣚" },
                                                        { name: "Apple Minimal", icon: "󰀵" },
                                                        { name: "Rocket Launch", icon: "󰄛" }
                                                    ]

                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        readonly property bool isSelected: root.selectedLogo === modelData.icon

                                                        width: 130
                                                        height: 48
                                                        radius: 8
                                                        color: isSelected ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.12) : (logoMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, 0.02))
                                                        border.color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.08)
                                                        border.width: isSelected ? 1.5 : 1

                                                        RowLayout {
                                                            anchors.fill: parent
                                                            anchors.margins: 8
                                                            spacing: 8

                                                            Text {
                                                                text: modelData.icon
                                                                font.family: "JetBrainsMono Nerd Font"
                                                                font.pixelSize: CarbonCore.theme.fontPx(16)
                                                                color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.75)
                                                            }

                                                            Text {
                                                                text: modelData.name
                                                                font.family: CarbonCore.theme.font
                                                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                                                font.weight: isSelected ? Font.Bold : Font.Normal
                                                                color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.75)
                                                                elide: Text.ElideRight
                                                                Layout.fillWidth: true
                                                            }
                                                        }

                                                        MouseArea {
                                                            id: logoMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: {
                                                                root.selectedLogo = modelData.icon
                                                                if (typeof CarbonCore.theme !== "undefined") {
                                                                    CarbonCore.theme.distroIcon = modelData.icon
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // ===============================================
                                // SUB-SECTION 2: GENERAL NOTCH SETTINGS
                                // ===============================================
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: root.activeSubSection === "Settings"
                                    spacing: 14

                                    // ── Top Bezel Status Card ──
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 48
                                        radius: 10
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1
                                        visible: root.notchDockPosition === "top"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 14
                                            spacing: 10

                                            Text {
                                                text: "󰘚"
                                                font.family: CarbonCore.theme.fontMono
                                                font.pixelSize: CarbonCore.theme.fontPx(14)
                                                color: CarbonCore.theme.primary
                                            }

                                            ColumnLayout {
                                                spacing: 1
                                                Text {
                                                    text: "Top Bezel Dock Active"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                    font.weight: Font.Bold
                                                    color: Qt.rgba(1, 1, 1, 0.90)
                                                }
                                                Text {
                                                    text: "Drag the blueprint bar downward to dock to bottom and reveal bottom bar controls."
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                    color: Qt.rgba(1, 1, 1, 0.45)
                                                }
                                            }

                                            Item { Layout.fillWidth: true }

                                            Rectangle {
                                                Layout.preferredHeight: 24
                                                Layout.preferredWidth: 130
                                                radius: 5
                                                color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15)
                                                border.color: CarbonCore.theme.primary
                                                border.width: 1

                                                RowLayout {
                                                    anchors.centerIn: parent
                                                    spacing: 4
                                                    Text {
                                                        text: "󰘕"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(10)
                                                        color: CarbonCore.theme.primary
                                                    }
                                                    Text {
                                                        text: "Dock to Bottom"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        font.weight: Font.DemiBold
                                                        color: CarbonCore.theme.primary
                                                    }
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.dockToBottom()
                                                }
                                            }
                                        }
                                    }

                                    // ── Dedicated Bottom Bar Configuration Card ──
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: bottomBarCol.implicitHeight + 28
                                        radius: 12
                                        color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.08)
                                        border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.35)
                                        border.width: 1
                                        visible: root.notchDockPosition === "bottom"

                                        ColumnLayout {
                                            id: bottomBarCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: 12

                                            RowLayout {
                                                Layout.fillWidth: true

                                                ColumnLayout {
                                                    spacing: 2
                                                    Text {
                                                        text: "󰘕  Bottom Bar Configuration & Bezel Dynamics"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(13)
                                                        font.weight: Font.Bold
                                                        color: CarbonCore.theme.primary
                                                    }
                                                    Text {
                                                        text: "Settings tailored for when notch bars are docked to the bottom of the screen."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                                        color: Qt.rgba(1, 1, 1, 0.60)
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    Layout.preferredHeight: 24
                                                    Layout.preferredWidth: 124
                                                    radius: 5
                                                    color: Qt.rgba(1, 1, 1, 0.08)
                                                    border.color: Qt.rgba(1, 1, 1, 0.15)
                                                    border.width: 1

                                                    RowLayout {
                                                        anchors.centerIn: parent
                                                        spacing: 4
                                                        Text {
                                                            text: "󰘚"
                                                            font.family: CarbonCore.theme.fontMono
                                                            font.pixelSize: CarbonCore.theme.fontPx(10)
                                                            color: CarbonCore.theme.primary
                                                        }
                                                        Text {
                                                            text: "Dock to Top"
                                                            font.family: CarbonCore.theme.font
                                                            font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                            color: Qt.rgba(1, 1, 1, 0.85)
                                                        }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.dockToTop()
                                                    }
                                                }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Bottom Window Clearance / App Gap"
                                                from: 0
                                                to: 32
                                                value: root.previewBottomGap
                                                unit: "px"
                                                onMoved: function(v) {
                                                    root.previewBottomGap = Math.round(v)
                                                    root.saveBottomSetting("notchAppGap", Math.round(v))
                                                }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Bottom Edge Lift / Offset"
                                                from: 0
                                                to: 20
                                                value: root.previewBottomOffset
                                                unit: "px"
                                                onMoved: function(v) {
                                                    root.previewBottomOffset = Math.round(v)
                                                    root.saveBottomSetting("bottomOffset", Math.round(v))
                                                }
                                            }

                                            // Bottom Exclusive Zone Toggle
                                            RowLayout {
                                                Layout.fillWidth: true

                                                ColumnLayout {
                                                    spacing: 2
                                                    Text {
                                                        text: "Reserve Space on Bottom Bezel"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                                        color: Qt.rgba(1, 1, 1, 0.90)
                                                    }
                                                    Text {
                                                        text: "Pushes tiled and maximized windows upward to prevent overlapping the bottom notch bars."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(10)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    Layout.preferredWidth: 44
                                                    Layout.preferredHeight: 24
                                                    radius: 12
                                                    color: root.previewBottomExclusiveZone ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15)

                                                    Behavior on color { ColorAnimation { duration: 180 } }

                                                    Rectangle {
                                                        width: 18
                                                        height: 18
                                                        radius: 9
                                                        color: root.previewBottomExclusiveZone ? (CarbonCore.theme.m3onPrimary || CarbonCore.theme.bg || "#000000") : (CarbonCore.theme.fg || "#ffffff")
                                                        x: root.previewBottomExclusiveZone ? 23 : 3
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            root.previewBottomExclusiveZone = !root.previewBottomExclusiveZone
                                                            root.saveBottomSetting("exclusiveZone", root.previewBottomExclusiveZone)
                                                        }
                                                    }
                                                }
                                            }

                                            // Smart Bottom Autohide Toggle
                                            RowLayout {
                                                Layout.fillWidth: true

                                                ColumnLayout {
                                                    spacing: 2
                                                    Text {
                                                        text: "Smart Bottom Autohide on Fullscreen"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                                        color: Qt.rgba(1, 1, 1, 0.90)
                                                    }
                                                    Text {
                                                        text: "Smoothly tuck the notch bar away when a window is focused in full screen mode."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(10)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    Layout.preferredWidth: 44
                                                    Layout.preferredHeight: 24
                                                    radius: 12
                                                    color: root.previewBottomAutohide ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15)

                                                    Behavior on color { ColorAnimation { duration: 180 } }

                                                    Rectangle {
                                                        width: 18
                                                        height: 18
                                                        radius: 9
                                                        color: root.previewBottomAutohide ? (CarbonCore.theme.m3onPrimary || CarbonCore.theme.bg || "#000000") : (CarbonCore.theme.fg || "#ffffff")
                                                        x: root.previewBottomAutohide ? 23 : 3
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            root.previewBottomAutohide = !root.previewBottomAutohide
                                                            root.saveBottomSetting("autohide", root.previewBottomAutohide)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Notch Geometry Sliders Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: geomSecCol.implicitHeight + 28
                                        radius: 12
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: geomSecCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: 12

                                            ColumnLayout {
                                                spacing: 2
                                                Text {
                                                    text: "Bar Geometry & Dimensions"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(13)
                                                    font.weight: Font.Bold
                                                    color: Qt.rgba(1, 1, 1, 0.95)
                                                }
                                                Text {
                                                    text: "Configure the vertical profile and curvature of the three screen notches."
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                                    color: Qt.rgba(1, 1, 1, 0.50)
                                                }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Notch Height"
                                                from: 26
                                                to: 48
                                                value: root.previewNotchHeight
                                                unit: "px"
                                                onMoved: function(v) { root.previewNotchHeight = Math.round(v) }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Ear Curvature Fillet Radius"
                                                from: 4
                                                to: 20
                                                value: root.previewEarRadius
                                                unit: "px"
                                                onMoved: function(v) { root.previewEarRadius = Math.round(v) }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Bottom Corner Convex Radius"
                                                from: 6
                                                to: 24
                                                value: root.previewBottomRadius
                                                unit: "px"
                                                onMoved: function(v) { root.previewBottomRadius = Math.round(v) }
                                            }
                                        }
                                    }

                                    // Notch Atmosphere & Surface Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: atmoSecCol.implicitHeight + 28
                                        radius: 12
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: atmoSecCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: 12

                                            ColumnLayout {
                                                spacing: 2
                                                Text {
                                                    text: "Atmosphere & Optical Effects"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(13)
                                                    font.weight: Font.Bold
                                                    color: Qt.rgba(1, 1, 1, 0.95)
                                                }
                                                Text {
                                                    text: "OLED opacity, edge spacing, and compositor blur shaders."
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                                    color: Qt.rgba(1, 1, 1, 0.50)
                                                }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Notch Surface Opacity"
                                                from: 0.20
                                                to: 1.00
                                                value: root.previewNotchOpacity
                                                decimals: 2
                                                onMoved: function(v) { root.previewNotchOpacity = v }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Screen / App Gaps"
                                                from: 0
                                                to: 24
                                                value: root.previewAppGap
                                                unit: "px"
                                                onMoved: function(v) { root.previewAppGap = Math.round(v) }
                                            }

                                            // Blur Toggle
                                            RowLayout {
                                                Layout.fillWidth: true

                                                ColumnLayout {
                                                    spacing: 2
                                                    Text {
                                                        text: "Hardware Dual-Kawase Blur"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                                        color: Qt.rgba(1, 1, 1, 0.90)
                                                    }
                                                    Text {
                                                        text: "Real-time background frosting beneath notch surfaces."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(10)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    Layout.preferredWidth: 44
                                                    Layout.preferredHeight: 24
                                                    radius: 12
                                                    color: root.previewBlur ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15)

                                                    Behavior on color { ColorAnimation { duration: 180 } }

                                                    Rectangle {
                                                        width: 18
                                                        height: 18
                                                        radius: 9
                                                        color: root.previewBlur ? (CarbonCore.theme.m3onPrimary || "#000000") : "#ffffff"
                                                        x: root.previewBlur ? 23 : 3
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.previewBlur = !root.previewBlur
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

                // ---------------------------------------------------------------
                // ---------------------------------------------------------------
                // MODE 1: MINIMAL ISLAND (Compact Floating Dynamic Pill)
                // ---------------------------------------------------------------
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.currentMode === 1
                    spacing: 0

                    // ── 1. Blueprint Canvas Preview Section ────────────────────
                    Item {
                        id: minBlueprintSection
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.minimalCardExpanded ? CarbonCore.theme.px(380) : CarbonCore.theme.px(270)
                        Layout.minimumHeight: CarbonCore.theme.px(250)
                        clip: true

                        Behavior on Layout.preferredHeight {
                            NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                        }

                        // Inset Rounded Card Container with 1px border
                        Rectangle {
                            id: minBlueprintCard
                            anchors.fill: parent
                            anchors.margins: CarbonCore.theme.px(14)
                            radius: CarbonCore.theme.px(14)
                            color: Qt.rgba(0, 0, 0, 0.40)
                            border.color: Qt.rgba(1, 1, 1, 0.12)
                            border.width: 1
                            clip: true

                            // Dotted Matrix Grid Canvas (Crisp 1.2px dots, 18px grid)
                            Canvas {
                                id: minBlueprintDots
                                anchors.fill: parent
                                opacity: 0.22
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.fillStyle = "#FFFFFF"
                                    var spacing = 18
                                    for (var x = spacing / 2; x < width; x += spacing) {
                                        for (var y = spacing / 2; y < height; y += spacing) {
                                            ctx.beginPath()
                                            ctx.arc(x, y, 1.2, 0, Math.PI * 2)
                                            ctx.fill()
                                        }
                                    }
                                }
                            }

                            // ── Blueprint Screen Workspace ─────────────────────
                            Item {
                                id: minimalBlueprintWorkspace
                                anchors.fill: parent
                                anchors.margins: 1
                                clip: true

                                // Top Border Snap Flash Effect
                                Rectangle {
                                    id: minTopSnapFlash
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 3
                                    color: CarbonCore.theme.primary
                                    opacity: 0.0
                                    z: 30

                                    SequentialAnimation {
                                        id: minTopFlashAnim
                                        NumberAnimation { target: minTopSnapFlash; property: "opacity"; to: 0.85; duration: 80; easing.type: Easing.OutQuad }
                                        NumberAnimation { target: minTopSnapFlash; property: "opacity"; to: 0.0; duration: 320; easing.type: Easing.OutQuad }
                                    }
                                }

                                // Bottom Border Snap Flash Effect
                                Rectangle {
                                    id: minBottomSnapFlash
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 3
                                    color: CarbonCore.theme.primary
                                    opacity: 0.0
                                    z: 30

                                    SequentialAnimation {
                                        id: minBottomFlashAnim
                                        NumberAnimation { target: minBottomSnapFlash; property: "opacity"; to: 0.85; duration: 80; easing.type: Easing.OutQuad }
                                        NumberAnimation { target: minBottomSnapFlash; property: "opacity"; to: 0.0; duration: 320; easing.type: Easing.OutQuad }
                                    }
                                }

                                // Top Dock Receiver Bay (Faint dashed bay shown while dragging)
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.max(220, minCapsuleItem.width + 40)
                                    height: root.previewIslandHeight + 12
                                    color: root.minimalBarsY < (root.minimalMaxY * 0.35) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.08) : "transparent"
                                    border.color: root.minimalBarsY < (root.minimalMaxY * 0.35) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40) : Qt.rgba(1, 1, 1, 0.10)
                                    border.width: 1
                                    radius: 8
                                    opacity: (root.isDraggingMinimal && root.minimalBarsY > 15) ? 1.0 : 0.0
                                    z: 1
                                    Behavior on opacity { NumberAnimation { duration: 180 } }
                                    Behavior on color { ColorAnimation { duration: 180 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "↑ RELEASE TO DOCK TO TOP BEZEL"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                        font.weight: Font.Bold
                                        color: CarbonCore.theme.primary
                                        visible: parent.opacity > 0.5
                                    }
                                }

                                // Bottom Dock Receiver Bay (Faint dashed bay shown while dragging)
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.max(220, minCapsuleItem.width + 40)
                                    height: root.previewIslandHeight + 12
                                    color: root.minimalBarsY > (root.minimalMaxY * 0.65) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.08) : "transparent"
                                    border.color: root.minimalBarsY > (root.minimalMaxY * 0.65) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40) : Qt.rgba(1, 1, 1, 0.10)
                                    border.width: 1
                                    radius: 8
                                    opacity: (root.isDraggingMinimal && root.minimalBarsY < (root.minimalMaxY - 15)) ? 1.0 : 0.0
                                    z: 1
                                    Behavior on opacity { NumberAnimation { duration: 180 } }
                                    Behavior on color { ColorAnimation { duration: 180 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "↓ RELEASE TO DOCK TO BOTTOM BEZEL"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                        font.weight: Font.Bold
                                        color: CarbonCore.theme.primary
                                        visible: parent.opacity > 0.5
                                    }
                                }

                                // Drop / Rise Connection Traces Canvas (Vertical Guide Lines)
                                Canvas {
                                    id: minTraceCanvas
                                    anchors.fill: parent
                                    visible: root.minimalBarsY > 4 && root.minimalBarsY < (root.minimalMaxY - 4)
                                    z: 2

                                    Connections {
                                        target: root
                                        function onMinimalBarsYChanged() { minTraceCanvas.requestPaint() }
                                    }

                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)

                                        var inUpperHalf = root.minimalBarsY <= (root.minimalMaxY * 0.5)
                                        var yTarget = inUpperHalf ? 0 : height
                                        var yBar = inUpperHalf ? root.minimalBarsY : (root.minimalBarsY + root.previewIslandHeight)

                                        ctx.strokeStyle = Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.45)
                                        ctx.lineWidth = 1.0
                                        ctx.setLineDash([3, 3])

                                        var leftX = Math.round(minCapsuleItem.x)
                                        var rightX = Math.round(minCapsuleItem.x + minCapsuleItem.width)
                                        var midX = Math.round(minCapsuleItem.x + minCapsuleItem.width / 2)

                                        ctx.beginPath()
                                        ctx.moveTo(leftX, yTarget)
                                        ctx.lineTo(leftX, yBar)
                                        ctx.moveTo(rightX, yTarget)
                                        ctx.lineTo(rightX, yBar)
                                        ctx.moveTo(midX, yTarget)
                                        ctx.lineTo(midX, yBar)
                                        ctx.stroke()
                                    }
                                }

                                // ── Interactive Minimal Island Capsule ─────────────────
                                Item {
                                    id: minCapsuleItem
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: {
                                        if (root.isDraggingMinimal) return root.minimalBarsY
                                        if (root.minimalDockPosition === "top") {
                                            return (root.minimalCapsuleStyle === "notch") ? 0 : root.previewIslandTopMargin
                                        } else {
                                            return minimalBlueprintWorkspace.height - height - ((root.minimalCapsuleStyle === "notch") ? 0 : root.previewIslandTopMargin)
                                        }
                                    }
                                    z: 10

                                    Behavior on y {
                                        enabled: !root.isDraggingMinimal
                                        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                                    }

                                    readonly property int targetWidth: {
                                        if (root.minimalActiveView === "music") {
                                            return Math.max(CarbonCore.theme.px(240), root.previewIslandWidth + CarbonCore.theme.px(120))
                                        } else {
                                            return Math.max(CarbonCore.theme.px(134), root.previewIslandWidth)
                                        }
                                    }

                                    width: targetWidth
                                    height: root.previewIslandHeight

                                    Behavior on width {
                                        NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on height {
                                        NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                                    }

                                    scale: minCapsuleMouse.containsMouse ? 1.02 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 160 } }

                                    // Capsule Surface (Floating Pill vs Flush Notch)
                                    Rectangle {
                                        id: minCapsuleSurface
                                        anchors.fill: parent
                                        radius: (root.minimalCapsuleStyle === "notch")
                                            ? (root.minimalDockPosition === "top" ? CarbonCore.theme.px(14) : CarbonCore.theme.px(14))
                                            : height / 2
                                        color: Qt.rgba(0.06, 0.08, 0.12, root.previewIslandOpacity)
                                        border.color: minCapsuleMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40)
                                        border.width: 1

                                        // Notch Flat Bezel Top Edge Alignment
                                        Rectangle {
                                            visible: root.minimalCapsuleStyle === "notch" && root.minimalDockPosition === "top"
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: 1
                                            color: Qt.rgba(1, 1, 1, 0.15)
                                        }

                                        // Notch Flat Bezel Bottom Edge Alignment
                                        Rectangle {
                                            visible: root.minimalCapsuleStyle === "notch" && root.minimalDockPosition === "bottom"
                                            anchors.bottom: parent.bottom
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: 1
                                            color: Qt.rgba(1, 1, 1, 0.15)
                                        }
                                    }

                                    // ── Content View 1: TIME & TELEMETRY RESTING MODE ──
                                    RowLayout {
                                        id: timeViewRow
                                        anchors.fill: parent
                                        anchors.leftMargin: CarbonCore.theme.px(10)
                                        anchors.rightMargin: CarbonCore.theme.px(10)
                                        spacing: CarbonCore.theme.px(8)
                                        visible: root.minimalActiveView === "time"
                                        opacity: root.minimalActiveView === "time" ? 1.0 : 0.0
                                        Behavior on opacity { NumberAnimation { duration: 200 } }

                                        // Workspace Badge
                                        Rectangle {
                                            Layout.preferredWidth: CarbonCore.theme.px(18)
                                            Layout.preferredHeight: CarbonCore.theme.px(18)
                                            radius: width / 2
                                            color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25)
                                            border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.60)
                                            border.width: 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: "1"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                font.weight: Font.Bold
                                                color: CarbonCore.theme.primary
                                            }
                                        }

                                        // Crisp Digital Clock
                                        Text {
                                            text: Qt.formatTime(new Date(), "hh:mm")
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                            font.weight: Font.Bold
                                            color: "#FFFFFF"
                                        }

                                        Item { Layout.fillWidth: true }

                                        // Battery Indicator
                                        RowLayout {
                                            spacing: CarbonCore.theme.px(3)
                                            Text {
                                                text: "󰂄"
                                                font.family: CarbonCore.theme.fontMono
                                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                                color: CarbonCore.theme.primary
                                            }
                                            Text {
                                                text: "96%"
                                                font.family: CarbonCore.theme.fontMono
                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                color: Qt.rgba(1, 1, 1, 0.65)
                                            }
                                        }

                                        // Pulsing Music Indicator Dot (Click switches to music view)
                                        Rectangle {
                                            Layout.preferredWidth: CarbonCore.theme.px(8)
                                            Layout.preferredHeight: CarbonCore.theme.px(8)
                                            radius: width / 2
                                            color: CarbonCore.theme.primary

                                            SequentialAnimation on opacity {
                                                running: root.visible && root.currentMode === 1 && root.minimalActiveView === "time"
                                                loops: Animation.Infinite
                                                NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutQuad }
                                                NumberAnimation { to: 1.0; duration: 900; easing.type: Easing.InOutQuad }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                anchors.margins: -4
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.minimalActiveView = "music"
                                            }
                                        }
                                    }

                                    // ── Content View 2: LIVE MUSIC & CAVA EQUALIZER MODE ──
                                    RowLayout {
                                        id: musicViewRow
                                        anchors.fill: parent
                                        anchors.leftMargin: CarbonCore.theme.px(8)
                                        anchors.rightMargin: CarbonCore.theme.px(8)
                                        spacing: CarbonCore.theme.px(8)
                                        visible: root.minimalActiveView === "music"
                                        opacity: root.minimalActiveView === "music" ? 1.0 : 0.0
                                        Behavior on opacity { NumberAnimation { duration: 200 } }

                                        // Rotating Album Art / Vinyl Micro-Orb
                                        Rectangle {
                                            Layout.preferredWidth: CarbonCore.theme.px(20)
                                            Layout.preferredHeight: CarbonCore.theme.px(20)
                                            radius: width / 2
                                            color: Qt.rgba(0, 0, 0, 0.50)
                                            border.color: CarbonCore.theme.primary
                                            border.width: 1
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                source: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.artUrl) ? CarbonCore.lyricsService.artUrl : ""
                                                fillMode: Image.PreserveAspectCrop
                                                visible: status === Image.Ready
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰝚"
                                                font.family: CarbonCore.theme.fontMono
                                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                                color: CarbonCore.theme.primary
                                                visible: parent.children[0].status !== Image.Ready
                                            }

                                            RotationAnimation on rotation {
                                                running: root.minimalActiveView === "music"
                                                loops: Animation.Infinite
                                                from: 0
                                                to: 360
                                                duration: 4000
                                            }
                                        }

                                        // Track Title & Artist Marquee
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0

                                            Text {
                                                text: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.trackTitle && CarbonCore.lyricsService.trackTitle.length > 0)
                                                    ? CarbonCore.lyricsService.trackTitle
                                                    : "ELECTROCHEMISTRY in One Shot: All Con..."
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                                font.weight: Font.Bold
                                                color: "#FFFFFF"
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }

                                            Text {
                                                text: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.trackArtist && CarbonCore.lyricsService.trackArtist.length > 0)
                                                    ? CarbonCore.lyricsService.trackArtist
                                                    : "JEE Wallah"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                color: Qt.rgba(1, 1, 1, 0.55)
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }

                                        // Live 5-Bar Mini CAVA Equalizer
                                        RowLayout {
                                            Layout.preferredHeight: CarbonCore.theme.px(12)
                                            spacing: CarbonCore.theme.px(2.5)

                                            Repeater {
                                                model: 5
                                                delegate: Rectangle {
                                                    required property int index
                                                    Layout.preferredWidth: CarbonCore.theme.px(2.5)
                                                    readonly property real wave: Math.abs(Math.sin(vanishWorkspace ? (vanishWorkspace.continuousPhase * 2.5 + index * 0.9) : (index * 0.5)))
                                                    Layout.preferredHeight: CarbonCore.theme.px(3) + CarbonCore.theme.px(9) * wave
                                                    radius: CarbonCore.theme.px(1)
                                                    color: CarbonCore.theme.primary
                                                    Layout.alignment: Qt.AlignBottom
                                                }
                                            }
                                        }
                                    }

                                    // Interactive Dragging & Click MouseArea on Capsule
                                    MouseArea {
                                        id: minCapsuleMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                        drag.target: minDragProxy
                                        drag.axis: Drag.YAxis
                                        drag.minimumY: 0
                                        drag.maximumY: root.minimalMaxY

                                        onPressed: {
                                            root.isDraggingMinimal = true
                                            minDragProxy.y = minCapsuleItem.y
                                        }

                                        onReleased: {
                                            root.isDraggingMinimal = false
                                            if (root.minimalBarsY > (root.minimalMaxY * 0.5)) {
                                                root.dockMinimalToBottom()
                                            } else {
                                                root.dockMinimalToTop()
                                            }
                                        }

                                        onClicked: {
                                            root.minimalCardExpanded = !root.minimalCardExpanded
                                        }
                                        onDoubleClicked: {
                                            root.minimalActiveView = (root.minimalActiveView === "music") ? "time" : "music"
                                        }
                                    }
                                }

                                // Hidden proxy for Y-drag tracking
                                Item {
                                    id: minDragProxy
                                    x: minCapsuleItem.x
                                    y: minCapsuleItem.y
                                    width: minCapsuleItem.width
                                    height: minCapsuleItem.height
                                    onYChanged: {
                                        if (root.isDraggingMinimal) {
                                            root.minimalBarsY = Math.max(0, Math.min(root.minimalMaxY, minDragProxy.y))
                                        }
                                    }
                                }

                                // ── Expanded Floating Card (Dynamic Island Morph Preview) ──
                                Item {
                                    id: minExpandedCard
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: {
                                        if (root.minimalDockPosition === "top") {
                                            return minCapsuleItem.y + minCapsuleItem.height + CarbonCore.theme.px(10)
                                        } else {
                                            return minCapsuleItem.y - height - CarbonCore.theme.px(10)
                                        }
                                    }
                                    width: root.minimalActiveView === "music" ? CarbonCore.theme.px(280) : CarbonCore.theme.px(240)
                                    height: CarbonCore.theme.px(106)
                                    z: 15
                                    visible: opacity > 0.01
                                    opacity: root.minimalCardExpanded ? 1.0 : 0.0
                                    scale: root.minimalCardExpanded ? 1.0 : 0.92

                                    Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                    Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.10 } }
                                    Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: CarbonCore.theme.px(12)
                                        color: Qt.rgba(0.06, 0.08, 0.12, 0.94)
                                        border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40)
                                        border.width: 1
                                        clip: true

                                        // Sub-Card A: Expanded Music Player Card
                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: CarbonCore.theme.px(10)
                                            spacing: CarbonCore.theme.px(6)
                                            visible: root.minimalActiveView === "music"

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: CarbonCore.theme.px(8)

                                                Rectangle {
                                                    Layout.preferredWidth: CarbonCore.theme.px(34)
                                                    Layout.preferredHeight: CarbonCore.theme.px(34)
                                                    radius: CarbonCore.theme.px(6)
                                                    color: Qt.rgba(0, 0, 0, 0.40)
                                                    border.color: CarbonCore.theme.primary
                                                    border.width: 1
                                                    clip: true

                                                    Image {
                                                        anchors.fill: parent
                                                        source: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.artUrl) ? CarbonCore.lyricsService.artUrl : ""
                                                        fillMode: Image.PreserveAspectCrop
                                                        visible: status === Image.Ready
                                                    }
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "󰝚"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(14)
                                                        color: CarbonCore.theme.primary
                                                        visible: parent.children[0].status !== Image.Ready
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1

                                                    Text {
                                                        text: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.trackTitle && CarbonCore.lyricsService.trackTitle.length > 0)
                                                            ? CarbonCore.lyricsService.trackTitle
                                                            : "ELECTROCHEMISTRY in One Shot..."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                                        font.weight: Font.Bold
                                                        color: "#FFFFFF"
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                    }

                                                    Text {
                                                        text: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.trackArtist && CarbonCore.lyricsService.trackArtist.length > 0)
                                                            ? CarbonCore.lyricsService.trackArtist
                                                            : "JEE Wallah"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                                        color: Qt.rgba(1, 1, 1, 0.55)
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                    }
                                                }
                                            }

                                            // Scrubber & Progress
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: CarbonCore.theme.px(6)

                                                Text {
                                                    text: "110:20"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(8)
                                                    color: Qt.rgba(1, 1, 1, 0.50)
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    height: CarbonCore.theme.px(3)
                                                    radius: CarbonCore.theme.px(1.5)
                                                    color: Qt.rgba(1, 1, 1, 0.12)

                                                    Rectangle {
                                                        width: parent.width * 0.38
                                                        height: parent.height
                                                        radius: parent.radius
                                                        color: CarbonCore.theme.primary
                                                    }
                                                }

                                                Text {
                                                    text: "472:05"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(8)
                                                    color: Qt.rgba(1, 1, 1, 0.50)
                                                }
                                            }

                                            // Transport Controls Row
                                            RowLayout {
                                                Layout.alignment: Qt.AlignHCenter
                                                spacing: CarbonCore.theme.px(14)

                                                Text { text: "󰒮"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(12); color: Qt.rgba(1, 1, 1, 0.75) }
                                                Rectangle {
                                                    width: CarbonCore.theme.px(24); height: CarbonCore.theme.px(24); radius: width / 2
                                                    color: CarbonCore.theme.primary
                                                    Text { anchors.centerIn: parent; text: "󰏤"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(11); color: CarbonCore.theme.m3onPrimary || "#000000" }
                                                }
                                                Text { text: "󰒭"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(12); color: Qt.rgba(1, 1, 1, 0.75) }
                                            }
                                        }

                                        // Sub-Card B: Expanded Calendar & Date Card
                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: CarbonCore.theme.px(10)
                                            spacing: CarbonCore.theme.px(4)
                                            visible: root.minimalActiveView === "time"

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: "CALENDAR & DATE"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                    font.weight: Font.Bold
                                                    color: CarbonCore.theme.primary
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: Qt.formatDate(new Date(), "MMMM yyyy").toUpperCase()
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(8)
                                                    color: Qt.rgba(1, 1, 1, 0.50)
                                                }
                                            }

                                            Text {
                                                text: Qt.formatDate(new Date(), "dddd, MMMM d")
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(12)
                                                font.weight: Font.Bold
                                                color: "#FFFFFF"
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: CarbonCore.theme.px(6)

                                                Repeater {
                                                    model: ["M", "T", "W", "T", "F", "S", "S"]
                                                    delegate: Rectangle {
                                                        required property int index
                                                        required property var modelData
                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: CarbonCore.theme.px(20)
                                                        radius: CarbonCore.theme.px(4)
                                                        color: index === 1 ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25) : Qt.rgba(1, 1, 1, 0.04)
                                                        border.color: index === 1 ? CarbonCore.theme.primary : "transparent"
                                                        border.width: 1

                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: modelData
                                                            font.family: CarbonCore.theme.fontMono
                                                            font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                            font.weight: index === 1 ? Font.Bold : Font.Normal
                                                            color: index === 1 ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.60)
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

                    // ── 2. Separator Hairline ──────────────────────────────────
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Qt.rgba(1, 1, 1, 0.08)
                    }

                    // ── 3. Sub-Section Switcher: "Designs" vs "Settings" ───────
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: CarbonCore.theme.px(44)
                        Layout.leftMargin: CarbonCore.theme.px(16)
                        Layout.rightMargin: CarbonCore.theme.px(16)

                        RowLayout {
                            anchors.fill: parent

                            // Segmented Tab Switcher
                            Rectangle {
                                height: CarbonCore.theme.px(30)
                                width: CarbonCore.theme.px(180)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(0, 0, 0, 0.25)
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 0

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: CarbonCore.theme.px(7)
                                        color: root.minimalSubSection === "Designs" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : "transparent"
                                        border.color: root.minimalSubSection === "Designs" ? CarbonCore.theme.primary : "transparent"
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰙵  Designs"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: root.minimalSubSection === "Designs" ? Font.Bold : Font.Normal
                                            color: root.minimalSubSection === "Designs" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.minimalSubSection = "Designs"
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: CarbonCore.theme.px(7)
                                        color: root.minimalSubSection === "Settings" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : "transparent"
                                        border.color: root.minimalSubSection === "Settings" ? CarbonCore.theme.primary : "transparent"
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰒓  Settings"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: root.minimalSubSection === "Settings" ? Font.Bold : Font.Normal
                                            color: root.minimalSubSection === "Settings" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.minimalSubSection = "Settings"
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Sub-View Switcher (Music vs Time)
                            Rectangle {
                                height: CarbonCore.theme.px(28)
                                width: minViewToggleRow.implicitWidth + CarbonCore.theme.px(18)
                                radius: CarbonCore.theme.px(6)
                                color: minViewMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : (root.minimalActiveView === "music" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : Qt.rgba(0, 0, 0, 0.25))
                                border.color: root.minimalActiveView === "music" ? CarbonCore.theme.primary : (minViewMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.12))
                                border.width: 1

                                RowLayout {
                                    id: minViewToggleRow
                                    anchors.centerIn: parent
                                    spacing: CarbonCore.theme.px(6)

                                    Text {
                                        text: root.minimalActiveView === "music" ? "󰝚" : "󰥔"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                        color: root.minimalActiveView === "music" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                    }

                                    Text {
                                        text: root.minimalActiveView === "music" ? "View: Music" : "View: Time"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                        font.weight: Font.DemiBold
                                        color: root.minimalActiveView === "music" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.85)
                                    }
                                }

                                MouseArea {
                                    id: minViewMouse
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.minimalActiveView = (root.minimalActiveView === "music") ? "time" : "music"
                                }
                            }

                            // Style Switcher (Pill vs Notch)
                            Rectangle {
                                height: CarbonCore.theme.px(28)
                                width: minStyleToggleRow.implicitWidth + CarbonCore.theme.px(18)
                                radius: CarbonCore.theme.px(6)
                                color: minStyleMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : (root.minimalCapsuleStyle === "notch" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : Qt.rgba(0, 0, 0, 0.25))
                                border.color: root.minimalCapsuleStyle === "notch" ? CarbonCore.theme.primary : (minStyleMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.12))
                                border.width: 1

                                RowLayout {
                                    id: minStyleToggleRow
                                    anchors.centerIn: parent
                                    spacing: CarbonCore.theme.px(6)

                                    Text {
                                        text: root.minimalCapsuleStyle === "notch" ? "󰹑" : "󰝥"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                        color: root.minimalCapsuleStyle === "notch" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                    }

                                    Text {
                                        text: root.minimalCapsuleStyle === "notch" ? "Style: Notch" : "Style: Pill"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                        font.weight: Font.DemiBold
                                        color: root.minimalCapsuleStyle === "notch" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.85)
                                    }
                                }

                                MouseArea {
                                    id: minStyleMouse
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.minimalCapsuleStyle = (root.minimalCapsuleStyle === "notch") ? "pill" : "notch"
                                        root.saveTideConfig("notchMode", root.minimalCapsuleStyle === "notch")
                                    }
                                }
                            }

                            // Expand Card Toggle
                            Rectangle {
                                height: CarbonCore.theme.px(28)
                                width: minExpandToggleRow.implicitWidth + CarbonCore.theme.px(18)
                                radius: CarbonCore.theme.px(6)
                                color: minExpandMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : (root.minimalCardExpanded ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : Qt.rgba(0, 0, 0, 0.25))
                                border.color: root.minimalCardExpanded ? CarbonCore.theme.primary : (minExpandMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.12))
                                border.width: 1

                                RowLayout {
                                    id: minExpandToggleRow
                                    anchors.centerIn: parent
                                    spacing: CarbonCore.theme.px(6)

                                    Text {
                                        text: root.minimalCardExpanded ? "󰅃" : "󰅀"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                        color: root.minimalCardExpanded ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                    }

                                    Text {
                                        text: root.minimalCardExpanded ? "Collapse Card" : "Expand Card"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                        font.weight: Font.DemiBold
                                        color: root.minimalCardExpanded ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.85)
                                    }
                                }

                                MouseArea {
                                    id: minExpandMouse
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.minimalCardExpanded = !root.minimalCardExpanded
                                }
                            }

                            // Mode Enable / Disable Toggle Button
                            Rectangle {
                                readonly property bool isEnabled: root.activeSystemMode === "minimal" || root.activeSystemMode === "minimal_notch"
                                height: CarbonCore.theme.px(28)
                                width: minToggleRow2.implicitWidth + 24
                                radius: CarbonCore.theme.px(6)
                                color: isEnabled 
                                    ? (minToggleMouse2.containsMouse ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.28) : Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18))
                                    : (minToggleMouse2.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.25))
                                border.color: isEnabled ? CarbonCore.theme.primary : (minToggleMouse2.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.12))
                                border.width: 1

                                RowLayout {
                                    id: minToggleRow2
                                    anchors.centerIn: parent
                                    spacing: CarbonCore.theme.px(6)

                                    Text {
                                        text: parent.parent.isEnabled ? "󰄬" : "󰄱"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                        color: parent.parent.isEnabled ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.50)
                                    }

                                    Text {
                                        text: parent.parent.isEnabled ? "Minimal Island Enabled" : "Enable Minimal Island"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                        font.weight: Font.DemiBold
                                        color: parent.parent.isEnabled ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.85)
                                    }
                                }

                                MouseArea {
                                    id: minToggleMouse2
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (parent.isEnabled) {
                                            root.activateMode("notch")
                                        } else {
                                            root.activateMode(root.minimalCapsuleStyle === "notch" ? "minimal_notch" : "minimal")
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── 4. Scrollable Controls Body ────────────────────────────
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Flickable {
                            id: minControlsFlickable
                            anchors.fill: parent
                            contentWidth: width
                            contentHeight: minControlsColumn.implicitHeight + 30
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: minControlsColumn
                                width: minControlsFlickable.width - 32
                                x: 16
                                y: 8
                                spacing: CarbonCore.theme.px(14)

                                // ===============================================
                                // SUB-SECTION 1: DESIGNS
                                // ===============================================
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: root.minimalSubSection === "Designs"
                                    spacing: CarbonCore.theme.px(14)

                                    // Section Heading
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "MINIMAL ISLAND // THEMES & CAPSULE STYLES"
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: Font.Bold
                                            color: Qt.rgba(1, 1, 1, 0.90)
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: "DYNAMIC CAPSULE ARCHITECTURE"
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(9)
                                            color: CarbonCore.theme.primary
                                        }
                                    }

                                    // Grid of Designs
                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: CarbonCore.theme.px(12)

                                        // Design 1: Minimal Digital Pill (Default)
                                        Rectangle {
                                            width: CarbonCore.theme.px(240)
                                            height: CarbonCore.theme.px(100)
                                            radius: CarbonCore.theme.px(10)
                                            color: root.selectedMinimalDesign === "minimal_digital" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.12) : Qt.rgba(0.05, 0.06, 0.08, 0.70)
                                            border.color: root.selectedMinimalDesign === "minimal_digital" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.10)
                                            border.width: root.selectedMinimalDesign === "minimal_digital" ? 1.5 : 1

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                spacing: CarbonCore.theme.px(4)

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Text {
                                                        text: "󰝥  Minimal Digital Pill"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                        font.weight: Font.Bold
                                                        color: CarbonCore.theme.primary
                                                    }
                                                    Item { Layout.fillWidth: true }
                                                    Text {
                                                        text: "ACTIVE"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(8)
                                                        font.weight: Font.Bold
                                                        color: CarbonCore.theme.primary
                                                    }
                                                }

                                                Text {
                                                    text: "Floating rounded pill with live digital clock, battery telemetry, and fluid media morphing."
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: Qt.rgba(1, 1, 1, 0.60)
                                                    wrapMode: Text.WordWrap
                                                    Layout.fillWidth: true
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.selectedMinimalDesign = "minimal_digital"
                                            }
                                        }

                                        // Design 2: Valley Typographic
                                        Rectangle {
                                            width: CarbonCore.theme.px(240)
                                            height: CarbonCore.theme.px(100)
                                            radius: CarbonCore.theme.px(10)
                                            color: root.selectedMinimalDesign === "valley_typo" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.12) : Qt.rgba(0.05, 0.06, 0.08, 0.70)
                                            border.color: root.selectedMinimalDesign === "valley_typo" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.10)
                                            border.width: root.selectedMinimalDesign === "valley_typo" ? 1.5 : 1

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                spacing: CarbonCore.theme.px(4)

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Text {
                                                        text: "󰸗  Valley Typographic"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                        font.weight: Font.Bold
                                                        color: root.selectedMinimalDesign === "valley_typo" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.85)
                                                    }
                                                    Item { Layout.fillWidth: true }
                                                }

                                                Text {
                                                    text: "Expanded calendar typography with stylized day headings and minimalist time."
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: Qt.rgba(1, 1, 1, 0.60)
                                                    wrapMode: Text.WordWrap
                                                    Layout.fillWidth: true
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.selectedMinimalDesign = "valley_typo"
                                            }
                                        }

                                        // Design 3: Tactical Cyber Capsule
                                        Rectangle {
                                            width: CarbonCore.theme.px(240)
                                            height: CarbonCore.theme.px(100)
                                            radius: CarbonCore.theme.px(10)
                                            color: root.selectedMinimalDesign === "tactical_capsule" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.12) : Qt.rgba(0.05, 0.06, 0.08, 0.70)
                                            border.color: root.selectedMinimalDesign === "tactical_capsule" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.10)
                                            border.width: root.selectedMinimalDesign === "tactical_capsule" ? 1.5 : 1

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                spacing: CarbonCore.theme.px(4)

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Text {
                                                        text: "󰞌  Tactical Cyber Capsule"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                        font.weight: Font.Bold
                                                        color: root.selectedMinimalDesign === "tactical_capsule" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.85)
                                                    }
                                                    Item { Layout.fillWidth: true }
                                                }

                                                Text {
                                                    text: "Cyberpunk bracket borders with monospaced telemetry counters and high-contrast audio indicators."
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: Qt.rgba(1, 1, 1, 0.60)
                                                    wrapMode: Text.WordWrap
                                                    Layout.fillWidth: true
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.selectedMinimalDesign = "tactical_capsule"
                                            }
                                        }
                                    }

                                    // Interactive Sub-View Behavior Card
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: minBehCol.implicitHeight + 28
                                        radius: CarbonCore.theme.px(12)
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: minBehCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: CarbonCore.theme.px(10)

                                            Text {
                                                text: "Dynamic Island Capsule Automation"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(13)
                                                font.weight: Font.Bold
                                                color: Qt.rgba(1, 1, 1, 0.95)
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                ColumnLayout {
                                                    spacing: 2
                                                    Text {
                                                        text: "Show Synced Lyrics in Capsule"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                                        font.weight: Font.Medium
                                                        color: Qt.rgba(1, 1, 1, 0.85)
                                                    }
                                                    Text {
                                                        text: "Scroll kinetic karaoke lines live inside the capsule while music is playing."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    width: 44; height: 24; radius: 12
                                                    color: root.previewIslandSyncedLyrics ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15)
                                                    Behavior on color { ColorAnimation { duration: 180 } }

                                                    Rectangle {
                                                        width: 18; height: 18; radius: 9
                                                        color: root.previewIslandSyncedLyrics ? (CarbonCore.theme.m3onPrimary || "#000000") : "#ffffff"
                                                        x: root.previewIslandSyncedLyrics ? 23 : 3
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.previewIslandSyncedLyrics = !root.previewIslandSyncedLyrics
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // ===============================================
                                // SUB-SECTION 2: SETTINGS (Copied from old settings app)
                                // ===============================================
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: root.minimalSubSection === "Settings"
                                    spacing: CarbonCore.theme.px(14)

                                    // ── Top / Bottom Bezel Dock Status Card ──
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 48
                                        radius: CarbonCore.theme.px(10)
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 14
                                            spacing: 10

                                            Text {
                                                text: root.minimalDockPosition === "top" ? "󰘚" : "󰘕"
                                                font.family: CarbonCore.theme.fontMono
                                                font.pixelSize: CarbonCore.theme.fontPx(14)
                                                color: CarbonCore.theme.primary
                                            }

                                            ColumnLayout {
                                                spacing: 1
                                                Text {
                                                    text: root.minimalDockPosition === "top" ? "Top Bezel Dock Active" : "Bottom Bezel Dock Active"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                    font.weight: Font.Bold
                                                    color: Qt.rgba(1, 1, 1, 0.90)
                                                }
                                                Text {
                                                    text: root.minimalDockPosition === "top"
                                                        ? "Minimal Island sits at top screen bezel. Drag down on blueprint to dock to bottom."
                                                        : "Minimal Island sits at bottom screen bezel. Drag up on blueprint to dock to top."
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                    color: Qt.rgba(1, 1, 1, 0.45)
                                                }
                                            }

                                            Item { Layout.fillWidth: true }

                                            Rectangle {
                                                Layout.preferredHeight: 24
                                                Layout.preferredWidth: 124
                                                radius: 5
                                                color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15)
                                                border.color: CarbonCore.theme.primary
                                                border.width: 1

                                                RowLayout {
                                                    anchors.centerIn: parent
                                                    spacing: 4
                                                    Text {
                                                        text: root.minimalDockPosition === "top" ? "󰘕" : "󰘚"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(10)
                                                        color: CarbonCore.theme.primary
                                                    }
                                                    Text {
                                                        text: root.minimalDockPosition === "top" ? "Dock to Bottom" : "Dock to Top"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        font.weight: Font.DemiBold
                                                        color: CarbonCore.theme.primary
                                                    }
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.minimalDockPosition === "top") root.dockMinimalToBottom()
                                                        else root.dockMinimalToTop()
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // ── 1. Geometry & Dimensions Card ──
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: minGeomCol.implicitHeight + 28
                                        radius: CarbonCore.theme.px(12)
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: minGeomCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: CarbonCore.theme.px(12)

                                            Text {
                                                text: "󰘚  Island Geometry & Screen Margins"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(13)
                                                font.weight: Font.Bold
                                                color: CarbonCore.theme.primary
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Island Resting Height"
                                                from: 20
                                                to: 50
                                                value: root.previewIslandHeight
                                                unit: "px"
                                                onMoved: function(v) {
                                                    root.previewIslandHeight = Math.round(v)
                                                    root.saveTideConfig("islandHeight", Math.round(v))
                                                }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Island Resting Width"
                                                from: 80
                                                to: 400
                                                value: root.previewIslandWidth
                                                unit: "px"
                                                onMoved: function(v) {
                                                    root.previewIslandWidth = Math.round(v)
                                                    root.saveTideConfig("islandWidth", Math.round(v))
                                                }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Top Margin (Floating Distance)"
                                                from: 0
                                                to: 24
                                                value: root.previewIslandTopMargin
                                                unit: "px"
                                                onMoved: function(v) {
                                                    root.previewIslandTopMargin = Math.round(v)
                                                    root.saveTideConfig("islandTopMargin", Math.round(v))
                                                }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Dock Ear Fillet Radius (Notch Style)"
                                                from: 0
                                                to: 16
                                                value: root.previewNotchEarRadius
                                                unit: "px"
                                                onMoved: function(v) {
                                                    root.previewNotchEarRadius = Math.round(v)
                                                    root.saveTideConfig("notchEarRadius", Math.round(v))
                                                }
                                            }
                                        }
                                    }

                                    // ── 2. Surface & Glass Atmosphere Card ──
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: minSurfCol.implicitHeight + 28
                                        radius: CarbonCore.theme.px(12)
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: minSurfCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: CarbonCore.theme.px(12)

                                            Text {
                                                text: "󰏤  Surface Atmosphere & Frosted Glass"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(13)
                                                font.weight: Font.Bold
                                                color: CarbonCore.theme.primary
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Island Surface Opacity"
                                                from: 20
                                                to: 100
                                                value: Math.round(root.previewIslandOpacity * 100)
                                                unit: "%"
                                                onMoved: function(v) {
                                                    root.previewIslandOpacity = Math.round(v) / 100.0
                                                    root.saveTideConfig("islandBackgroundOpacity", Math.round(v))
                                                }
                                            }

                                            // Frosted Glass Blur Switch
                                            RowLayout {
                                                Layout.fillWidth: true
                                                ColumnLayout {
                                                    spacing: 2
                                                    Text {
                                                        text: "Frosted Glass Blur"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                                        font.weight: Font.Medium
                                                        color: Qt.rgba(1, 1, 1, 0.85)
                                                    }
                                                    Text {
                                                        text: "Enable real-time backdrop blur behind the minimal island capsule."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    width: 44; height: 24; radius: 12
                                                    color: root.previewIslandBlur ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15)
                                                    Behavior on color { ColorAnimation { duration: 180 } }

                                                    Rectangle {
                                                        width: 18; height: 18; radius: 9
                                                        color: root.previewIslandBlur ? (CarbonCore.theme.m3onPrimary || "#000000") : "#ffffff"
                                                        x: root.previewIslandBlur ? 23 : 3
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            root.previewIslandBlur = !root.previewIslandBlur
                                                            root.saveTideConfig("shellBlurEnabled", root.previewIslandBlur)
                                                        }
                                                    }
                                                }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Blur Radius Size"
                                                from: 1
                                                to: 16
                                                value: root.previewIslandBlurSize
                                                unit: "px"
                                                onMoved: function(v) {
                                                    root.previewIslandBlurSize = Math.round(v)
                                                    root.saveTideConfig("shellBlurSize", Math.round(v))
                                                }
                                            }

                                            RichWidgets.RazorWireSlider {
                                                Layout.fillWidth: true
                                                label: "Blur Sampling Passes"
                                                from: 1
                                                to: 4
                                                value: root.previewIslandBlurPasses
                                                unit: "passes"
                                                onMoved: function(v) {
                                                    root.previewIslandBlurPasses = Math.round(v)
                                                    root.saveTideConfig("shellBlurPasses", Math.round(v))
                                                }
                                            }
                                        }
                                    }

                                    // ── 3. Behavior & Indicators Card ──
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: minBehCardCol.implicitHeight + 28
                                        radius: CarbonCore.theme.px(12)
                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: minBehCardCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: CarbonCore.theme.px(12)

                                            Text {
                                                text: "󰄬  Behavior & Desktop Integration"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(13)
                                                font.weight: Font.Bold
                                                color: CarbonCore.theme.primary
                                            }

                                            // Workspace Switch Indicator Switch
                                            RowLayout {
                                                Layout.fillWidth: true
                                                ColumnLayout {
                                                    spacing: 2
                                                    Text {
                                                        text: "Workspace Switch Indicator"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                                        font.weight: Font.Medium
                                                        color: Qt.rgba(1, 1, 1, 0.85)
                                                    }
                                                    Text {
                                                        text: "Display workspace badge when switching between virtual desktops."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    width: 44; height: 24; radius: 12
                                                    color: root.previewShowWorkspaceCapsule ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15)
                                                    Behavior on color { ColorAnimation { duration: 180 } }

                                                    Rectangle {
                                                        width: 18; height: 18; radius: 9
                                                        color: root.previewShowWorkspaceCapsule ? (CarbonCore.theme.m3onPrimary || "#000000") : "#ffffff"
                                                        x: root.previewShowWorkspaceCapsule ? 23 : 3
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            root.previewShowWorkspaceCapsule = !root.previewShowWorkspaceCapsule
                                                            root.saveTideConfig("showWorkspaceCapsule", root.previewShowWorkspaceCapsule)
                                                        }
                                                    }
                                                }
                                            }

                                            // Auto-Hide Island Switch
                                            RowLayout {
                                                Layout.fillWidth: true
                                                ColumnLayout {
                                                    spacing: 2
                                                    Text {
                                                        text: "Auto-Hide Island"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                                        font.weight: Font.Medium
                                                        color: Qt.rgba(1, 1, 1, 0.85)
                                                    }
                                                    Text {
                                                        text: "Automatically hide minimal capsule when inactive and reveal on bezel hover."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    width: 44; height: 24; radius: 12
                                                    color: root.previewIslandAutoHide ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15)
                                                    Behavior on color { ColorAnimation { duration: 180 } }

                                                    Rectangle {
                                                        width: 18; height: 18; radius: 9
                                                        color: root.previewIslandAutoHide ? (CarbonCore.theme.m3onPrimary || "#000000") : "#ffffff"
                                                        x: root.previewIslandAutoHide ? 23 : 3
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            root.previewIslandAutoHide = !root.previewIslandAutoHide
                                                            root.saveTideConfig("islandAutoHideEnabled", root.previewIslandAutoHide)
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

                // ---------------------------------------------------------------
                // MODE 2: VANISH // NUCLEUS (Barless sp³ Radial Desktop Studio)
                // ---------------------------------------------------------------
                ColumnLayout {
                    anchors.fill: parent
                    visible: root.currentMode === 2
                    spacing: 0

                    // ── 1. Blueprint Canvas Preview Section ────────────────────
                    Item {
                        id: vanishBlueprintSection
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.vanishMediaPlaying ? CarbonCore.theme.px(420) : CarbonCore.theme.px(340)
                        Layout.minimumHeight: CarbonCore.theme.px(300)
                        clip: true

                        Behavior on Layout.preferredHeight {
                            NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                        }

                        // Inset Rounded Card Container with 1px border
                        Rectangle {
                            id: vanishBlueprintCard
                            anchors.fill: parent
                            anchors.margins: CarbonCore.theme.px(14)
                            radius: CarbonCore.theme.px(14)
                            color: Qt.rgba(0, 0, 0, 0.40)
                            border.color: Qt.rgba(1, 1, 1, 0.12)
                            border.width: 1
                            clip: true

                            // Dotted Matrix Grid Canvas (Crisp 1.2px dots, 18px grid)
                            Canvas {
                                id: vanishBlueprintDots
                                anchors.fill: parent
                                opacity: 0.22
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.fillStyle = "#FFFFFF"
                                    var spacing = 18
                                    for (var x = spacing / 2; x < width; x += spacing) {
                                        for (var y = spacing / 2; y < height; y += spacing) {
                                            ctx.beginPath()
                                            ctx.arc(x, y, 1.2, 0, Math.PI * 2)
                                            ctx.fill()
                                        }
                                    }
                                }
                            }

                            // ── Blueprint Screen Workspace ─────────────────────
                            Item {
                                id: vanishWorkspace
                                anchors.fill: parent
                                anchors.margins: 1
                                clip: true

                                property string focusedLobe: ""
                                property real continuousPhase: 0.0
                                property string draggingOrbId: ""

                                readonly property var lobeColors: ({
                                    "coral": Qt.rgba(255/255, 107/255, 107/255, 1.0),
                                    "amber": Qt.rgba(255/255, 209/255, 102/255, 1.0)
                                })

                                Timer {
                                    interval: 16
                                    running: root.currentMode === 2
                                    repeat: true
                                    onTriggered: {
                                        vanishWorkspace.continuousPhase = (vanishWorkspace.continuousPhase + 0.02) % 628.3
                                    }
                                }

                                // Dismiss focused lobe when clicking blank workspace
                                MouseArea {
                                    anchors.fill: parent
                                    z: 0
                                    onClicked: vanishWorkspace.focusedLobe = ""
                                }

                                // Center coordinate calculation
                                readonly property real cx: width / 2
                                property real cy: (height / 2) - (root.vanishMediaPlaying ? CarbonCore.theme.px(38) : CarbonCore.theme.px(14))
                                readonly property real orbitalDist: CarbonCore.theme.px(116)

                                Behavior on cy {
                                    NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                                }

                                // ── 1. The Four Lobe Buttons (Clean floating circular discs, NO teardrops!) ──
                                Item {
                                    id: lobesClusterLayer
                                    anchors.fill: parent
                                    z: 5

                                    Repeater {
                                        model: [
                                            {
                                                id: "spaces",
                                                deg: 195,
                                                icon: "layout-grid",
                                                title: "Apps",
                                                col: Qt.rgba(255/255, 107/255, 107/255, 1.0), // Salmon/Coral
                                                satellites: [
                                                    { icon: "󰆍", name: "Terminal" },
                                                    { icon: "󰈹", name: "Browser" },
                                                    { icon: "󰨞", name: "Editor" },
                                                    { icon: "󰉋", name: "Files" }
                                                ]
                                            },
                                            {
                                                id: "connect",
                                                deg: 235,
                                                icon: "sliders",
                                                title: "Connect",
                                                col: Qt.rgba(255/255, 107/255, 107/255, 1.0), // Salmon/Coral
                                                satellites: [
                                                    { icon: "󰤨", name: "Wi-Fi" },
                                                    { icon: "󰂯", name: "Bluetooth" },
                                                    { icon: "󰕾", name: "Volume" },
                                                    { icon: "󰃠", name: "Brightness" }
                                                ]
                                            },
                                            {
                                                id: "alerts",
                                                deg: 305,
                                                icon: "sparkles",
                                                title: "Alerts",
                                                col: Qt.rgba(255/255, 209/255, 102/255, 1.0), // Golden Amber
                                                badge: "9+",
                                                badgeBg: Qt.rgba(255/255, 107/255, 107/255, 1.0), // Salmon/Coral
                                                satellites: [
                                                    { icon: "󰂛", name: "DND" },
                                                    { icon: "󰎟", name: "Clear" },
                                                    { icon: "󰋚", name: "History" },
                                                    { icon: "󰒓", name: "Settings" }
                                                ]
                                            },
                                            {
                                                id: "launch",
                                                deg: 345,
                                                icon: "command",
                                                title: "Utilities",
                                                col: Qt.rgba(255/255, 209/255, 102/255, 1.0), // Golden Amber
                                                satellites: [
                                                    { icon: "󰍉", name: "Search" },
                                                    { icon: "󰄄", name: "Screenshot" },
                                                    { icon: "󰠮", name: "Notes" },
                                                    { icon: "󰆍", name: "Terminal" }
                                                ]
                                            }
                                        ]

                                        delegate: Item {
                                            id: lobeDelegate
                                            required property var modelData

                                            readonly property real rad: modelData.deg * (Math.PI / 180.0)
                                            readonly property real defaultX: vanishWorkspace.cx + vanishWorkspace.orbitalDist * Math.cos(rad) - (width / 2)
                                            readonly property real defaultY: vanishWorkspace.cy + vanishWorkspace.orbitalDist * Math.sin(rad) - (height / 2)

                                            property real customX: -9999
                                            property real customY: -9999

                                            x: (customX !== -9999) ? customX : defaultX
                                            y: (customY !== -9999) ? customY : defaultY
                                            width: CarbonCore.theme.px(42)
                                            height: CarbonCore.theme.px(42)
                                            z: isDragging ? 50 : (isFocused ? 20 : 5)

                                            readonly property bool isDragging: vanishWorkspace.draggingOrbId === modelData.id
                                            readonly property bool isFocused: vanishWorkspace.focusedLobe === modelData.id
                                            readonly property bool isDimmed: vanishWorkspace.focusedLobe !== "" && !isFocused && !isDragging

                                            scale: isDragging ? 1.18 : (isFocused ? 1.12 : (lobeMouse.containsMouse ? 1.08 : 1.0))
                                            opacity: isDimmed ? 0.35 : 1.0
                                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                            Behavior on opacity { NumberAnimation { duration: 180 } }

                                            Connections {
                                                target: root
                                                function onResetVanishOrbsRequested() {
                                                    lobeDelegate.customX = -9999
                                                    lobeDelegate.customY = -9999
                                                }
                                            }

                                            // Blooming Satellites Container
                                            Item {
                                                anchors.centerIn: parent
                                                width: 1
                                                height: 1
                                                z: -1

                                                Repeater {
                                                    model: modelData.satellites
                                                    delegate: Item {
                                                        id: satItem
                                                        required property int index
                                                        required property var modelData

                                                        readonly property var satAngles: [-48, -16, 16, 48]
                                                        readonly property real relDeg: (index < satAngles.length) ? satAngles[index] : 0
                                                        readonly property real relRad: (lobeDelegate.modelData.deg + relDeg) * (Math.PI / 180.0)
                                                        readonly property real satDist: CarbonCore.theme.px(44)

                                                        property real satPop: lobeDelegate.isFocused ? 1.0 : 0.0
                                                        Behavior on satPop { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.15 } }

                                                        x: satDist * Math.cos(relRad) * satPop - (width / 2)
                                                        y: satDist * Math.sin(relRad) * satPop - (height / 2)
                                                        width: CarbonCore.theme.px(28)
                                                        height: CarbonCore.theme.px(28)
                                                        visible: satPop > 0.02
                                                        opacity: satPop

                                                        Rectangle {
                                                            anchors.fill: parent
                                                            radius: width / 2
                                                            color: satMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0.06, 0.08, 0.12, 0.90)
                                                            border.color: satMouse.containsMouse ? lobeDelegate.modelData.col : Qt.rgba(lobeDelegate.modelData.col.r, lobeDelegate.modelData.col.g, lobeDelegate.modelData.col.b, 0.50)
                                                            border.width: 1.2

                                                            Text {
                                                                anchors.centerIn: parent
                                                                text: satItem.modelData.icon
                                                                font.family: CarbonCore.theme.fontMono
                                                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                                                color: satMouse.containsMouse ? "#FFFFFF" : lobeDelegate.modelData.col
                                                            }

                                                            MouseArea {
                                                                id: satMouse
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                            }
                                                        }
                                                    }
                                                }
                                            }

                                            // Dragging Elevation Accent Ring
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: parent.width + CarbonCore.theme.px(8)
                                                height: parent.height + CarbonCore.theme.px(8)
                                                radius: width / 2
                                                color: "transparent"
                                                border.color: Qt.rgba(modelData.col.r, modelData.col.g, modelData.col.b, lobeDelegate.isDragging ? 0.75 : (lobeMouse.containsMouse ? 0.35 : 0.0))
                                                border.width: 1.5
                                                Behavior on border.color { ColorAnimation { duration: 140 } }
                                            }

                                            // Tactile Dragging Position HUD Badge
                                            Rectangle {
                                                visible: lobeDelegate.isDragging
                                                anchors.bottom: parent.top
                                                anchors.bottomMargin: CarbonCore.theme.px(8)
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                height: CarbonCore.theme.px(18)
                                                width: dragCoordText.implicitWidth + CarbonCore.theme.px(12)
                                                radius: CarbonCore.theme.px(4)
                                                color: Qt.rgba(0.06, 0.08, 0.12, 0.95)
                                                border.color: modelData.col
                                                border.width: 1

                                                Text {
                                                    id: dragCoordText
                                                    anchors.centerIn: parent
                                                    text: modelData.title + " • X: " + Math.round(lobeDelegate.x) + " Y: " + Math.round(lobeDelegate.y)
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                    font.weight: Font.Bold
                                                    color: modelData.col
                                                }
                                            }

                                            // Main Lobe Tip Disc
                                            Rectangle {
                                                anchors.fill: parent
                                                radius: width / 2
                                                color: lobeMouse.containsMouse 
                                                    ? Qt.rgba(modelData.col.r, modelData.col.g, modelData.col.b, 0.35) 
                                                    : (isFocused 
                                                       ? Qt.rgba(modelData.col.r, modelData.col.g, modelData.col.b, 0.25) 
                                                       : Qt.rgba(0.06, 0.08, 0.12, 0.92))
                                                border.color: modelData.col
                                                border.width: 1.8

                                                UiAtoms.MonolineIcon {
                                                    anchors.centerIn: parent
                                                    name: modelData.icon
                                                    size: CarbonCore.theme.px(20)
                                                    strokeColor: (lobeMouse.containsMouse || isFocused) ? "#FFFFFF" : modelData.col
                                                    strokeWidth: 1.8
                                                }

                                                // Alerts Unread Badge Pill (Matches live screen top-left 9+ pill badge)
                                                Rectangle {
                                                    visible: modelData.badge !== undefined && modelData.badge.length > 0
                                                    anchors.top: parent.top
                                                    anchors.left: parent.left
                                                    anchors.topMargin: -CarbonCore.theme.px(4)
                                                    anchors.leftMargin: -CarbonCore.theme.px(4)
                                                    width: Math.max(CarbonCore.theme.px(22), badgeLabel.implicitWidth + CarbonCore.theme.px(8))
                                                    height: CarbonCore.theme.px(16)
                                                    radius: CarbonCore.theme.px(8)
                                                    color: modelData.badgeBg || Qt.rgba(255/255, 107/255, 107/255, 1.0)
                                                    border.color: Qt.rgba(0.05, 0.07, 0.10, 1.0)
                                                    border.width: 1.5

                                                    Text {
                                                        id: badgeLabel
                                                        anchors.centerIn: parent
                                                        text: modelData.badge || ""
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                        font.weight: Font.Bold
                                                        color: "#0b0e14"
                                                    }
                                                }

                                                MouseArea {
                                                    id: lobeMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: lobeDelegate.isDragging ? Qt.ClosedHandCursor : (containsMouse ? Qt.OpenHandCursor : Qt.ArrowCursor)

                                                    drag.target: lobeDelegate
                                                    drag.axis: Drag.XAndYAxis
                                                    drag.minimumX: CarbonCore.theme.px(10)
                                                    drag.maximumX: Math.max(CarbonCore.theme.px(20), vanishWorkspace.width - lobeDelegate.width - CarbonCore.theme.px(10))
                                                    drag.minimumY: CarbonCore.theme.px(10)
                                                    drag.maximumY: Math.max(CarbonCore.theme.px(20), vanishWorkspace.height - lobeDelegate.height - CarbonCore.theme.px(10))

                                                    property int startX: 0
                                                    property int startY: 0
                                                    property bool moved: false

                                                    onPressed: (mouse) => {
                                                        startX = mouse.x
                                                        startY = mouse.y
                                                        moved = false
                                                        vanishWorkspace.draggingOrbId = modelData.id
                                                    }

                                                    onPositionChanged: (mouse) => {
                                                        if (drag.active) {
                                                            var dx = mouse.x - startX
                                                            var dy = mouse.y - startY
                                                            if (Math.abs(dx) > 3 || Math.abs(dy) > 3) {
                                                                moved = true
                                                            }
                                                            lobeDelegate.customX = lobeDelegate.x
                                                            lobeDelegate.customY = lobeDelegate.y
                                                        }
                                                    }

                                                    onReleased: (mouse) => {
                                                        if (drag.active) {
                                                            lobeDelegate.customX = lobeDelegate.x
                                                            lobeDelegate.customY = lobeDelegate.y
                                                        }
                                                        vanishWorkspace.draggingOrbId = ""
                                                        if (!moved) {
                                                            if (vanishWorkspace.focusedLobe === modelData.id) {
                                                                vanishWorkspace.focusedLobe = ""
                                                            } else {
                                                                vanishWorkspace.focusedLobe = modelData.id
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // ── 2. Central Nucleus & Multi-Track Bohr Orbit System ──
                                Item {
                                    id: centerNucleusItem
                                    x: vanishWorkspace.cx
                                    y: vanishWorkspace.cy
                                    width: 1
                                    height: 1
                                    z: 8

                                    Behavior on y {
                                        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                                    }

                                    // 2A. Concentric Multi-Track Bohr Orbits & Two Comet Satellites Canvas
                                    Canvas {
                                        id: vanishOrbitsCanvas
                                        anchors.centerIn: parent
                                        width: CarbonCore.theme.px(160)
                                        height: CarbonCore.theme.px(160)

                                        Connections {
                                            target: vanishWorkspace
                                            function onContinuousPhaseChanged() {
                                                vanishOrbitsCanvas.requestPaint()
                                            }
                                        }

                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            var cx = width / 2
                                            var cy = height / 2
                                            var phase = vanishWorkspace.continuousPhase
                                            var primaryCol = (CarbonCore.theme.primary || Qt.rgba(201/255, 190/255, 146/255, 1.0))
                                            var m = root.vanishMediaPlaying ? 1.0 : 0.0

                                            ctx.lineCap = "round"

                                            // ── Track 1 (Inner Arc, r = 37px): 3 pieces 120° apart ──
                                            // Visible in resting state; fades out when media is playing to make room for liquid halo
                                            if (m < 0.99) {
                                                var r1 = 37.0
                                                var a1 = -phase * 0.28
                                                var alpha1 = 0.38 * (1.0 - m)
                                                var arcSpan1 = (26.0 / r1) / 2.0
                                                var step1 = (2.0 * Math.PI) / 3.0
                                                ctx.save()
                                                ctx.lineWidth = 3.2
                                                ctx.strokeStyle = Qt.rgba(240/255, 242/255, 240/255, alpha1)
                                                for (var k = 0; k < 3; k++) {
                                                    var ang1 = a1 + (k * step1)
                                                    ctx.beginPath()
                                                    ctx.arc(cx, cy, r1, ang1 - arcSpan1, ang1 + arcSpan1)
                                                    ctx.stroke()
                                                }
                                                ctx.restore()
                                            }

                                            // ── Track 2 (Mid Arc / Ring after Visualizer): 3 pieces 120° apart ──
                                            // Resting: r = 48.0px. Playing: expands to r = 54.0px to encircle the Liquid Halo!
                                            var r2 = 48.0 + (6.0 * m)
                                            var a2 = phase * 0.24
                                            var arcSpan2 = (38.0 / r2) / 2.0
                                            var step2 = (2.0 * Math.PI) / 3.0
                                            var alpha2 = 0.36 + (0.09 * m)
                                            ctx.save()
                                            ctx.lineWidth = 3.6
                                            ctx.strokeStyle = Qt.rgba(240/255, 242/255, 240/255, alpha2)
                                            for (var j = 0; j < 3; j++) {
                                                var ang2 = a2 + (j * step2)
                                                ctx.beginPath()
                                                ctx.arc(cx, cy, r2, ang2 - arcSpan2, ang2 + arcSpan2)
                                                ctx.stroke()
                                            }
                                            ctx.restore()

                                            // ── Track 3 (Satellite Orbit & 2 Bullseye Comets, r = 62px) ──
                                            // Visible in resting state; fades out when media plays to create breathing room
                                            if (m < 0.99) {
                                                var r3 = 62.0
                                                var satAngle = -phase * 0.24
                                                var tailAngle = 36.0 * (Math.PI / 180.0)
                                                var satAlphaFactor = (1.0 - m)
                                                var alpha3 = 0.26 * satAlphaFactor

                                                // Synchronized orbit arcs in gaps between the 2 satellites
                                                var arcHalfSpan3 = (34.0 * Math.PI) / 180.0
                                                var gapMidOffset = (Math.PI + tailAngle) / 2.0
                                                ctx.save()
                                                ctx.lineWidth = 2.4
                                                ctx.strokeStyle = Qt.rgba(240/255, 242/255, 240/255, alpha3)
                                                for (var s = 0; s < 2; s++) {
                                                    var midAngle = satAngle + gapMidOffset + (s * Math.PI)
                                                    ctx.beginPath()
                                                    ctx.arc(cx, cy, r3, midAngle - arcHalfSpan3, midAngle + arcHalfSpan3)
                                                    ctx.stroke()
                                                }
                                                ctx.restore()

                                                // Fading comet tails + Bullseye nodes
                                                function drawCometNode(ang) {
                                                    var steps = 20
                                                    var sAngle = tailAngle / steps
                                                    for (var t = 0; t < steps; t++) {
                                                        var st = ang + t * sAngle
                                                        var en = ang + (t + 1) * sAngle
                                                        var frac = 1.0 - (t / steps)
                                                        ctx.beginPath()
                                                        ctx.arc(cx, cy, r3, st, en)
                                                        ctx.lineWidth = 2.2 * (0.5 + 0.5 * frac)
                                                        ctx.strokeStyle = Qt.rgba(primaryCol.r, primaryCol.g, primaryCol.b, frac * 0.60 * satAlphaFactor)
                                                        ctx.stroke()
                                                    }

                                                    var sx = cx + r3 * Math.cos(ang)
                                                    var sy = cy + r3 * Math.sin(ang)

                                                    // Outer ring
                                                    ctx.beginPath()
                                                    ctx.arc(sx, sy, 5.2, 0, Math.PI * 2)
                                                    ctx.lineWidth = 1.2
                                                    ctx.strokeStyle = Qt.rgba(primaryCol.r, primaryCol.g, primaryCol.b, 0.75 * satAlphaFactor)
                                                    ctx.fillStyle = Qt.rgba(primaryCol.r, primaryCol.g, primaryCol.b, 0.15 * satAlphaFactor)
                                                    ctx.fill()
                                                    ctx.stroke()

                                                    // Inner core
                                                    ctx.beginPath()
                                                    ctx.arc(sx, sy, 2.6, 0, Math.PI * 2)
                                                    ctx.fillStyle = Qt.rgba(primaryCol.r, primaryCol.g, primaryCol.b, 0.95 * satAlphaFactor)
                                                    ctx.fill()
                                                }

                                                drawCometNode(satAngle)
                                                drawCometNode(satAngle + Math.PI)
                                            }
                                        }
                                    }

                                    // 2B. Siri-Style Liquid Halo Audio Visualizer (Active when media is playing)
                                    Canvas {
                                        id: liquidHaloCanvas
                                        anchors.centerIn: parent
                                        width: CarbonCore.theme.px(140)
                                        height: CarbonCore.theme.px(140)
                                        z: 4
                                        visible: opacity > 0.01
                                        opacity: root.vanishMediaPlaying ? 1.0 : 0.0
                                        Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

                                        Connections {
                                            target: vanishWorkspace
                                            function onContinuousPhaseChanged() {
                                                if (liquidHaloCanvas.visible) liquidHaloCanvas.requestPaint()
                                            }
                                        }

                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)

                                            var cx = width / 2.0
                                            var cy = height / 2.0
                                            var p = vanishWorkspace.continuousPhase

                                            // Dynamic audio energy harmonics
                                            var bass = 0.50 + 0.40 * Math.sin(p * 2.8)
                                            var mids = 0.45 + 0.35 * Math.sin(p * 2.1 + 1.2)
                                            var treble = 0.40 + 0.35 * Math.cos(p * 3.6 - 0.8)
                                            var bassOffset = bass * 3.2

                                            function drawClosedRing(baseRadius, amp, m1, m2, p1, p2, col) {
                                                var samples = 120
                                                var step = (2.0 * Math.PI) / samples

                                                ctx.beginPath()
                                                for (var i = 0; i <= samples; i++) {
                                                    var theta = i * step
                                                    var deformation = (amp > 0.0001)
                                                        ? amp * (0.6 * Math.sin(m1 * theta + p1) + 0.4 * Math.sin(m2 * theta + p2))
                                                        : 0.0
                                                    var r = Math.min(50.5, Math.max(28.0, baseRadius + deformation))
                                                    var px = cx + r * Math.cos(theta)
                                                    var py = cy + r * Math.sin(theta)

                                                    if (i === 0) {
                                                        ctx.moveTo(px, py)
                                                    } else {
                                                        ctx.lineTo(px, py)
                                                    }
                                                }
                                                ctx.closePath()

                                                // Translucent fluid liquid fill
                                                ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, 0.22)
                                                ctx.fill()

                                                // Crisp contour boundary stroke
                                                ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.78)
                                                ctx.lineWidth = 1.3
                                                ctx.stroke()
                                            }

                                            // Layer 3 (treble): Purple
                                            drawClosedRing(
                                                34.0 + bassOffset + 2.0,
                                                1.8 + treble * 8.5,
                                                4, 2,
                                                p * 2.5, -p * 1.8,
                                                Qt.rgba(168/255, 85/255, 247/255, 1.0)
                                            )

                                            // Layer 2 (mids): Electric Blue
                                            drawClosedRing(
                                                34.0 + bassOffset + 1.0,
                                                2.0 + mids * 9.5,
                                                3, 5,
                                                -p * 1.9, p * 1.4,
                                                Qt.rgba(59/255, 130/255, 246/255, 1.0)
                                            )

                                            // Layer 1 (bass): Cyan / Neon Teal
                                            drawClosedRing(
                                                34.0 + bassOffset,
                                                2.5 + bass * 11.5,
                                                2, 3,
                                                p * 2.1, -p * 1.4,
                                                Qt.rgba(0/255, 240/255, 255/255, 1.0)
                                            )
                                        }
                                    }

                                    // 2D. Central Core Disc (ONLY Time inside, bold crisp white!)
                                    Rectangle {
                                        id: vanishCoreDisc
                                        anchors.centerIn: parent
                                        width: CarbonCore.theme.px(54)
                                        height: CarbonCore.theme.px(54)
                                        radius: width / 2
                                        z: 10
                                        color: Qt.rgba(0.08, 0.085, 0.10, 0.94)
                                        border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.45)
                                        border.width: 1.2

                                        // Pulsing Outer Neon Halo
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: parent.width + CarbonCore.theme.px(10)
                                            height: width
                                            radius: width / 2
                                            color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.22)
                                            opacity: root.vanishMediaPlaying ? 0.60 : 0.30
                                            z: -1
                                            Behavior on opacity { NumberAnimation { duration: 250 } }
                                        }

                                        // Crisp Bold Time Readout (NO DATE INSIDE!)
                                        Text {
                                            anchors.centerIn: parent
                                            text: Qt.formatTime(new Date(), "hh:mm")
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(12.5)
                                            font.weight: Font.Bold
                                            color: "#FFFFFF"
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.vanishMediaPlaying = !root.vanishMediaPlaying
                                        }
                                    }
                                }

                                // ── 3. Floating Media Player & Morphing Date Display below Atom ──
                                Item {
                                    id: vanishFloatingMedia
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: vanishWorkspace.cy + (root.vanishMediaPlaying ? CarbonCore.theme.px(74) : CarbonCore.theme.px(60))
                                    width: Math.min(parent.width - CarbonCore.theme.px(32), CarbonCore.theme.px(380))
                                    height: root.vanishMediaPlaying ? CarbonCore.theme.px(82) : CarbonCore.theme.px(24)
                                    z: 15

                                    Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                    Behavior on height { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        spacing: CarbonCore.theme.px(4)

                                        // 3A. Track Title & Artist with Album Art Thumbnail (Visible when media playing)
                                        Item {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: root.vanishMediaPlaying ? CarbonCore.theme.px(30) : 0
                                            visible: opacity > 0.01
                                            opacity: root.vanishMediaPlaying ? 1.0 : 0.0
                                            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                            Behavior on Layout.preferredHeight { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: CarbonCore.theme.px(8)

                                                // Rounded Square Album Art Thumbnail
                                                Rectangle {
                                                    Layout.preferredWidth: CarbonCore.theme.px(26)
                                                    Layout.preferredHeight: CarbonCore.theme.px(26)
                                                    radius: CarbonCore.theme.px(5)
                                                    color: Qt.rgba(0.08, 0.10, 0.14, 0.85)
                                                    border.color: Qt.rgba(1, 1, 1, 0.18)
                                                    border.width: 1
                                                    clip: true

                                                    Image {
                                                        anchors.fill: parent
                                                        source: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.artUrl) ? CarbonCore.lyricsService.artUrl : ""
                                                        sourceSize: Qt.size(52, 52)
                                                        fillMode: Image.PreserveAspectCrop
                                                        visible: status === Image.Ready && source !== ""
                                                    }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "󰝚"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(13)
                                                        color: CarbonCore.theme.primary
                                                        visible: parent.children[0].status !== Image.Ready || !parent.children[0].source
                                                    }
                                                }

                                                // Title & Artist Column
                                                ColumnLayout {
                                                    spacing: 1
                                                    Text {
                                                        text: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.trackTitle) ? CarbonCore.lyricsService.trackTitle : "ELECTROCHEMISTRY in One Shot: All Con..."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                        font.weight: Font.Bold
                                                        color: "#FFFFFF"
                                                        elide: Text.ElideRight
                                                        Layout.maximumWidth: CarbonCore.theme.px(240)
                                                    }

                                                    Text {
                                                        text: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.trackArtist) ? CarbonCore.lyricsService.trackArtist : "JEE Wallah"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.55)
                                                        elide: Text.ElideRight
                                                        Layout.maximumWidth: CarbonCore.theme.px(240)
                                                    }
                                                }
                                            }
                                        }

                                        // 3B. Transport Controls Row (Visible when media playing)
                                        Item {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: root.vanishMediaPlaying ? CarbonCore.theme.px(28) : 0
                                            visible: opacity > 0.01
                                            opacity: root.vanishMediaPlaying ? 1.0 : 0.0
                                            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                            Behavior on Layout.preferredHeight { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: CarbonCore.theme.px(10)

                                                // Elapsed Time
                                                Text {
                                                    text: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.currentPosition !== undefined) ? CarbonCore.lyricsService.formatTime(CarbonCore.lyricsService.currentPosition) : "110:20"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: Qt.rgba(1, 1, 1, 0.45)
                                                }

                                                // Prev Button
                                                Rectangle {
                                                    Layout.preferredWidth: CarbonCore.theme.px(22)
                                                    Layout.preferredHeight: CarbonCore.theme.px(22)
                                                    radius: width / 2
                                                    color: prevMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0.08, 0.10, 0.14, 0.70)
                                                    border.color: prevMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.14)
                                                    border.width: 1

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "󰒮"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                                        color: prevMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.75)
                                                    }

                                                    MouseArea {
                                                        id: prevMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.skipPrevious) CarbonCore.lyricsService.skipPrevious()
                                                        }
                                                    }
                                                }

                                                // Play / Pause Button (Solid light salmon/coral circle with dark icon)
                                                Rectangle {
                                                    Layout.preferredWidth: CarbonCore.theme.px(28)
                                                    Layout.preferredHeight: CarbonCore.theme.px(28)
                                                    radius: width / 2
                                                    color: playMouse.containsMouse ? Qt.rgba(255/255, 185/255, 185/255, 1.0) : Qt.rgba(255/255, 165/255, 165/255, 1.0)
                                                    scale: playMouse.containsMouse ? 1.08 : 1.0
                                                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.isPlaying) ? "󰏤" : "󰐊"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                                        font.weight: Font.Bold
                                                        color: "#0b0e14"
                                                    }

                                                    MouseArea {
                                                        id: playMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.togglePlaying) {
                                                                CarbonCore.lyricsService.togglePlaying()
                                                            }
                                                        }
                                                    }
                                                }

                                                // Next Button
                                                Rectangle {
                                                    Layout.preferredWidth: CarbonCore.theme.px(22)
                                                    Layout.preferredHeight: CarbonCore.theme.px(22)
                                                    radius: width / 2
                                                    color: nextMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0.08, 0.10, 0.14, 0.70)
                                                    border.color: nextMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.14)
                                                    border.width: 1

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "󰒭"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                                        color: nextMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.75)
                                                    }

                                                    MouseArea {
                                                        id: nextMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.skipNext) CarbonCore.lyricsService.skipNext()
                                                        }
                                                    }
                                                }

                                                // Total Duration
                                                Text {
                                                    text: (typeof CarbonCore.lyricsService !== "undefined" && CarbonCore.lyricsService.duration !== undefined) ? CarbonCore.lyricsService.formatTime(CarbonCore.lyricsService.duration) : "472:05"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: Qt.rgba(1, 1, 1, 0.45)
                                                }
                                            }
                                        }

                                        // 3C. Centered Date Caption (Always visible; rests directly below atom when media is off)
                                        Item {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: CarbonCore.theme.px(18)

                                            Text {
                                                anchors.centerIn: parent
                                                text: Qt.formatDate(new Date(), "ddd d MMM")
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                                font.weight: Font.DemiBold
                                                color: Qt.rgba(1, 1, 1, 0.85)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── 2. Separator Hairline ──────────────────────────────────
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Qt.rgba(1, 1, 1, 0.08)
                    }

                    // ── 3. Sub-Section Switcher: "Designs" vs "Settings" ───────
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: CarbonCore.theme.px(44)

                        Layout.leftMargin: CarbonCore.theme.px(16)

                        Layout.rightMargin: CarbonCore.theme.px(16)

                        RowLayout {
                            anchors.fill: parent

                            // Segmented Tab Switcher
                            Rectangle {
                                height: CarbonCore.theme.px(30)

                                width: CarbonCore.theme.px(180)

                                radius: CarbonCore.theme.px(8)

                                color: Qt.rgba(0, 0, 0, 0.25)
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 0

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: CarbonCore.theme.px(7)

                                        color: root.vanishSubSection === "Designs" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : "transparent"
                                        border.color: root.vanishSubSection === "Designs" ? CarbonCore.theme.primary : "transparent"
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰙵  Designs"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: root.vanishSubSection === "Designs" ? Font.Bold : Font.Normal
                                            color: root.vanishSubSection === "Designs" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.vanishSubSection = "Designs"
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: CarbonCore.theme.px(7)

                                        color: root.vanishSubSection === "Settings" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : "transparent"
                                        border.color: root.vanishSubSection === "Settings" ? CarbonCore.theme.primary : "transparent"
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰒓  Settings"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: root.vanishSubSection === "Settings" ? Font.Bold : Font.Normal
                                            color: root.vanishSubSection === "Settings" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.vanishSubSection = "Settings"
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Reset Draggable Orbs Button
                            Rectangle {
                                height: CarbonCore.theme.px(28)
                                width: vanishResetBtnText.implicitWidth + CarbonCore.theme.px(20)
                                radius: CarbonCore.theme.px(6)
                                color: vanishResetBtnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.20)
                                border.color: vanishResetBtnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.10)
                                border.width: 1

                                Text {
                                    id: vanishResetBtnText
                                    anchors.centerIn: parent
                                    text: "󰑐  Reset Orbs"
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                    color: Qt.rgba(1, 1, 1, 0.75)
                                }

                                MouseArea {
                                    id: vanishResetBtnMouse
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.resetOrbPositions()
                                }
                            }

                            // Quick Toggle Media Preview Button in sub-header
                            Rectangle {
                                height: CarbonCore.theme.px(28)

                                width: vanishPreviewBtnText.implicitWidth + 20
                                radius: CarbonCore.theme.px(6)

                                color: vanishPreviewBtnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.20)
                                border.color: vanishPreviewBtnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.10)
                                border.width: 1

                                Text {
                                    id: vanishPreviewBtnText
                                    anchors.centerIn: parent
                                    text: root.vanishMediaPlaying ? "󰝛  Hide Media" : "󰝚  Show Media"
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                    color: Qt.rgba(1, 1, 1, 0.75)
                                }

                                MouseArea {
                                    id: vanishPreviewBtnMouse
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.vanishMediaPlaying = !root.vanishMediaPlaying
                                }
                            }

                            // Mode Enable / Disable Toggle Button
                            Rectangle {
                                readonly property bool isEnabled: root.activeSystemMode === "nucleus" || root.activeSystemMode === "vanish"
                                height: CarbonCore.theme.px(28)

                                width: vanishToggleRow.implicitWidth + 24
                                radius: CarbonCore.theme.px(6)

                                color: isEnabled 
                                    ? (vanishToggleMouse.containsMouse ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.28) : Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18))
                                    : (vanishToggleMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.25))
                                border.color: isEnabled ? CarbonCore.theme.primary : (vanishToggleMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.12))
                                border.width: 1

                                RowLayout {
                                    id: vanishToggleRow
                                    anchors.centerIn: parent
                                    spacing: CarbonCore.theme.px(6)

                                    Text {
                                        text: parent.parent.isEnabled ? "󰄬" : "󰄱"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                        color: parent.parent.isEnabled ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.50)
                                    }

                                    Text {
                                        text: parent.parent.isEnabled ? "Vanish Mode Enabled" : "Enable Vanish Mode"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(10.5)
                                        font.weight: Font.DemiBold
                                        color: parent.parent.isEnabled ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.85)
                                    }
                                }

                                MouseArea {
                                    id: vanishToggleMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (parent.isEnabled) {
                                            root.activateMode("notch")
                                        } else {
                                            root.activateMode("nucleus")
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ── 4. Scrollable Controls Body ────────────────────────────
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Flickable {
                            id: vanishControlsFlickable
                            anchors.fill: parent
                            contentWidth: width
                            contentHeight: vanishControlsColumn.implicitHeight + 30
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: vanishControlsColumn
                                width: vanishControlsFlickable.width - 32
                                x: 16
                                y: 8
                                spacing: CarbonCore.theme.px(14)

                                // ===============================================
                                // SUB-SECTION 1: DESIGNS (Empty placeholder slots)
                                // ===============================================
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: root.vanishSubSection === "Designs"
                                    spacing: CarbonCore.theme.px(14)

                                    // Section Heading
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "VANISH NUCLEUS // THEMES & ORBITAL VARIATIONS"
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: Font.Bold
                                            color: Qt.rgba(1, 1, 1, 0.90)
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: "BARLESS SP³ TOPOLOGY"
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(9)
                                            color: CarbonCore.theme.primary
                                        }
                                    }

                                    // Grid of Variations: 1 active default + empty coming-soon cards
                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: CarbonCore.theme.px(12)

                                        // Active Card: sp3 Hybrid Orbital
                                        Rectangle {
                                            width: CarbonCore.theme.px(260)

                                            height: CarbonCore.theme.px(120)

                                            radius: CarbonCore.theme.px(10)

                                            color: Qt.rgba(0.05, 0.06, 0.08, 0.80)
                                            border.color: CarbonCore.theme.primary
                                            border.width: 1.5

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                spacing: CarbonCore.theme.px(6)

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Text {
                                                        text: "󱐋"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(16)
                                                        color: CarbonCore.theme.primary
                                                    }
                                                    Text {
                                                        text: "sp³ Hybrid Orbital"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                                        font.weight: Font.Bold
                                                        color: "#FFFFFF"
                                                    }
                                                    Item { Layout.fillWidth: true }
                                                    Rectangle {
                                                        Layout.preferredWidth: CarbonCore.theme.px(50)

                                                        Layout.preferredHeight: CarbonCore.theme.px(18)

                                                        radius: CarbonCore.theme.px(4)

                                                        color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20)
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "ACTIVE"
                                                            font.family: CarbonCore.theme.fontMono
                                                            font.pixelSize: CarbonCore.theme.fontPx(8)
                                                            font.weight: Font.Bold
                                                            color: CarbonCore.theme.primary
                                                        }
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: "Tetrahedral 4-satellite valence system with continuous electron spin and floating media."
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                                    color: Qt.rgba(1, 1, 1, 0.60)
                                                    wrapMode: Text.WordWrap
                                                }
                                            }
                                        }

                                        // Empty Slot 1: Coming Soon
                                        Rectangle {
                                            width: CarbonCore.theme.px(260)

                                            height: CarbonCore.theme.px(120)

                                            radius: CarbonCore.theme.px(10)

                                            color: Qt.rgba(0, 0, 0, 0.15)
                                            border.color: Qt.rgba(1, 1, 1, 0.10)
                                            border.width: 1

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: CarbonCore.theme.px(6)

                                                Text {
                                                    text: "󰐕"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(22)
                                                    color: Qt.rgba(1, 1, 1, 0.25)
                                                    Layout.alignment: Qt.AlignHCenter
                                                }

                                                Text {
                                                    text: "Variation Slot #2"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                    font.weight: Font.Bold
                                                    color: Qt.rgba(1, 1, 1, 0.50)
                                                    Layout.alignment: Qt.AlignHCenter
                                                }

                                                Text {
                                                    text: "No variations created yet"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                    color: Qt.rgba(1, 1, 1, 0.30)
                                                    Layout.alignment: Qt.AlignHCenter
                                                }
                                            }
                                        }

                                        // Empty Slot 2: Coming Soon
                                        Rectangle {
                                            width: CarbonCore.theme.px(260)

                                            height: CarbonCore.theme.px(120)

                                            radius: CarbonCore.theme.px(10)

                                            color: Qt.rgba(0, 0, 0, 0.15)
                                            border.color: Qt.rgba(1, 1, 1, 0.10)
                                            border.width: 1

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: CarbonCore.theme.px(6)

                                                Text {
                                                    text: "󰐕"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(22)
                                                    color: Qt.rgba(1, 1, 1, 0.25)
                                                    Layout.alignment: Qt.AlignHCenter
                                                }

                                                Text {
                                                    text: "Variation Slot #3"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                    font.weight: Font.Bold
                                                    color: Qt.rgba(1, 1, 1, 0.50)
                                                    Layout.alignment: Qt.AlignHCenter
                                                }

                                                Text {
                                                    text: "No variations created yet"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                    color: Qt.rgba(1, 1, 1, 0.30)
                                                    Layout.alignment: Qt.AlignHCenter
                                                }
                                            }
                                        }

                                        // Create Custom Variation Slot
                                        Rectangle {
                                            width: CarbonCore.theme.px(260)

                                            height: CarbonCore.theme.px(120)

                                            radius: CarbonCore.theme.px(10)

                                            color: createVarMouse.containsMouse ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.08) : Qt.rgba(0, 0, 0, 0.12)
                                            border.color: createVarMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.10)
                                            border.width: 1

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: CarbonCore.theme.px(6)

                                                Text {
                                                    text: "󰐕"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(20)
                                                    color: createVarMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.35)
                                                    Layout.alignment: Qt.AlignHCenter
                                                }

                                                Text {
                                                    text: "+ New Orbital Variation"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                                    font.weight: Font.Bold
                                                    color: createVarMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.60)
                                                    Layout.alignment: Qt.AlignHCenter
                                                }

                                                Text {
                                                    text: "Studio builder coming in update"
                                                    font.family: CarbonCore.theme.font
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: Qt.rgba(1, 1, 1, 0.30)
                                                    Layout.alignment: Qt.AlignHCenter
                                                }
                                            }

                                            MouseArea {
                                                id: createVarMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                            }
                                        }
                                    }
                                }

                                // ===============================================
                                // SUB-SECTION 2: SETTINGS (Live Vanish Mode Settings)
                                // ===============================================
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    visible: root.vanishSubSection === "Settings"
                                    spacing: CarbonCore.theme.px(14)

                                    // ── Card 1: Transition Dynamics ───────────
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: transCol.implicitHeight + 28
                                        radius: CarbonCore.theme.px(12)

                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: transCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: CarbonCore.theme.px(12)

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: "TRANSITION DYNAMICS"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                                    font.weight: Font.Bold
                                                    color: CarbonCore.theme.primary
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: root.vanishTransitionEnabled ? "ENABLED" : "DIRECT"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: Qt.rgba(1, 1, 1, 0.45)
                                                }
                                            }

                                            // Toggle: Enable Cinematic Transition Overlay
                                            RowLayout {
                                                Layout.fillWidth: true
                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: CarbonCore.theme.px(2)

                                                    Text {
                                                        text: "Cinematic Transition Overlay"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                        font.weight: Font.Medium
                                                        color: "#FFFFFF"
                                                    }
                                                    Text {
                                                        text: "Play full-screen cinematic overlay when opening or vanishing the hub."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.preferredWidth: CarbonCore.theme.px(38)

                                                    Layout.preferredHeight: CarbonCore.theme.px(20)

                                                    radius: CarbonCore.theme.px(10)

                                                    color: root.vanishTransitionEnabled ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15)

                                                    Rectangle {
                                                        x: root.vanishTransitionEnabled ? parent.width - width - 2 : 2
                                                        y: 2
                                                        width: CarbonCore.theme.px(16)

                                                        height: CarbonCore.theme.px(16)

                                                        radius: CarbonCore.theme.px(8)

                                                        color: root.vanishTransitionEnabled ? (CarbonCore.theme.m3onPrimary || "#000000") : "#FFFFFF"

                                                        Behavior on x {
                                                            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                                        }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            root.vanishTransitionEnabled = !root.vanishTransitionEnabled
                                                            root.saveVanishConfig("nucleus.transition", root.vanishTransitionEnabled)
                                                        }
                                                    }
                                                }
                                            }

                                            // Slider: Transition Duration
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: CarbonCore.theme.px(12)

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: CarbonCore.theme.px(2)

                                                    Text {
                                                        text: "Transition Duration"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                        font.weight: Font.Medium
                                                        color: "#FFFFFF"
                                                    }
                                                    Text {
                                                        text: "Length of the wallpaper blur, satellite expansion, and atom collapse."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                Slider {
                                                    Layout.preferredWidth: CarbonCore.theme.px(160)

                                                    from: 300
                                                    to: 1500
                                                    stepSize: 50
                                                    value: root.vanishWallpaperDuration
                                                    onMoved: {
                                                        root.vanishWallpaperDuration = Math.round(value)
                                                        root.saveVanishConfig("wallpaperDuration", root.vanishWallpaperDuration)
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.preferredWidth: CarbonCore.theme.px(54)

                                                    Layout.preferredHeight: CarbonCore.theme.px(22)

                                                    radius: CarbonCore.theme.px(4)

                                                    color: Qt.rgba(1, 1, 1, 0.08)
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: root.vanishWallpaperDuration + " ms"
                                                        font.family: CarbonCore.theme.fontMono
                                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                                        color: CarbonCore.theme.primary
                                                    }
                                                }
                                            }

                                            // Option Selector: Transition Wordmark
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: CarbonCore.theme.px(10)

                                                ColumnLayout {
                                                    Layout.preferredWidth: CarbonCore.theme.px(150)

                                                    spacing: CarbonCore.theme.px(2)

                                                    Text {
                                                        text: "Transition Wordmark"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                        font.weight: Font.Medium
                                                        color: "#FFFFFF"
                                                    }
                                                    Text {
                                                        text: "Text displayed momentarily."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: CarbonCore.theme.px(6)

                                                    Repeater {
                                                        model: ["Wooshh!!", "Vanish", "Hyperdrive", "Quantum", "Zero"]
                                                        delegate: Rectangle {
                                                            required property string modelData
                                                            readonly property bool isSelected: root.vanishTransitionWord === modelData

                                                            Layout.fillWidth: true
                                                            Layout.preferredHeight: CarbonCore.theme.px(24)

                                                            radius: CarbonCore.theme.px(6)

                                                            color: isSelected ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.22) : (wordMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                                                            border.color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12)
                                                            border.width: 1

                                                            Text {
                                                                anchors.centerIn: parent
                                                                text: modelData
                                                                font.family: CarbonCore.theme.font
                                                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                                                font.weight: isSelected ? Font.Bold : Font.Normal
                                                                color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70)
                                                            }

                                                            MouseArea {
                                                                id: wordMouse
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: {
                                                                    root.vanishTransitionWord = modelData
                                                                    root.saveVanishConfig("nucleus.transitionWord", modelData)
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // ── Card 2: Resting Desktop Atom ──────────
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: restingCol.implicitHeight + 28
                                        radius: CarbonCore.theme.px(12)

                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: restingCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: CarbonCore.theme.px(12)

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: "RESTING DESKTOP ATOM"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                                    font.weight: Font.Bold
                                                    color: CarbonCore.theme.primary
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: root.vanishShowRestingAtom ? "VISIBLE ON WALLPAPER" : "HIDDEN"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: Qt.rgba(1, 1, 1, 0.45)
                                                }
                                            }

                                            // Toggle: Show Resting Atom
                                            RowLayout {
                                                Layout.fillWidth: true
                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: CarbonCore.theme.px(2)

                                                    Text {
                                                        text: "Show Resting Atom on Desktop"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                        font.weight: Font.Medium
                                                        color: "#FFFFFF"
                                                    }
                                                    Text {
                                                        text: "Keep a minimalist 14px carbon atom visible on the wallpaper when all apps are minimized."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.preferredWidth: CarbonCore.theme.px(38)

                                                    Layout.preferredHeight: CarbonCore.theme.px(20)

                                                    radius: CarbonCore.theme.px(10)

                                                    color: root.vanishShowRestingAtom ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15)

                                                    Rectangle {
                                                        x: root.vanishShowRestingAtom ? parent.width - width - 2 : 2
                                                        y: 2
                                                        width: CarbonCore.theme.px(16)

                                                        height: CarbonCore.theme.px(16)

                                                        radius: CarbonCore.theme.px(8)

                                                        color: root.vanishShowRestingAtom ? (CarbonCore.theme.m3onPrimary || "#000000") : "#FFFFFF"

                                                        Behavior on x {
                                                            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                                        }
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            root.vanishShowRestingAtom = !root.vanishShowRestingAtom
                                                            root.saveVanishConfig("nucleus.showRestingAtom", root.vanishShowRestingAtom)
                                                        }
                                                    }
                                                }
                                            }

                                            // Option Selector: Resting Spin Behavior
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: CarbonCore.theme.px(10)

                                                ColumnLayout {
                                                    Layout.preferredWidth: CarbonCore.theme.px(150)

                                                    spacing: CarbonCore.theme.px(2)

                                                    Text {
                                                        text: "Resting Spin Behavior"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                        font.weight: Font.Medium
                                                        color: "#FFFFFF"
                                                    }
                                                    Text {
                                                        text: "When electron rings rotate."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: CarbonCore.theme.px(6)

                                                    Repeater {
                                                        model: [
                                                            { id: "hover", label: "Hover / Press Only" },
                                                            { id: "always", label: "Always Spin" },
                                                            { id: "never", label: "Static (No Spin)" }
                                                        ]
                                                        delegate: Rectangle {
                                                            required property var modelData
                                                            readonly property bool isSelected: root.vanishRestingSpin === modelData.id

                                                            Layout.fillWidth: true
                                                            Layout.preferredHeight: CarbonCore.theme.px(24)

                                                            radius: CarbonCore.theme.px(6)

                                                            color: isSelected ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.22) : (spinMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                                                            border.color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12)
                                                            border.width: 1

                                                            Text {
                                                                anchors.centerIn: parent
                                                                text: modelData.label
                                                                font.family: CarbonCore.theme.font
                                                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                                                font.weight: isSelected ? Font.Bold : Font.Normal
                                                                color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70)
                                                            }

                                                            MouseArea {
                                                                id: spinMouse
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: {
                                                                    root.vanishRestingSpin = modelData.id
                                                                    root.saveVanishConfig("nucleus.restingSpin", modelData.id)
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // ── Card 3: Audio Visualizer & Wallpaper Shader ─
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: visCol.implicitHeight + 28
                                        radius: CarbonCore.theme.px(12)

                                        color: Qt.rgba(0, 0, 0, 0.22)
                                        border.color: Qt.rgba(1, 1, 1, 0.08)
                                        border.width: 1

                                        ColumnLayout {
                                            id: visCol
                                            anchors.fill: parent
                                            anchors.margins: 14
                                            spacing: CarbonCore.theme.px(12)

                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    text: "AUDIO VISUALIZER & WALLPAPER"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                                    font.weight: Font.Bold
                                                    color: CarbonCore.theme.primary
                                                }
                                                Item { Layout.fillWidth: true }
                                                Text {
                                                    text: "SHADERS & SYNCS"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: Qt.rgba(1, 1, 1, 0.45)
                                                }
                                            }

                                            // Music Visualizer Style
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: CarbonCore.theme.px(10)

                                                ColumnLayout {
                                                    Layout.preferredWidth: CarbonCore.theme.px(150)

                                                    spacing: CarbonCore.theme.px(2)

                                                    Text {
                                                        text: "Music Visualizer Style"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                        font.weight: Font.Medium
                                                        color: "#FFFFFF"
                                                    }
                                                    Text {
                                                        text: "Waveform geometry around core."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: CarbonCore.theme.px(6)

                                                    Repeater {
                                                        model: [
                                                            { id: "liquidHalo", label: "Liquid Halo" },
                                                            { id: "orbitalWave", label: "Orbital Wave" },
                                                            { id: "bars", label: "Classic Bars" },
                                                            { id: "none", label: "Disabled" }
                                                        ]
                                                        delegate: Rectangle {
                                                            required property var modelData
                                                            readonly property bool isSelected: root.vanishMusicVisualizer === modelData.id

                                                            Layout.fillWidth: true
                                                            Layout.preferredHeight: CarbonCore.theme.px(24)

                                                            radius: CarbonCore.theme.px(6)

                                                            color: isSelected ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.22) : (visMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                                                            border.color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12)
                                                            border.width: 1

                                                            Text {
                                                                anchors.centerIn: parent
                                                                text: modelData.label
                                                                font.family: CarbonCore.theme.font
                                                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                                                font.weight: isSelected ? Font.Bold : Font.Normal
                                                                color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70)
                                                            }

                                                            MouseArea {
                                                                id: visMouse
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: {
                                                                    root.vanishMusicVisualizer = modelData.id
                                                                    root.saveVanishConfig("musicVisualizer", modelData.id)
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }

                                            // Wallpaper Transition Effect
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: CarbonCore.theme.px(10)

                                                ColumnLayout {
                                                    Layout.preferredWidth: CarbonCore.theme.px(150)

                                                    spacing: CarbonCore.theme.px(2)

                                                    Text {
                                                        text: "Wallpaper Transition"
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                                        font.weight: Font.Medium
                                                        color: "#FFFFFF"
                                                    }
                                                    Text {
                                                        text: "Shader on wallpaper switch."
                                                        font.family: CarbonCore.theme.font
                                                        font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                                        color: Qt.rgba(1, 1, 1, 0.45)
                                                    }
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: CarbonCore.theme.px(6)

                                                    Repeater {
                                                        model: [
                                                            { id: "cinematic", label: "Cinematic" },
                                                            { id: "fade", label: "Crossfade" },
                                                            { id: "zoom", label: "Hyper Zoom" },
                                                            { id: "slide", label: "Smooth Slide" }
                                                        ]
                                                        delegate: Rectangle {
                                                            required property var modelData
                                                            readonly property bool isSelected: root.vanishWallpaperAnimation === modelData.id

                                                            Layout.fillWidth: true
                                                            Layout.preferredHeight: CarbonCore.theme.px(24)

                                                            radius: CarbonCore.theme.px(6)

                                                            color: isSelected ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.22) : (wpMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                                                            border.color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12)
                                                            border.width: 1

                                                            Text {
                                                                anchors.centerIn: parent
                                                                text: modelData.label
                                                                font.family: CarbonCore.theme.font
                                                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                                                font.weight: isSelected ? Font.Bold : Font.Normal
                                                                color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70)
                                                            }

                                                            MouseArea {
                                                                id: wpMouse
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: {
                                                                    root.vanishWallpaperAnimation = modelData.id
                                                                    root.saveVanishConfig("wallpaperAnimation", modelData.id)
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
                    }
                }
            }
        }
    }
    // === modules/NetworkTab.qml ===
    component NetworkTab: Item {
        id: root

        implicitWidth: 800
        implicitHeight: 600

        property string selectedSsid: ""
        property string passwordInput: ""
        property bool showPassword: false
        property string localIp: "192.168.1.9"
        property string gatewayIp: "192.168.1.1"
        property string pingResult: ""
        property bool pinging: false

        // Fetch IP and Gateway
        Process {
            id: ipProc
            command: ["bash", "-c", "ip -4 -br addr show | grep -v '^lo' | awk '{print $1 \":\" $3}'; ip route show default 2>/dev/null | awk '{print \"gw:\" $3}'"]
            stdout: StdioCollector {
                id: ipCollector
                waitForEnd: true
            }
            onExited: {
                var lines = ipCollector.text.trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var l = lines[i].trim()
                    if (l.startsWith("gw:")) {
                        root.gatewayIp = l.replace("gw:", "").trim()
                    } else if (l.includes(":")) {
                        var parts = l.split(":")
                        if (parts.length > 1 && parts[1].length > 0) {
                            root.localIp = parts[1].trim()
                        }
                    }
                }
            }
        }

        // Diagnostic Ping Process
        Process {
            id: pingProc
            command: ["bash", "-c", "ping -c 1 -W 1 1.1.1.1 2>/dev/null | grep 'time=' | sed -E 's/.*time=([0-9.]+) ms/\\1 ms/'"]
            stdout: StdioCollector {
                id: pingCollector
                waitForEnd: true
            }
            onExited: {
                root.pinging = false
                var res = pingCollector.text.trim()
                if (res.length > 0) {
                    root.pingResult = res
                } else {
                    root.pingResult = "Offline / Timeout"
                }
            }
        }

        function testPing() {
            root.pinging = true
            root.pingResult = "Testing..."
            if (!pingProc.running) pingProc.running = true
        }

        Timer {
            interval: 8000
            repeat: true
            running: root.visible
            triggeredOnStart: true
            onTriggered: {
                if (!ipProc.running) ipProc.running = true
            }
        }

        Component.onCompleted: {
            CarbonCore.wifiController.refreshState()
            CarbonCore.wifiController.refreshNetworks(false)
            root.testPing()
        }

        // Scrollable Layout
        Flickable {
            anchors.fill: parent
            contentWidth: width
            contentHeight: contentCol.implicitHeight + CarbonCore.theme.px(48)
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            ColumnLayout {
                id: contentCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: CarbonCore.theme.px(24)
                anchors.rightMargin: CarbonCore.theme.px(24)
                anchors.topMargin: CarbonCore.theme.px(20)
                spacing: CarbonCore.theme.px(20)

                // =================================================================
                // 1. HERO BANNER: NETWORK STATUS & MASTER WI-FI TOGGLE
                // =================================================================
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: CarbonCore.theme.px(100)
                    radius: CarbonCore.theme.px(12)
                    color: Qt.rgba(0, 0, 0, 0.30)
                    border.color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: CarbonCore.theme.px(16)
                        spacing: CarbonCore.theme.px(16)

                        // Network Icon with active state halo
                        Rectangle {
                            Layout.preferredWidth: CarbonCore.theme.px(60)
                            Layout.preferredHeight: CarbonCore.theme.px(60)
                            radius: CarbonCore.theme.px(12)
                            color: CarbonCore.wifiController.enabled ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15) : Qt.rgba(1, 1, 1, 0.05)
                            border.color: CarbonCore.wifiController.enabled ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40) : Qt.rgba(1, 1, 1, 0.10)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: {
                                    if (!CarbonCore.wifiController.enabled) return "󰤭"
                                    if (CarbonCore.wifiController.currentSsid.length > 0) return "󰤨"
                                    return "󰤩"
                                }
                                font.family: CarbonCore.theme.fontMono
                                font.pixelSize: CarbonCore.theme.fontPx(28)
                                color: CarbonCore.wifiController.enabled ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.40)
                            }
                        }

                        // Network State & Telemetry Text
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(4)

                            RowLayout {
                                spacing: CarbonCore.theme.px(8)

                                Text {
                                    text: {
                                        if (!CarbonCore.wifiController.enabled) return "WIRELESS RADIO DISABLED"
                                        if (CarbonCore.wifiController.currentSsid.length > 0) return CarbonCore.wifiController.currentSsid.toUpperCase()
                                        return "NO ACTIVE CONNECTION"
                                    }
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(14)
                                    font.weight: Font.Bold
                                    color: Qt.rgba(1, 1, 1, 0.95)
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    Layout.preferredWidth: CarbonCore.theme.px(76)
                                    Layout.preferredHeight: CarbonCore.theme.px(18)
                                    radius: CarbonCore.theme.px(9)
                                    color: (CarbonCore.wifiController.currentSsid.length > 0) ? Qt.rgba(0.2, 0.8, 0.4, 0.15) : Qt.rgba(1, 0.7, 0.2, 0.15)
                                    border.color: (CarbonCore.wifiController.currentSsid.length > 0) ? Qt.rgba(0.2, 0.8, 0.4, 0.5) : Qt.rgba(1, 0.7, 0.2, 0.5)
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: (CarbonCore.wifiController.currentSsid.length > 0) ? "● CONNECTED" : (CarbonCore.wifiController.enabled ? "○ IDLE" : "✕ OFF")
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                        font.weight: Font.Bold
                                        color: (CarbonCore.wifiController.currentSsid.length > 0) ? "#55FF99" : (CarbonCore.wifiController.enabled ? "#FFAA33" : Qt.rgba(1, 1, 1, 0.5))
                                    }
                                }
                            }

                            // Network Details IP & Gateway
                            RowLayout {
                                spacing: CarbonCore.theme.px(14)

                                Text {
                                    text: "IP: " + root.localIp
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                    color: Qt.rgba(1, 1, 1, 0.60)
                                }

                                Text {
                                    text: "GW: " + root.gatewayIp
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                    color: Qt.rgba(1, 1, 1, 0.45)
                                }

                                Text {
                                    text: "RTT: " + (root.pingResult ? root.pingResult : "checking...")
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                    color: CarbonCore.theme.primary
                                }
                            }
                        }

                        // Master Wi-Fi Power Switch
                        Rectangle {
                            Layout.preferredWidth: CarbonCore.theme.px(130)
                            Layout.preferredHeight: CarbonCore.theme.px(36)
                            radius: CarbonCore.theme.px(18)
                            color: CarbonCore.wifiController.enabled ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : Qt.rgba(1, 1, 1, 0.06)
                            border.color: CarbonCore.wifiController.enabled ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15)
                            border.width: 1
                            scale: toggleMouse.pressed ? 0.96 : (toggleMouse.containsMouse ? 1.02 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 120 } }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: CarbonCore.theme.px(8)

                                Text {
                                    text: CarbonCore.wifiController.enabled ? "󰤨" : "󰤭"
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(14)
                                    color: CarbonCore.wifiController.enabled ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.4)
                                }

                                Text {
                                    text: CarbonCore.wifiController.enabled ? "Wi-Fi ON" : "Wi-Fi OFF"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                    font.weight: Font.DemiBold
                                    color: CarbonCore.wifiController.enabled ? Qt.rgba(1, 1, 1, 0.95) : Qt.rgba(1, 1, 1, 0.5)
                                }
                            }

                            MouseArea {
                                id: toggleMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    CarbonCore.wifiController.setEnabled(!CarbonCore.wifiController.enabled)
                                }
                            }
                        }
                    }
                }

                // =================================================================
                // 2. DETECTED WIRELESS NETWORKS
                // =================================================================
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: networksCol.implicitHeight + CarbonCore.theme.px(28)
                    radius: CarbonCore.theme.px(12)
                    color: Qt.rgba(0, 0, 0, 0.22)
                    border.color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1

                    ColumnLayout {
                        id: networksCol
                        anchors.fill: parent
                        anchors.margins: CarbonCore.theme.px(16)
                        spacing: CarbonCore.theme.px(14)

                        // Header Row with Rescan Button
                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: "WIRELESS ENVIRONMENTS"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(12)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.90)
                            }

                            Item { Layout.fillWidth: true }

                            // Scan / Refresh Button
                            Rectangle {
                                Layout.preferredWidth: CarbonCore.theme.px(90)
                                Layout.preferredHeight: CarbonCore.theme.px(28)
                                radius: CarbonCore.theme.px(6)
                                color: scanMouse.containsMouse ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18) : Qt.rgba(1, 1, 1, 0.05)
                                border.color: scanMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12)
                                border.width: 1
                                scale: scanMouse.pressed ? 0.96 : 1.0

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: CarbonCore.theme.px(6)

                                    Text {
                                        text: "󰑐"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                        color: CarbonCore.theme.primary
                                        RotationAnimation on rotation {
                                            running: root.visible && CarbonCore.wifiController.scanning
                                            from: 0; to: 360
                                            duration: 1000
                                            loops: Animation.Infinite
                                        }
                                    }

                                    Text {
                                        text: CarbonCore.wifiController.scanning ? "Scanning..." : "Rescan"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(10)
                                        font.weight: Font.Medium
                                        color: Qt.rgba(1, 1, 1, 0.85)
                                    }
                                }

                                MouseArea {
                                    id: scanMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: CarbonCore.wifiController.refreshNetworks(true)
                                }
                            }
                        }

                        // Empty State or Wi-Fi Disabled
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: CarbonCore.theme.px(60)
                            visible: !CarbonCore.wifiController.enabled || CarbonCore.wifiController.networks.length === 0

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: CarbonCore.theme.px(10)

                                Text {
                                    text: !CarbonCore.wifiController.enabled ? "󰤭" : "󰤨"
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(18)
                                    color: Qt.rgba(1, 1, 1, 0.3)
                                }

                                Text {
                                    text: !CarbonCore.wifiController.enabled ? "Turn Wi-Fi on to discover nearby wireless networks" : "No networks detected. Click Rescan to search."
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                    color: Qt.rgba(1, 1, 1, 0.4)
                                }
                            }
                        }

                        // Networks List Repeater
                        Repeater {
                            model: CarbonCore.wifiController.networks

                            delegate: Rectangle {
                                id: netCard
                                required property var modelData
                                readonly property bool isCurrent: (CarbonCore.wifiController.currentSsid === modelData.ssid && modelData.ssid.length > 0)
                                readonly property bool isExpanded: (root.selectedSsid === modelData.ssid)

                                Layout.fillWidth: true
                                implicitHeight: isExpanded ? CarbonCore.theme.px(108) : CarbonCore.theme.px(48)
                                radius: CarbonCore.theme.px(8)
                                color: isCurrent ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.12) : (netMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.03))
                                border.color: isCurrent ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.50) : (netMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(1, 1, 1, 0.06))
                                border.width: 1

                                Behavior on implicitHeight { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: CarbonCore.theme.px(10)
                                    spacing: CarbonCore.theme.px(10)

                                    // Main Row
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: CarbonCore.theme.px(12)

                                        // Signal Icon
                                        Text {
                                            text: {
                                                var sig = modelData.signal || 50
                                                if (sig > 75) return "󰤨"
                                                if (sig > 50) return "󰤥"
                                                if (sig > 25) return "󰤢"
                                                return "󰤟"
                                            }
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(16)
                                            color: isCurrent ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70)
                                        }

                                        // Network Name (SSID)
                                        Text {
                                            text: modelData.ssid || "Hidden Network"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(12)
                                            font.weight: isCurrent ? Font.DemiBold : Font.Normal
                                            color: isCurrent ? Qt.rgba(1, 1, 1, 0.98) : Qt.rgba(1, 1, 1, 0.85)
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                        }

                                        // Security Badge
                                        Rectangle {
                                            Layout.preferredWidth: CarbonCore.theme.px(54)
                                            Layout.preferredHeight: CarbonCore.theme.px(20)
                                            radius: CarbonCore.theme.px(4)
                                            color: Qt.rgba(1, 1, 1, 0.06)
                                            visible: modelData.security && modelData.security.length > 0

                                            RowLayout {
                                                anchors.centerIn: parent
                                                spacing: CarbonCore.theme.px(4)

                                                Text {
                                                    text: "󰌾"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                                    color: Qt.rgba(1, 1, 1, 0.5)
                                                }

                                                Text {
                                                    text: modelData.security.includes("WPA") ? "WPA2" : "SEC"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                                    color: Qt.rgba(1, 1, 1, 0.6)
                                                }
                                            }
                                        }

                                        // Status Badge (Connected / Disconnect)
                                        Rectangle {
                                            Layout.preferredWidth: CarbonCore.theme.px(82)
                                            Layout.preferredHeight: CarbonCore.theme.px(24)
                                            radius: CarbonCore.theme.px(6)
                                            color: isCurrent ? Qt.rgba(0.2, 0.8, 0.4, 0.2) : "transparent"
                                            border.color: isCurrent ? "#55FF99" : "transparent"
                                            border.width: 1
                                            visible: isCurrent

                                            Text {
                                                anchors.centerIn: parent
                                                text: "CONNECTED"
                                                font.family: CarbonCore.theme.fontMono
                                                font.pixelSize: CarbonCore.theme.fontPx(9)
                                                font.weight: Font.Bold
                                                color: "#55FF99"
                                            }
                                        }

                                        // Action Button (Disconnect or Connect Drawer)
                                        Rectangle {
                                            Layout.preferredWidth: CarbonCore.theme.px(74)
                                            Layout.preferredHeight: CarbonCore.theme.px(24)
                                            radius: CarbonCore.theme.px(6)
                                            color: isCurrent ? Qt.rgba(1, 0.2, 0.2, 0.15) : Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15)
                                            border.color: isCurrent ? "#FF5555" : CarbonCore.theme.primary
                                            border.width: 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: isCurrent ? "Disconnect" : (isExpanded ? "Close" : "Connect")
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                                font.weight: Font.Medium
                                                color: isCurrent ? "#FF6666" : CarbonCore.theme.primary
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (isCurrent) {
                                                        CarbonCore.wifiController.disconnectCurrent()
                                                    } else {
                                                        if (isExpanded) {
                                                            root.selectedSsid = ""
                                                        } else {
                                                            root.selectedSsid = modelData.ssid
                                                            root.passwordInput = ""
                                                            // If open network or already saved, connect immediately
                                                            if (!modelData.security || modelData.security.length === 0 || modelData.saved) {
                                                                CarbonCore.wifiController.connectToNetwork(modelData.ssid, "")
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Expandable Inline Password Drawer
                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: isExpanded && !isCurrent
                                        spacing: CarbonCore.theme.px(8)

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: CarbonCore.theme.px(32)
                                            radius: CarbonCore.theme.px(6)
                                            color: Qt.rgba(0, 0, 0, 0.40)
                                            border.color: Qt.rgba(1, 1, 1, 0.20)
                                            border.width: 1

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: CarbonCore.theme.px(10)
                                                anchors.rightMargin: CarbonCore.theme.px(10)
                                                spacing: CarbonCore.theme.px(8)

                                                TextInput {
                                                    id: passField
                                                    Layout.fillWidth: true
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                                    color: Qt.rgba(1, 1, 1, 0.95)
                                                    text: root.passwordInput
                                                    onTextChanged: root.passwordInput = text
                                                    onAccepted: {
                                                        CarbonCore.wifiController.connectToNetwork(modelData.ssid, root.passwordInput)
                                                        root.selectedSsid = ""
                                                    }
                                                }

                                                // Show Password Eye Toggle
                                                Text {
                                                    text: root.showPassword ? "󰈈" : "󰈉"
                                                    font.family: CarbonCore.theme.fontMono
                                                    font.pixelSize: CarbonCore.theme.fontPx(14)
                                                    color: Qt.rgba(1, 1, 1, 0.5)

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.showPassword = !root.showPassword
                                                    }
                                                }
                                            }
                                        }

                                        // Confirm Connect Button
                                        Rectangle {
                                            Layout.preferredWidth: CarbonCore.theme.px(70)
                                            Layout.preferredHeight: CarbonCore.theme.px(32)
                                            radius: CarbonCore.theme.px(6)
                                            color: CarbonCore.theme.primary
                                            scale: connMouse.pressed ? 0.95 : 1.0

                                            Text {
                                                anchors.centerIn: parent
                                                text: "Join"
                                                font.family: CarbonCore.theme.font
                                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                                font.weight: Font.Bold
                                                color: "#000000"
                                            }

                                            MouseArea {
                                                id: connMouse
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    CarbonCore.wifiController.connectToNetwork(modelData.ssid, root.passwordInput)
                                                    root.selectedSsid = ""
                                                }
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: netMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    z: -1
                                    onClicked: {
                                        if (!isCurrent) {
                                            if (root.selectedSsid === modelData.ssid) root.selectedSsid = ""
                                            else root.selectedSsid = modelData.ssid
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =================================================================
                // 3. HARDWARE ADAPTER MATRIX
                // =================================================================
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: adapterCol.implicitHeight + CarbonCore.theme.px(28)
                    radius: CarbonCore.theme.px(12)
                    color: Qt.rgba(0, 0, 0, 0.22)
                    border.color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1

                    ColumnLayout {
                        id: adapterCol
                        anchors.fill: parent
                        anchors.margins: CarbonCore.theme.px(16)
                        spacing: CarbonCore.theme.px(12)

                        Text {
                            text: "NETWORK INTERFACE CONTROLLERS"
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(12)
                            font.weight: Font.Bold
                            color: Qt.rgba(1, 1, 1, 0.90)
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(12)

                            // Wi-Fi NIC Card
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: CarbonCore.theme.px(64)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(1, 1, 1, 0.03)
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: CarbonCore.theme.px(12)
                                    spacing: CarbonCore.theme.px(10)

                                    Text {
                                        text: "󰤨"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(20)
                                        color: CarbonCore.theme.primary
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: CarbonCore.theme.px(2)

                                        Text {
                                            text: "Wireless Interface (wlp2s0)"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: Font.Bold
                                            color: Qt.rgba(1, 1, 1, 0.90)
                                        }

                                        Text {
                                            text: CarbonCore.wifiController.enabled ? "Status: UP / 802.11ac" : "Status: DOWN"
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(10)
                                            color: CarbonCore.wifiController.enabled ? "#55FF99" : Qt.rgba(1, 1, 1, 0.4)
                                        }
                                    }
                                }
                            }

                            // Ethernet NIC Card
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: CarbonCore.theme.px(64)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(1, 1, 1, 0.03)
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: CarbonCore.theme.px(12)
                                    spacing: CarbonCore.theme.px(10)

                                    Text {
                                        text: "󰈀"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(20)
                                        color: Qt.rgba(1, 1, 1, 0.4)
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: CarbonCore.theme.px(2)

                                        Text {
                                            text: "Ethernet Interface (enp1s0)"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: Font.Bold
                                            color: Qt.rgba(1, 1, 1, 0.90)
                                        }

                                        Text {
                                            text: "Cable Disconnected"
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(10)
                                            color: Qt.rgba(1, 1, 1, 0.4)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom Spacing
                Item { Layout.preferredHeight: CarbonCore.theme.px(12) }
            }
        }
    }
    // === modules/AudioTab.qml ===
    component AudioTab: Item {
        id: root

        implicitWidth: 800
        implicitHeight: 600

        readonly property bool pwReady: Pipewire.ready

        // PipeWire Sink & Source Node Filtering
        readonly property var allNodes: pwReady ? Pipewire.nodes.values : []
        readonly property var sinks: allNodes.filter(n => n.audio && !n.isStream
            && (n.properties["media.class"] === "Audio/Sink" || (n.isSink && !n.properties["media.class"]))
            && !/virtual|null|stream/i.test(String(n.properties["media.class"] || n.properties["node.name"] || n.name || "")))
        readonly property var sources: allNodes.filter(n => n.audio && !n.isStream
            && (n.properties["media.class"] === "Audio/Source" || ((n.type & PwNodeType.Flag.Source) !== 0 && !n.properties["media.class"]))
            && !/monitor|virtual|null|stream/i.test(String(n.properties["media.class"] || n.properties["node.name"] || n.name || "")))

        readonly property var defaultSink: pwReady ? Pipewire.defaultAudioSink : null
        readonly property var defaultSource: pwReady ? Pipewire.defaultAudioSource : null

        // Track application streams routed to default sink
        PwNodeLinkTracker {
            id: linkTracker
            node: root.defaultSink
        }
        readonly property var streams: linkTracker.linkGroups

        // Keep live audio state bound for default sink & source
        PwObjectTracker {
            objects: [ root.defaultSink, root.defaultSource ].filter(n => n !== null)
        }

        // ALSA Route / Port Detection
        property var outputPorts: []
        property string activeOutputPort: ""

        Process {
            id: sinkProc
            command: ["pactl", "list", "sinks"]
            stdout: StdioCollector {
                id: sinkCollector
                waitForEnd: true
            }
            onExited: (code, status) => root.parseSinks(sinkCollector.text)
        }

        function refreshOutputPorts() {
            if (!root.pwReady || !root.defaultSink) return
            root.activeOutputPort = ""
            if (!sinkProc.running) sinkProc.running = true
        }

        function parseSinks(text) {
            const name = root.defaultSink ? String(root.defaultSink.name || "") : ""
            let foundPorts = []
            for (const block of String(text).split(/\r?\nSink #/)) {
                const nm = /^\tName: (.+)$/m.exec(block)
                if (name && nm && nm[1] !== name) continue
                const port = /^\s*Active Port: (.+)$/m.exec(block)
                if (port) root.activeOutputPort = port[1].trim()
                const portSection = block.split(/\r?\n\tPorts:\r?\n/)[1]
                if (portSection) {
                    const portsText = portSection.split(/\r?\n\tActive Port:/)[0]
                    const re = /^\t\t([a-z0-9_.-]+)\s*:\s*([^(]+?)(?:\s*\((.*)\))?$/gmi
                    let m
                    while ((m = re.exec(portsText))) {
                        const pName = m[1].trim()
                        let pDesc = m[2].trim()
                        if (pDesc.length === 0) pDesc = pName
                        foundPorts.push({ name: pName, desc: pDesc })
                    }
                    if (foundPorts.length > 0) break
                }
            }
            if (foundPorts.length === 0 && name.includes("analog")) {
                foundPorts = [
                    { name: "analog-output-speaker", desc: "Built-in Speakers" },
                    { name: "analog-output-headphones", desc: "Headphones" }
                ]
            }
            root.outputPorts = foundPorts
        }

        function selectOutputPort(portName) {
            if (!root.defaultSink) return
            Quickshell.execDetached(["pactl", "set-sink-port", root.defaultSink.name, portName])
            Quickshell.execDetached(["amixer", "-q", "sset", "Master", "unmute"])
            if (/speaker/i.test(portName)) {
                Quickshell.execDetached(["amixer", "-q", "sset", "Speaker", "unmute", "100%"])
            } else if (/headphone/i.test(portName)) {
                Quickshell.execDetached(["amixer", "-q", "sset", "Headphone", "unmute", "100%"])
            }
            root.activeOutputPort = portName
            refreshOutputPorts()
        }

        function nodeDisplayName(n) {
            if (!n) return "Default Audio Device"
            const props = n.properties || {}
            const desc = String(props["node.description"] || n.description || props["device.description"] || n.nickname || "")
            if (desc && desc.trim() !== "" && desc !== "?") return desc.trim()
            const alsaChip = String(props["alsa.name"] || props["alsa.mixer_name"] || props["alsa.card_name"] || "")
            if (alsaChip) return alsaChip
            const app = String(props["application.name"] || props["application.process.binary"] || "")
            if (app && app.trim() !== "" && app !== "?") return app.trim()
            return String(n.name || "Audio Device")
        }

        Component.onCompleted: {
            root.refreshOutputPorts()
        }

        // Scrollable Settings Layout
        Flickable {
            anchors.fill: parent
            contentWidth: width
            contentHeight: contentCol.implicitHeight + CarbonCore.theme.px(48)
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            ColumnLayout {
                id: contentCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: CarbonCore.theme.px(24)
                anchors.rightMargin: CarbonCore.theme.px(24)
                anchors.topMargin: CarbonCore.theme.px(20)
                spacing: CarbonCore.theme.px(20)

                // =================================================================
                // 1. HERO BANNER: PIPEWIRE MATRIX & DYNAMIC SPECTRUM
                // =================================================================
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: CarbonCore.theme.px(90)
                    radius: CarbonCore.theme.px(12)
                    color: Qt.rgba(0, 0, 0, 0.30)
                    border.color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: CarbonCore.theme.px(16)
                        spacing: CarbonCore.theme.px(16)

                        // Audio Core Icon with subtle halo
                        Rectangle {
                            Layout.preferredWidth: CarbonCore.theme.px(54)
                            Layout.preferredHeight: CarbonCore.theme.px(54)
                            radius: CarbonCore.theme.px(10)
                            color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.12)
                            border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.35)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "󰓃"
                                font.family: CarbonCore.theme.fontMono
                                font.pixelSize: CarbonCore.theme.fontPx(26)
                                color: CarbonCore.theme.primary
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(3)

                            RowLayout {
                                spacing: CarbonCore.theme.px(8)

                                Text {
                                    text: "PIPEWIRE AUDIO ENGINE"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(14)
                                    font.weight: Font.Bold
                                    color: Qt.rgba(1, 1, 1, 0.95)
                                }

                                Rectangle {
                                    Layout.preferredWidth: CarbonCore.theme.px(64)
                                    Layout.preferredHeight: CarbonCore.theme.px(18)
                                    radius: CarbonCore.theme.px(9)
                                    color: (root.defaultSink && !root.defaultSink.audio.muted) ? Qt.rgba(0.2, 0.8, 0.4, 0.15) : Qt.rgba(1, 1, 1, 0.08)
                                    border.color: (root.defaultSink && !root.defaultSink.audio.muted) ? Qt.rgba(0.2, 0.8, 0.4, 0.5) : Qt.rgba(1, 1, 1, 0.15)
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: (root.defaultSink && !root.defaultSink.audio.muted) ? "● ACTIVE" : "○ MUTED"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(9)
                                        font.weight: Font.Bold
                                        color: (root.defaultSink && !root.defaultSink.audio.muted) ? "#55FF99" : Qt.rgba(1, 1, 1, 0.5)
                                    }
                                }
                            }

                            Text {
                                text: root.defaultSink ? root.nodeDisplayName(root.defaultSink) : "Scanning audio subsystem..."
                                font.family: CarbonCore.theme.fontMono
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                color: Qt.rgba(1, 1, 1, 0.55)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        // Tactile Fluid Equalizer / Spectrum Visualizer
                        Row {
                            Layout.alignment: Qt.AlignVCenter
                            spacing: CarbonCore.theme.px(3)

                            Repeater {
                                model: 18

                                delegate: Rectangle {
                                    id: specBar
                                    required property int index
                                    width: CarbonCore.theme.px(3)
                                    radius: 1.5

                                    readonly property bool isAudioActive: (root.defaultSink && root.defaultSink.audio && !root.defaultSink.audio.muted && root.defaultSink.audio.volume > 0)
                                    property real targetHeight: 4

                                    height: targetHeight
                                    Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }

                                    color: {
                                        if (!isAudioActive) return Qt.rgba(1, 1, 1, 0.12)
                                        var norm = index / 18.0
                                        return (norm > 0.8) ? "#FF5577" : ((norm > 0.6) ? "#FFAA33" : CarbonCore.theme.primary)
                                    }

                                    Timer {
                                        interval: 120 + (specBar.index * 12)
                                        running: root.visible && specBar.visible && specBar.isAudioActive
                                        repeat: true
                                        onTriggered: {
                                            var base = Math.sin(Date.now() / 200.0 + specBar.index * 0.6) * 0.5 + 0.5
                                            specBar.targetHeight = Math.max(4, Math.round(base * 32 * (root.defaultSink.audio.volume || 0.5)))
                                        }
                                        onRunningChanged: { if (!running) specBar.targetHeight = 4 }
                                    }
                                }
                            }
                        }
                    }
                }

                // =================================================================
                // 2. MASTER OUTPUT SECTION
                // =================================================================
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: masterOutputCol.implicitHeight + CarbonCore.theme.px(28)
                    radius: CarbonCore.theme.px(12)
                    color: Qt.rgba(0, 0, 0, 0.22)
                    border.color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1

                    ColumnLayout {
                        id: masterOutputCol
                        anchors.fill: parent
                        anchors.margins: CarbonCore.theme.px(16)
                        spacing: CarbonCore.theme.px(14)

                        // Header Row
                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: "MASTER AUDIO OUTPUT"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(12)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.90)
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: {
                                    if (!root.defaultSink || !root.defaultSink.audio) return "0%"
                                    if (root.defaultSink.audio.muted) return "MUTED"
                                    return Math.round(root.defaultSink.audio.volume * 100) + "%"
                                }
                                font.family: CarbonCore.theme.fontMono
                                font.pixelSize: CarbonCore.theme.fontPx(12)
                                font.weight: Font.Bold
                                color: (root.defaultSink && root.defaultSink.audio && root.defaultSink.audio.muted) ? "#FF6666" : CarbonCore.theme.primary
                            }
                        }

                        // Output Route / Devices Selector Chips
                        Flow {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(8)

                            // 1. Sinks from PipeWire
                            Repeater {
                                model: root.sinks

                                delegate: Rectangle {
                                    id: sinkChip
                                    required property var modelData
                                    readonly property bool isSelected: (root.defaultSink && root.defaultSink.id === modelData.id)

                                    width: chipRow.implicitWidth + CarbonCore.theme.px(20)
                                    height: CarbonCore.theme.px(34)
                                    radius: CarbonCore.theme.px(8)
                                    color: isSelected ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18) : (chipMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))
                                    border.color: isSelected ? CarbonCore.theme.primary : (chipMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.08))
                                    border.width: 1
                                    scale: chipMouse.pressed ? 0.97 : (chipMouse.containsMouse ? 1.02 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 120 } }

                                    RowLayout {
                                        id: chipRow
                                        anchors.centerIn: parent
                                        spacing: CarbonCore.theme.px(8)

                                        Text {
                                            text: {
                                                var name = root.nodeDisplayName(modelData).toLowerCase()
                                                if (name.includes("headphone") || name.includes("headset")) return "󰋋"
                                                if (name.includes("hdmi") || name.includes("displayport")) return "󰡁"
                                                if (name.includes("bluez") || name.includes("bluetooth")) return "󰂯"
                                                return "󰓃"
                                            }
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(14)
                                            color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.6)
                                        }

                                        Text {
                                            text: root.nodeDisplayName(modelData)
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: isSelected ? Font.DemiBold : Font.Normal
                                            color: isSelected ? Qt.rgba(1, 1, 1, 0.95) : Qt.rgba(1, 1, 1, 0.70)
                                        }
                                    }

                                    MouseArea {
                                        id: chipMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Quickshell.execDetached(["wpctl", "set-default", String(modelData.id)])
                                        }
                                    }
                                }
                            }

                            // 2. Hardware Ports (Speakers / Headphones on current sink)
                            Repeater {
                                model: root.outputPorts

                                delegate: Rectangle {
                                    id: portChip
                                    required property var modelData
                                    readonly property bool isPortActive: (root.activeOutputPort === modelData.name)

                                    width: portRow.implicitWidth + CarbonCore.theme.px(20)
                                    height: CarbonCore.theme.px(34)
                                    radius: CarbonCore.theme.px(8)
                                    color: isPortActive ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18) : (portMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))
                                    border.color: isPortActive ? CarbonCore.theme.primary : (portMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.08))
                                    border.width: 1
                                    scale: portMouse.pressed ? 0.97 : (portMouse.containsMouse ? 1.02 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 120 } }

                                    RowLayout {
                                        id: portRow
                                        anchors.centerIn: parent
                                        spacing: CarbonCore.theme.px(8)

                                        Text {
                                            text: /headphone/i.test(modelData.name) ? "󰋋" : "󰓃"
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(14)
                                            color: isPortActive ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.6)
                                        }

                                        Text {
                                            text: modelData.desc
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: isPortActive ? Font.DemiBold : Font.Normal
                                            color: isPortActive ? Qt.rgba(1, 1, 1, 0.95) : Qt.rgba(1, 1, 1, 0.70)
                                        }
                                    }

                                    MouseArea {
                                        id: portMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectOutputPort(modelData.name)
                                    }
                                }
                            }
                        }

                        // Master Volume Slider & Mute Button
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(12)

                            // Mute / Unmute Button
                            Rectangle {
                                Layout.preferredWidth: CarbonCore.theme.px(42)
                                Layout.preferredHeight: CarbonCore.theme.px(42)
                                radius: CarbonCore.theme.px(8)
                                color: (root.defaultSink && root.defaultSink.audio && root.defaultSink.audio.muted) ? Qt.rgba(1, 0.2, 0.2, 0.2) : (muteMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.05))
                                border.color: (root.defaultSink && root.defaultSink.audio && root.defaultSink.audio.muted) ? "#FF5555" : (muteMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.10))
                                border.width: 1
                                scale: muteMouse.pressed ? 0.95 : 1.0

                                Text {
                                    anchors.centerIn: parent
                                    text: (root.defaultSink && root.defaultSink.audio && root.defaultSink.audio.muted) ? "󰝟" : "󰕾"
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(16)
                                    color: (root.defaultSink && root.defaultSink.audio && root.defaultSink.audio.muted) ? "#FF6666" : CarbonCore.theme.primary
                                }

                                MouseArea {
                                    id: muteMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.defaultSink && root.defaultSink.audio) {
                                            root.defaultSink.audio.muted = !root.defaultSink.audio.muted
                                        } else {
                                            Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
                                        }
                                    }
                                }
                            }

                            // RazorWire Slider for Master Volume
                            RichWidgets.RazorWireSlider {
                                Layout.fillWidth: true
                                label: "Master Output Level"
                                from: 0.0
                                to: 1.0
                                stepSize: 0.01
                                decimals: 0
                                unit: "%"
                                value: (root.defaultSink && root.defaultSink.audio) ? root.defaultSink.audio.volume : 0.5
                                onMoved: (val) => {
                                    if (root.defaultSink && root.defaultSink.audio) {
                                        root.defaultSink.audio.volume = val
                                    }
                                }
                            }
                        }

                        // Quick Volume Preset Buttons
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(8)

                            Repeater {
                                model: [
                                    { label: "25%", val: 0.25 },
                                    { label: "50%", val: 0.50 },
                                    { label: "75%", val: 0.75 },
                                    { label: "100%", val: 1.00 }
                                ]

                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: CarbonCore.theme.px(28)
                                    radius: CarbonCore.theme.px(6)
                                    color: preMouse.containsMouse ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15) : Qt.rgba(1, 1, 1, 0.04)
                                    border.color: preMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.08)
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(10)
                                        color: preMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.75)
                                    }

                                    MouseArea {
                                        id: preMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.defaultSink && root.defaultSink.audio) {
                                                root.defaultSink.audio.volume = modelData.val
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // =================================================================
                // 3. MASTER INPUT (MICROPHONE) SECTION
                // =================================================================
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: masterInputCol.implicitHeight + CarbonCore.theme.px(28)
                    radius: CarbonCore.theme.px(12)
                    color: Qt.rgba(0, 0, 0, 0.22)
                    border.color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1

                    ColumnLayout {
                        id: masterInputCol
                        anchors.fill: parent
                        anchors.margins: CarbonCore.theme.px(16)
                        spacing: CarbonCore.theme.px(14)

                        // Header Row
                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: "INPUT SOURCE & SENSITIVITY"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(12)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.90)
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: {
                                    if (!root.defaultSource || !root.defaultSource.audio) return "0%"
                                    if (root.defaultSource.audio.muted) return "MUTED"
                                    return Math.round(root.defaultSource.audio.volume * 100) + "%"
                                }
                                font.family: CarbonCore.theme.fontMono
                                font.pixelSize: CarbonCore.theme.fontPx(12)
                                font.weight: Font.Bold
                                color: (root.defaultSource && root.defaultSource.audio && root.defaultSource.audio.muted) ? "#FF6666" : CarbonCore.theme.primary
                            }
                        }

                        // Input Sources Chips
                        Flow {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(8)

                            Repeater {
                                model: root.sources

                                delegate: Rectangle {
                                    id: srcChip
                                    required property var modelData
                                    readonly property bool isSelected: (root.defaultSource && root.defaultSource.id === modelData.id)

                                    width: srcRow.implicitWidth + CarbonCore.theme.px(20)
                                    height: CarbonCore.theme.px(34)
                                    radius: CarbonCore.theme.px(8)
                                    color: isSelected ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18) : (srcMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04))
                                    border.color: isSelected ? CarbonCore.theme.primary : (srcMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.08))
                                    border.width: 1

                                    RowLayout {
                                        id: srcRow
                                        anchors.centerIn: parent
                                        spacing: CarbonCore.theme.px(8)

                                        Text {
                                            text: "󰍬"
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(14)
                                            color: isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.6)
                                        }

                                        Text {
                                            text: root.nodeDisplayName(modelData)
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: isSelected ? Font.DemiBold : Font.Normal
                                            color: isSelected ? Qt.rgba(1, 1, 1, 0.95) : Qt.rgba(1, 1, 1, 0.70)
                                        }
                                    }

                                    MouseArea {
                                        id: srcMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Quickshell.execDetached(["wpctl", "set-default", String(modelData.id)])
                                        }
                                    }
                                }
                            }
                        }

                        // Mic Volume & Mute Row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: CarbonCore.theme.px(12)

                            // Mic Mute Button
                            Rectangle {
                                Layout.preferredWidth: CarbonCore.theme.px(42)
                                Layout.preferredHeight: CarbonCore.theme.px(42)
                                radius: CarbonCore.theme.px(8)
                                color: (root.defaultSource && root.defaultSource.audio && root.defaultSource.audio.muted) ? Qt.rgba(1, 0.2, 0.2, 0.2) : (micMuteMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.05))
                                border.color: (root.defaultSource && root.defaultSource.audio && root.defaultSource.audio.muted) ? "#FF5555" : (micMuteMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.10))
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: (root.defaultSource && root.defaultSource.audio && root.defaultSource.audio.muted) ? "󰍭" : "󰍬"
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(16)
                                    color: (root.defaultSource && root.defaultSource.audio && root.defaultSource.audio.muted) ? "#FF6666" : CarbonCore.theme.primary
                                }

                                MouseArea {
                                    id: micMuteMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.defaultSource && root.defaultSource.audio) {
                                            root.defaultSource.audio.muted = !root.defaultSource.audio.muted
                                        } else {
                                            Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"])
                                        }
                                    }
                                }
                            }

                            // RazorWire Slider for Microphone Sensitivity
                            RichWidgets.RazorWireSlider {
                                Layout.fillWidth: true
                                label: "Microphone Gain"
                                from: 0.0
                                to: 1.0
                                stepSize: 0.01
                                decimals: 0
                                unit: "%"
                                value: (root.defaultSource && root.defaultSource.audio) ? root.defaultSource.audio.volume : 0.8
                                onMoved: (val) => {
                                    if (root.defaultSource && root.defaultSource.audio) {
                                        root.defaultSource.audio.volume = val
                                    }
                                }
                            }
                        }
                    }
                }

                // =================================================================
                // 4. APPLICATION AUDIO STREAMS MIXER
                // =================================================================
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: appMixerCol.implicitHeight + CarbonCore.theme.px(28)
                    radius: CarbonCore.theme.px(12)
                    color: Qt.rgba(0, 0, 0, 0.22)
                    border.color: Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1

                    ColumnLayout {
                        id: appMixerCol
                        anchors.fill: parent
                        anchors.margins: CarbonCore.theme.px(16)
                        spacing: CarbonCore.theme.px(12)

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: "APPLICATION AUDIO MIXER"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(12)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.90)
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: root.streams.length + " active stream" + (root.streams.length === 1 ? "" : "s")
                                font.family: CarbonCore.theme.fontMono
                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                color: Qt.rgba(1, 1, 1, 0.40)
                            }
                        }

                        // No Active Streams Placeholder
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: CarbonCore.theme.px(50)
                            visible: root.streams.length === 0

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: CarbonCore.theme.px(10)

                                Text {
                                    text: "󰓃"
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(16)
                                    color: Qt.rgba(1, 1, 1, 0.3)
                                }

                                Text {
                                    text: "No active application audio streams playing right now"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(11)
                                    color: Qt.rgba(1, 1, 1, 0.4)
                                }
                            }
                        }

                        // Active Stream Rows
                        Repeater {
                            model: root.streams

                            delegate: Rectangle {
                                id: streamCard
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: CarbonCore.theme.px(54)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(1, 1, 1, 0.03)
                                border.color: Qt.rgba(1, 1, 1, 0.06)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: CarbonCore.theme.px(12)
                                    anchors.rightMargin: CarbonCore.theme.px(12)
                                    spacing: CarbonCore.theme.px(12)

                                    // App Glyph
                                    Text {
                                        text: {
                                            var app = String(modelData.name || "").toLowerCase()
                                            if (app.includes("firefox")) return "󰈹"
                                            if (app.includes("chrome") || app.includes("chromium")) return "󰊯"
                                            if (app.includes("spotify")) return "󰓇"
                                            if (app.includes("discord")) return "󰙯"
                                            if (app.includes("cava")) return "󱑽"
                                            return "󰓃"
                                        }
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(18)
                                        color: CarbonCore.theme.primary
                                        Layout.preferredWidth: CarbonCore.theme.px(24)
                                    }

                                    Text {
                                        text: modelData.name || "App Stream"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                        font.weight: Font.Medium
                                        color: Qt.rgba(1, 1, 1, 0.90)
                                        Layout.preferredWidth: CarbonCore.theme.px(110)
                                        elide: Text.ElideRight
                                    }

                                    // Stream Mute Button
                                    Rectangle {
                                        Layout.preferredWidth: CarbonCore.theme.px(30)
                                        Layout.preferredHeight: CarbonCore.theme.px(30)
                                        radius: CarbonCore.theme.px(6)
                                        color: (modelData.audio && modelData.audio.muted) ? Qt.rgba(1, 0.2, 0.2, 0.2) : (appMuteMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent")
                                        border.color: (modelData.audio && modelData.audio.muted) ? "#FF5555" : Qt.rgba(1, 1, 1, 0.12)
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: (modelData.audio && modelData.audio.muted) ? "󰝟" : "󰕾"
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(12)
                                            color: (modelData.audio && modelData.audio.muted) ? "#FF6666" : Qt.rgba(1, 1, 1, 0.70)
                                        }

                                        MouseArea {
                                            id: appMuteMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.audio) {
                                                    modelData.audio.muted = !modelData.audio.muted
                                                }
                                            }
                                        }
                                    }

                                    // Interactive Mini Volume Slider
                                    Item {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: CarbonCore.theme.px(18)

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 2
                                            radius: 1
                                            color: Qt.rgba(1, 1, 1, 0.12)
                                        }

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width * Math.max(0.0, Math.min(1.0, (modelData.audio ? modelData.audio.volume : 0.5)))
                                            height: 2
                                            radius: 1
                                            color: CarbonCore.theme.primary
                                        }

                                        Rectangle {
                                            x: (parent.width - 10) * Math.max(0.0, Math.min(1.0, (modelData.audio ? modelData.audio.volume : 0.5)))
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 10
                                            height: 10
                                            radius: 5
                                            color: CarbonCore.theme.primary
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onPositionChanged: (mouse) => {
                                                if (pressed && modelData.audio) {
                                                    var r = Math.max(0.0, Math.min(1.0, mouse.x / width))
                                                    modelData.audio.volume = r
                                                }
                                            }
                                            onClicked: (mouse) => {
                                                if (modelData.audio) {
                                                    var r = Math.max(0.0, Math.min(1.0, mouse.x / width))
                                                    modelData.audio.volume = r
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        text: Math.round((modelData.audio ? modelData.audio.volume : 0) * 100) + "%"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                        color: CarbonCore.theme.primary
                                        Layout.preferredWidth: CarbonCore.theme.px(36)
                                        horizontalAlignment: Text.AlignRight
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom Spacing
                Item { Layout.preferredHeight: CarbonCore.theme.px(12) }
            }
        }
    }
    // === modules/DisplaysTab.qml ===
    component DisplaysTab: Item {
        id: root

        implicitWidth: 800
        implicitHeight: 600

        property string selectedMonitor: ""
        property var monitorsList: []

        // Active selected monitor properties
        property int monitorWidth: 1366
        property int monitorHeight: 768
        property real monitorRate: 60.0
        property int monitorTransform: 0 // 0: Landscape, 1: Portrait (90 deg), 2: Inverted, 3: Portrait (270 deg)
        property real monitorScale: 1.0

        function syncActiveMonitor() {
            if (!root.monitorsList || root.monitorsList.length === 0) return
            var found = null
            for (var i = 0; i < root.monitorsList.length; i++) {
                if (root.monitorsList[i].name === root.selectedMonitor) {
                    found = root.monitorsList[i]
                    break
                }
            }
            if (!found) {
                found = root.monitorsList[0]
                root.selectedMonitor = found.name
            }
            root.monitorWidth = found.width || 1366
            root.monitorHeight = found.height || 768
            root.monitorRate = found.refreshRate || 60.0
            root.monitorTransform = found.transform || 0
            root.monitorScale = found.scale || 1.0
            root.vrrEnabled = (found.vrr === true || found.vrr === 1)
        }

        onSelectedMonitorChanged: root.syncActiveMonitor()

        function updateMonitorInList(name, patch) {
            var list = []
            for (var i = 0; i < root.monitorsList.length; i++) {
                var item = Object.assign({}, root.monitorsList[i])
                if (item.name === name) {
                    for (var key in patch) {
                        item[key] = patch[key]
                    }
                }
                list.push(item)
            }
            root.monitorsList = list
            root.syncActiveMonitor()
        }

        // Global & Hardware states
        property real globalShellScale: (CarbonCore.theme && CarbonCore.theme.shellScale !== undefined) ? CarbonCore.theme.shellScale : 1.0
        property int colorTemp: 6500
        property bool vrrEnabled: false
        property bool tenBitEnabled: false
        property bool directScanoutEnabled: true
        property bool mirrorEnabled: false

        // -----------------------------------------------------------------------
        // RUST BACKEND IPC SOCKET CLIENT (/tmp/carbon-hub.sock)
        // -----------------------------------------------------------------------
        Socket {
            id: hubSocket
            path: "/tmp/carbon-hub.sock"
            connected: true

            onConnectedChanged: {
                if (connected) {
                    root.sendHub({ "module": "display", "action": "get_monitors" })
                    root.sendHub({ "module": "display", "action": "get_shell_scale" })
                }
            }

            parser: SplitParser {
                splitMarker: "\n"
                onRead: function(chunk) {
                    var raw = chunk.trim()
                    if (!raw) return
                    try {
                        var resp = JSON.parse(raw)
                        if (resp && resp.status === "ok" && resp.data) {
                            if (resp.action === "get_monitors") {
                                var arr = resp.data
                                if (Array.isArray(arr) && arr.length > 0) {
                                    root.monitorsList = arr
                                    root.syncActiveMonitor()
                                }
                            } else if (resp.action === "get_shell_scale" || resp.action === "set_shell_scale") {
                                if (resp.data && resp.data.scale !== undefined) {
                                    root.globalShellScale = resp.data.scale
                                }
                            } else if (resp.action === "set_orientation") {
                                if (resp.data && resp.data.transform !== undefined) {
                                    var mon = resp.data.monitor || root.selectedMonitor
                                    root.updateMonitorInList(mon, { "transform": resp.data.transform })
                                }
                            } else if (resp.action === "set_resolution") {
                                if (resp.data) {
                                    var mon = resp.data.monitor || root.selectedMonitor
                                    var patch = {}
                                    if (resp.data.w) patch["width"] = resp.data.w
                                    if (resp.data.h) patch["height"] = resp.data.h
                                    if (resp.data.rate) patch["refreshRate"] = resp.data.rate
                                    root.updateMonitorInList(mon, patch)
                                }
                            } else if (resp.action === "set_scale") {
                                if (resp.data && resp.data.scale !== undefined) {
                                    var mon = resp.data.monitor || root.selectedMonitor
                                    root.updateMonitorInList(mon, { "scale": resp.data.scale })
                                }
                            } else if (resp.action === "set_vrr") {
                                if (resp.data && resp.data.state !== undefined) {
                                    root.vrrEnabled = (resp.data.state === 1)
                                }
                            }
                        }
                    } catch (e) {
                        console.log("[DisplaysTab] Socket parse error:", e)
                    }
                }
            }
        }

        Timer {
            id: reconnectTimer
            interval: 1500
            repeat: true
            running: !hubSocket.connected
            onTriggered: {
                hubSocket.connected = true
            }
        }

        function sendHub(obj) {
            if (hubSocket.connected) {
                hubSocket.write(JSON.stringify(obj) + "\n")
                hubSocket.flush()
            }
        }

        // Debounced IPC dispatches
        Timer {
            id: scaleDebounce
            interval: 32
            repeat: false
            onTriggered: root.sendHub({ "module": "display", "action": "set_scale", "monitor": root.selectedMonitor, "scale": root.monitorScale })
        }
        function queueScale(val) {
            root.monitorScale = val
            root.updateMonitorInList(root.selectedMonitor, { "scale": val })
            scaleDebounce.restart()
        }

        Timer {
            id: shellScaleDebounce
            interval: 100
            repeat: false
            onTriggered: {
                root.sendHub({ "module": "display", "action": "set_shell_scale", "scale": root.globalShellScale })
                if (CarbonCore.theme) {
                    CarbonCore.theme.shellScale = root.globalShellScale
                    CarbonCore.theme.fontScale = root.globalShellScale
                }
            }
        }
        function queueShellScale(val) {
            root.globalShellScale = val
            shellScaleDebounce.restart()
        }

        FileView {
            id: barPosFile
            path: (Quickshell.env("HOME") || "") + "/.config/carbon/carbon-bar-position.json"
            watchChanges: true
            blockLoading: true
            printErrors: false
            onLoaded: root.readShellScale()
            onFileChanged: {
                reload()
                root.readShellScale()
            }
        }

        function readShellScale() {
            try {
                var txt = barPosFile.text().trim()
                if (txt.length > 0) {
                    var d = JSON.parse(txt)
                    if (d.scale !== undefined) {
                        var s = Math.max(0.75, Math.min(1.50, parseFloat(d.scale) || 1.0))
                        root.globalShellScale = s
                    }
                }
            } catch (e) {}
        }

        Timer {
            id: tempDebounce
            interval: 32
            repeat: false
            onTriggered: root.sendHub({ "module": "display", "action": "set_temperature", "temp": root.colorTemp })
        }
        function queueTemp(val) {
            root.colorTemp = Math.round(val)
            tempDebounce.restart()
        }

        function initScreensFallback() {
            if ((!root.monitorsList || root.monitorsList.length === 0) && Quickshell.screens && Quickshell.screens.length > 0) {
                var fallback = []
                for (var s = 0; s < Quickshell.screens.length; s++) {
                    var scr = Quickshell.screens[s]
                    fallback.push({
                        name: scr.name || "eDP-1",
                        width: scr.width || 1366,
                        height: scr.height || 768,
                        refreshRate: 60.0,
                        transform: 0,
                        scale: 1.0,
                        focused: (s === 0)
                    })
                }
                root.monitorsList = fallback
                root.syncActiveMonitor()
            }
        }

        Component.onCompleted: {
            root.initScreensFallback()
            root.sendHub({ "module": "display", "action": "get_monitors" })
            root.sendHub({ "module": "display", "action": "get_shell_scale" })
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // ===================================================================
            // TOP SECTION: THE FLUID BLUEPRINT CANVAS
            // ===================================================================
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 300
                Layout.minimumHeight: 280
                clip: true

                // Inset Card Container with Rounded Corners & Clip to prevent bleeding
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 14
                    radius: 14
                    color: Qt.rgba(0, 0, 0, 0.35)
                    border.color: Qt.rgba(1, 1, 1, 0.12)
                    border.width: 1
                    clip: true

                    // Dotted Matrix Grid (Crisp 1.2px dots, 18px spacing, opacity 0.22)
                    Canvas {
                        id: blueprintCanvas
                        anchors.fill: parent
                        opacity: 0.22
                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            ctx.fillStyle = "#FFFFFF"
                            var spacing = 18
                            for (var x = spacing / 2; x < width; x += spacing) {
                                for (var y = spacing / 2; y < height; y += spacing) {
                                    ctx.beginPath()
                                    ctx.arc(x, y, 1.2, 0, Math.PI * 2)
                                    ctx.fill()
                                }
                            }
                        }
                    }

                    // Interactive Monitor Nodes in Blueprint (Horizontally scrollable if multi-monitor)
                    Flickable {
                        anchors.fill: parent
                        contentWidth: Math.max(width, monitorRow.implicitWidth + 56)
                        contentHeight: height
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true

                        RowLayout {
                            id: monitorRow
                            anchors.centerIn: parent
                            spacing: 28

                        Repeater {
                            model: root.monitorsList

                            delegate: Item {
                                id: monitorContainer
                                required property var modelData
                                required property int index

                                readonly property bool isPortrait: (modelData.transform === 1 || modelData.transform === 3)
                                readonly property bool isSelected: root.selectedMonitor === modelData.name

                                // Original shape and aspect ratio
                                width: isPortrait ? 104 : 188
                                height: isPortrait ? 164 : 104

                                scale: monitorMouse.pressed ? 0.97 : (monitorMouse.containsMouse ? 1.03 : 1.0)

                                Behavior on width {
                                    NumberAnimation { duration: 400; easing.type: Easing.InOutExpo }
                                }
                                Behavior on height {
                                    NumberAnimation { duration: 400; easing.type: Easing.InOutExpo }
                                }
                                Behavior on scale {
                                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 12
                                    clip: true
                                    color: Qt.rgba(0.06, 0.06, 0.08, 0.85)
                                    border.width: monitorContainer.isSelected ? 1.5 : 1
                                    border.color: monitorContainer.isSelected ? CarbonCore.theme.primary : (monitorMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.12))

                                    Behavior on border.color { ColorAnimation { duration: 200 } }
                                    Behavior on color { ColorAnimation { duration: 200 } }

                                    // Glowing ambient halo when selected
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: -1
                                        radius: 13
                                        color: "transparent"
                                        border.width: 1
                                        border.color: monitorContainer.isSelected ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40) : "transparent"
                                        opacity: monitorContainer.isSelected ? 1 : 0
                                        Behavior on opacity { NumberAnimation { duration: 250 } }
                                    }

                                    // Content inside node stays strictly upright & horizontal (NO rotation)
                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 3

                                        Text {
                                            text: modelData.name
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(13)
                                            font.weight: Font.Bold
                                            color: monitorContainer.isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.90)
                                            Layout.alignment: Qt.AlignHCenter
                                        }

                                        Text {
                                            text: (modelData.width || 1920) + " × " + (modelData.height || 1080)
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(10)
                                            color: Qt.rgba(1, 1, 1, 0.60)
                                            Layout.alignment: Qt.AlignHCenter
                                        }

                                        Text {
                                            text: Math.round(modelData.refreshRate || 60) + "Hz  •  " + (monitorContainer.isPortrait ? "Portrait" : "Landscape")
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: monitorContainer.isPortrait ? CarbonCore.theme.fontPx(7.5) : CarbonCore.theme.fontPx(9)
                                            color: monitorContainer.isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.45)
                                            Layout.alignment: Qt.AlignHCenter
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: (modelData.focused || index === 0) ? 68 : 72
                                            Layout.preferredHeight: 16
                                            radius: 6
                                            color: monitorContainer.isSelected ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18) : Qt.rgba(1, 1, 1, 0.06)
                                            Layout.alignment: Qt.AlignHCenter

                                            Behavior on color { ColorAnimation { duration: 150 } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: (modelData.focused || index === 0) ? "PRIMARY" : "EXT // STANDBY"
                                                font.family: CarbonCore.theme.fontMono
                                                font.pixelSize: CarbonCore.theme.fontPx(8)
                                                font.weight: Font.Bold
                                                color: monitorContainer.isSelected ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.45)
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: monitorMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectedMonitor = modelData.name
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

            // 1px Top Border Separating Blueprint From Controls
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            // ===================================================================
            // BOTTOM 2-COLUMN ASYMMETRIC CONTROLS
            // ===================================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // ---------------------------------------------------------------
                // BOTTOM LEFT COLUMN: Geometry & Active Monitor
                // ---------------------------------------------------------------
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 460

                    Flickable {
                        anchors.fill: parent
                        contentWidth: width
                        contentHeight: leftColContent.implicitHeight + 40
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: leftColContent
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 20
                            spacing: 16

                            // Header dynamically bound to selected monitor
                            Text {
                                text: "GEOMETRY: " + root.selectedMonitor.toUpperCase()
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.45)
                            }

                            // Orientation Selector: [ ⬒ Landscape ] | [ ◧ Portrait ]
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 38
                                radius: 10
                                color: Qt.rgba(0, 0, 0, 0.25)
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    spacing: 4

                                    readonly property bool isCurrentPortrait: (root.monitorTransform === 1 || root.monitorTransform === 3)

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 8
                                        color: !parent.isCurrentPortrait ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18) : (landMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                                        border.color: !parent.isCurrentPortrait ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.50) : "transparent"
                                        border.width: 1

                                        scale: landMouse.pressed ? 0.98 : (landMouse.containsMouse ? 1.01 : 1.0)

                                        Behavior on color { ColorAnimation { duration: 180 } }
                                        Behavior on border.color { ColorAnimation { duration: 180 } }
                                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "⬒  Landscape"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: !parent.parent.isCurrentPortrait ? Font.DemiBold : Font.Normal
                                            color: !parent.parent.isCurrentPortrait ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                        }

                                        MouseArea {
                                            id: landMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.monitorTransform = 0
                                                root.updateMonitorInList(root.selectedMonitor, { "transform": 0 })
                                                root.sendHub({ "module": "display", "action": "set_orientation", "monitor": root.selectedMonitor, "transform": 0 })
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 8
                                        color: parent.isCurrentPortrait ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18) : (portMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                                        border.color: parent.isCurrentPortrait ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.50) : "transparent"
                                        border.width: 1

                                        scale: portMouse.pressed ? 0.98 : (portMouse.containsMouse ? 1.01 : 1.0)

                                        Behavior on color { ColorAnimation { duration: 180 } }
                                        Behavior on border.color { ColorAnimation { duration: 180 } }
                                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "◧  Portrait"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(11)
                                            font.weight: parent.parent.isCurrentPortrait ? Font.DemiBold : Font.Normal
                                            color: parent.parent.isCurrentPortrait ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                        }

                                        MouseArea {
                                            id: portMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.monitorTransform = 1
                                                root.updateMonitorInList(root.selectedMonitor, { "transform": 1 })
                                                root.sendHub({ "module": "display", "action": "set_orientation", "monitor": root.selectedMonitor, "transform": 1 })
                                            }
                                        }
                                    }
                                }
                            }

                            // Resolution: Manual Digit Inputs [ 1366 ] × [ 768 ]
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "Resolution (px)"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(12)
                                    font.weight: Font.Medium
                                    color: Qt.rgba(1, 1, 1, 0.85)
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    // Width Box
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 36
                                        radius: 8
                                        color: resWInput.activeFocus ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.08) : (wBoxMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.35))
                                        border.color: resWInput.activeFocus ? CarbonCore.theme.primary : (wBoxMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.10))
                                        border.width: 1

                                        Behavior on color { ColorAnimation { duration: 180 } }
                                        Behavior on border.color { ColorAnimation { duration: 180 } }

                                        TextInput {
                                            id: resWInput
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            verticalAlignment: TextInput.AlignVCenter
                                            text: String(root.monitorWidth)
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(12)
                                            color: Qt.rgba(1, 1, 1, 0.90)
                                            selectByMouse: true
                                            onEditingFinished: {
                                                var val = parseInt(text)
                                                if (val > 0) {
                                                    root.monitorWidth = val
                                                    root.updateMonitorInList(root.selectedMonitor, { "width": val })
                                                    root.sendHub({ "module": "display", "action": "set_resolution", "monitor": root.selectedMonitor, "w": val, "h": parseInt(resHInput.text) })
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: wBoxMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.NoButton
                                        }
                                    }

                                    Text {
                                        text: "×"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(14)
                                        color: Qt.rgba(1, 1, 1, 0.40)
                                    }

                                    // Height Box
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 36
                                        radius: 8
                                        color: resHInput.activeFocus ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.08) : (hBoxMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.35))
                                        border.color: resHInput.activeFocus ? CarbonCore.theme.primary : (hBoxMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.10))
                                        border.width: 1

                                        Behavior on color { ColorAnimation { duration: 180 } }
                                        Behavior on border.color { ColorAnimation { duration: 180 } }

                                        TextInput {
                                            id: resHInput
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            verticalAlignment: TextInput.AlignVCenter
                                            text: String(root.monitorHeight)
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(12)
                                            color: Qt.rgba(1, 1, 1, 0.90)
                                            selectByMouse: true
                                            onEditingFinished: {
                                                var val = parseInt(text)
                                                if (val > 0) {
                                                    root.monitorHeight = val
                                                    root.updateMonitorInList(root.selectedMonitor, { "height": val })
                                                    root.sendHub({ "module": "display", "action": "set_resolution", "monitor": root.selectedMonitor, "w": parseInt(resWInput.text), "h": val })
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: hBoxMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.NoButton
                                        }
                                    }
                                }
                            }

                            // Refresh Rate Flush Buttons
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "Refresh Rate"
                                    font.family: CarbonCore.theme.font
                                    font.pixelSize: CarbonCore.theme.fontPx(12)
                                    font.weight: Font.Medium
                                    color: Qt.rgba(1, 1, 1, 0.85)
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    readonly property real currentRate: root.monitorRate
                                    readonly property var availableRates: {
                                        for (var i = 0; i < root.monitorsList.length; i++) {
                                            var m = root.monitorsList[i]
                                            if (m.name === root.selectedMonitor && m.availableModes && Array.isArray(m.availableModes)) {
                                                var rates = []
                                                for (var j = 0; j < m.availableModes.length; j++) {
                                                    var parts = String(m.availableModes[j]).split("@")
                                                    if (parts.length > 1) {
                                                        var r = Math.round(parseFloat(parts[1]))
                                                        if (!isNaN(r) && r > 0 && rates.indexOf(r) === -1) {
                                                            rates.push(r)
                                                        }
                                                    }
                                                }
                                                if (rates.length > 0) {
                                                    rates.sort(function(a, b) { return a - b })
                                                    return rates
                                                }
                                            }
                                        }
                                        return [48, 60, 120, 144]
                                    }

                                    Repeater {
                                        model: parent.availableRates

                                        delegate: Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 32
                                            radius: 8
                                            readonly property bool isActive: Math.round(parent.parent.currentRate) === modelData
                                            color: isActive ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18) : (rateMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.02))
                                            border.color: isActive ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.08)
                                            border.width: 1

                                            scale: rateMouse.pressed ? 0.95 : (rateMouse.containsMouse ? 1.04 : 1.0)

                                            Behavior on color { ColorAnimation { duration: 180 } }
                                            Behavior on border.color { ColorAnimation { duration: 180 } }
                                            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: (parent.isActive ? "◆ " : "") + modelData + "Hz"
                                                font.family: CarbonCore.theme.fontMono
                                                font.pixelSize: CarbonCore.theme.fontPx(10)
                                                font.weight: parent.isActive ? Font.Bold : Font.Normal
                                                color: parent.isActive ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                            }

                                            MouseArea {
                                                id: rateMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.monitorRate = modelData
                                                    root.updateMonitorInList(root.selectedMonitor, { "refreshRate": modelData })
                                                    root.sendHub({ "module": "display", "action": "set_resolution", "monitor": root.selectedMonitor, "w": root.monitorWidth, "h": root.monitorHeight, "rate": modelData })
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Monitor Fractional Scale Slider
                            RichWidgets.RazorWireSlider {
                                Layout.fillWidth: true
                                label: "Monitor Fractional Scale"
                                from: 0.80
                                to: 2.00
                                stepSize: 0.05
                                decimals: 2
                                unit: "x"
                                value: root.monitorScale
                                onMoved: (val) => root.queueScale(val)
                            }
                        }
                    }
                }

                // 1px Vertical Hairline Separator
                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    color: Qt.rgba(1, 1, 1, 0.08)
                }

                // ---------------------------------------------------------------
                // BOTTOM RIGHT COLUMN: Global Shell & Hardware
                // ---------------------------------------------------------------
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 340

                    Flickable {
                        anchors.fill: parent
                        contentWidth: width
                        contentHeight: rightColContent.implicitHeight + 40
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: rightColContent
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 20
                            spacing: 16

                            // Header
                            Text {
                                text: "GLOBAL & HARDWARE"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.45)
                            }

                            // Global Shell Scale
                            RichWidgets.RazorWireSlider {
                                Layout.fillWidth: true
                                label: "Global Shell Scale"
                                from: 0.75
                                to: 1.50
                                stepSize: 0.05
                                decimals: 2
                                unit: "x"
                                value: root.globalShellScale
                                onMoved: (val) => root.queueShellScale(val)
                            }

                            // Night-Owl Optics (Temperature) with ice-white to warm-amber gradient track
                            RichWidgets.RazorWireSlider {
                                Layout.fillWidth: true
                                label: "Night-Owl Optics"
                                from: 3000
                                to: 6500
                                stepSize: 100
                                decimals: 0
                                unit: "K"
                                value: root.colorTemp
                                useGradientTrack: true
                                gradientStart: "#E6F4F1"
                                gradientEnd: "#F5A623"
                                onMoved: (val) => root.queueTemp(val)
                            }

                            // Structural Hairline
                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: Qt.rgba(1, 1, 1, 0.08)
                            }

                            // Feature Matrix Header
                            Text {
                                text: "HARDWARE FEATURE MATRIX"
                                font.family: CarbonCore.theme.font
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.45)
                            }

                            // Hardware Feature 1: Variable Refresh Rate (VRR)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                radius: 8
                                color: vrrMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
                                Behavior on color { ColorAnimation { duration: 150 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    Text {
                                        text: "Variable Refresh Rate (VRR)"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                        font.weight: Font.Medium
                                        color: Qt.rgba(1, 1, 1, 0.85)
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    UiAtoms.TerminalStatusBadge {
                                        checked: root.vrrEnabled
                                        interactive: false
                                        Layout.alignment: Qt.AlignRight
                                        Layout.preferredWidth: implicitWidth
                                        Layout.preferredHeight: 24
                                        scale: vrrMouse.pressed ? 0.95 : (vrrMouse.containsMouse ? 1.05 : 1.0)
                                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    }
                                }

                                MouseArea {
                                    id: vrrMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.vrrEnabled = !root.vrrEnabled
                                        root.sendHub({ "module": "display", "action": "set_vrr", "state": root.vrrEnabled ? 1 : 0 })
                                    }
                                }
                            }

                            // Hardware Feature 2: 10-Bit Color Depth
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                radius: 8
                                color: tenBitMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
                                Behavior on color { ColorAnimation { duration: 150 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    Text {
                                        text: "10-Bit Color Depth"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                        font.weight: Font.Medium
                                        color: Qt.rgba(1, 1, 1, 0.85)
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    UiAtoms.TerminalStatusBadge {
                                        checked: root.tenBitEnabled
                                        interactive: false
                                        Layout.alignment: Qt.AlignRight
                                        Layout.preferredWidth: implicitWidth
                                        Layout.preferredHeight: 24
                                        scale: tenBitMouse.pressed ? 0.95 : (tenBitMouse.containsMouse ? 1.05 : 1.0)
                                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    }
                                }

                                MouseArea {
                                    id: tenBitMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.tenBitEnabled = !root.tenBitEnabled
                                        root.sendHub({ "module": "display", "action": "set_display_feature", "feature": "10bit", "value": root.tenBitEnabled })
                                    }
                                }
                            }

                            // Hardware Feature 3: Direct Scanout
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                radius: 8
                                color: directScanoutMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
                                Behavior on color { ColorAnimation { duration: 150 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    Text {
                                        text: "Direct Scanout"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                        font.weight: Font.Medium
                                        color: Qt.rgba(1, 1, 1, 0.85)
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    UiAtoms.TerminalStatusBadge {
                                        checked: root.directScanoutEnabled
                                        interactive: false
                                        Layout.alignment: Qt.AlignRight
                                        Layout.preferredWidth: implicitWidth
                                        Layout.preferredHeight: 24
                                        scale: directScanoutMouse.pressed ? 0.95 : (directScanoutMouse.containsMouse ? 1.05 : 1.0)
                                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    }
                                }

                                MouseArea {
                                    id: directScanoutMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.directScanoutEnabled = !root.directScanoutEnabled
                                        root.sendHub({ "module": "display", "action": "set_display_feature", "feature": "direct_scanout", "value": root.directScanoutEnabled })
                                    }
                                }
                            }

                            // Hardware Feature 4: Mirror Display (Clone)
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                radius: 8
                                color: mirrorMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
                                Behavior on color { ColorAnimation { duration: 150 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    Text {
                                        text: "Mirror Display (Clone)"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(12)
                                        font.weight: Font.Medium
                                        color: Qt.rgba(1, 1, 1, 0.85)
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    UiAtoms.TerminalStatusBadge {
                                        checked: root.mirrorEnabled
                                        interactive: false
                                        Layout.alignment: Qt.AlignRight
                                        Layout.preferredWidth: implicitWidth
                                        Layout.preferredHeight: 24
                                        scale: mirrorMouse.pressed ? 0.95 : (mirrorMouse.containsMouse ? 1.05 : 1.0)
                                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    }
                                }

                                MouseArea {
                                    id: mirrorMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.mirrorEnabled = !root.mirrorEnabled
                                        root.sendHub({ "module": "display", "action": "set_display_feature", "feature": "mirror", "value": root.mirrorEnabled })
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    // === modules/PanelsCanvasTab.qml ===
    /**
     * PanelsCanvasTab.qml:
     * Carbon Shell // Panels & Canvas Architectural Studio
     *
     * Implements:
     *   1. Segmented Switcher for the 3 Core Panels:
     *        - Side Panel (Focus HUD Drawer)
     *        - Main Center Panel (Command Center Floating Card)
     *        - Spatial Canvas (2D Blueprint Layout Editor)
     *   2. General Settings Section placed first for each panel type:
     *        - Docking positions, keybind triggers, edge sensors, timers, snap controls.
     *   3. Architectural Blueprint Background:
     *        - Deep blueprint styling with dual-frequency precision grid, coordinate crosshairs, and rulers.
     *   4. Side Panel (Focus HUD):
     *        - Authentic left-edge sliding drawer with working countdown timer, duration chips, and ambient ASMR.
     *   5. Main Center Panel (Command Center):
     *        - Totally interactable top/bottom center floating card dock featuring Overview, GitHub, and live Telemetry graphs.
     *   6. Spatial Canvas (2D Layout Editor):
     *        - 5-Node layout where tiles display ONLY the clean Carbon brand logo (CarbonLogoIcon),
     *          smoothly draggable to reposition tiles with laser connectors and Zoom Focus capability.
     */
    component PanelsCanvasTab: Item {
        id: root

        implicitWidth: 800
        implicitHeight: 600

        // Active panel: 0 = Side Panel (Focus HUD), 1 = Main Center Panel (Command Center), 2 = Spatial Canvas
        property int currentPanel: 1

        // Sub-view: "Settings" or "Blueprint"
        property string activeSubSection: "Settings" // "Settings" | "Blueprint"

        // ── Global & Shared Settings ─────────────────────────────────────────────
        readonly property string configDir: Quickshell.env("CARBON_CONFIG_DIR") || ((Quickshell.env("HOME") || "") + "/.config/carbon")
        property real globalPanelOpacity: 0.92
        property bool globalBlurEnabled: true
        property bool clickOutsideDismiss: true
        property bool escKeyDismiss: true
        property string activeKeybindFocus: "SUPER + SHIFT + F"
        property string activeKeybindCenter: "SUPER + G"
        property string activeKeybindCanvas: "SUPER + `"

        // ── Side Panel (Focus HUD) Configuration ─────────────────────────────────
        property bool sideEdgeHoverEnabled: true
        property int sideEdgeSensorWidth: 4
        property int sideDefaultFocusMin: 25
        property int sideDefaultBreakMin: 5
        property string sideDefaultSound: "rain" // "rain" | "binaural" | "white" | "none"
        property bool sideWaylandBlackout: true

        // Side Panel Preview State (Interactive)
        property bool sideTimerRunning: false
        property int sideRemainingSeconds: 25 * 60
        property string sideActiveMode: "focus" // "focus" | "break"
        property string sideActiveSound: "none"
        property var sideTasks: [
            { title: "Architectural Blueprint verification", done: true },
            { title: "CalDAV event synchronization", done: false },
            { title: "Low-latency IPC socket healthcheck", done: false }
        ]

        Timer {
            id: sideCountdownTimer
            interval: 1000
            repeat: true
            running: root.sideTimerRunning
            onTriggered: {
                if (root.sideRemainingSeconds > 0) {
                    root.sideRemainingSeconds--
                } else {
                    root.sideTimerRunning = false
                }
            }
        }

        function toggleSideTimer() {
            root.sideTimerRunning = !root.sideTimerRunning
        }

        function resetSideTimer(minutes) {
            root.sideTimerRunning = false
            var m = minutes || (root.sideActiveMode === "focus" ? root.sideDefaultFocusMin : root.sideDefaultBreakMin)
            root.sideRemainingSeconds = m * 60
        }

        // ── Main Center Panel (Command Center) Configuration ─────────────────────
        property string centerDockEdge: "bottom" // "bottom" | "top"
        property string centerDefaultChannel: "overview" // "overview" | "github" | "telemetry"
        property string centerWeatherCity: "Patna"
        property string centerWeatherTemp: "22°C"
        property string centerWeatherDesc: "Clear Sky"
        property int centerTelemetryInterval: 1000 // ms
        property bool centerAnimatingOut: false

        // Center Panel Preview State (Interactive)
        property string centerCurrentChannel: "overview"
        property real centerTelemetryTick: 0.0
        property var centerCpuHistory: [28, 35, 42, 38, 55, 62, 48, 40, 45, 52, 60, 58, 49, 44, 38, 42, 50, 65, 58, 48, 42, 39, 45, 54, 48, 52, 46, 40]
        property var centerRamHistory: [52, 52, 53, 53, 54, 54, 55, 55, 54, 54, 55, 56, 56, 55, 55, 54, 55, 55, 56, 56, 57, 57, 56, 56, 55, 55, 56, 56]
        property string centerTelemetrySubMode: "cpu" // "cpu" | "ram"
        property string centerSelectedNote: "Project Notes // Antigravity"
        property var centerClipboardItems: [
            { text: "git checkout -b feat/panels-canvas-studio", time: "2m ago" },
            { text: "https://github.com/xzshogun/carbon-shell", time: "14m ago" },
            { text: "hyprctl dispatch workspace 1", time: "1h ago" }
        ]

        Timer {
            id: centerTelemetryTicker
            interval: root.centerTelemetryInterval
            repeat: true
            running: root.currentPanel === 1 && root.centerCurrentChannel === "telemetry"
            onTriggered: {
                var newCpuVal = Math.round(30 + Math.random() * 45)
                var newRamVal = Math.round(52 + Math.random() * 6)
                var cList = root.centerCpuHistory.slice()
                cList.push(newCpuVal)
                while (cList.length > 28) cList.shift()
                root.centerCpuHistory = cList

                var rList = root.centerRamHistory.slice()
                rList.push(newRamVal)
                while (rList.length > 28) rList.shift()
                root.centerRamHistory = rList
            }
        }

        function saveCenterBarEdgeConfig(edge) {
            root.centerDockEdge = edge
            var script = "import json, os\n" +
                "dir = os.environ.get('CARBON_CONFIG_DIR', os.path.expanduser('~/.config/carbon'))\n" +
                "os.makedirs(dir, exist_ok=True)\n" +
                "p1 = os.path.join(dir, 'carbon-bar-position.json')\n" +
                "d1 = json.load(open(p1)) if os.path.exists(p1) else {}\n" +
                "d1['mainBarEdge'] = '" + edge + "'\n" +
                "json.dump(d1, open(p1, 'w'), indent=2)\n"
            Quickshell.execDetached(["python3", "-c", script])
        }

        // ── Spatial Canvas Configuration ─────────────────────────────────────────
        property string canvasDefaultView: "overview" // "overview" | "focused"
        property bool canvasGridSnap: true
        property real canvasDragDamping: 0.85
        property real canvasZoomScale: 0.42
        property bool canvasIsZoomFocused: false
        property int canvasFocusedNodeIndex: 0
        property real canvasPanX: 0
        property real canvasPanY: 0

        // 5-Node Model: Positions are relative to the canvas center (X: 0, Y: 0)
        // Only logos are displayed inside each node card!
        property var canvasNodes: [
            {
                id: "node_0_0",
                name: "WORKSPACE BLUEPRINT",
                badge: "[ 0,  0 ]",
                sub: "Core Window & Workspace Switcher",
                glyph: "grid_view",
                brandIcon: "󰣇",
                defaultX: 0,
                defaultY: 0,
                x: 0,
                y: 0,
                color: CarbonCore.theme.primary
            },
            {
                id: "node_m1_0",
                name: "CONNECTIVITY HUB",
                badge: "[ -1,  0 ]",
                sub: "Wi-Fi 6 & Bluetooth 5.3 Unified Deck",
                glyph: "wifi",
                brandIcon: "󰤨",
                defaultX: -260,
                defaultY: 0,
                x: -260,
                y: 0,
                color: "#4FC3F7"
            },
            {
                id: "node_1_0",
                name: "WALLPAPER & ENGINE",
                badge: "[  1,  0 ]",
                sub: "Studio Discovery & Matugen Engine",
                glyph: "palette",
                brandIcon: "󰸉",
                defaultX: 260,
                defaultY: 0,
                x: 260,
                y: 0,
                color: "#BA68C8"
            },
            {
                id: "node_0_m1",
                name: "QUICK FILE BROWSER",
                badge: "[  0, -1 ]",
                sub: "Aesthetic Files & Storage Deck",
                glyph: "folder_open",
                brandIcon: "󰉋",
                defaultX: 0,
                defaultY: -170,
                x: 0,
                y: -170,
                color: "#FFB74D"
            },
            {
                id: "node_0_1",
                name: "SYSTEM CONTROL & MEDIA",
                badge: "[  0,  1 ]",
                sub: "MPRIS Media Mixer & Session Power",
                glyph: "graphic_eq",
                brandIcon: "󰓃",
                defaultX: 0,
                defaultY: 170,
                x: 0,
                y: 170,
                color: "#4DB6AC"
            }
        ]

        function resetCanvasNodes() {
            var copy = []
            for (var i = 0; i < root.canvasNodes.length; i++) {
                var n = Object.assign({}, root.canvasNodes[i])
                n.x = n.defaultX
                n.y = n.defaultY
                copy.push(n)
            }
            root.canvasNodes = copy
            zoomToCanvasOverview()
        }

        function zoomToCanvasNode(index) {
            if (index < 0 || index >= root.canvasNodes.length) return
            root.canvasFocusedNodeIndex = index
            root.canvasIsZoomFocused = true
            var targetNode = root.canvasNodes[index]
            // Center the camera on this node
            root.canvasPanX = -targetNode.x
            root.canvasPanY = -targetNode.y
            root.canvasZoomScale = 1.0
        }

        function zoomToCanvasOverview() {
            root.canvasIsZoomFocused = false
            root.canvasPanX = 0
            root.canvasPanY = 0
            root.canvasZoomScale = 0.42
        }

        // ── External Trigger Helpers ─────────────────────────────────────────────
        function triggerExternalLaunch(cmd) {
            Quickshell.execDetached(["sh", (Quickshell.env("HOME") || "") + "/.config/hypr/scripts/carbon-ipc.sh", cmd])
        }

        // ══════════════════════════════════════════════════════════════════════════
        // MAIN LAYOUT
        // ══════════════════════════════════════════════════════════════════════════
        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // =====================================================================
            // 1. TOP HEADER & PANEL SWITCHER (Pill Bar)
            // =====================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: CarbonCore.theme.px(64)
                color: Qt.rgba(0, 0, 0, 0.22)
                border.color: Qt.rgba(1, 1, 1, 0.08)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: CarbonCore.theme.px(20)
                    anchors.rightMargin: CarbonCore.theme.px(20)
                    spacing: CarbonCore.theme.px(16)

                    // Title & Tagline
                    ColumnLayout {
                        spacing: 2
                        Text {
                            text: "PANELS & CANVAS STUDIO"
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(14)
                            font.weight: Font.Bold
                            color: CarbonCore.theme.primary
                        }
                        Text {
                            text: "Architectural blueprint layout customizer & interactive deck manager"
                            font.family: CarbonCore.theme.font
                            font.pixelSize: CarbonCore.theme.fontPx(11)
                            color: Qt.rgba(1, 1, 1, 0.45)
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Rubber-Segment Category Selector
                    Rectangle {
                        Layout.preferredHeight: CarbonCore.theme.px(38)
                        Layout.preferredWidth: CarbonCore.theme.px(420)
                        radius: CarbonCore.theme.px(19)
                        color: Qt.rgba(0, 0, 0, 0.45)
                        border.color: Qt.rgba(1, 1, 1, 0.12)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: CarbonCore.theme.px(3)
                            spacing: CarbonCore.theme.px(4)

                            // Button 0: Side Panel
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: CarbonCore.theme.px(16)
                                color: (root.currentPanel === 0) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.22) : (p0Mouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                                border.color: (root.currentPanel === 0) ? CarbonCore.theme.primary : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: CarbonCore.theme.px(6)
                                    Text {
                                        text: "󰍹"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(13)
                                        color: (root.currentPanel === 0) ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                    }
                                    Text {
                                        text: "Side Panel"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                        font.weight: (root.currentPanel === 0) ? Font.DemiBold : Font.Normal
                                        color: (root.currentPanel === 0) ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.65)
                                    }
                                }
                                MouseArea {
                                    id: p0Mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.currentPanel = 0
                                }
                            }

                            // Button 1: Main Center Panel
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: CarbonCore.theme.px(16)
                                color: (root.currentPanel === 1) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.22) : (p1Mouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                                border.color: (root.currentPanel === 1) ? CarbonCore.theme.primary : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: CarbonCore.theme.px(6)
                                    Text {
                                        text: "󰕮"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(13)
                                        color: (root.currentPanel === 1) ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                    }
                                    Text {
                                        text: "Center Panel"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                        font.weight: (root.currentPanel === 1) ? Font.DemiBold : Font.Normal
                                        color: (root.currentPanel === 1) ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.65)
                                    }
                                }
                                MouseArea {
                                    id: p1Mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.currentPanel = 1
                                }
                            }

                            // Button 2: Spatial Canvas
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: CarbonCore.theme.px(16)
                                color: (root.currentPanel === 2) ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.22) : (p2Mouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                                border.color: (root.currentPanel === 2) ? CarbonCore.theme.primary : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: CarbonCore.theme.px(6)
                                    Text {
                                        text: "󰘚"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(13)
                                        color: (root.currentPanel === 2) ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.65)
                                    }
                                    Text {
                                        text: "Spatial Canvas"
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(11.5)
                                        font.weight: (root.currentPanel === 2) ? Font.DemiBold : Font.Normal
                                        color: (root.currentPanel === 2) ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.65)
                                    }
                                }
                                MouseArea {
                                    id: p2Mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.currentPanel = 2
                                }
                            }
                        }
                    }

                    // Sub-section toggle: [ General Settings | Blueprint Preview ]
                    Rectangle {
                        Layout.preferredHeight: CarbonCore.theme.px(34)
                        Layout.preferredWidth: CarbonCore.theme.px(190)
                        radius: CarbonCore.theme.px(6)
                        color: Qt.rgba(0, 0, 0, 0.35)
                        border.color: Qt.rgba(1, 1, 1, 0.10)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: CarbonCore.theme.px(5)
                                color: root.activeSubSection === "Settings" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : "transparent"
                                border.color: root.activeSubSection === "Settings" ? CarbonCore.theme.primary : "transparent"
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "SETTINGS"
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                    font.weight: Font.Bold
                                    color: root.activeSubSection === "Settings" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.50)
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.activeSubSection = "Settings"
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: CarbonCore.theme.px(5)
                                color: root.activeSubSection === "Blueprint" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : "transparent"
                                border.color: root.activeSubSection === "Blueprint" ? CarbonCore.theme.primary : "transparent"
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "BLUEPRINT"
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(10)
                                    font.weight: Font.Bold
                                    color: root.activeSubSection === "Blueprint" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.50)
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.activeSubSection = "Blueprint"
                                }
                            }
                        }
                    }
                }
            }

            // =====================================================================
            // 2. MAIN WORKSPACE AREA (Split or View Stack)
            // =====================================================================
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                // ─────────────────────────────────────────────────────────────────
                // VIEW A: GENERAL SETTINGS (First Section per User Request)
                // ─────────────────────────────────────────────────────────────────
                Flickable {
                    anchors.fill: parent
                    visible: root.activeSubSection === "Settings"
                    contentWidth: width
                    contentHeight: settingsContentCol.implicitHeight + CarbonCore.theme.px(48)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: settingsContentCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: CarbonCore.theme.px(24)
                        spacing: CarbonCore.theme.px(20)

                        // ── Active Panel Identity Banner ──
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: CarbonCore.theme.px(74)
                            radius: CarbonCore.theme.px(10)
                            color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.08)
                            border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.28)
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: CarbonCore.theme.px(16)
                                spacing: CarbonCore.theme.px(14)

                                Rectangle {
                                    Layout.preferredWidth: CarbonCore.theme.px(42)
                                    Layout.preferredHeight: CarbonCore.theme.px(42)
                                    radius: CarbonCore.theme.px(8)
                                    color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20)
                                    border.color: CarbonCore.theme.primary
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.currentPanel === 0 ? "󰍹" : (root.currentPanel === 1 ? "󰕮" : "󰘚")
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(20)
                                        color: CarbonCore.theme.primary
                                    }
                                }

                                ColumnLayout {
                                    spacing: 2
                                    Text {
                                        text: root.currentPanel === 0
                                              ? "NOTCH SIDE PANEL (FOCUS HUD)"
                                              : (root.currentPanel === 1 ? "MAIN CENTER PANEL (COMMAND CENTER)" : "2D SPATIAL CANVAS (OS SUITE)")
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(13.5)
                                        font.weight: Font.Bold
                                        color: CarbonCore.theme.primary
                                    }
                                    Text {
                                        text: root.currentPanel === 0
                                              ? "Left screen-border sliding focus drawer with Pomodoro timer, binaural sound, and task deck."
                                              : (root.currentPanel === 1
                                                 ? "Central floating dock with Notes, Calendar, Recent Apps, GitHub PR uplink, and live Telemetry waves."
                                                 : "5-Node spatial blueprint suite with draggable logo-only cards and smooth Zoom Focus.")
                                        font.family: CarbonCore.theme.font
                                        font.pixelSize: CarbonCore.theme.fontPx(11)
                                        color: Qt.rgba(1, 1, 1, 0.65)
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                // Quick Jump to Blueprint Preview Button
                                Rectangle {
                                    Layout.preferredHeight: CarbonCore.theme.px(32)
                                    Layout.preferredWidth: jumpBtnText.implicitWidth + CarbonCore.theme.px(24)
                                    radius: CarbonCore.theme.px(6)
                                    color: jumpBtnMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15)
                                    border.color: CarbonCore.theme.primary
                                    border.width: 1

                                    Text {
                                        id: jumpBtnText
                                        anchors.centerIn: parent
                                        text: "OPEN BLUEPRINT CANVAS ↗"
                                        font.family: CarbonCore.theme.fontMono
                                        font.pixelSize: CarbonCore.theme.fontPx(10)
                                        font.weight: Font.Bold
                                        color: jumpBtnMouse.containsMouse ? "#000000" : CarbonCore.theme.primary
                                    }
                                    MouseArea {
                                        id: jumpBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.activeSubSection = "Blueprint"
                                    }
                                }
                            }
                        }

                        // ── PANEL-SPECIFIC GENERAL SETTINGS ──

                        // 1. SIDE PANEL SETTINGS
                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: root.currentPanel === 0
                            spacing: CarbonCore.theme.px(12)

                            Text {
                                text: "GENERAL BEHAVIOR & TRIGGERS"
                                font.family: CarbonCore.theme.fontMono
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.50)
                            }

                            // Card: Edge Trigger & Screen Blackout
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: sideCard1Col.implicitHeight + CarbonCore.theme.px(28)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(0, 0, 0, 0.30)
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                ColumnLayout {
                                    id: sideCard1Col
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: CarbonCore.theme.px(14)
                                    spacing: CarbonCore.theme.px(12)

                                    // Row 1: Edge Hover Sensor
                                    RowLayout {
                                        Layout.fillWidth: true
                                        ColumnLayout {
                                            spacing: 2
                                            Text { text: "Left Edge Hover Reveal"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); font.weight: Font.DemiBold; color: "#FFFFFF" }
                                            Text { text: "Automatically slide out the Focus HUD when cursor hits leftmost screen boundary"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11); color: Qt.rgba(1, 1, 1, 0.45) }
                                        }
                                        Item { Layout.fillWidth: true }
                                        Switch {
                                            checked: root.sideEdgeHoverEnabled
                                            onToggled: root.sideEdgeHoverEnabled = checked
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(1, 1, 1, 0.06) }

                                    // Row 2: Wayland Full Blackout
                                    RowLayout {
                                        Layout.fillWidth: true
                                        ColumnLayout {
                                            spacing: 2
                                            Text { text: "Wayland Deep Focus Blackout"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); font.weight: Font.DemiBold; color: "#FFFFFF" }
                                            Text { text: "Dim desktop wallpaper and background apps to eliminate distractions during focus"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11); color: Qt.rgba(1, 1, 1, 0.45) }
                                        }
                                        Item { Layout.fillWidth: true }
                                        Switch {
                                            checked: root.sideWaylandBlackout
                                            onToggled: root.sideWaylandBlackout = checked
                                        }
                                    }
                                }
                            }

                            Text {
                                text: "DEFAULT SESSION TIMERS & SOUNDS"
                                font.family: CarbonCore.theme.fontMono
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.50)
                                Layout.topMargin: CarbonCore.theme.px(8)
                            }

                            // Card: Durations & Ambient Audio
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: sideCard2Col.implicitHeight + CarbonCore.theme.px(28)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(0, 0, 0, 0.30)
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                ColumnLayout {
                                    id: sideCard2Col
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: CarbonCore.theme.px(14)
                                    spacing: CarbonCore.theme.px(14)

                                    // Focus Duration Chips
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Focus Duration"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); color: "#FFFFFF"; Layout.preferredWidth: CarbonCore.theme.px(160) }
                                        RowLayout {
                                            spacing: CarbonCore.theme.px(8)
                                            Repeater {
                                                model: [15, 25, 45, 60]
                                                delegate: Rectangle {
                                                    width: CarbonCore.theme.px(64); height: CarbonCore.theme.px(28); radius: CarbonCore.theme.px(6)
                                                    color: root.sideDefaultFocusMin === modelData ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25) : Qt.rgba(1, 1, 1, 0.06)
                                                    border.color: root.sideDefaultFocusMin === modelData ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12)
                                                    border.width: 1
                                                    Text { anchors.centerIn: parent; text: modelData + " MIN"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(10); font.weight: Font.Bold; color: root.sideDefaultFocusMin === modelData ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70) }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.sideDefaultFocusMin = modelData; root.resetSideTimer(modelData) } }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(1, 1, 1, 0.06) }

                                    // Ambient Sound Preset Chips
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Default Ambient Noise"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); color: "#FFFFFF"; Layout.preferredWidth: CarbonCore.theme.px(160) }
                                        RowLayout {
                                            spacing: CarbonCore.theme.px(8)
                                            Repeater {
                                                model: [
                                                    { id: "rain", label: "🌧 Rain ASMR" },
                                                    { id: "binaural", label: "🎧 Binaural" },
                                                    { id: "white", label: "📻 White Noise" },
                                                    { id: "none", label: "🔇 Mute" }
                                                ]
                                                delegate: Rectangle {
                                                    width: CarbonCore.theme.px(100); height: CarbonCore.theme.px(28); radius: CarbonCore.theme.px(6)
                                                    color: root.sideDefaultSound === modelData.id ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25) : Qt.rgba(1, 1, 1, 0.06)
                                                    border.color: root.sideDefaultSound === modelData.id ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12)
                                                    border.width: 1
                                                    Text { anchors.centerIn: parent; text: modelData.label; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(10); font.weight: Font.DemiBold; color: root.sideDefaultSound === modelData.id ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70) }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.sideDefaultSound = modelData.id }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // 2. MAIN CENTER PANEL SETTINGS
                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: root.currentPanel === 1
                            spacing: CarbonCore.theme.px(12)

                            Text {
                                text: "DOCKING ORIENTATION & GEOMETRY"
                                font.family: CarbonCore.theme.fontMono
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.50)
                            }

                            // Card: Dock Position & Starting Channel
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: centerCard1Col.implicitHeight + CarbonCore.theme.px(28)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(0, 0, 0, 0.30)
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                ColumnLayout {
                                    id: centerCard1Col
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: CarbonCore.theme.px(14)
                                    spacing: CarbonCore.theme.px(14)

                                    // Dock Edge Selector
                                    RowLayout {
                                        Layout.fillWidth: true
                                        ColumnLayout {
                                            spacing: 2
                                            Text { text: "Screen Dock Attachment"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); font.weight: Font.DemiBold; color: "#FFFFFF" }
                                            Text { text: "Choose whether the Command Center floats up from the bottom or drops down from top center"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11); color: Qt.rgba(1, 1, 1, 0.45) }
                                        }
                                        Item { Layout.fillWidth: true }
                                        RowLayout {
                                            spacing: CarbonCore.theme.px(8)
                                            Rectangle {
                                                width: CarbonCore.theme.px(110); height: CarbonCore.theme.px(28); radius: CarbonCore.theme.px(6)
                                                color: root.centerDockEdge === "bottom" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25) : Qt.rgba(1, 1, 1, 0.06)
                                                border.color: root.centerDockEdge === "bottom" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12); border.width: 1
                                                Text { anchors.centerIn: parent; text: "BOTTOM CENTER"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9.5); font.weight: Font.Bold; color: root.centerDockEdge === "bottom" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.saveCenterBarEdgeConfig("bottom") }
                                            }
                                            Rectangle {
                                                width: CarbonCore.theme.px(110); height: CarbonCore.theme.px(28); radius: CarbonCore.theme.px(6)
                                                color: root.centerDockEdge === "top" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25) : Qt.rgba(1, 1, 1, 0.06)
                                                border.color: root.centerDockEdge === "top" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12); border.width: 1
                                                Text { anchors.centerIn: parent; text: "TOP CENTER"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9.5); font.weight: Font.Bold; color: root.centerDockEdge === "top" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.saveCenterBarEdgeConfig("top") }
                                            }
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(1, 1, 1, 0.06) }

                                    // Default Initial Channel
                                    RowLayout {
                                        Layout.fillWidth: true
                                        ColumnLayout {
                                            spacing: 2
                                            Text { text: "Default Startup Channel"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); font.weight: Font.DemiBold; color: "#FFFFFF" }
                                            Text { text: "The primary tab visible whenever the Command Center panel is opened"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11); color: Qt.rgba(1, 1, 1, 0.45) }
                                        }
                                        Item { Layout.fillWidth: true }
                                        RowLayout {
                                            spacing: CarbonCore.theme.px(8)
                                            Repeater {
                                                model: ["overview", "github", "telemetry"]
                                                delegate: Rectangle {
                                                    width: CarbonCore.theme.px(90); height: CarbonCore.theme.px(28); radius: CarbonCore.theme.px(6)
                                                    color: root.centerDefaultChannel === modelData ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25) : Qt.rgba(1, 1, 1, 0.06)
                                                    border.color: root.centerDefaultChannel === modelData ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12); border.width: 1
                                                    Text { anchors.centerIn: parent; text: modelData.toUpperCase(); font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9.5); font.weight: Font.Bold; color: root.centerDefaultChannel === modelData ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70) }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.centerDefaultChannel = modelData; root.centerCurrentChannel = modelData } }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                text: "DATA UPLINKS & TELEMETRY STREAM"
                                font.family: CarbonCore.theme.fontMono
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.50)
                                Layout.topMargin: CarbonCore.theme.px(8)
                            }

                            // Card: Weather City & Telemetry Sample Rate
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: centerCard2Col.implicitHeight + CarbonCore.theme.px(28)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(0, 0, 0, 0.30)
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                ColumnLayout {
                                    id: centerCard2Col
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: CarbonCore.theme.px(14)
                                    spacing: CarbonCore.theme.px(14)

                                    // Weather City Input
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Weather Location City"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); color: "#FFFFFF"; Layout.preferredWidth: CarbonCore.theme.px(180) }
                                        Rectangle {
                                            Layout.preferredWidth: CarbonCore.theme.px(160); Layout.preferredHeight: CarbonCore.theme.px(28); radius: CarbonCore.theme.px(6)
                                            color: Qt.rgba(1, 1, 1, 0.06); border.color: Qt.rgba(1, 1, 1, 0.15); border.width: 1
                                            TextInput {
                                                anchors.fill: parent; anchors.margins: CarbonCore.theme.px(6)
                                                text: root.centerWeatherCity
                                                color: "#FFFFFF"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11)
                                                verticalAlignment: TextInput.AlignVCenter
                                                onTextChanged: root.centerWeatherCity = text
                                            }
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            text: root.centerWeatherTemp + " • " + root.centerWeatherDesc
                                            font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(11); color: CarbonCore.theme.primary
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(1, 1, 1, 0.06) }

                                    // Telemetry Stream Rate
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Telemetry Polling Rate"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); color: "#FFFFFF"; Layout.preferredWidth: CarbonCore.theme.px(180) }
                                        RowLayout {
                                            spacing: CarbonCore.theme.px(8)
                                            Repeater {
                                                model: [
                                                    { ms: 500, label: "0.5s Fast" },
                                                    { ms: 1000, label: "1.0s Norm" },
                                                    { ms: 2500, label: "2.5s Eco" }
                                                ]
                                                delegate: Rectangle {
                                                    width: CarbonCore.theme.px(80); height: CarbonCore.theme.px(28); radius: CarbonCore.theme.px(6)
                                                    color: root.centerTelemetryInterval === modelData.ms ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25) : Qt.rgba(1, 1, 1, 0.06)
                                                    border.color: root.centerTelemetryInterval === modelData.ms ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12); border.width: 1
                                                    Text { anchors.centerIn: parent; text: modelData.label; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9.5); font.weight: Font.Bold; color: root.centerTelemetryInterval === modelData.ms ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70) }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.centerTelemetryInterval = modelData.ms }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // 3. SPATIAL CANVAS SETTINGS
                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: root.currentPanel === 2
                            spacing: CarbonCore.theme.px(12)

                            Text {
                                text: "2D CANVAS GEOMETRY & DRAGGABLE PHYSICS"
                                font.family: CarbonCore.theme.fontMono
                                font.pixelSize: CarbonCore.theme.fontPx(11)
                                font.weight: Font.Bold
                                color: Qt.rgba(1, 1, 1, 0.50)
                            }

                            // Card: Drag & Snap & Reset
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: canvasCard1Col.implicitHeight + CarbonCore.theme.px(28)
                                radius: CarbonCore.theme.px(8)
                                color: Qt.rgba(0, 0, 0, 0.30)
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1

                                ColumnLayout {
                                    id: canvasCard1Col
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: CarbonCore.theme.px(14)
                                    spacing: CarbonCore.theme.px(14)

                                    // Snap to Grid Toggle
                                    RowLayout {
                                        Layout.fillWidth: true
                                        ColumnLayout {
                                            spacing: 2
                                            Text { text: "Magnetic 3x3 Grid Snapping"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); font.weight: Font.DemiBold; color: "#FFFFFF" }
                                            Text { text: "Snap dragged node tiles automatically to clean architectural grid positions"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11); color: Qt.rgba(1, 1, 1, 0.45) }
                                        }
                                        Item { Layout.fillWidth: true }
                                        Switch {
                                            checked: root.canvasGridSnap
                                            onToggled: root.canvasGridSnap = checked
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(1, 1, 1, 0.06) }

                                    // Default Startup Zoom
                                    RowLayout {
                                        Layout.fillWidth: true
                                        ColumnLayout {
                                            spacing: 2
                                            Text { text: "Default Startup Presentation"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); font.weight: Font.DemiBold; color: "#FFFFFF" }
                                            Text { text: "Present all 5 nodes in full overview or open zoomed directly into Node 0,0"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11); color: Qt.rgba(1, 1, 1, 0.45) }
                                        }
                                        Item { Layout.fillWidth: true }
                                        RowLayout {
                                            spacing: CarbonCore.theme.px(8)
                                            Rectangle {
                                                width: CarbonCore.theme.px(110); height: CarbonCore.theme.px(28); radius: CarbonCore.theme.px(6)
                                                color: root.canvasDefaultView === "overview" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25) : Qt.rgba(1, 1, 1, 0.06)
                                                border.color: root.canvasDefaultView === "overview" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12); border.width: 1
                                                Text { anchors.centerIn: parent; text: "5-NODE OVERVIEW"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: root.canvasDefaultView === "overview" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.canvasDefaultView = "overview" }
                                            }
                                            Rectangle {
                                                width: CarbonCore.theme.px(110); height: CarbonCore.theme.px(28); radius: CarbonCore.theme.px(6)
                                                color: root.canvasDefaultView === "focused" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25) : Qt.rgba(1, 1, 1, 0.06)
                                                border.color: root.canvasDefaultView === "focused" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.12); border.width: 1
                                                Text { anchors.centerIn: parent; text: "CENTER FOCUSED"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: root.canvasDefaultView === "focused" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.70) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.canvasDefaultView = "focused" }
                                            }
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(1, 1, 1, 0.06) }

                                    // Reset Nodes Action
                                    RowLayout {
                                        Layout.fillWidth: true
                                        ColumnLayout {
                                            spacing: 2
                                            Text { text: "Reset Node Placement"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); font.weight: Font.DemiBold; color: "#FFFFFF" }
                                            Text { text: "Return all 5 dragged tiles to standard Cardinal Cross (+) layout coordinates"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11); color: Qt.rgba(1, 1, 1, 0.45) }
                                        }
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            width: CarbonCore.theme.px(150); height: CarbonCore.theme.px(28); radius: CarbonCore.theme.px(6)
                                            color: resetMouse.containsMouse ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : Qt.rgba(1, 1, 1, 0.06)
                                            border.color: resetMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15); border.width: 1
                                            Text { anchors.centerIn: parent; text: "RESET TO DEFAULT (+)"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9.5); font.weight: Font.Bold; color: resetMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.80) }
                                            MouseArea {
                                                id: resetMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.resetCanvasNodes()
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ── GLOBAL FAST TRIGGER SHORTCUTS ──
                        Text {
                            text: "KEYBOARD SHORTCUTS & LAUNCHERS"
                            font.family: CarbonCore.theme.fontMono
                            font.pixelSize: CarbonCore.theme.fontPx(11)
                            font.weight: Font.Bold
                            color: Qt.rgba(1, 1, 1, 0.50)
                            Layout.topMargin: CarbonCore.theme.px(8)
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: keybindCol.implicitHeight + CarbonCore.theme.px(24)
                            radius: CarbonCore.theme.px(8)
                            color: Qt.rgba(0, 0, 0, 0.30)
                            border.color: Qt.rgba(1, 1, 1, 0.08)
                            border.width: 1

                            ColumnLayout {
                                id: keybindCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: CarbonCore.theme.px(14)
                                spacing: CarbonCore.theme.px(12)

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Side Panel (Focus HUD)"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12); color: "#FFFFFF"; Layout.preferredWidth: CarbonCore.theme.px(180) }
                                    Rectangle {
                                        Layout.preferredHeight: CarbonCore.theme.px(24); Layout.preferredWidth: CarbonCore.theme.px(130); radius: CarbonCore.theme.px(4)
                                        color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15); border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40); border.width: 1
                                        Text { anchors.centerIn: parent; text: root.activeKeybindFocus; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(10); font.weight: Font.Bold; color: CarbonCore.theme.primary }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        width: CarbonCore.theme.px(100); height: CarbonCore.theme.px(24); radius: CarbonCore.theme.px(4); color: t1.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.08); border.color: CarbonCore.theme.primary; border.width: 1
                                        Text { anchors.centerIn: parent; text: "TEST LAUNCH"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: t1.containsMouse ? "#000" : CarbonCore.theme.primary }
                                        MouseArea { id: t1; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.triggerExternalLaunch("toggle-focus") }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(1, 1, 1, 0.06) }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Main Center Panel"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12); color: "#FFFFFF"; Layout.preferredWidth: CarbonCore.theme.px(180) }
                                    Rectangle {
                                        Layout.preferredHeight: CarbonCore.theme.px(24); Layout.preferredWidth: CarbonCore.theme.px(130); radius: CarbonCore.theme.px(4)
                                        color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15); border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40); border.width: 1
                                        Text { anchors.centerIn: parent; text: root.activeKeybindCenter; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(10); font.weight: Font.Bold; color: CarbonCore.theme.primary }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        width: CarbonCore.theme.px(100); height: CarbonCore.theme.px(24); radius: CarbonCore.theme.px(4); color: t2.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.08); border.color: CarbonCore.theme.primary; border.width: 1
                                        Text { anchors.centerIn: parent; text: "TEST LAUNCH"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: t2.containsMouse ? "#000" : CarbonCore.theme.primary }
                                        MouseArea { id: t2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.triggerExternalLaunch("toggle-command-center") }
                                    }
                                }

                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(1, 1, 1, 0.06) }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Spatial Canvas 2D"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12); color: "#FFFFFF"; Layout.preferredWidth: CarbonCore.theme.px(180) }
                                    Rectangle {
                                        Layout.preferredHeight: CarbonCore.theme.px(24); Layout.preferredWidth: CarbonCore.theme.px(130); radius: CarbonCore.theme.px(4)
                                        color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.15); border.color: Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.40); border.width: 1
                                        Text { anchors.centerIn: parent; text: root.activeKeybindCanvas; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(10); font.weight: Font.Bold; color: CarbonCore.theme.primary }
                                    }
                                    Item { Layout.fillWidth: true }
                                    Rectangle {
                                        width: CarbonCore.theme.px(100); height: CarbonCore.theme.px(24); radius: CarbonCore.theme.px(4); color: t3.containsMouse ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.08); border.color: CarbonCore.theme.primary; border.width: 1
                                        Text { anchors.centerIn: parent; text: "TEST LAUNCH"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: t3.containsMouse ? "#000" : CarbonCore.theme.primary }
                                        MouseArea { id: t3; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.triggerExternalLaunch("toggle-spatial-canvas") }
                                    }
                                }
                            }
                        }
                    }
                }

                // ─────────────────────────────────────────────────────────────────
                // VIEW B: ARCHITECTURAL BLUEPRINT CANVAS PREVIEW
                // ─────────────────────────────────────────────────────────────────
                Item {
                    anchors.fill: parent
                    visible: root.activeSubSection === "Blueprint"

                    // Blueprint Outer Card Container
                    Rectangle {
                        id: blueprintCardContainer
                        anchors.fill: parent
                        anchors.margins: CarbonCore.theme.px(16)
                        radius: CarbonCore.theme.px(14)
                        color: "#071018"
                        border.color: Qt.rgba(0.20, 0.60, 0.85, 0.35)
                        border.width: 1
                        clip: true

                        // ── Architectural Blueprint Dual-Grid Canvas ──
                        Canvas {
                            id: blueprintGridCanvas
                            anchors.fill: parent
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)

                                // 1. Minor Grid Lines (every 16px)
                                ctx.strokeStyle = "rgba(28, 62, 88, 0.35)"
                                ctx.lineWidth = 0.8
                                var minorStep = 16
                                ctx.beginPath()
                                for (var x = 0; x < width; x += minorStep) {
                                    ctx.moveTo(x, 0); ctx.lineTo(x, height)
                                }
                                for (var y = 0; y < height; y += minorStep) {
                                    ctx.moveTo(0, y); ctx.lineTo(width, y)
                                }
                                ctx.stroke()

                                // 2. Major Grid Lines (every 64px)
                                ctx.strokeStyle = "rgba(42, 110, 150, 0.60)"
                                ctx.lineWidth = 1.2
                                var majorStep = 64
                                ctx.beginPath()
                                for (var mx = 0; mx < width; mx += majorStep) {
                                    ctx.moveTo(mx, 0); ctx.lineTo(mx, height)
                                }
                                for (var my = 0; my < height; my += majorStep) {
                                    ctx.moveTo(0, my); ctx.lineTo(width, my)
                                }
                                ctx.stroke()

                                // 3. Technical Crosshairs at intersections
                                ctx.fillStyle = "rgba(80, 190, 240, 0.70)"
                                for (var cx = 0; cx < width; cx += majorStep) {
                                    for (var cy = 0; cy < height; cy += majorStep) {
                                        ctx.fillRect(cx - 3, cy, 7, 1)
                                        ctx.fillRect(cx, cy - 3, 1, 7)
                                    }
                                }
                            }
                        }

                        // ── Technical Blueprint Header Banner ──
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: CarbonCore.theme.px(30)
                            color: Qt.rgba(7/255, 16/255, 24/255, 0.85)
                            border.color: Qt.rgba(42/255, 110/255, 150/255, 0.40)
                            border.width: 1
                            z: 20

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: CarbonCore.theme.px(12)
                                anchors.rightMargin: CarbonCore.theme.px(12)
                                spacing: CarbonCore.theme.px(10)

                                Text {
                                    text: "PROJECT: CARBON SHELL // SCHEMATIC VIEW"
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                    font.weight: Font.Bold
                                    color: Qt.rgba(80/255, 190/255, 240/255, 0.90)
                                }

                                Rectangle { Layout.preferredHeight: 12; Layout.preferredWidth: 1; color: Qt.rgba(1, 1, 1, 0.15) }

                                Text {
                                    text: root.currentPanel === 0
                                          ? "MODULE: NOTCH SIDE PANEL (FOCUS HUD)"
                                          : (root.currentPanel === 1 ? "MODULE: MAIN CENTER PANEL (COMMAND CENTER)" : "MODULE: 2D SPATIAL CANVAS")
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(9)
                                    color: CarbonCore.theme.primary
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "SCALE: 1:1 // ORTHOGRAPHIC"
                                    font.family: CarbonCore.theme.fontMono
                                    font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                    color: Qt.rgba(1, 1, 1, 0.35)
                                }
                            }
                        }

                        // ── Blueprint Viewport Container (Where the Panels sit) ──
                        Item {
                            id: blueprintViewport
                            anchors.fill: parent
                            anchors.topMargin: CarbonCore.theme.px(30)
                            clip: true

                            // ══════════════════════════════════════════════════════
                            // PREVIEW 1: SIDE PANEL (Focus HUD)
                            // ══════════════════════════════════════════════════════
                            Rectangle {
                                id: previewSidePanel
                                visible: root.currentPanel === 0
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: Math.min(CarbonCore.theme.px(340), parent.width * 0.45)
                                color: Qt.rgba(10/255, 11/255, 14/255, 0.94)
                                border.color: Qt.rgba(255/255, 255/255, 255/255, 0.16)
                                border.width: 1
                                clip: true

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: CarbonCore.theme.px(18)
                                    spacing: CarbonCore.theme.px(14)

                                    // Side Panel Header
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: "HYPER-TUNNEL"
                                            color: "#FFFFFF"
                                            font.family: CarbonCore.theme.font
                                            font.pixelSize: CarbonCore.theme.fontPx(13)
                                            font.bold: true
                                            font.letterSpacing: 1.5
                                        }
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            Layout.preferredHeight: CarbonCore.theme.px(20); Layout.preferredWidth: CarbonCore.theme.px(70); radius: CarbonCore.theme.px(10)
                                            color: root.sideTimerRunning ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : Qt.rgba(1, 1, 1, 0.08)
                                            border.color: root.sideTimerRunning ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15); border.width: 1
                                            Text {
                                                anchors.centerIn: parent
                                                text: root.sideTimerRunning ? "FOCUSING" : "IDLE"
                                                font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(8.5); font.weight: Font.Bold
                                                color: root.sideTimerRunning ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.60)
                                            }
                                        }
                                    }

                                    // Interactive Countdown Clock
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: CarbonCore.theme.px(100)
                                        radius: CarbonCore.theme.px(12)
                                        color: Qt.rgba(0, 0, 0, 0.35)
                                        border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1

                                        ColumnLayout {
                                            anchors.centerIn: parent
                                            spacing: CarbonCore.theme.px(6)

                                            Text {
                                                readonly property int mins: Math.floor(root.sideRemainingSeconds / 60)
                                                readonly property int secs: root.sideRemainingSeconds % 60
                                                readonly property string mm: mins < 10 ? "0" + mins : mins
                                                readonly property string ss: secs < 10 ? "0" + secs : secs
                                                text: mm + ":" + ss
                                                font.family: CarbonCore.theme.fontMono
                                                font.pixelSize: CarbonCore.theme.fontPx(32)
                                                font.weight: Font.Bold
                                                color: "#FFFFFF"
                                                Layout.alignment: Qt.AlignHCenter
                                            }

                                            // Play / Pause Button
                                            Rectangle {
                                                Layout.preferredHeight: CarbonCore.theme.px(26); Layout.preferredWidth: CarbonCore.theme.px(90); radius: CarbonCore.theme.px(13)
                                                Layout.alignment: Qt.AlignHCenter
                                                color: root.sideTimerRunning ? Qt.rgba(255, 80, 80, 0.25) : Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.25)
                                                border.color: root.sideTimerRunning ? "#FF5252" : CarbonCore.theme.primary; border.width: 1

                                                RowLayout {
                                                    anchors.centerIn: parent; spacing: CarbonCore.theme.px(6)
                                                    Text { text: root.sideTimerRunning ? "⏸" : "▶"; font.pixelSize: CarbonCore.theme.fontPx(10); color: root.sideTimerRunning ? "#FF5252" : CarbonCore.theme.primary }
                                                    Text { text: root.sideTimerRunning ? "PAUSE" : "START"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: root.sideTimerRunning ? "#FF5252" : CarbonCore.theme.primary }
                                                }

                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.toggleSideTimer()
                                                }
                                            }
                                        }
                                    }

                                    // Preset Chips
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: CarbonCore.theme.px(6)
                                        Repeater {
                                            model: [25, 50, 90]
                                            delegate: Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: CarbonCore.theme.px(26); radius: CarbonCore.theme.px(6)
                                                color: Qt.rgba(1, 1, 1, 0.06); border.color: Qt.rgba(1, 1, 1, 0.12); border.width: 1
                                                Text { anchors.centerIn: parent; text: modelData + "m"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9.5); font.weight: Font.Bold; color: Qt.rgba(1, 1, 1, 0.70) }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.resetSideTimer(modelData) }
                                            }
                                        }
                                    }

                                    // Ambient Audio Switcher
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: CarbonCore.theme.px(54)
                                        radius: CarbonCore.theme.px(8)
                                        color: Qt.rgba(0, 0, 0, 0.25)
                                        border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1

                                        RowLayout {
                                            anchors.fill: parent; anchors.margins: CarbonCore.theme.px(10); spacing: CarbonCore.theme.px(8)
                                            Text { text: "🎧"; font.pixelSize: CarbonCore.theme.fontPx(16) }
                                            ColumnLayout {
                                                spacing: 1
                                                Text { text: "Ambient ASMR"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11); font.bold: true; color: "#FFFFFF" }
                                                Text { text: root.sideActiveSound === "none" ? "Muted" : root.sideActiveSound.toUpperCase(); font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); color: CarbonCore.theme.primary }
                                            }
                                            Item { Layout.fillWidth: true }
                                            Rectangle {
                                                Layout.preferredHeight: CarbonCore.theme.px(22); Layout.preferredWidth: CarbonCore.theme.px(54); radius: CarbonCore.theme.px(4)
                                                color: root.sideActiveSound !== "none" ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : Qt.rgba(1, 1, 1, 0.08)
                                                border.color: root.sideActiveSound !== "none" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.15); border.width: 1
                                                Text { anchors.centerIn: parent; text: root.sideActiveSound !== "none" ? "ACTIVE" : "OFF"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(8.5); font.weight: Font.Bold; color: root.sideActiveSound !== "none" ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.50) }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.sideActiveSound = (root.sideActiveSound === "none" ? "rain" : "none")
                                                }
                                            }
                                        }
                                    }

                                    // Interactive Task Items
                                    Text { text: "FOCUS OBJECTIVES"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9.5); font.weight: Font.Bold; color: Qt.rgba(1, 1, 1, 0.40) }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: CarbonCore.theme.px(6)
                                        Repeater {
                                            model: root.sideTasks
                                            delegate: RowLayout {
                                                Layout.fillWidth: true; spacing: CarbonCore.theme.px(8)
                                                Rectangle {
                                                    width: CarbonCore.theme.px(14); height: CarbonCore.theme.px(14); radius: CarbonCore.theme.px(3)
                                                    color: modelData.done ? CarbonCore.theme.primary : "transparent"
                                                    border.color: modelData.done ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.35); border.width: 1
                                                    Text { anchors.centerIn: parent; visible: modelData.done; text: "✓"; font.pixelSize: CarbonCore.theme.fontPx(9); font.bold: true; color: "#000" }
                                                    MouseArea {
                                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            var copy = root.sideTasks.slice()
                                                            copy[index].done = !copy[index].done
                                                            root.sideTasks = copy
                                                        }
                                                    }
                                                }
                                                Text {
                                                    text: modelData.title
                                                    font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11)
                                                    color: modelData.done ? Qt.rgba(1, 1, 1, 0.40) : "#FFFFFF"
                                                    font.strikeout: modelData.done
                                                    Layout.fillWidth: true
                                                }
                                            }
                                        }
                                    }

                                    Item { Layout.fillHeight: true }
                                }
                            }

                            // ══════════════════════════════════════════════════════
                            // PREVIEW 2: MAIN CENTER PANEL (Command Center)
                            // ══════════════════════════════════════════════════════
                            Rectangle {
                                id: previewCenterCard
                                visible: root.currentPanel === 1
                                width: Math.min(CarbonCore.theme.px(640), parent.width - CarbonCore.theme.px(48))
                                height: Math.min(CarbonCore.theme.px(360), parent.height - CarbonCore.theme.px(32))
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: root.centerDockEdge === "bottom" ? CarbonCore.theme.px(24) : -CarbonCore.theme.px(24)

                                Behavior on anchors.verticalCenterOffset {
                                    NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                                }

                                radius: CarbonCore.theme.px(16)
                                color: Qt.rgba(0.06, 0.07, 0.09, 0.92)
                                border.color: Qt.rgba(CarbonCore.theme.outline.r, CarbonCore.theme.outline.g, CarbonCore.theme.outline.b, 0.22)
                                border.width: 1
                                clip: true

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: CarbonCore.theme.px(14)
                                    spacing: CarbonCore.theme.px(10)

                                    // ── Center Card Header (Channel Switcher) ──
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: CarbonCore.theme.px(10)

                                        Text {
                                            text: "COMMAND CENTER"
                                            font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(12.5); font.weight: Font.Bold; color: CarbonCore.theme.primary
                                        }

                                        Item { Layout.fillWidth: true }

                                        // Channels: Overview / GitHub / Telemetry
                                        RowLayout {
                                            spacing: CarbonCore.theme.px(4)
                                            Repeater {
                                                model: [
                                                    { id: "overview", label: "OVERVIEW", icon: "󰘚" },
                                                    { id: "github", label: "GITHUB", icon: "󰊤" },
                                                    { id: "telemetry", label: "TELEMETRY", icon: "󰓅" }
                                                ]
                                                delegate: Rectangle {
                                                    width: CarbonCore.theme.px(92); height: CarbonCore.theme.px(26); radius: CarbonCore.theme.px(6)
                                                    color: root.centerCurrentChannel === modelData.id ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.22) : (chMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                                                    border.color: root.centerCurrentChannel === modelData.id ? CarbonCore.theme.primary : "transparent"; border.width: 1

                                                    RowLayout {
                                                        anchors.centerIn: parent; spacing: CarbonCore.theme.px(4)
                                                        Text { text: modelData.icon; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(11); color: root.centerCurrentChannel === modelData.id ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.50) }
                                                        Text { text: modelData.label; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: root.centerCurrentChannel === modelData.id ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.60) }
                                                    }

                                                    MouseArea {
                                                        id: chMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.centerCurrentChannel = modelData.id
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(1, 1, 1, 0.08) }

                                    // ── Channel 1: OVERVIEW ──
                                    ColumnLayout {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        visible: root.centerCurrentChannel === "overview"
                                        spacing: CarbonCore.theme.px(10)

                                        // Row 1: Notes & Calendar/Weather
                                        RowLayout {
                                            Layout.fillWidth: true; Layout.fillHeight: true; spacing: CarbonCore.theme.px(10)

                                            // Obsidian Notes Tile
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.fillHeight: true; radius: CarbonCore.theme.px(10)
                                                color: Qt.rgba(0, 0, 0, 0.28); border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1

                                                ColumnLayout {
                                                    anchors.fill: parent; anchors.margins: CarbonCore.theme.px(10); spacing: CarbonCore.theme.px(6)
                                                    RowLayout {
                                                        Text { text: "󰠮"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(12); color: "#B388FF" }
                                                        Text { text: "OBSIDIAN NOTES"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: Qt.rgba(1, 1, 1, 0.60) }
                                                    }
                                                    Text { text: root.centerSelectedNote; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11.5); font.bold: true; color: "#FFFFFF"; elide: Text.ElideRight; Layout.fillWidth: true }
                                                    Text { text: "• Implemented 2D spatial canvas with logo-only tiles\n• Unified Plus Jakarta Sans font across hud\n• Restored Hyprland safe mode crash recovery"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(9.5); color: Qt.rgba(1, 1, 1, 0.50); Layout.fillWidth: true }
                                                    Item { Layout.fillHeight: true }
                                                }
                                            }

                                            // Calendar & Weather Tile
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.fillHeight: true; radius: CarbonCore.theme.px(10)
                                                color: Qt.rgba(0, 0, 0, 0.28); border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1

                                                ColumnLayout {
                                                    anchors.fill: parent; anchors.margins: CarbonCore.theme.px(10); spacing: CarbonCore.theme.px(6)
                                                    RowLayout {
                                                        Text { text: "󰅐"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(12); color: CarbonCore.theme.primary }
                                                        Text { text: "SCHEDULE & WEATHER"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: Qt.rgba(1, 1, 1, 0.60) }
                                                    }
                                                    RowLayout {
                                                        spacing: CarbonCore.theme.px(12)
                                                        Text { text: "18:42"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(20); font.weight: Font.Bold; color: "#FFFFFF" }
                                                        ColumnLayout {
                                                            spacing: 1
                                                            Text { text: root.centerWeatherCity.toUpperCase(); font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(8.5); color: CarbonCore.theme.primary; font.weight: Font.Bold }
                                                            Text { text: root.centerWeatherTemp + " " + root.centerWeatherDesc; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(10); color: Qt.rgba(1, 1, 1, 0.65) }
                                                        }
                                                    }
                                                    Text { text: "No overlapping CalDAV schedule alerts right now"; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(9.5); color: Qt.rgba(1, 1, 1, 0.45) }
                                                    Item { Layout.fillHeight: true }
                                                }
                                            }
                                        }

                                        // Row 2: Recent Apps Dock & Clipboard History
                                        RowLayout {
                                            Layout.fillWidth: true; Layout.preferredHeight: CarbonCore.theme.px(64); spacing: CarbonCore.theme.px(10)

                                            // Recent Apps Dock
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.fillHeight: true; radius: CarbonCore.theme.px(10)
                                                color: Qt.rgba(0, 0, 0, 0.28); border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1

                                                RowLayout {
                                                    anchors.fill: parent; anchors.margins: CarbonCore.theme.px(8); spacing: CarbonCore.theme.px(10)
                                                    Text { text: "󰀻 RECENT:"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: Qt.rgba(1, 1, 1, 0.50) }
                                                    Repeater {
                                                        model: [
                                                            { name: "Terminal", icon: "󰆍" },
                                                            { name: "VS Code", icon: "󰨞" },
                                                            { name: "Browser", icon: "󰈹" },
                                                            { name: "Files", icon: "󰉋" },
                                                            { name: "Settings", icon: "󰒓" }
                                                        ]
                                                        delegate: Rectangle {
                                                            width: CarbonCore.theme.px(34); height: CarbonCore.theme.px(34); radius: CarbonCore.theme.px(6)
                                                            color: appMouse.containsMouse ? Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.20) : Qt.rgba(1, 1, 1, 0.06)
                                                            border.color: appMouse.containsMouse ? CarbonCore.theme.primary : "transparent"; border.width: 1
                                                            Text { anchors.centerIn: parent; text: modelData.icon; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(15); color: appMouse.containsMouse ? CarbonCore.theme.primary : "#FFFFFF" }
                                                            MouseArea { id: appMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor }
                                                        }
                                                    }
                                                    Item { Layout.fillWidth: true }
                                                }
                                            }

                                            // Clipboard History
                                            Rectangle {
                                                Layout.preferredWidth: CarbonCore.theme.px(220); Layout.fillHeight: true; radius: CarbonCore.theme.px(10)
                                                color: Qt.rgba(0, 0, 0, 0.28); border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1

                                                RowLayout {
                                                    anchors.fill: parent; anchors.margins: CarbonCore.theme.px(10); spacing: CarbonCore.theme.px(8)
                                                    Text { text: "󰅍"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(14); color: CarbonCore.theme.primary }
                                                    ColumnLayout {
                                                        Layout.fillWidth: true; spacing: 1
                                                        Text { text: "CLIPBOARD"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(8.5); font.weight: Font.Bold; color: Qt.rgba(1, 1, 1, 0.50) }
                                                        Text { text: root.centerClipboardItems[0].text; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(10); color: "#FFFFFF"; elide: Text.ElideRight; Layout.fillWidth: true }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // ── Channel 2: GITHUB UPLINK ──
                                    ColumnLayout {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        visible: root.centerCurrentChannel === "github"
                                        spacing: CarbonCore.theme.px(8)

                                        RowLayout {
                                            Layout.fillWidth: true; spacing: CarbonCore.theme.px(8)
                                            Text { text: "󰊤 REPOSITORY SYNCHRONIZATION"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(10); font.weight: Font.Bold; color: CarbonCore.theme.primary }
                                            Item { Layout.fillWidth: true }
                                            Text { text: "branch: main [UP TO DATE]"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); color: Qt.rgba(1, 1, 1, 0.40) }
                                        }

                                        Repeater {
                                            model: [
                                                { pr: "#42", title: "feat: Panels & Canvas Studio in Settings Hub", author: "xzshogun", status: "MERGED" },
                                                { pr: "#41", title: "fix: Hyprland safe mode package.path recovery", author: "xzshogun", status: "MERGED" },
                                                { pr: "#40", title: "feat: 2D Spatial Zoom Canvas with brand logos", author: "xzshogun", status: "OPEN" }
                                            ]
                                            delegate: Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: CarbonCore.theme.px(36); radius: CarbonCore.theme.px(6)
                                                color: Qt.rgba(1, 1, 1, 0.04); border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1

                                                RowLayout {
                                                    anchors.fill: parent; anchors.margins: CarbonCore.theme.px(10); spacing: CarbonCore.theme.px(10)
                                                    Text { text: modelData.pr; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(10); font.weight: Font.Bold; color: CarbonCore.theme.primary }
                                                    Text { text: modelData.title; font.family: CarbonCore.theme.font; font.pixelSize: CarbonCore.theme.fontPx(11); color: "#FFFFFF"; Layout.fillWidth: true; elide: Text.ElideRight }
                                                    Rectangle {
                                                        width: CarbonCore.theme.px(54); height: CarbonCore.theme.px(18); radius: CarbonCore.theme.px(4)
                                                        color: modelData.status === "MERGED" ? Qt.rgba(180, 100, 255, 0.20) : Qt.rgba(80, 200, 120, 0.20)
                                                        border.color: modelData.status === "MERGED" ? "#B388FF" : "#69F0AE"; border.width: 1
                                                        Text { anchors.centerIn: parent; text: modelData.status; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(8); font.weight: Font.Bold; color: modelData.status === "MERGED" ? "#B388FF" : "#69F0AE" }
                                                    }
                                                }
                                            }
                                        }
                                        Item { Layout.fillHeight: true }
                                    }

                                    // ── Channel 3: TELEMETRY STREAM ──
                                    ColumnLayout {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        visible: root.centerCurrentChannel === "telemetry"
                                        spacing: CarbonCore.theme.px(8)

                                        RowLayout {
                                            Layout.fillWidth: true; spacing: CarbonCore.theme.px(10)
                                            Text { text: "LIVE TELEMETRY WAVEFORM STREAM"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(10); font.weight: Font.Bold; color: CarbonCore.theme.primary }
                                            Item { Layout.fillWidth: true }
                                            Text { text: "SAMPLE: 1000ms // 28 NODES"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(8.5); color: Qt.rgba(1, 1, 1, 0.40) }
                                        }

                                        // Real-time Bar Graphs for CPU & RAM
                                        RowLayout {
                                            Layout.fillWidth: true; Layout.fillHeight: true; spacing: CarbonCore.theme.px(12)

                                            // CPU Graph Card
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.fillHeight: true; radius: CarbonCore.theme.px(8)
                                                color: Qt.rgba(0, 0, 0, 0.35); border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1

                                                ColumnLayout {
                                                    anchors.fill: parent; anchors.margins: CarbonCore.theme.px(10); spacing: CarbonCore.theme.px(6)
                                                    RowLayout {
                                                        Text { text: "CPU WORKLOAD"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: CarbonCore.theme.primary }
                                                        Item { Layout.fillWidth: true }
                                                        Text { text: root.centerCpuHistory[root.centerCpuHistory.length - 1] + "%"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(11); font.weight: Font.Bold; color: "#FFFFFF" }
                                                    }
                                                    // Bars row
                                                    RowLayout {
                                                        Layout.fillWidth: true; Layout.fillHeight: true; spacing: CarbonCore.theme.px(3)
                                                        Repeater {
                                                            model: root.centerCpuHistory
                                                            delegate: Rectangle {
                                                                Layout.fillWidth: true
                                                                Layout.alignment: Qt.AlignBottom
                                                                height: Math.max(CarbonCore.theme.px(4), (modelData / 100.0) * CarbonCore.theme.px(65))
                                                                radius: CarbonCore.theme.px(2)
                                                                color: CarbonCore.theme.primary
                                                                opacity: 0.40 + (index / 28.0) * 0.60
                                                            }
                                                        }
                                                    }
                                                }
                                            }

                                            // RAM Graph Card
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.fillHeight: true; radius: CarbonCore.theme.px(8)
                                                color: Qt.rgba(0, 0, 0, 0.35); border.color: Qt.rgba(1, 1, 1, 0.08); border.width: 1

                                                ColumnLayout {
                                                    anchors.fill: parent; anchors.margins: CarbonCore.theme.px(10); spacing: CarbonCore.theme.px(6)
                                                    RowLayout {
                                                        Text { text: "RAM ALLOCATION"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); font.weight: Font.Bold; color: "#64B5F6" }
                                                        Item { Layout.fillWidth: true }
                                                        Text { text: root.centerRamHistory[root.centerRamHistory.length - 1] + "%"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(11); font.weight: Font.Bold; color: "#FFFFFF" }
                                                    }
                                                    // Bars row
                                                    RowLayout {
                                                        Layout.fillWidth: true; Layout.fillHeight: true; spacing: CarbonCore.theme.px(3)
                                                        Repeater {
                                                            model: root.centerRamHistory
                                                            delegate: Rectangle {
                                                                Layout.fillWidth: true
                                                                Layout.alignment: Qt.AlignBottom
                                                                height: Math.max(CarbonCore.theme.px(4), (modelData / 100.0) * CarbonCore.theme.px(65))
                                                                radius: CarbonCore.theme.px(2)
                                                                color: "#64B5F6"
                                                                opacity: 0.40 + (index / 28.0) * 0.60
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // ══════════════════════════════════════════════════════
                            // PREVIEW 3: SPATIAL CANVAS (Draggable, Logo-Only Tiles)
                            // ══════════════════════════════════════════════════════
                            Item {
                                id: previewSpatialWorkspace
                                visible: root.currentPanel === 2
                                anchors.fill: parent

                                // Pan & Zoom Container Item
                                Item {
                                    id: canvasCamera
                                    anchors.centerIn: parent
                                    width: parent.width
                                    height: parent.height
                                    scale: root.canvasZoomScale
                                    x: (parent.width / 2) + root.canvasPanX
                                    y: (parent.height / 2) + root.canvasPanY

                                    Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
                                    Behavior on x { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
                                    Behavior on y { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }

                                    // ── Laser Schematic Connector Lines linking nodes to center (0,0) ──
                                    Shape {
                                        anchors.fill: parent
                                        z: 1
                                        ShapePath {
                                            strokeColor: (root.canvasNodes && root.canvasNodes.length > 1) ? root.canvasNodes[1].color : CarbonCore.theme.primary
                                            strokeWidth: 1.5
                                            fillColor: "transparent"
                                            dashPattern: [4, 4]
                                            startX: (canvasCamera.width / 2) + (root.canvasNodes && root.canvasNodes[0] ? root.canvasNodes[0].x : 0)
                                            startY: (canvasCamera.height / 2) + (root.canvasNodes && root.canvasNodes[0] ? root.canvasNodes[0].y : 0)
                                            PathLine {
                                                x: (canvasCamera.width / 2) + (root.canvasNodes && root.canvasNodes[1] ? root.canvasNodes[1].x : 0)
                                                y: (canvasCamera.height / 2) + (root.canvasNodes && root.canvasNodes[1] ? root.canvasNodes[1].y : 0)
                                            }
                                        }
                                        ShapePath {
                                            strokeColor: (root.canvasNodes && root.canvasNodes.length > 2) ? root.canvasNodes[2].color : CarbonCore.theme.primary
                                            strokeWidth: 1.5
                                            fillColor: "transparent"
                                            dashPattern: [4, 4]
                                            startX: (canvasCamera.width / 2) + (root.canvasNodes && root.canvasNodes[0] ? root.canvasNodes[0].x : 0)
                                            startY: (canvasCamera.height / 2) + (root.canvasNodes && root.canvasNodes[0] ? root.canvasNodes[0].y : 0)
                                            PathLine {
                                                x: (canvasCamera.width / 2) + (root.canvasNodes && root.canvasNodes[2] ? root.canvasNodes[2].x : 0)
                                                y: (canvasCamera.height / 2) + (root.canvasNodes && root.canvasNodes[2] ? root.canvasNodes[2].y : 0)
                                            }
                                        }
                                        ShapePath {
                                            strokeColor: (root.canvasNodes && root.canvasNodes.length > 3) ? root.canvasNodes[3].color : CarbonCore.theme.primary
                                            strokeWidth: 1.5
                                            fillColor: "transparent"
                                            dashPattern: [4, 4]
                                            startX: (canvasCamera.width / 2) + (root.canvasNodes && root.canvasNodes[0] ? root.canvasNodes[0].x : 0)
                                            startY: (canvasCamera.height / 2) + (root.canvasNodes && root.canvasNodes[0] ? root.canvasNodes[0].y : 0)
                                            PathLine {
                                                x: (canvasCamera.width / 2) + (root.canvasNodes && root.canvasNodes[3] ? root.canvasNodes[3].x : 0)
                                                y: (canvasCamera.height / 2) + (root.canvasNodes && root.canvasNodes[3] ? root.canvasNodes[3].y : 0)
                                            }
                                        }
                                        ShapePath {
                                            strokeColor: (root.canvasNodes && root.canvasNodes.length > 4) ? root.canvasNodes[4].color : CarbonCore.theme.primary
                                            strokeWidth: 1.5
                                            fillColor: "transparent"
                                            dashPattern: [4, 4]
                                            startX: (canvasCamera.width / 2) + (root.canvasNodes && root.canvasNodes[0] ? root.canvasNodes[0].x : 0)
                                            startY: (canvasCamera.height / 2) + (root.canvasNodes && root.canvasNodes[0] ? root.canvasNodes[0].y : 0)
                                            PathLine {
                                                x: (canvasCamera.width / 2) + (root.canvasNodes && root.canvasNodes[4] ? root.canvasNodes[4].x : 0)
                                                y: (canvasCamera.height / 2) + (root.canvasNodes && root.canvasNodes[4] ? root.canvasNodes[4].y : 0)
                                            }
                                        }
                                    }

                                    // ── The 5 Interactive Draggable Tiles (LOGO-ONLY per requirement) ──
                                    Repeater {
                                        model: root.canvasNodes
                                        delegate: Item {
                                            id: tileDelegate
                                            width: CarbonCore.theme.px(190)
                                            height: CarbonCore.theme.px(125)
                                            x: (canvasCamera.width / 2) + modelData.x - (width / 2)
                                            y: (canvasCamera.height / 2) + modelData.y - (height / 2)
                                            z: (root.canvasIsZoomFocused && root.canvasFocusedNodeIndex === index) ? 10 : 2

                                            // Tile Visual Card
                                            Rectangle {
                                                id: tileCard
                                                anchors.fill: parent
                                                radius: CarbonCore.theme.px(12)
                                                color: Qt.rgba(10/255, 14/255, 20/255, 0.94)
                                                border.color: (root.canvasIsZoomFocused && root.canvasFocusedNodeIndex === index)
                                                              ? CarbonCore.theme.primary
                                                              : (tileMouse.containsMouse ? modelData.color : Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, 0.35))
                                                border.width: (root.canvasIsZoomFocused && root.canvasFocusedNodeIndex === index) ? 2 : 1
                                                clip: true

                                                Behavior on border.color { ColorAnimation { duration: 150 } }

                                                // Soft ambient neon glow
                                                Rectangle {
                                                    anchors.fill: parent
                                                    radius: CarbonCore.theme.px(12)
                                                    color: modelData.color
                                                    opacity: (root.canvasIsZoomFocused && root.canvasFocusedNodeIndex === index) ? 0.12 : (tileMouse.containsMouse ? 0.08 : 0.03)
                                                }

                                                ColumnLayout {
                                                    anchors.fill: parent
                                                    anchors.margins: CarbonCore.theme.px(10)
                                                    spacing: CarbonCore.theme.px(6)

                                                    // Top Bar: Title & Coordinates Badge
                                                    RowLayout {
                                                        Layout.fillWidth: true; spacing: CarbonCore.theme.px(6)

                                                        Text {
                                                            text: modelData.name
                                                            font.family: CarbonCore.theme.font
                                                            font.pixelSize: CarbonCore.theme.fontPx(8.5)
                                                            font.weight: Font.Bold
                                                            color: "#FFFFFF"
                                                            elide: Text.ElideRight
                                                            Layout.fillWidth: true
                                                        }

                                                        Rectangle {
                                                            Layout.preferredHeight: CarbonCore.theme.px(16); Layout.preferredWidth: coordText.implicitWidth + CarbonCore.theme.px(10); radius: CarbonCore.theme.px(4)
                                                            color: Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, 0.20)
                                                            border.color: modelData.color; border.width: 1
                                                            Text {
                                                                id: coordText
                                                                anchors.centerIn: parent
                                                                text: modelData.badge
                                                                font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(7.5); font.weight: Font.Bold
                                                                color: modelData.color
                                                            }
                                                        }
                                                    }

                                                    // ── CENTER BODY: ONLY THE LOGO ──
                                                    Item {
                                                        Layout.fillWidth: true
                                                        Layout.fillHeight: true

                                                        UiAtoms.CarbonLogoIcon {
                                                            anchors.centerIn: parent
                                                            width: CarbonCore.theme.px(34)
                                                            height: CarbonCore.theme.px(34)
                                                            color: modelData.color
                                                            twinColor: CarbonCore.theme.primary
                                                            spinning: (root.canvasIsZoomFocused && root.canvasFocusedNodeIndex === index)
                                                        }
                                                    }

                                                    // Bottom Bar: Drag Indicator & Zoom Focus Action
                                                    RowLayout {
                                                        Layout.fillWidth: true; spacing: CarbonCore.theme.px(6)

                                                        RowLayout {
                                                            spacing: CarbonCore.theme.px(3)
                                                            Text { text: "󰍡"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(9); color: Qt.rgba(1, 1, 1, 0.40) }
                                                            Text { text: "DRAGGABLE"; font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(7.5); color: Qt.rgba(1, 1, 1, 0.40) }
                                                        }

                                                        Item { Layout.fillWidth: true }

                                                        // Zoom Focus Action Pill
                                                        Rectangle {
                                                            Layout.preferredHeight: CarbonCore.theme.px(20); Layout.preferredWidth: zoomPillText.implicitWidth + CarbonCore.theme.px(12); radius: CarbonCore.theme.px(4)
                                                            color: zoomPillMouse.containsMouse ? modelData.color : Qt.rgba(1, 1, 1, 0.08)
                                                            border.color: modelData.color; border.width: 1

                                                            Text {
                                                                id: zoomPillText
                                                                anchors.centerIn: parent
                                                                text: (root.canvasIsZoomFocused && root.canvasFocusedNodeIndex === index) ? "FOCUSED" : "ZOOM FOCUS"
                                                                font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(7.5); font.weight: Font.Bold
                                                                color: zoomPillMouse.containsMouse ? "#000000" : modelData.color
                                                            }

                                                            MouseArea {
                                                                id: zoomPillMouse
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: {
                                                                    if (root.canvasIsZoomFocused && root.canvasFocusedNodeIndex === index) {
                                                                        root.zoomToCanvasOverview()
                                                                    } else {
                                                                        root.zoomToCanvasNode(index)
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }

                                            // Drag MouseArea: Drag tile across the blueprint
                                            MouseArea {
                                                id: tileMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                                drag.target: tileDelegate
                                                drag.axis: Drag.XAndYAxis

                                                onPositionChanged: {
                                                    if (drag.active) {
                                                        // Calculate coordinate relative to canvas center
                                                        var relX = (tileDelegate.x + (tileDelegate.width / 2)) - (canvasCamera.width / 2)
                                                        var relY = (tileDelegate.y + (tileDelegate.height / 2)) - (canvasCamera.height / 2)

                                                        if (root.canvasGridSnap) {
                                                            relX = Math.round(relX / 32) * 32
                                                            relY = Math.round(relY / 32) * 32
                                                        }

                                                        var list = root.canvasNodes.slice()
                                                        list[index].x = relX
                                                        list[index].y = relY
                                                        root.canvasNodes = list
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // ── Spatial Canvas Floating HUD Controls (Bottom-Right) ──
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.right: parent.right
                                    anchors.margins: CarbonCore.theme.px(16)
                                    height: CarbonCore.theme.px(34)
                                    width: hudRow.implicitWidth + CarbonCore.theme.px(24)
                                    radius: CarbonCore.theme.px(17)
                                    color: Qt.rgba(7/255, 16/255, 24/255, 0.90)
                                    border.color: Qt.rgba(42/255, 110/255, 150/255, 0.60)
                                    border.width: 1
                                    z: 30

                                    RowLayout {
                                        id: hudRow
                                        anchors.centerIn: parent
                                        spacing: CarbonCore.theme.px(12)

                                        Text {
                                            text: root.canvasIsZoomFocused
                                                  ? "FOCUSED: " + root.canvasNodes[root.canvasFocusedNodeIndex].name
                                                  : "5-NODE OVERVIEW"
                                            font.family: CarbonCore.theme.fontMono
                                            font.pixelSize: CarbonCore.theme.fontPx(9.5)
                                            font.weight: Font.Bold
                                            color: CarbonCore.theme.primary
                                        }

                                        Rectangle { Layout.preferredHeight: 14; Layout.preferredWidth: 1; color: Qt.rgba(1, 1, 1, 0.15) }

                                        // Zoom Out / Overview Action
                                        Rectangle {
                                            Layout.preferredHeight: CarbonCore.theme.px(22); Layout.preferredWidth: CarbonCore.theme.px(76); radius: CarbonCore.theme.px(11)
                                            color: overMouse.containsMouse ? CarbonCore.theme.primary : Qt.rgba(CarbonCore.theme.primary.r, CarbonCore.theme.primary.g, CarbonCore.theme.primary.b, 0.18)
                                            border.color: CarbonCore.theme.primary; border.width: 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: root.canvasIsZoomFocused ? "OVERVIEW" : "ZOOM (0,0)"
                                                font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(8); font.weight: Font.Bold
                                                color: overMouse.containsMouse ? "#000" : CarbonCore.theme.primary
                                            }
                                            MouseArea {
                                                id: overMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (root.canvasIsZoomFocused) root.zoomToCanvasOverview()
                                                    else root.zoomToCanvasNode(0)
                                                }
                                            }
                                        }

                                        // Reset Positions Action
                                        Rectangle {
                                            Layout.preferredHeight: CarbonCore.theme.px(22); Layout.preferredWidth: CarbonCore.theme.px(64); radius: CarbonCore.theme.px(11)
                                            color: resMouse.containsMouse ? Qt.rgba(255, 255, 255, 0.20) : Qt.rgba(255, 255, 255, 0.08)
                                            border.color: Qt.rgba(255, 255, 255, 0.20); border.width: 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: "RESET"
                                                font.family: CarbonCore.theme.fontMono; font.pixelSize: CarbonCore.theme.fontPx(8); font.weight: Font.Bold
                                                color: "#FFFFFF"
                                            }
                                            MouseArea {
                                                id: resMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                                onClicked: root.resetCanvasNodes()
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
}
