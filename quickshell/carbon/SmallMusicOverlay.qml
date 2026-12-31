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
 * SmallMusicOverlay: Modern OneUI / Android 13/14 styled floating media overlay.
 * Features:
 *  - Output device badge / Spotify header
 *  - Album art background blur + rounded album thumbnail
 *  - Track title & artist typography
 *  - Animated wavy visualizer & interactive progress scrubber
 *  - 5-button transport controls (Shuffle, Prev, Play/Pause, Next, Loop)
 */
Item {
    id: root

    implicitWidth: 340
    implicitHeight: 180
    width: 340
    height: 180
    clip: true

    signal closeRequested()

    readonly property var activePlayer: CarbonCore.lyricsService.activePlayer
    readonly property bool isPlaying: CarbonCore.lyricsService.isPlaying
    readonly property bool hasTrack: CarbonCore.lyricsService.hasTrack
    readonly property real currentPosition: CarbonCore.lyricsService.currentPosition
    readonly property real totalLength: CarbonCore.lyricsService.totalLength

    property bool open: true
    property bool attachedBottom: false
    property bool animatingOut: false
    onOpenChanged: {
        if (!open) {
            animatingOut = true
            animatingOutTimer.restart()
        } else {
            animatingOut = false
            animatingOutTimer.stop()
        }
    }
    Timer {
        id: animatingOutTimer
        interval: 200
        onTriggered: root.animatingOut = false
    }

    readonly property string deviceName: {
        if (Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.description && Pipewire.defaultAudioSink.description.length > 0) {
            return Pipewire.defaultAudioSink.description
        }
        if (activePlayer && activePlayer.identity && activePlayer.identity.length > 0) {
            return activePlayer.identity
        }
        return "Audio Output"
    }

    readonly property bool isSpotify: activePlayer && activePlayer.identity && activePlayer.identity.toLowerCase().includes("spotify")

    Item {
        id: bgCard
        width: parent.width
        height: parent.height

        /* Swallow clicks on the popup card background so they don't dismiss the window */
        MouseArea {
            anchors.fill: parent
            z: -1
            onClicked: {}
        }

        Shape {
            id: cardBgShape
            anchors.fill: parent
            layer.enabled: false
            preferredRendererType: Shape.GeometryRenderer

            // 1. Fill background (Seamlessly attached: square top, rounded bottom)
            ShapePath {
                fillColor: Qt.rgba(CarbonCore.theme.bg.r, CarbonCore.theme.bg.g, CarbonCore.theme.bg.b, CarbonCore.theme.shellOpacity)
                strokeColor: "transparent"
                strokeWidth: 0
                startX: 0; startY: 0
                PathLine { x: bgCard.width; y: 0 }
                PathLine { x: bgCard.width; y: bgCard.height - 20 }
                PathArc { x: bgCard.width - 20; y: bgCard.height; radiusX: 20; radiusY: 20 }
                PathLine { x: 20; y: bgCard.height }
                PathArc { x: 0; y: bgCard.height - 20; radiusX: 20; radiusY: 20 }
                PathLine { x: 0; y: 0 }
            }

            // 2. Continuous stroke (Right, Bottom, Left - NO stroke on top edge to blend seamlessly into the bar)
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.open ? Qt.rgba(CarbonCore.theme.accentLit.r, CarbonCore.theme.accentLit.g, CarbonCore.theme.accentLit.b, 0.45) : CarbonCore.theme.outline
                strokeWidth: 1
                startX: bgCard.width; startY: 0
                PathLine { x: bgCard.width; y: bgCard.height - 20 }
                PathArc { x: bgCard.width - 20; y: bgCard.height; radiusX: 20; radiusY: 20 }
                PathLine { x: 20; y: bgCard.height }
                PathArc { x: 0; y: bgCard.height - 20; radiusX: 20; radiusY: 20 }
                PathLine { x: 0; y: 0 }
            }
        }

        opacity: root.open ? 1.0 : 0.0
        y: root.open ? 0 : (!root.attachedBottom ? -height : height)

        Behavior on opacity {
            NumberAnimation {
                duration: root.open ? 180 : 140
                easing.bezierCurve: CarbonCore.theme.animCurves.expressiveDefaultEffects
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: root.open ? 240 : 160
                easing.bezierCurve: root.open ? CarbonCore.theme.animCurves.expressiveDefaultSpatial : CarbonCore.theme.animCurves.standardAccel
            }
        }

        /* ── Subtle blurred/dimmed album art ambient background ───────── */
        Image {
            anchors.fill: parent
            source: CarbonCore.lyricsService.artUrl
            sourceSize: Qt.size(280, 200)
            fillMode: Image.PreserveAspectCrop
            opacity: 0.14
            visible: status === Image.Ready && source != ""
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 6

            /* ── 1. Top Header Row: Device / App Badge + Close Button ── */
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // App / Device Icon
                    Text {
                        text: "music_note"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 14
                        color: CarbonCore.theme.accentLit
                    }

                    // Device Name (e.g. boAt Rockerz 400 / Galaxy Buds2 Pro)
                    Text {
                        Layout.fillWidth: true
                        text: root.deviceName
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(10)
                        font.weight: Font.DemiBold
                        color: Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.78)
                        elide: Text.ElideRight
                    }
                }

                // Close Button
                Rectangle {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: 10
                    color: closeArea.containsMouse ? Qt.rgba(1, 0.3, 0.3, 0.28) : Qt.rgba(1, 1, 1, 0.08)

                    Text {
                        anchors.centerIn: parent
                        text: "close"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 14
                        color: closeArea.containsMouse ? "#ff5555" : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.65)
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.closeRequested()
                    }
                }
            }

            /* ── 2. Middle Row: Track Title & Artist + Album Art Thumbnail ── */
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: root.hasTrack ? CarbonCore.lyricsService.trackTitle : "No Media Playing"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(13)
                        font.weight: Font.Bold
                        color: CarbonCore.theme.fg
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.hasTrack ? (CarbonCore.lyricsService.trackArtist || "Unknown Artist") : "Waiting for playback..."
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(10)
                        font.weight: Font.Normal
                        color: CarbonCore.theme.accent
                        elide: Text.ElideRight
                    }
                }

                // Album Art Thumbnail
                Rectangle {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 42
                    radius: 9
                    color: Qt.rgba(0.12, 0.14, 0.18, 0.9)
                    border.color: Qt.rgba(CarbonCore.theme.accentLit.r, CarbonCore.theme.accentLit.g, CarbonCore.theme.accentLit.b, 0.35)
                    border.width: 1
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: CarbonCore.lyricsService.artUrl
                        sourceSize: Qt.size(84, 84)
                        fillMode: Image.PreserveAspectCrop
                        visible: status === Image.Ready && source != ""
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "music_note"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 18
                        color: root.isPlaying ? CarbonCore.theme.accentLit : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.45)
                        visible: !CarbonCore.lyricsService.artUrl || CarbonCore.lyricsService.artUrl === ""
                    }
                }
            }

            /* ── 3. Animated Wavy Visualizer & Interactive Progress Bar ─ */
            RichWidgets.WavySeekBar {
                Layout.fillWidth: true
                waveHeight: 16
                barHeight: 8
                timeLabelSize: 8
                accentColor: CarbonCore.theme.accent
                accentLitColor: CarbonCore.theme.accentLit
            }

            /* ── 4. Transport Controls Row (Shuffle, Prev, Play/Pause, Next, Loop) ── */
            RowLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignHCenter

                Item { Layout.fillWidth: true }

                // Shuffle
                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 13
                    color: shufArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "shuffle"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 14
                        color: shufArea.containsMouse ? CarbonCore.theme.accentLit : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.65)
                    }

                    MouseArea {
                        id: shufArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["playerctl", "shuffle", "Toggle"])
                    }
                }

                Item { Layout.preferredWidth: 8 }

                // Previous
                Rectangle {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    radius: 14
                    color: prevArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "skip_previous"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 18
                        color: prevArea.containsMouse ? CarbonCore.theme.accentLit : CarbonCore.theme.fg
                    }

                    MouseArea {
                        id: prevArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: CarbonCore.lyricsService.skipPrevious()
                    }
                }

                Item { Layout.preferredWidth: 8 }

                // Play / Pause (Accent filled circle)
                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: 17
                    color: playArea.containsMouse ? CarbonCore.theme.accentLit : CarbonCore.theme.accent
                    border.color: CarbonCore.theme.accentLit
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: root.isPlaying ? "pause" : "play_arrow"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 18
                        color: CarbonCore.theme.isDark ? "#121118" : "#ffffff"
                    }

                    MouseArea {
                        id: playArea
                        anchors.fill: parent
                        hoverEnabled: true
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
                    color: nextArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "skip_next"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 18
                        color: nextArea.containsMouse ? CarbonCore.theme.accentLit : CarbonCore.theme.fg
                    }

                    MouseArea {
                        id: nextArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: CarbonCore.lyricsService.skipNext()
                    }
                }

                Item { Layout.preferredWidth: 8 }

                // Loop / Repeat
                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 13
                    color: loopArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "repeat"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: 14
                        color: loopArea.containsMouse ? CarbonCore.theme.accentLit : Qt.rgba(CarbonCore.theme.fg.r, CarbonCore.theme.fg.g, CarbonCore.theme.fg.b, 0.65)
                    }

                    MouseArea {
                        id: loopArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["playerctl", "loop", "Track"])
                    }
                }

                Item { Layout.fillWidth: true }
            }
        }
    }
}
