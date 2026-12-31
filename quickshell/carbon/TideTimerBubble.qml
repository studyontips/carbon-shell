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
    id: bubbleHost
    anchors.fill: parent
    property var ownerRoot: null
    property var ownerIsland: null
    property var mainCapsule: null
    readonly property alias bubbleX: timerBubble.x
    readonly property alias bubbleY: timerBubble.y
    readonly property alias bubbleWidth: timerBubble.width
    readonly property alias bubbleHeight: timerBubble.height
    readonly property alias bubbleVisible: timerBubble.visible
    signal unloaded()

    function syncInitialShow() {
        if (ownerIsland && ownerIsland.timerBubbleWanted && !timerBubble.mounted) {
            timerBubble.mounted = true;
            timerBubbleShowAnimation.restart();
        }
    }
    onOwnerIslandChanged: syncInitialShow()
    Component.onCompleted: syncInitialShow()

    Item {
        id: timerBubble

        property bool mounted: false
        property real reveal: 0
        readonly property int bubbleSize: 34
        readonly property real hiddenX: bubbleHost.mainCapsule ? (bubbleHost.mainCapsule.x + bubbleHost.mainCapsule.width - width * 0.62) : 0
        readonly property real shownX: bubbleHost.mainCapsule ? (bubbleHost.mainCapsule.x + bubbleHost.mainCapsule.width + 8) : 0
        readonly property real centerY: bubbleHost.mainCapsule ? (bubbleHost.mainCapsule.y + bubbleHost.mainCapsule.height / 2 - height / 2) : 0

        width: bubbleSize
        height: bubbleSize
        x: hiddenX + (shownX - hiddenX) * reveal
        y: centerY + (1 - reveal) * 10
        z: 6
        visible: mounted
        opacity: reveal * (bubbleHost.ownerRoot ? bubbleHost.ownerRoot.autoHideProgress : 1)
        scale: (0.55 + reveal * 0.45) * (0.96 + (bubbleHost.ownerRoot ? bubbleHost.ownerRoot.autoHideProgress : 1) * 0.04) * (1 + (bubbleHost.ownerIsland ? bubbleHost.ownerIsland.timerCompletionPulse : 0) * 0.12)
        transformOrigin: Item.Center

        Connections {
            target: bubbleHost.ownerIsland

            function onTimerBubbleWantedChanged() {
                timerBubbleShowAnimation.stop();
                timerBubbleHideAnimation.stop();

                if (bubbleHost.ownerIsland.timerBubbleWanted) {
                    timerBubble.mounted = true;
                    timerBubbleShowAnimation.restart();
                } else {
                    timerBubbleHideAnimation.restart();
                }
            }

            function onTimerProgressChanged() {
                timerBubbleRing.requestPaint();
            }

            function onTimerRemainingSecondsChanged() {
                timerBubbleRing.requestPaint();
            }

            function onTimerTotalSecondsChanged() {
                timerBubbleRing.requestPaint();
            }

            function onTimerCompletionAnimatingChanged() {
                timerBubbleRing.requestPaint();
            }

            function onTimerCompletionFlashChanged() {
                timerBubbleRing.requestPaint();
            }
        }

        NumberAnimation {
            id: timerBubbleShowAnimation

            target: timerBubble
            property: "reveal"
            from: timerBubble.reveal
            to: 1
            duration: 360
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: timerBubbleHideAnimation

            target: timerBubble
            property: "reveal"
            from: timerBubble.reveal
            to: 0
            duration: 280
            easing.type: Easing.InCubic
            onStopped: {
                if ((!bubbleHost.ownerIsland || !bubbleHost.ownerIsland.timerBubbleWanted) && timerBubble.reveal <= 0.001) {
                    timerBubble.mounted = false;
                    bubbleHost.unloaded();
                }
            }
        }

        SequentialAnimation {
            id: timerBubbleCompletionAnimation

            running: bubbleHost.ownerIsland ? bubbleHost.ownerIsland.timerCompletionAnimating : false

            onStarted: {
                timerBubbleShowAnimation.stop();
                timerBubbleHideAnimation.stop();
                timerBubble.mounted = true;
                timerBubble.reveal = 1;
            }

            onStopped: {
                if (bubbleHost.ownerIsland.timerCompletionAnimating)
                    bubbleHost.ownerIsland.timerCompletionAnimating = false;
                bubbleHost.ownerIsland.timerCompletionPulse = 0;
                bubbleHost.ownerIsland.timerCompletionFlash = 0;
                timerBubbleRing.requestPaint();
            }

            ParallelAnimation {
                NumberAnimation {
                    target: bubbleHost.ownerIsland
                    property: "timerCompletionPulse"
                    from: 0
                    to: 1
                    duration: 140
                    easing.type: Easing.OutCubic
                }

                NumberAnimation {
                    target: bubbleHost.ownerIsland
                    property: "timerCompletionFlash"
                    from: 0
                    to: 1
                    duration: 140
                    easing.type: Easing.OutCubic
                }
            }

            ParallelAnimation {
                NumberAnimation {
                    target: bubbleHost.ownerIsland
                    property: "timerCompletionPulse"
                    from: 1
                    to: 0
                    duration: 380
                    easing.type: Easing.OutCubic
                }

                NumberAnimation {
                    target: bubbleHost.ownerIsland
                    property: "timerCompletionFlash"
                    from: 1
                    to: 0
                    duration: 380
                    easing.type: Easing.InOutQuad
                }
            }

            PauseAnimation {
                duration: 380
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: width / 2
            color: CarbonCore.styleTokens.black
        }

        Canvas {
            id: timerBubbleRing

            anchors.fill: parent
            anchors.margins: 1

            Component.onCompleted: requestPaint()
            onVisibleChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                const centerX = width / 2;
                const centerY = height / 2;
                if (!bubbleHost.ownerIsland) return;
                const completionActive = bubbleHost.ownerIsland.timerCompletionAnimating;
                const flash = Math.max(0, Math.min(1, bubbleHost.ownerIsland.timerCompletionFlash));
                const lineWidth = completionActive ? 3 + flash : 3;
                const radius = Math.min(width, height) / 2 - lineWidth / 2;
                const progress = Math.max(0, Math.min(1, bubbleHost.ownerIsland.timerProgress));
                const startAngle = -Math.PI / 2;
                const endAngle = startAngle - Math.PI * 2 * progress;

                ctx.clearRect(0, 0, width, height);
                ctx.lineCap = "round";
                ctx.lineWidth = lineWidth;

                ctx.beginPath();
                ctx.strokeStyle = "#303036";
                ctx.arc(centerX, centerY, radius, 0, Math.PI * 2);
                ctx.stroke();

                if (completionActive) {
                    if (flash > 0) {
                        ctx.beginPath();
                        ctx.lineWidth = lineWidth + 1.5;
                        ctx.strokeStyle = "rgba(255, 204, 0, " + (0.18 * flash) + ")";
                        ctx.arc(centerX, centerY, radius, 0, Math.PI * 2);
                        ctx.stroke();
                    }

                    ctx.beginPath();
                    ctx.lineWidth = lineWidth;
                    ctx.strokeStyle = "rgba(255, 204, 0, " + (0.72 + 0.28 * flash) + ")";
                    ctx.arc(centerX, centerY, radius, 0, Math.PI * 2);
                    ctx.stroke();
                } else if (progress > 0) {
                    ctx.beginPath();
                    ctx.strokeStyle = "#ffcc00";
                    ctx.arc(centerX, centerY, radius, startAngle, endAngle, true);
                    ctx.stroke();
                }
            }
        }

        Text {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -1
            text: "󰔛"
            color: "white"
            font.pixelSize: bubbleHost.ownerRoot ? (bubbleHost.ownerRoot.iconFontSize - 1) : 13
            font.family: bubbleHost.ownerRoot ? bubbleHost.ownerRoot.iconFontFamily : "Material Symbols Rounded"
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        MouseArea {
            anchors.fill: parent
            enabled: timerBubble.mounted && bubbleHost.ownerRoot && bubbleHost.ownerRoot.autoHideProgress > 0.5
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: {
                if (bubbleHost.ownerRoot.autoHideEnabled) {
                    bubbleHost.ownerRoot.autoHidePointerInside = true;
                    bubbleHost.ownerRoot.showAutoHiddenIsland();
                }
            }
            onExited: {
                if (bubbleHost.ownerRoot.autoHideEnabled) {
                    bubbleHost.ownerRoot.autoHidePointerInside = false;
                    bubbleHost.ownerRoot.scheduleAutoHide();
                }
            }
            onClicked: bubbleHost.ownerIsland.showExpandedTimerPage()
        }
    }
}
