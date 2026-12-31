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

QtObject {


    // === components/MonolineIcon.qml ===
    component MonolineIcon: Item {
        id: root

        property string name: ""
        property color strokeColor: "#ffffff"
        property real strokeWidth: 1.75
        property real size: 24

        width: size
        height: size

        readonly property string pathData: CarbonCore.monolinePaths.getPath(root.name)

        Shape {
            id: shape
            width: 24
            height: 24
            anchors.centerIn: parent
            scale: root.width / 24.0
            preferredRendererType: Shape.GeometryRenderer
            visible: root.pathData.length > 0

            ShapePath {
                strokeColor: root.strokeColor
                strokeWidth: root.strokeWidth
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg {
                    path: root.pathData
                }
            }
        }
    }
    // === components/CarbonLogoIcon.qml ===
    /**
     * CarbonLogoIcon:
     * Crisp, scalable vector brand mark icon for Carbon Shell.
     * Renders the clean luminous nucleus and dual-vortex spiral arms.
     */
    component CarbonLogoIcon: Item {
        id: root

        implicitWidth: CarbonCore.theme.px(18)
        implicitHeight: CarbonCore.theme.px(18)

        property color color: CarbonCore.theme.accent
        property color twinColor: root.color
        property real twinOpacity: 0.45
        property bool spinning: false
        property real customRotation: 0

        Behavior on color { ColorAnimation { duration: 150 } }

        Item {
            id: container
            width: 200
            height: 200
            anchors.centerIn: parent
            scale: Math.min(root.width, root.height) / 116.0
            transformOrigin: Item.Center
            rotation: root.customRotation

            // 1. Soft Ambient Halo Disk
            Rectangle {
                anchors.centerIn: parent
                width: 64
                height: 64
                radius: 32
                color: root.color
                opacity: 0.15
                antialiasing: true
            }

            // 2. Central Nucleus Core
            Rectangle {
                anchors.centerIn: parent
                width: 44
                height: 44
                radius: 22
                color: root.color
                antialiasing: true
            }

            // 3. Spiral 2: Secondary Twin Swirl
            Shape {
                anchors.fill: parent
                antialiasing: true
                smooth: true
                preferredRendererType: Shape.GeometryRenderer
                opacity: root.twinOpacity

                ShapePath {
                    strokeColor: root.twinColor
                    strokeWidth: 12
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M100.0 138.0 L98.1 138.2 L96.2 138.3 L94.2 138.3 L92.3 138.2 L90.3 138.0 L88.4 137.7 L86.4 137.3 L84.5 136.8 L82.6 136.2 L80.7 135.5 L78.8 134.7 L76.9 133.8 L75.1 132.8 L73.3 131.8 L71.6 130.6 L69.9 129.3 L68.3 128.0 L66.8 126.5 L65.3 125.0 L63.9 123.3 L62.5 121.6 L61.2 119.9 L60.0 118.0 L59.0 116.1 L57.9 114.1 L57.0 112.1 L56.2 110.0 L55.5 107.8 L54.9 105.6 L54.4 103.4 L54.0 101.1 L53.8 98.8 L53.6 96.5 L53.6 94.2 L53.7 91.8 L53.9 89.5 L54.2 87.1 L54.6 84.8 L55.2 82.4 L55.9 80.1 L56.7 77.8 L57.6 75.5 L58.6 73.3 L59.8 71.1 L61.1 69.0 L62.5 66.9 L64.0 64.8 L65.6 62.9 L67.3 61.0 L69.1 59.2 L71.0 57.5 L73.0 55.9 L75.1 54.3 L77.3 52.9 L79.6 51.6 L81.9 50.3 L84.3 49.2 L86.8 48.3 L89.4 47.4 L92.0 46.6 L94.6 46.0 L97.3 45.6 L100.0 45.2 L102.7 45.0 L105.5 44.9 L108.3 45.0 L111.1 45.2 L113.9 45.5 L116.6 46.0 L119.4 46.7"
                    }
                }
            }

            // 4. Spiral 1: Primary Master Swirl
            Shape {
                anchors.fill: parent
                antialiasing: true
                smooth: true
                preferredRendererType: Shape.GeometryRenderer
                opacity: 1.0

                ShapePath {
                    strokeColor: root.color
                    strokeWidth: 14
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg {
                        path: "M100.0 62.0 L101.9 61.8 L103.8 61.7 L105.8 61.7 L107.7 61.8 L109.7 62.0 L111.6 62.3 L113.6 62.7 L115.5 63.2 L117.4 63.8 L119.3 64.5 L121.2 65.3 L123.1 66.2 L124.9 67.2 L126.7 68.2 L128.4 69.4 L130.1 70.7 L131.7 72.0 L133.2 73.5 L134.7 75.0 L136.1 76.7 L137.5 78.4 L138.8 80.1 L140.0 82.0 L141.0 83.9 L142.1 85.9 L143.0 87.9 L143.8 90.0 L144.5 92.2 L145.1 94.4 L145.6 96.6 L146.0 98.9 L146.2 101.2 L146.4 103.5 L146.4 105.8 L146.3 108.2 L146.1 110.5 L145.8 112.9 L145.4 115.2 L144.8 117.6 L144.1 119.9 L143.3 122.2 L142.4 124.5 L141.4 126.7 L140.2 128.9 L138.9 131.0 L137.5 133.1 L136.0 135.2 L134.4 137.1 L132.7 139.0 L130.9 140.8 L129.0 142.5 L127.0 144.1 L124.9 145.7 L122.7 147.1 L120.4 148.4 L118.1 149.7 L115.7 150.8 L113.2 151.7 L110.6 152.6 L108.0 153.4 L105.4 154.0 L102.7 154.4 L100.0 154.8 L97.3 155.0 L94.5 155.1 L91.7 155.0 L88.9 154.8 L86.1 154.5 L83.4 154.0 L80.6 153.3"
                    }
                }
            }
        }
    }
    // === components/CircularProgress.qml ===
    component CircularProgress: Item {
        id: root

        property real progress: 0.0
        property real thickness: 2
        property real radius: Math.min(width, height) / 2 - thickness
        property color baseColor: "#2AFFFFFF"
        property color lineColor: CarbonCore.theme.accent

        Canvas {
            id: canvas
            anchors.fill: parent
            antialiasing: true

            readonly property real centerX: width / 2
            readonly property real centerY: height / 2
            readonly property real startAngle: -Math.PI / 2
            readonly property real endAngle: startAngle + (2 * Math.PI * Math.max(0, Math.min(1, root.progress)))

            onEndAngleChanged: requestPaint()

            Connections {
                target: root
                function onProgressChanged() { canvas.requestPaint(); }
                function onBaseColorChanged() { canvas.requestPaint(); }
                function onLineColorChanged() { canvas.requestPaint(); }
            }

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();

                const cx = centerX;
                const cy = centerY;
                const r = Math.max(1, root.radius);

                ctx.lineWidth = root.thickness;
                ctx.lineCap = "round";

                // Base track
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, 2 * Math.PI, false);
                ctx.strokeStyle = root.baseColor;
                ctx.stroke();

                // Progress arc
                if (root.progress > 0.001) {
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, startAngle, endAngle, false);
                    ctx.strokeStyle = root.lineColor;
                    ctx.stroke();
                }
            }
        }
    }
    // === components/IconButton.qml ===
    /**
     * A single Nerd Font glyph in a fixed-size rounded chip with a hover tooltip.
     * Building block for the bar modules.
     */
    component IconButton: Item {
        id: root

        property string glyph: ""
        property string tip: ""
        property color color: CarbonCore.theme.fgDim
        property color hoverColor: CarbonCore.theme.fg
        property color bg: "transparent"
        property color hoverBg: CarbonCore.theme.bgHover
        property real size: CarbonCore.theme.iconSize
        property bool pointer: false
        property bool tooltipOn: true
        signal clicked(var mouse)
        signal wheel(var event)
        signal entered()
        signal exited()

        implicitWidth: size + 12
        implicitHeight: size + 12

        property string fontFamily: CarbonCore.theme.fontIcon

        Rectangle {
            id: chip
            anchors.fill: parent
            radius: (parent.width + parent.height) / 8
            color: root.bg
            Behavior on color { ColorAnimation { duration: CarbonCore.theme.motionDurationShort3 } }
        }

        Text {
            anchors.centerIn: parent
            text: root.glyph
            font.family: root.fontFamily
            font.pixelSize: root.size
            color: root.hover ? root.hoverColor : root.color
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            Behavior on color { ColorAnimation { duration: CarbonCore.theme.motionDurationShort3 } }
        }

        property bool hover: false

        scale: iconMouse.pressed ? 0.92 : (root.hover ? 1.08 : 1.0)
        Behavior on scale {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutBack
                easing.overshoot: 1.3
            }
        }

        MouseArea {
            id: iconMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: root.pointer ? Qt.PointingHandCursor : Qt.ArrowCursor
            onEntered: { root.hover = true; chip.color = root.hoverBg; root.entered(); }
            onExited: { root.hover = false; chip.color = root.bg; root.exited(); }
            onClicked: (mouse) => root.clicked(mouse)
            onWheel: (wheel) => root.wheel(wheel)
        }

        Tooltip {
            readonly property bool show: root.tooltipOn && root.hover && root.tip.length > 0
            text: root.tip
            anchors.bottom: parent.top
            anchors.bottomMargin: 4
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }
    // === components/MarqueeText.qml ===
    component MarqueeText: Item {
        id: root

        property string text: ""
        property string fontFamily: "JetBrainsMono Nerd Font"
        property int pixelSize: CarbonCore.theme.fontPx(13)
        property int fontWeight: Font.Medium
        property color textColor: CarbonCore.theme.fg
        property bool scrolling: true
        property real gap: 40
        property real speed: 28
        property int startDelay: 1500

        implicitWidth: primaryText.implicitWidth
        implicitHeight: primaryText.implicitHeight
        clip: true

        readonly property bool overflowing: root.width > 0 && primaryText.implicitWidth > root.width + 1
        readonly property bool animating: root.scrolling && root.overflowing

        Row {
            id: track
            spacing: root.gap

            Text {
                id: primaryText
                text: root.text
                font.family: root.fontFamily
                font.pixelSize: root.pixelSize
                font.weight: root.fontWeight
                color: root.textColor
                verticalAlignment: Text.AlignVCenter
                width: root.animating || root.width <= 0 ? implicitWidth : Math.min(implicitWidth, root.width)
                elide: root.animating ? Text.ElideNone : Text.ElideRight
            }

            Text {
                id: secondaryText
                text: root.text
                font.family: root.fontFamily
                font.pixelSize: root.pixelSize
                font.weight: root.fontWeight
                color: root.textColor
                verticalAlignment: Text.AlignVCenter
                width: implicitWidth
                visible: root.animating
            }
        }

        SequentialAnimation {
            id: scrollAnim
            running: root.animating
            loops: Animation.Infinite

            PauseAnimation { duration: root.startDelay }

            NumberAnimation {
                target: track
                property: "x"
                from: 0
                to: -(primaryText.implicitWidth + root.gap)
                duration: Math.max(1, (primaryText.implicitWidth + root.gap) / root.speed * 1000)
                easing.type: Easing.Linear
            }
        }

        onAnimatingChanged: {
            if (!root.animating) {
                scrollAnim.stop();
                track.x = 0;
            }
        }

        onTextChanged: {
            track.x = 0;
        }
    }
    // === components/Tooltip.qml ===
    /**
     * Minimal tooltip bubble. Parent it inside a MouseArea-tracked container and
     * set `visible` yourself (or attach to a hover signal).
     */
    component Tooltip: Rectangle {
        id: root

        default property alias content: contentRow.children

        property string text: ""
        property int maxWidth: 260
        property bool show: false

        readonly property real desiredW: Math.min(maxWidth, Math.max(contentText.implicitWidth + 20, contentRow.width > 0 ? contentRow.width + 24 : contentText.implicitWidth + 20))
        readonly property real desiredH: contentRow.height > 0 ? contentRow.height + 16 : contentText.implicitHeight + 16

        width: desiredW
        height: desiredH

        visible: show
        color: CarbonCore.theme.bgAlt
        border.color: CarbonCore.theme.outline
        border.width: 1
        radius: 8
        z: 100

        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: CarbonCore.motion.fast } }

        Text {
            id: contentText
            visible: root.text.length > 0 && contentRow.children.length === 0
            anchors.fill: parent
            anchors.margins: 8
            text: root.text
            color: CarbonCore.theme.fg
            font.family: CarbonCore.theme.font
            font.pixelSize: CarbonCore.theme.fontPx(11)
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 4
            visible: contentRow.children.length > 0
        }
    }
    // === components/NotchContainer.qml ===
    /**
     * Top-Attached Notch Container matching SaneAspect / Tide Island exact geometry:
     * - Native Rectangle body with clipped top corners and smooth convex bottom corners
     * - Native PathArc ear fillets curving outward seamlessly into the screen edge
     * - No fuzzy SVG approximations, no stroke outlines
     */
    component NotchContainer: Item {
        id: root

        property bool leftFillet: true
        property bool rightFillet: true
        property real filletRadius: Math.round(10 * (CarbonCore.theme && CarbonCore.theme.shellScale !== undefined ? CarbonCore.theme.shellScale : 1.0))
        property real bottomRadius: Math.round(14 * (CarbonCore.theme && CarbonCore.theme.shellScale !== undefined ? CarbonCore.theme.shellScale : 1.0))
        property real contentSpacing: Math.round(7 * (CarbonCore.theme && CarbonCore.theme.shellScale !== undefined ? CarbonCore.theme.shellScale : 1.0))
        property real horizontalPadding: Math.round(12 * (CarbonCore.theme && CarbonCore.theme.shellScale !== undefined ? CarbonCore.theme.shellScale : 1.0))
        property real earWidth: 0

        default property alias content: contentRow.data
        readonly property real contentImplicitWidth: contentRow.implicitWidth

        implicitHeight: (root.dragActive || root.isUploading)
            ? Math.round(48 * (CarbonCore.theme && CarbonCore.theme.shellScale !== undefined ? CarbonCore.theme.shellScale : 1.0))
            : Math.round(34 * (CarbonCore.theme && CarbonCore.theme.shellScale !== undefined ? CarbonCore.theme.shellScale : 1.0))
        implicitWidth: Math.max(70, contentRow.implicitWidth 
                       + (leftFillet ? filletRadius : 0) 
                       + (rightFillet ? filletRadius : 0) 
                       + (horizontalPadding * 2))
        width: implicitWidth

        Behavior on width {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }
        height: implicitHeight
        Behavior on height {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }

        property var uploadHosts: ["Buzzheavier", "x0.at", "kappa.lol"]
        property int currentHostIndex: 0

        property bool attachedBottom: false
        property bool hasAttachedPopup: false
        property real notchOpacity: 0.96

        readonly property color defaultBorderColor: "transparent"
        property color borderColor: defaultBorderColor
        property bool dragActive: false
        property bool isUploading: false

        readonly property string dropEngineBin: {
            var envPath = Quickshell.env("CARBON_DROP_ENGINE")
            if (envPath && envPath.length > 0) return envPath
            var home = Quickshell.env("HOME") || ""
            if (home.length > 0) {
                return home + "/.local/bin/carbon-drop-engine"
            }
            return "carbon-drop-engine"
        }

        // SaneAspect deep dark OLED notch surface
        readonly property color notchBgColor: CarbonCore.theme.isDark 
            ? Qt.rgba(0.04, 0.04, 0.06, root.notchOpacity) 
            : Qt.rgba(CarbonCore.theme.bg.r, CarbonCore.theme.bg.g, CarbonCore.theme.bg.b, root.notchOpacity)

        // 1. Central Body: Clipped to hide top rounded corners, showing bottom convex corners
        Item {
            id: bodyClip
            clip: true
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: (root.leftFillet && root.filletRadius > 0) ? root.filletRadius : 0
            anchors.rightMargin: (root.rightFillet && root.filletRadius > 0) ? root.filletRadius : 0

            Rectangle {
                id: notchBackground
                anchors.left: parent.left
                anchors.leftMargin: (!root.leftFillet && root.rightFillet) ? -root.bottomRadius : 0
                anchors.right: parent.right
                anchors.rightMargin: (!root.rightFillet && root.leftFillet) ? -root.bottomRadius : 0
                y: root.attachedBottom ? 0 : -root.bottomRadius
                height: parent.height + root.bottomRadius
                radius: root.bottomRadius
                color: root.notchBgColor
                border.width: (root.dragActive || root.isUploading) ? 2 : 0
                border.color: (root.dragActive || root.isUploading) ? (root.isUploading ? "#f5b86e" : "#8ee8a8") : "transparent"

                Behavior on border.width {
                    NumberAnimation {
                        duration: 150
                        easing.type: Easing.OutQuad
                    }
                }

                Behavior on border.color {
                    ColorAnimation {
                        duration: 200
                        easing.type: Easing.OutQuad
                    }
                }

                MouseArea {
                    id: notchWheelMouseArea
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: (wheel) => {
                        if (wheel.angleDelta.y > 0) {
                            root.currentHostIndex = (root.currentHostIndex + 1) % root.uploadHosts.length;
                        } else {
                            root.currentHostIndex = (root.currentHostIndex - 1 + root.uploadHosts.length) % root.uploadHosts.length;
                        }
                        notchText.text = "API: " + root.uploadHosts[root.currentHostIndex].toUpperCase();
                        hostTextResetTimer.restart();
                    }
                }
            }
        }

        // 2. Left Ear Fillet (SaneAspect exact PathArc geometry)
        Shape {
            id: leftEar
            visible: root.leftFillet && root.filletRadius > 0
            x: 0
            y: root.attachedBottom ? (root.height - root.filletRadius) : 0
            width: root.filletRadius
            height: root.filletRadius
            preferredRendererType: Shape.GeometryRenderer
            antialiasing: true
            asynchronous: false

            ShapePath {
                fillColor: root.notchBgColor
                strokeColor: "transparent"
                strokeWidth: 0
                startX: 0
                startY: root.attachedBottom ? leftEar.height : 0
                PathLine { x: leftEar.width; y: root.attachedBottom ? leftEar.height : 0 }
                PathLine { x: leftEar.width; y: root.attachedBottom ? 0 : leftEar.height }
                PathArc {
                    x: 0
                    y: root.attachedBottom ? leftEar.height : 0
                    radiusX: leftEar.width
                    radiusY: leftEar.height
                    direction: root.attachedBottom ? PathArc.Clockwise : PathArc.Counterclockwise
                }
            }
        }

        // 3. Right Ear Fillet (SaneAspect exact PathArc geometry)
        Shape {
            id: rightEar
            visible: root.rightFillet && root.filletRadius > 0
            x: root.width - root.filletRadius
            y: root.attachedBottom ? (root.height - root.filletRadius) : 0
            width: root.filletRadius
            height: root.filletRadius
            preferredRendererType: Shape.GeometryRenderer
            antialiasing: true
            asynchronous: false

            ShapePath {
                fillColor: root.notchBgColor
                strokeColor: "transparent"
                strokeWidth: 0
                startX: 0
                startY: root.attachedBottom ? 0 : rightEar.height
                PathLine { x: 0; y: root.attachedBottom ? rightEar.height : 0 }
                PathLine { x: rightEar.width; y: root.attachedBottom ? rightEar.height : 0 }
                PathArc {
                    x: 0
                    y: root.attachedBottom ? 0 : rightEar.height
                    radiusX: rightEar.width
                    radiusY: rightEar.height
                    direction: root.attachedBottom ? PathArc.Clockwise : PathArc.Counterclockwise
                }
            }
        }

        property bool isPlaying: false
        property string trackTitle: ""
        property alias mouseArea: notchWheelMouseArea

        Timer {
            id: hostTextResetTimer
            interval: 1500
            onTriggered: notchText.text = "" // Revert to default text
        }

        Text {
            id: notchText
            anchors.centerIn: parent
            z: 95
            visible: text.length > 0
            text: ""
            color: (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.accentLit) ? CarbonCore.theme.accentLit : "#8ee8a8"
            font.family: (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.fontMono) ? CarbonCore.theme.fontMono : "JetBrainsMono Nerd Font"
            font.pixelSize: (typeof CarbonCore.theme !== "undefined" && CarbonCore.theme.fontPx) ? CarbonCore.theme.fontPx(11) : 11
            font.bold: true
        }

        Row {
            id: contentRow
            z: 1
            opacity: notchText.text.length > 0 ? 0.0 : 1.0
            visible: opacity > 0.01
            Behavior on opacity {
                NumberAnimation { duration: 150 }
            }
            height: root.hasAttachedPopup ? root.implicitHeight : root.height
            anchors.verticalCenter: root.hasAttachedPopup ? undefined : parent.verticalCenter
            anchors.top: root.hasAttachedPopup && !root.attachedBottom ? parent.top : undefined
            anchors.bottom: root.hasAttachedPopup && root.attachedBottom ? parent.bottom : undefined
            anchors.left: (!root.rightFillet && root.leftFillet) ? undefined : ((root.leftFillet && root.rightFillet) ? undefined : parent.left)
            anchors.leftMargin: (!root.rightFillet && root.leftFillet) ? undefined : ((root.leftFillet && root.rightFillet) ? undefined : ((root.leftFillet ? root.filletRadius : 0) + root.horizontalPadding))
            anchors.right: (!root.rightFillet && root.leftFillet) ? parent.right : undefined
            anchors.rightMargin: (!root.rightFillet && root.leftFillet) ? root.horizontalPadding : undefined
            anchors.horizontalCenter: (root.leftFillet && root.rightFillet) ? parent.horizontalCenter : undefined
            spacing: root.contentSpacing
        }

        Process {
            id: uploadProcess
            running: false
            command: []
            stdout: StdioCollector {
                id: uploadStdout
                waitForEnd: true
            }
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
                        if (l.startsWith("http://") || l.startsWith("https://")) {
                            url = l;
                            break;
                        }
                    }
                } catch(e) {}

                if (url && url.length > 0) {
                    Quickshell.execDetached(["wl-copy", url]);
                    Quickshell.execDetached(["notify-send", "-a", "Carbon Drop", "File Uploaded", "Link copied to clipboard:\n" + url]);
                }

                root.isUploading = false;
            }
        }

        DropArea {
            id: notchDropArea
            anchors.fill: parent
            z: 99

            onEntered: (drag) => {
                if (drag.hasUrls) {
                    drag.accept(Qt.CopyAction);
                    root.dragActive = true;
                }
            }

            onPositionChanged: (drag) => {
                if (drag.hasUrls) {
                    drag.accept(Qt.CopyAction);
                }
            }

            onExited: {
                root.dragActive = false;
            }

            onDropped: (drop) => {
                root.dragActive = false;
                if (!drop.hasUrls || drop.urls.length === 0) return;
                drop.acceptProposedAction();

                let rawUrl = drop.urls[0].toString();
                let cleanPath = decodeURIComponent(rawUrl.replace(/^file:\/\//, ""));
                if (!cleanPath || cleanPath.length === 0) return;

                root.isUploading = true;

                let selectedHost = (root.uploadHosts && root.uploadHosts.length > root.currentHostIndex)
                    ? root.uploadHosts[root.currentHostIndex]
                    : "Buzzheavier";

                let engineCmd = [
                    root.dropEngineBin || (home ? (home + "/.local/bin/carbon-drop-engine") : "carbon-drop-engine"),
                    selectedHost,
                    cleanPath
                ];

                uploadProcess.command = engineCmd;
                uploadProcess.running = true;
            }
        }
    }
    // === components/TerminalStatusBadge.qml ===
    component TerminalStatusBadge: Item {
        id: root

        property bool checked: false
        property bool interactive: true
        signal clicked()

        implicitWidth: textLabel.implicitWidth + 12
        implicitHeight: 24

        Rectangle {
            id: bg
            anchors.fill: parent
            radius: 4
            color: {
                if (!root.interactive) return "transparent"
                if (mouseArea.pressed) return Qt.rgba(1, 1, 1, 0.10)
                if (mouseArea.containsMouse) return Qt.rgba(1, 1, 1, 0.05)
                return "transparent"
            }
            border.color: (root.interactive && mouseArea.containsMouse) ? Qt.rgba(1, 1, 1, 0.15) : "transparent"
            border.width: 1

            Behavior on color { ColorAnimation { duration: 120 } }
            Behavior on border.color { ColorAnimation { duration: 120 } }
        }

        Text {
            id: textLabel
            anchors.centerIn: parent
            text: root.checked ? "[ ◆ ON ]" : "[ ◇ OFF ]"
            font.family: CarbonCore.theme.fontMono
            font.pixelSize: CarbonCore.theme.fontPx(11)
            font.weight: Font.DemiBold
            color: root.checked ? CarbonCore.theme.primary : Qt.rgba(1, 1, 1, 0.45)

            Behavior on color { ColorAnimation { duration: 150 } }
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: root.interactive
            enabled: root.interactive
            cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                root.checked = !root.checked
                root.clicked()
            }
        }
    }
    // === modules/DynamicIslandPill.qml ===
    /**
     * DynamicIslandPill: Animated HUD content rendered inside the center pill or notch
     * when HudService is active (volume, brightness, track change, charging).
     */
    component DynamicIslandPill: Item {
        id: root

        implicitHeight: CarbonCore.theme.px(26)
        implicitWidth: mainRow.implicitWidth

        Row {
            id: mainRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: CarbonCore.theme.px(10)

            /* ── Volume & Brightness HUD ─────────────────────────────────── */
            Row {
                id: sliderHud
                spacing: CarbonCore.theme.px(8)
                anchors.verticalCenter: parent.verticalCenter
                visible: CarbonCore.hudService.mode === "volume" || CarbonCore.hudService.mode === "brightness"

                Text {
                    id: iconText
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: CarbonCore.theme.fontIcon
                    font.pixelSize: CarbonCore.theme.fontPx(15)
                    color: CarbonCore.hudService.muted ? CarbonCore.theme.error : CarbonCore.theme.accent
                    text: CarbonCore.hudService.icon
                }

                Rectangle {
                    id: trackBg
                    width: CarbonCore.theme.px(90)
                    height: CarbonCore.theme.px(5)
                    radius: CarbonCore.theme.px(2.5)
                    color: Qt.alpha(CarbonCore.theme.fg, 0.15)
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true

                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        radius: CarbonCore.theme.px(2.5)
                        width: Math.max(0, Math.min(parent.width, parent.width * (CarbonCore.hudService.muted ? 0 : CarbonCore.hudService.value)))

                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop {
                                position: 0.0
                                color: CarbonCore.hudService.muted ? CarbonCore.theme.error : CarbonCore.theme.accent
                            }
                            GradientStop {
                                position: 1.0
                                color: CarbonCore.hudService.muted ? CarbonCore.theme.error : Qt.tint(CarbonCore.theme.accent, "#FFFFFF")
                            }
                        }

                        Behavior on width {
                            NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(11)
                    font.weight: Font.Bold
                    color: CarbonCore.hudService.muted ? CarbonCore.theme.error : CarbonCore.theme.fg
                    text: CarbonCore.hudService.text
                }
            }

            /* ── Track Change HUD ─────────────────────────────────────────── */
            Row {
                id: trackHud
                spacing: CarbonCore.theme.px(8)
                anchors.verticalCenter: parent.verticalCenter
                visible: CarbonCore.hudService.mode === "track"

                Rectangle {
                    width: CarbonCore.theme.px(20)
                    height: CarbonCore.theme.px(20)
                    radius: CarbonCore.theme.px(10)
                    color: CarbonCore.theme.bgAlt
                    border.color: CarbonCore.theme.accent
                    border.width: 1
                    clip: true
                    anchors.verticalCenter: parent.verticalCenter

                    Image {
                        anchors.fill: parent
                        source: CarbonCore.hudService.artUrl
                        sourceSize: Qt.size(CarbonCore.theme.px(40), CarbonCore.theme.px(40))
                        visible: CarbonCore.hudService.artUrl.length > 0
                        fillMode: Image.PreserveAspectCrop
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: CarbonCore.hudService.artUrl.length === 0
                        text: "music_note"
                        font.family: CarbonCore.theme.fontIcon
                        font.pixelSize: CarbonCore.theme.fontPx(13)
                        color: CarbonCore.theme.accent
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Text {
                        text: "NOW PLAYING"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(7)
                        font.weight: Font.Bold
                        color: CarbonCore.theme.accent
                    }

                    Text {
                        text: CarbonCore.hudService.title
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(10)
                        font.weight: Font.Bold
                        color: CarbonCore.theme.fg
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, CarbonCore.theme.px(140))
                    }
                }
            }

            /* ── Battery / Power HUD ──────────────────────────────────────── */
            Row {
                id: batteryHud
                spacing: CarbonCore.theme.px(8)
                anchors.verticalCenter: parent.verticalCenter
                visible: CarbonCore.hudService.mode === "battery"

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: CarbonCore.theme.fontIcon
                    font.pixelSize: CarbonCore.theme.fontPx(15)
                    color: CarbonCore.theme.accent
                    text: CarbonCore.hudService.icon
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Text {
                        text: CarbonCore.hudService.title
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(9)
                        font.weight: Font.Bold
                        color: CarbonCore.theme.fg
                    }

                    Text {
                        text: CarbonCore.hudService.subText
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(8)
                        color: CarbonCore.theme.fgDim
                        visible: text.length > 0
                    }
                }
            }
        }
    }
    // === components/CenterClock.qml ===
    /**
     * CenterClock: Live center-island clock supporting 5 distinct visual designs:
     *   1. titan      - Titan 3D Pop (Titan One bold font with dual-tone raised effect)
     *   2. digital    - Cyber Digital (Orbitron glowing digital tech style)
     *   3. minimal    - Modern Minimal (Valley Sans clean geometric with accent dot)
     *   4. pill_badge - Pill Capsule (Contained capsule badge with JetBrainsMono)
     *   5. stacked    - Stacked Dual (Two-line vertical HH/MM compact aesthetic)
     */
    component CenterClock: Item {
        id: root

        property string clockStyle: "titan"
        property string clockFormat: "12"
        property bool showDate: true
        property string hourStr: "12"
        property string minStr: "00"

        implicitHeight: mainLayout.implicitHeight
        implicitWidth: mainLayout.implicitWidth

        function updateTime() {
            var now = new Date()
            if (root.clockFormat === "24") {
                var h24 = now.getHours()
                root.hourStr = (h24 < 10 ? "0" : "") + h24
            } else {
                var h12 = now.getHours() % 12 || 12
                root.hourStr = (h12 < 10 ? "0" : "") + h12
            }
            var m = now.getMinutes()
            root.minStr = (m < 10 ? "0" : "") + m
        }

        Timer {
            interval: 1000
            repeat: true
            running: true
            triggeredOnStart: true
            onTriggered: root.updateTime()
        }

        FileView {
            id: cfgFile
            path: (Quickshell.env("HOME") || "") + "/.config/hypr/carbon-clock-style.json"
            watchChanges: true
            blockLoading: true
            printErrors: false
            onLoaded: root.applyConfig(cfgFile.text())
            onFileChanged: reload()
        }

        function applyConfig(txt) {
            if (!txt) return
            try {
                var parsed = JSON.parse(txt)
                if (parsed && parsed.style) {
                    root.clockStyle = parsed.style
                }
                if (parsed && parsed.format) {
                    root.clockFormat = parsed.format
                }
                if (parsed && parsed.showDate !== undefined) {
                    root.showDate = Boolean(parsed.showDate)
                }
                root.updateTime()
            } catch (e) {}
        }

        Item {
            id: mainLayout
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            implicitWidth: loader.item ? loader.item.implicitWidth : 50
            implicitHeight: loader.item ? loader.item.implicitHeight : 24
            width: implicitWidth
            height: implicitHeight

            Loader {
                id: loader
                anchors.centerIn: parent
                sourceComponent: {
                    switch (root.clockStyle) {
                        case "stacked":      return compStacked
                        case "mono_glow":    return compMonoGlow
                        case "split_pill":   return compSplitPill
                        case "orbitron":
                        case "digital":      return compOrbitron
                        case "minimal_pill":
                        case "minimal":
                        case "valley":       return compMinimalPill
                        case "titan":
                        default:             return compTitan
                    }
                }
            }
        }

        /* ── 1. Titan 3D Pop Component ───────────────────────────────────── */
        Component {
            id: compTitan
            Row {
                spacing: CarbonCore.theme.px(2)

                Text {
                    text: root.hourStr
                    font.family: "Plus Jakarta Sans"
                    font.pixelSize: CarbonCore.theme.fontPx(14)
                    font.weight: Font.Bold
                    color: CarbonCore.theme.fg
                }

                Text {
                    text: ":"
                    font.family: "Plus Jakarta Sans"
                    font.pixelSize: CarbonCore.theme.fontPx(14)
                    font.weight: Font.Bold
                    color: CarbonCore.theme.accent
                }

                Text {
                    text: root.minStr
                    font.family: "Plus Jakarta Sans"
                    font.pixelSize: CarbonCore.theme.fontPx(14)
                    font.weight: Font.Bold
                    color: CarbonCore.theme.accent
                }
            }
        }

        /* ── 2. Stacked Dual (Enlarged & High-Impact) ────────────────────── */
        Component {
            id: compStacked
            Row {
                spacing: CarbonCore.theme.px(6)

                Rectangle {
                    width: Math.max(1, CarbonCore.theme.px(3))
                    height: CarbonCore.theme.px(22)
                    radius: CarbonCore.theme.px(1.5)
                    color: CarbonCore.theme.accent
                }

                Column {
                    spacing: -CarbonCore.theme.px(5)

                    Text {
                        text: root.hourStr
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(12)
                        font.weight: Font.Black
                        color: CarbonCore.theme.fg
                    }

                    Text {
                        text: root.minStr
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(12)
                        font.weight: Font.Black
                        color: CarbonCore.theme.accent
                    }
                }
            }
        }

        /* ── 3. Nordic Monospace (Precision JetBrainsMono with Breathing Glow Dot) ── */
        Component {
            id: compMonoGlow
            Row {
                spacing: CarbonCore.theme.px(5)

                Text {
                    text: root.hourStr
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(13)
                    font.weight: Font.Bold
                    color: CarbonCore.theme.fg
                }

                Rectangle {
                    width: CarbonCore.theme.px(4)
                    height: CarbonCore.theme.px(4)
                    radius: CarbonCore.theme.px(2)
                    anchors.verticalCenter: parent.verticalCenter
                    color: CarbonCore.theme.accentLit
                }

                Text {
                    text: root.minStr
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(13)
                    font.weight: Font.Bold
                    color: CarbonCore.theme.accentLit
                }
            }
        }

        /* ── 4. Split Glass Tiles (Tactile Dual Pill) ────────────────────── */
        Component {
            id: compSplitPill
            Row {
                spacing: CarbonCore.theme.px(5)

                Rectangle {
                    width: CarbonCore.theme.px(26)
                    height: CarbonCore.theme.px(22)
                    radius: CarbonCore.theme.px(6)
                    color: Qt.alpha(CarbonCore.theme.fg, 0.09)
                    border.color: Qt.alpha(CarbonCore.theme.accent, 0.35)
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: root.hourStr
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(12)
                        font.weight: Font.Bold
                        color: CarbonCore.theme.fg
                    }
                }

                Text {
                    text: ":"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(12)
                    font.weight: Font.Black
                    color: CarbonCore.theme.accent
                }

                Rectangle {
                    width: CarbonCore.theme.px(26)
                    height: CarbonCore.theme.px(22)
                    radius: CarbonCore.theme.px(6)
                    color: Qt.alpha(CarbonCore.theme.accent, 0.16)
                    border.color: CarbonCore.theme.accent
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: root.minStr
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(12)
                        font.weight: Font.Bold
                        color: CarbonCore.theme.accentLit
                    }
                }
            }
        }

        /* ── 5. Cyberpunk HUD Matrix (Telemetry Brackets) ─────────────────── */
        Component {
            id: compOrbitron
            Row {
                spacing: CarbonCore.theme.px(3)

                Text {
                    text: "["
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(13)
                    font.weight: Font.Bold
                    color: CarbonCore.theme.accent
                }

                Text {
                    text: root.hourStr
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(12)
                    font.weight: Font.Black
                    color: CarbonCore.theme.fg
                }

                Text {
                    text: ":"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(12)
                    font.weight: Font.Black
                    color: CarbonCore.theme.accent
                }

                Text {
                    text: root.minStr
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(12)
                    font.weight: Font.Black
                    color: CarbonCore.theme.fg
                }

                Text {
                    text: "]"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: CarbonCore.theme.fontPx(13)
                    font.weight: Font.Bold
                    color: CarbonCore.theme.accent
                }
            }
        }

        /* ── 6. Aero Pill Badge (Unified Frosted Glass Capsule) ───────────── */
        Component {
            id: compMinimalPill
            Rectangle {
                height: CarbonCore.theme.px(22)
                width: aeroRow.implicitWidth + CarbonCore.theme.px(16)
                implicitHeight: CarbonCore.theme.px(22)
                implicitWidth: width
                radius: CarbonCore.theme.px(11)
                color: Qt.alpha(CarbonCore.theme.fg, 0.08)
                border.color: Qt.alpha(CarbonCore.theme.accent, 0.4)
                border.width: 1

                Row {
                    id: aeroRow
                    anchors.centerIn: parent
                    spacing: CarbonCore.theme.px(2)

                    Text {
                        text: root.hourStr
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(12)
                        font.weight: Font.Bold
                        color: CarbonCore.theme.fg
                    }

                    Text {
                        text: ":"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(12)
                        font.weight: Font.Black
                        color: CarbonCore.theme.accent
                    }

                    Text {
                        text: root.minStr
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: CarbonCore.theme.fontPx(12)
                        font.weight: Font.Bold
                        color: CarbonCore.theme.accentLit
                    }
                }
            }
        }
    }
    // === modules/Workspaces.qml ===
    /**
     * Workspace moons for the bar. One moon glyph () per workspace, stacked
     * vertically; the moon on the active workspace glows in the accent, the rest
     * sit dimmed and neutral. Clicking a moon jumps to that workspace.
     */
    component Workspaces: Item {
        id: root

        property var range: []
        property string activeName: "0"
        property int hoverIndex: -1

        function getShapeForWs(wsId) {
            switch (wsId) {
                case 1: return MaterialShape.Clover4Leaf
                case 2: return MaterialShape.Sunny
                case 3: return MaterialShape.Flower
                case 4: return MaterialShape.Cookie12Sided
                case 5: return MaterialShape.Gem
                case 6: return MaterialShape.Diamond
                case 7: return MaterialShape.Cookie4Sided
                case 8: return MaterialShape.SoftBurst
                case 9: return MaterialShape.Boom
                case 10: return MaterialShape.Ghostish
                default: {
                    const extraShapes = [
                        MaterialShape.Slanted,
                        MaterialShape.Pentagon,
                        MaterialShape.ClamShell,
                        MaterialShape.PuffyDiamond,
                        MaterialShape.Arch
                    ]
                    return extraShapes[Math.abs(wsId - 11) % extraShapes.length]
                }
            }
        }

        implicitWidth: 42
        implicitHeight: (range.length ? range.length * 34 + 10 : 0) + 6

        property var knownIds: [1]

        function rebuild() {
            var out = [];
            for (var i = 0; i < root.knownIds.length; i++)
                if (out.indexOf(root.knownIds[i]) === -1)
                    out.push(root.knownIds[i]);
            var a = parseInt(root.activeName, 10);
            if (a >= 1 && out.indexOf(a) === -1)
                out.push(a);
            out.sort(function (x, y) { return x - y; });
            var changed = root.range.length !== out.length;
            if (!changed)
                for (var j = 0; j < out.length; j++)
                    if (out[j] !== root.range[j]) { changed = true; break; }
            if (changed)
                root.range = out;
        }

        Connections {
            target: Hyprland.focusedMonitor
            function onActiveWorkspaceChanged() {
                if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.activeWorkspace) {
                    root.activeName = String(Hyprland.focusedMonitor.activeWorkspace.id)
                    root.rebuild()
                }
            }
        }

        Connections {
            target: Hyprland
            function onRawEvent(name, data) {
                if (name.indexOf("workspace") !== -1 || name.indexOf("monitor") !== -1) {
                    if (!listProbe.running) listProbe.running = true
                }
            }
        }

        Process {
            id: listProbe
            command: ["sh", "-c", "hyprctl workspaces -j | jq -r '.[].id' 2>/dev/null || true"]
            running: false
            stdout: SplitParser {
                onRead: (line) => {
                    var v = line.trim();
                    if (v.length === 0) return;
                    var id = parseInt(v, 10);
                    if (isNaN(id) || id < 1) return;
                    if (root.knownIds.indexOf(id) === -1)
                        root.knownIds = root.knownIds.concat([id]);
                    root.rebuild();
                }
            }
        }

        Component.onCompleted: {
            if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.activeWorkspace) {
                root.activeName = String(Hyprland.focusedMonitor.activeWorkspace.id)
            }
            listProbe.running = true
        }

        Column {
            anchors.fill: parent
            spacing: 14
            Repeater {
                model: root.range
                delegate: Item {
                    id: chip
                    required property int modelData
                    required property int index

                    readonly property bool active: root.activeName === String(modelData)
                    readonly property bool hovered: root.hoverIndex === index

                    width: 30
                    height: 30
                    anchors.horizontalCenter: parent.horizontalCenter
                    scale: chip.active ? 1.15 : (chip.hovered ? 1.08 : 1)

                    MaterialShape {
                        anchors.fill: parent
                        shape: chip.active ? root.getShapeForWs(chip.modelData) : (chip.hovered ? root.getShapeForWs(chip.modelData) : MaterialShape.Circle)
                        animationDuration: 280
                        animationEasing: Easing.OutBack
                        color: chip.active ? CarbonCore.theme.accent : (chip.hovered ? CarbonCore.theme.bgHover : "transparent")
                        Behavior on color { ColorAnimation { duration: CarbonCore.motion.fast } }
                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: CarbonCore.motion.fast
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.6
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: chip.active ? String(chip.modelData) : ""
                        font.family: chip.active ? "JetBrainsMono Nerd Font" : CarbonCore.theme.font
                        font.pixelSize: chip.active ? 11 : 16
                        font.weight: chip.active ? Font.Bold : Font.Normal
                        color: chip.active ? (CarbonCore.theme.isDark ? "#111111" : "#ffffff")
                             : chip.hovered ? CarbonCore.theme.fg : CarbonCore.theme.fgDim
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        Behavior on color { ColorAnimation { duration: CarbonCore.motion.fast } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached(["hyprctl", "dispatch", "workspace", String(modelData)])
                        onEntered: root.hoverIndex = index
                        onExited: root.hoverIndex = -1
                    }
                }
            }
        }
    }
}
