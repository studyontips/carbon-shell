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
    id: shell

    property bool open: false
    property bool mounted: false
    property bool rightSide: false
    property string panelKind: "wifi"
    property var provider: null
    property var mainCapsule: null
    property real availableWidth: 0
    property real detailWidth: 318
    property real detailHeight: 404
    property real detailGap: 16
    property string iconFontFamily: ""
    property string textFontFamily: ""
    property string heroFontFamily: ""

    property real revealProgress: 0
    readonly property alias surfaceItem: panelBody

    readonly property real capsuleX: mainCapsule ? mainCapsule.x : 0
    readonly property real capsuleY: mainCapsule ? mainCapsule.y : 0
    readonly property real capsuleWidth: mainCapsule ? mainCapsule.width : 0
    readonly property real capsuleHeight: mainCapsule ? mainCapsule.height : 0
    readonly property real shownX: rightSide
        ? Math.min(availableWidth - width - 16, capsuleX + capsuleWidth + detailGap)
        : Math.max(16, capsuleX - width - detailGap)
    readonly property real hiddenX: rightSide
        ? capsuleX + capsuleWidth - width - 28
        : capsuleX + 28
    readonly property real hiddenY: capsuleY + 20
    readonly property real panelScale: revealProgress

    function startPanelAnimation(nextOpen) {
        revealAnimation.stop();

        if (nextOpen) {
            revealAnimation.to = 1;
            revealAnimation.duration = 420;
            revealAnimation.easing.type = Easing.OutBack;
            revealAnimation.easing.overshoot = 0.5;
            revealAnimation.start();
        } else {
            revealAnimation.to = 0;
            revealAnimation.duration = 180;
            revealAnimation.easing.type = Easing.InCubic;
            revealAnimation.start();
        }
    }

    x: hiddenX + (shownX - hiddenX) * revealProgress
    y: hiddenY + (capsuleY - hiddenY) * revealProgress
    width: detailWidth
    height: detailHeight
    opacity: revealProgress
    visible: mounted || opacity > 0.001
    z: 3

    onOpenChanged: startPanelAnimation(open)

    NumberAnimation {
        id: revealAnimation

        target: shell
        property: "revealProgress"
    }

    Component.onCompleted: revealProgress = open ? 1 : 0

    Item {
        id: panelBody

        anchors.fill: parent
        transform: Scale {
            origin.x: shell.rightSide ? 0 : panelBody.width
            origin.y: Math.min(panelBody.height - 32, Math.max(36, shell.capsuleHeight - 215))
            xScale: shell.panelScale
            yScale: shell.panelScale
        }

        Loader {
            anchors.fill: parent
            active: shell.mounted
            asynchronous: false
            visible: active

            sourceComponent: Component {
                ConnectivityDetailPanel {
                    provider: shell.provider
                    panelKind: shell.panelKind
                    iconFontFamily: shell.iconFontFamily
                    textFontFamily: shell.textFontFamily
                    heroFontFamily: shell.heroFontFamily
                    presentationProgress: shell.revealProgress
                }
            }
        }
    }



    // === modules/tide/qml/connectivity/ConnectivityDetailPanel.qml ===
    component ConnectivityDetailPanel: Item {
        id: root

        property var provider: null
        property string panelKind: "wifi"
        property string iconFontFamily: ""
        property string textFontFamily: ""
        property string heroFontFamily: textFontFamily
        property real presentationProgress: 1

        readonly property bool isWifi: panelKind === "wifi"
        readonly property bool isBluetooth: panelKind === "bluetooth"
        readonly property bool isPower: panelKind === "power"
        readonly property var bluetoothDevices: provider ? provider.bluetoothDeviceValues || [] : []
        readonly property var bluetoothConnectedDevices: bluetoothDevicesForSection("connected")
        readonly property var bluetoothPairedDevices: bluetoothDevicesForSection("paired")
        readonly property var bluetoothAvailableDevices: bluetoothDevicesForSection("available")
        readonly property int bluetoothDeviceCount: bluetoothConnectedDevices.length
            + bluetoothPairedDevices.length
            + bluetoothAvailableDevices.length
        readonly property bool bluetoothScanning: provider && provider.bluetoothAdapter
            ? provider.bluetoothAdapter.discovering
            : !!(provider && provider.bluetoothListRunning)

        function safeString(value) {
            return value === undefined || value === null ? "" : String(value);
        }

        function wifiEntryVisible(connected) {
            if (!root.provider) return false;
            return !(connected && root.provider.wifiEnabled && safeString(root.provider.wifiCurrentSsid).length > 0);
        }

        function bluetoothDeviceVisible(device, section) {
            return root.provider && root.provider.bluetoothDeviceMatchesSection
                ? root.provider.bluetoothDeviceMatchesSection(device, section)
                : false;
        }

        function bluetoothDevicesForSection(section) {
            const devices = root.bluetoothDevices || [];
            const filtered = [];

            for (let index = 0; index < devices.length; index++) {
                const device = devices[index];
                if (root.bluetoothDeviceVisible(device, section))
                    filtered.push(device);
            }

            filtered.sort(function(left, right) {
                const leftNamed = root.provider && root.provider.bluetoothDeviceHasFriendlyName
                    ? root.provider.bluetoothDeviceHasFriendlyName(left)
                    : false;
                const rightNamed = root.provider && root.provider.bluetoothDeviceHasFriendlyName
                    ? root.provider.bluetoothDeviceHasFriendlyName(right)
                    : false;
                if (leftNamed !== rightNamed)
                    return leftNamed ? -1 : 1;

                const leftName = root.provider && root.provider.bluetoothDeviceName
                    ? root.provider.bluetoothDeviceName(left)
                    : "";
                const rightName = root.provider && root.provider.bluetoothDeviceName
                    ? root.provider.bluetoothDeviceName(right)
                    : "";
                return leftName.localeCompare(rightName);
            });

            return filtered;
        }

        function focusPromptField() {
            if (wifiPasswordPrompt.visible) {
                wifiPasswordField.forceActiveFocus();
                return;
            }

            if (bluetoothPairingPrompt.visible && bluetoothSecretField.visible)
                bluetoothSecretField.forceActiveFocus();
        }

        Timer {
            id: promptFocusTimer
            interval: 0
            repeat: false
            onTriggered: root.focusPromptField()
        }

        Connections {
            target: root.provider
            ignoreUnknownSignals: true

            function onWifiPendingPasswordSsidChanged() {
                promptFocusTimer.restart();
            }

            function onBluetoothPairingActiveChanged() {
                promptFocusTimer.restart();
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: 28
            color: CarbonCore.styleTokens.module
            opacity: 0.9
        }

        Item {
            id: contentRoot
            anchors.fill: parent
            anchors.margins: 16
            opacity: 0.45 + root.presentationProgress * 0.55

            Behavior on opacity {
                NumberAnimation {
                    duration: 140
                    easing.type: Easing.OutCubic
                }
            }

            Item {
                id: headerRow
                visible: !root.isPower
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: root.isPower ? 0 : 24

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.isWifi ? "Wi-Fi" : root.isBluetooth ? "Bluetooth" : "Power"
                    color: CarbonCore.styleTokens.textPrimary
                    font.pixelSize: 15
                    font.family: root.heroFontFamily
                    font.weight: Font.Bold
                }

                Rectangle {
                    id: bluetoothScanButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 58
                    height: 24
                    radius: 12
                    visible: root.isBluetooth && root.provider
                        && root.provider.bluetoothAvailable
                        && root.provider.bluetoothEnabled
                    color: bluetoothScanMouse.containsMouse
                        ? CarbonCore.styleTokens.moduleHover
                        : CarbonCore.styleTokens.secondaryButton

                    Text {
                        anchors.centerIn: parent
                        text: root.bluetoothScanning ? "Stop" : "Scan"
                        color: root.bluetoothScanning ? CarbonCore.styleTokens.accentSoft : CarbonCore.styleTokens.textPrimary
                        font.pixelSize: 10
                        font.family: root.textFontFamily
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: bluetoothScanMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.provider)
                                root.provider.toggleBluetoothScan();
                        }
                    }
                }
            }

            Column {
                id: topSection
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: headerRow.bottom
                anchors.topMargin: root.isPower ? 0 : 14
                spacing: 10

                Rectangle {
                    width: parent.width
                    height: visible ? 64 : 0
                    radius: 16
                    color: CarbonCore.styleTokens.transparent
                    visible: root.isWifi && root.provider && root.provider.wifiEnabled && root.provider.wifiCurrentSsid.length > 0

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.provider
                            && root.provider.wifiSupported
                            && root.provider.wifiAvailable
                            && !root.provider.wifiBusy
                        onClicked: {
                            if (root.provider)
                                root.provider.disconnectWifi();
                        }
                    }

                    Item {
                        anchors.fill: parent
                        anchors.margins: 14

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.provider ? root.provider.wifiGlyph : ""
                            color: CarbonCore.styleTokens.accent
                            font.pixelSize: 16
                            font.family: root.iconFontFamily
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 28
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.rightMargin: 24
                            text: root.provider ? root.provider.wifiCurrentSsid : ""
                            color: CarbonCore.styleTokens.textPrimary
                            font.pixelSize: 12
                            font.family: root.textFontFamily
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 28
                            anchors.bottom: parent.bottom
                            text: "Connected"
                            color: CarbonCore.styleTokens.textSoft
                            font.pixelSize: 11
                            font.family: root.textFontFamily
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "✓"
                            color: CarbonCore.styleTokens.success
                            font.pixelSize: 18
                            font.family: root.textFontFamily
                            font.weight: Font.DemiBold
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: root.provider && root.provider.wifiAvailabilityMessage.length > 0 && root.isWifi
                    text: root.provider ? root.provider.wifiAvailabilityMessage : ""
                    color: CarbonCore.styleTokens.textMuted
                    font.pixelSize: 11
                    font.family: root.textFontFamily
                    wrapMode: Text.Wrap
                }

                Text {
                    width: parent.width
                    visible: root.provider && root.provider.wifiInfoMessage.length > 0 && root.isWifi
                    text: root.provider ? root.provider.wifiInfoMessage : ""
                    color: CarbonCore.styleTokens.accentSoft
                    font.pixelSize: 11
                    font.family: root.textFontFamily
                    wrapMode: Text.Wrap
                }

                Text {
                    width: parent.width
                    visible: root.provider && root.provider.wifiError.length > 0 && root.isWifi
                    text: root.provider ? root.provider.wifiError : ""
                    color: CarbonCore.styleTokens.error
                    font.pixelSize: 11
                    font.family: root.textFontFamily
                    wrapMode: Text.Wrap
                }

                Text {
                    width: parent.width
                    visible: root.provider && root.provider.bluetoothAvailabilityMessage.length > 0 && root.isBluetooth
                    text: root.provider ? root.provider.bluetoothAvailabilityMessage : ""
                    color: CarbonCore.styleTokens.textMuted
                    font.pixelSize: 11
                    font.family: root.textFontFamily
                    wrapMode: Text.Wrap
                }

                Text {
                    width: parent.width
                    visible: root.provider && root.provider.bluetoothInfoMessage.length > 0 && root.isBluetooth
                    text: root.provider ? root.provider.bluetoothInfoMessage : ""
                    color: CarbonCore.styleTokens.accentSoft
                    font.pixelSize: 11
                    font.family: root.textFontFamily
                    wrapMode: Text.Wrap
                }

                Text {
                    width: parent.width
                    visible: root.provider && root.provider.bluetoothError.length > 0 && root.isBluetooth
                    text: root.provider ? root.provider.bluetoothError : ""
                    color: CarbonCore.styleTokens.error
                    font.pixelSize: 11
                    font.family: root.textFontFamily
                    wrapMode: Text.Wrap
                }

                Rectangle {
                    id: bluetoothPairingPrompt
                    width: parent.width
                    height: visible
                        ? ((root.provider && root.provider.bluetoothPairingRequiresInput)
                            ? 122
                            : ((root.provider && root.provider.bluetoothPairingRequiresConfirmation) ? 110 : 82))
                        : 0
                    radius: 16
                    color: CarbonCore.styleTokens.prompt
                    visible: root.isBluetooth && root.provider && root.provider.bluetoothPairingActive
                    clip: true

                    onVisibleChanged: {
                        if (visible)
                            promptFocusTimer.restart();
                    }

                    Item {
                        anchors.fill: parent
                        anchors.margins: 12

                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            spacing: 10

                            Text {
                                width: parent.width
                                text: root.provider ? root.provider.bluetoothPairingTitle : ""
                                color: CarbonCore.styleTokens.textPrimary
                                font.pixelSize: 12
                                font.family: root.textFontFamily
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: root.provider ? root.provider.bluetoothPairingMessage : ""
                                color: "#d2d4da"
                                font.pixelSize: 11
                                font.family: root.textFontFamily
                                wrapMode: Text.Wrap
                            }
                        }

                        Row {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            spacing: 8
                            visible: root.provider
                                && (root.provider.bluetoothPairingRequiresInput
                                    || root.provider.bluetoothPairingRequiresConfirmation)

                            Rectangle {
                                id: bluetoothSecretFieldFrame
                                width: visible
                                    ? Math.max(0, parent.width - bluetoothPrimaryButton.width - bluetoothCancelButton.width - 16)
                                    : 0
                                height: 34
                                radius: 12
                                color: CarbonCore.styleTokens.input
                                border.color: CarbonCore.styleTokens.inputBorder
                                border.width: 1
                                visible: root.provider && root.provider.bluetoothPairingRequiresInput

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.provider && root.provider.bluetoothPairingNumericInput
                                        ? "Passkey"
                                        : "PIN"
                                    color: CarbonCore.styleTokens.textTertiary
                                    font.pixelSize: 11
                                    font.family: root.textFontFamily
                                    visible: bluetoothSecretField.text.length === 0 && !bluetoothSecretField.activeFocus
                                }

                                TextInput {
                                    id: bluetoothSecretField
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    height: Math.min(parent.height - 8, implicitHeight + 2)
                                    color: CarbonCore.styleTokens.textPrimary
                                    font.pixelSize: 11
                                    font.family: root.textFontFamily
                                    verticalAlignment: TextInput.AlignVCenter
                                    topPadding: 0
                                    bottomPadding: 0
                                    leftPadding: 0
                                    rightPadding: 0
                                    clip: true
                                    selectByMouse: true
                                    cursorVisible: activeFocus
                                    inputMethodHints: root.provider && root.provider.bluetoothPairingNumericInput
                                        ? Qt.ImhDigitsOnly
                                        : Qt.ImhNoPredictiveText
                                    maximumLength: root.provider && root.provider.bluetoothPairingNumericInput ? 6 : 16
                                    text: root.provider ? root.provider.bluetoothPendingSecretValue : ""
                                    onTextChanged: {
                                        if (root.provider)
                                            root.provider.bluetoothPendingSecretValue = text;
                                    }
                                    Keys.onReturnPressed: {
                                        if (root.provider)
                                            root.provider.submitBluetoothPairingSecret();
                                    }
                                }
                            }

                            Rectangle {
                                id: bluetoothPrimaryButton
                                width: root.provider && root.provider.bluetoothPairingRequiresInput ? 50 : 76
                                height: 34
                                radius: 12
                                color: CarbonCore.styleTokens.accent

                                Text {
                                    anchors.centerIn: parent
                                    text: root.provider && root.provider.bluetoothPairingRequiresConfirmation
                                        ? "Confirm"
                                        : "Pair"
                                    color: CarbonCore.styleTokens.white
                                    font.pixelSize: 11
                                    font.family: root.textFontFamily
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        if (!root.provider)
                                            return;

                                        if (root.provider.bluetoothPairingRequiresConfirmation)
                                            root.provider.confirmBluetoothPairing();
                                        else
                                            root.provider.submitBluetoothPairingSecret();
                                    }
                                }
                            }

                            Rectangle {
                                id: bluetoothCancelButton
                                width: 58
                                height: 34
                                radius: 12
                                color: CarbonCore.styleTokens.secondaryButton

                                Text {
                                    anchors.centerIn: parent
                                    text: "Cancel"
                                    color: CarbonCore.styleTokens.textPrimary
                                    font.pixelSize: 11
                                    font.family: root.textFontFamily
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        if (root.provider)
                                            root.provider.cancelBluetoothPairing();
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: wifiPasswordPrompt
                    width: parent.width
                    height: visible ? 92 : 0
                    radius: 16
                    color: CarbonCore.styleTokens.prompt
                    visible: root.isWifi && root.provider && root.provider.wifiPendingPasswordSsid.length > 0
                    clip: true

                    onVisibleChanged: {
                        if (visible)
                            promptFocusTimer.restart();
                    }

                    Item {
                        anchors.fill: parent
                        anchors.margins: 12

                        Text {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.right: parent.right
                            text: "Enter password for " + (root.provider ? root.provider.wifiPendingPasswordSsid : "")
                            color: CarbonCore.styleTokens.textPrimary
                            font.pixelSize: 12
                            font.family: root.textFontFamily
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: joinButton.left
                            anchors.rightMargin: 8
                            anchors.bottom: parent.bottom
                            height: 34
                            radius: 12
                            color: CarbonCore.styleTokens.input
                            border.color: CarbonCore.styleTokens.inputBorder
                            border.width: 1

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Password"
                                color: CarbonCore.styleTokens.textTertiary
                                font.pixelSize: 11
                                font.family: root.textFontFamily
                                visible: root.provider && root.provider.wifiPendingPasswordValue.length === 0 && !wifiPasswordField.activeFocus
                            }

                            TextInput {
                                id: wifiPasswordField
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                height: Math.min(parent.height - 8, implicitHeight + 2)
                                color: CarbonCore.styleTokens.textPrimary
                                font.pixelSize: 11
                                font.family: root.textFontFamily
                                echoMode: TextInput.Password
                                verticalAlignment: TextInput.AlignVCenter
                                topPadding: 0
                                bottomPadding: 0
                                leftPadding: 0
                                rightPadding: 0
                                clip: true
                                selectByMouse: true
                                cursorVisible: activeFocus
                                text: root.provider ? root.provider.wifiPendingPasswordValue : ""
                                onTextChanged: {
                                    if (root.provider)
                                        root.provider.wifiPendingPasswordValue = text;
                                }
                                Keys.onReturnPressed: {
                                    if (root.provider)
                                        root.provider.submitWifiPassword();
                                }
                            }
                        }

                        Rectangle {
                            id: joinButton
                            anchors.right: cancelButton.left
                            anchors.rightMargin: 8
                            anchors.bottom: parent.bottom
                            width: 50
                            height: 34
                            radius: 12
                            color: CarbonCore.styleTokens.accent

                            Text {
                                anchors.centerIn: parent
                                text: "Join"
                                color: CarbonCore.styleTokens.white
                                font.pixelSize: 11
                                font.family: root.textFontFamily
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    if (root.provider)
                                        root.provider.submitWifiPassword();
                                }
                            }
                        }

                        Rectangle {
                            id: cancelButton
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            width: 50
                            height: 34
                            radius: 12
                            color: CarbonCore.styleTokens.secondaryButton

                            Text {
                                anchors.centerIn: parent
                                text: "Cancel"
                                color: CarbonCore.styleTokens.textPrimary
                                font.pixelSize: 11
                                font.family: root.textFontFamily
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    if (root.provider)
                                        root.provider.clearWifiPrompt();
                                }
                            }
                        }
                    }
                }
            }

            Flickable {
                id: contentFlick
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: topSection.bottom
                anchors.bottom: parent.bottom
                clip: true
                contentWidth: width
                contentHeight: contentColumn.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: contentColumn
                    width: contentFlick.width
                    spacing: 8

                    Row {
                        visible: root.isPower
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 12

                        Repeater {
                            model: [
                                { glyph: "\uf023", action: "triggerLock" },
                                { glyph: "\uf186", action: "triggerSleep" },
                                { glyph: "\uf021", action: "triggerRestart" },
                                { glyph: "\uf011", action: "triggerShutdown" }
                            ]

                            delegate: Rectangle {
                                width: 48
                                height: 48
                                radius: 14
                                color: CarbonCore.styleTokens.secondaryButton

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.glyph
                                    color: CarbonCore.styleTokens.textPrimary
                                    font.pixelSize: 17
                                    font.family: root.iconFontFamily
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        if (root.provider && root.provider[modelData.action])
                                            root.provider[modelData.action]();
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        visible: root.isPower
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8

                        Repeater {
                            model: [
                                { id: "pill", label: "Pill", glyph: "󰹍" },
                                { id: "notch", label: "Notch", glyph: "󰇄" },
                                { id: "nucleus", label: "Vanish", glyph: "󱐋" },
                                { id: "minimal_notch", label: "Minimal", glyph: "󰅀" }
                            ]

                            delegate: Rectangle {
                                readonly property bool isActive: root.provider && ((root.provider.currentBarMode === modelData.id) || (modelData.id === "minimal_notch" && root.provider.currentBarMode === "minimal"))
                                width: 68
                                height: 32
                                radius: 10
                                color: isActive ? CarbonCore.styleTokens.accent : (pwrDetailMouse.containsMouse ? CarbonCore.styleTokens.secondaryButtonHover : CarbonCore.styleTokens.secondaryButton)

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        text: modelData.glyph
                                        font.pixelSize: 12
                                        font.family: root.iconFontFamily
                                        color: isActive ? CarbonCore.styleTokens.white : CarbonCore.styleTokens.textPrimary
                                    }
                                    Text {
                                        text: modelData.label
                                        font.pixelSize: 10
                                        font.family: root.textFontFamily
                                        font.weight: Font.DemiBold
                                        color: isActive ? CarbonCore.styleTokens.white : CarbonCore.styleTokens.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: pwrDetailMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.provider && root.provider.shellRootController)
                                            root.provider.shellRootController.switchBarMode(modelData.id);
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        visible: root.isWifi && root.provider
                            && root.provider.wifiSupported
                            && root.provider.wifiAvailable
                            && !root.provider.wifiEnabled
                        text: "Turn on Wi-Fi to see nearby networks."
                        color: CarbonCore.styleTokens.textMuted
                        font.pixelSize: 12
                        font.family: root.textFontFamily
                        wrapMode: Text.Wrap
                    }

                    Text {
                        width: parent.width
                        visible: root.isWifi && root.provider && root.provider.wifiListRunning
                        text: "Scanning nearby networks..."
                        color: CarbonCore.styleTokens.textMuted
                        font.pixelSize: 12
                        font.family: root.textFontFamily
                    }

                    Repeater {
                        model: root.isWifi && root.provider ? root.provider.wifiNetworks : null

                        delegate: Rectangle {
                            width: contentColumn.width
                            height: visible ? 52 : 0
                            radius: 14
                            color: CarbonCore.styleTokens.transparent
                            visible: root.wifiEntryVisible(connected)
                            clip: true

                            MouseArea {
                                anchors.fill: parent
                                enabled: root.provider
                                    && root.provider.wifiSupported
                                    && root.provider.wifiAvailable
                                    && root.provider.wifiEnabled
                                    && !root.provider.wifiBusy
                                onClicked: {
                                    if (!root.provider) return;
                                    root.provider.connectWifiNetwork({
                                        ssid: ssid,
                                        type: type,
                                        secure: secure,
                                        savedConnection: savedConnection,
                                        connected: connected
                                    });
                                }
                            }

                            Item {
                                anchors.fill: parent
                                anchors.margins: 12

                                Text {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.provider ? root.provider.wifiGlyph : ""
                                    color: connected ? CarbonCore.styleTokens.accent : CarbonCore.styleTokens.disabledControl
                                    font.pixelSize: 14
                                    font.family: root.iconFontFamily
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 26
                                    anchors.top: parent.top
                                    anchors.right: rightInfo.left
                                    anchors.rightMargin: 8
                                    text: displayName
                                    color: CarbonCore.styleTokens.textPrimary
                                    font.pixelSize: 12
                                    font.family: root.textFontFamily
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 26
                                    anchors.bottom: parent.bottom
                                    anchors.right: rightInfo.left
                                    anchors.rightMargin: 8
                                    text: secure ? "Secure network" : "Open network"
                                    color: CarbonCore.styleTokens.textMuted
                                    font.pixelSize: 10
                                    font.family: root.textFontFamily
                                    elide: Text.ElideRight
                                }

                                Row {
                                    id: rightInfo
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6

                                    Text {
                                        text: signal + "%"
                                        color: "#f0f0f3"
                                        font.pixelSize: 11
                                        font.family: root.textFontFamily
                                        visible: signal >= 0
                                    }

                                    Text {
                                        text: ""
                                        color: CarbonCore.styleTokens.textSubtle
                                        font.pixelSize: 11
                                        font.family: root.iconFontFamily
                                        visible: secure
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        visible: root.isBluetooth && root.provider && root.provider.bluetoothAvailable && !root.provider.bluetoothEnabled
                        text: "Turn on Bluetooth to see nearby devices."
                        color: CarbonCore.styleTokens.textMuted
                        font.pixelSize: 12
                        font.family: root.textFontFamily
                        wrapMode: Text.Wrap
                    }

                    Text {
                        width: parent.width
                        visible: root.isBluetooth && root.provider
                            && root.provider.bluetoothEnabled
                            && root.bluetoothScanning
                        text: "Scanning nearby devices..."
                        color: CarbonCore.styleTokens.textMuted
                        font.pixelSize: 12
                        font.family: root.textFontFamily
                    }

                    Text {
                        width: parent.width
                        visible: root.isBluetooth && root.provider
                            && root.provider.bluetoothEnabled
                            && !root.bluetoothScanning
                            && root.bluetoothDeviceCount === 0
                        text: "No devices found. Put your device in pairing mode, then scan again."
                        color: CarbonCore.styleTokens.textMuted
                        font.pixelSize: 12
                        font.family: root.textFontFamily
                        wrapMode: Text.Wrap
                    }

                    Item {
                        width: parent.width
                        height: btConnectedSection.visible ? btConnectedSection.implicitHeight : 0
                        visible: root.isBluetooth && root.bluetoothConnectedDevices.length > 0

                        Column {
                            id: btConnectedSection
                            width: parent.width
                            spacing: 8

                            Text {
                                text: "Connected"
                                color: CarbonCore.styleTokens.textTertiary
                                font.pixelSize: 10
                                font.family: root.textFontFamily
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: root.bluetoothConnectedDevices

                                delegate: BluetoothDeviceRow {
                                    width: btConnectedSection.width
                                    provider: root.provider
                                    device: modelData
                                    section: "connected"
                                    iconFontFamily: root.iconFontFamily
                                    textFontFamily: root.textFontFamily
                                }
                            }
                        }
                    }

                    Item {
                        width: parent.width
                        height: btPairedSection.visible ? btPairedSection.implicitHeight : 0
                        visible: root.isBluetooth && root.bluetoothPairedDevices.length > 0

                        Column {
                            id: btPairedSection
                            width: parent.width
                            spacing: 8

                            Text {
                                text: "Paired"
                                color: CarbonCore.styleTokens.textTertiary
                                font.pixelSize: 10
                                font.family: root.textFontFamily
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: root.bluetoothPairedDevices

                                delegate: BluetoothDeviceRow {
                                    width: btPairedSection.width
                                    provider: root.provider
                                    device: modelData
                                    section: "paired"
                                    iconFontFamily: root.iconFontFamily
                                    textFontFamily: root.textFontFamily
                                }
                            }
                        }
                    }

                    Item {
                        width: parent.width
                        height: btAvailableSection.visible ? btAvailableSection.implicitHeight : 0
                        visible: root.isBluetooth && root.bluetoothAvailableDevices.length > 0

                        Column {
                            id: btAvailableSection
                            width: parent.width
                            spacing: 8

                            Text {
                                text: "Available"
                                color: CarbonCore.styleTokens.textTertiary
                                font.pixelSize: 10
                                font.family: root.textFontFamily
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: root.bluetoothAvailableDevices

                                delegate: BluetoothDeviceRow {
                                    width: btAvailableSection.width
                                    provider: root.provider
                                    device: modelData
                                    section: "available"
                                    iconFontFamily: root.iconFontFamily
                                    textFontFamily: root.textFontFamily
                                }
                            }
                        }
                    }
                }
            }

        }
    }
    // === modules/tide/qml/connectivity/BluetoothDeviceRow.qml ===
    component BluetoothDeviceRow: Rectangle {
        id: root

        property var provider: null
        property var device: null
        property string section: "available"
        property string iconFontFamily: ""
        property string textFontFamily: ""

        readonly property bool hasProvider: provider !== null && provider !== undefined
        readonly property bool hasDevice: device !== null && device !== undefined
        readonly property bool paired: hasDevice && (device.paired || device.bonded)
        readonly property bool connected: hasDevice && device.connected
        readonly property bool pairing: hasDevice && device.pairing
        readonly property bool busy: pairing || (hasDevice
            && (device.state === BluetoothDeviceState.Connecting
                || device.state === BluetoothDeviceState.Disconnecting))
        readonly property string pendingPath: hasProvider ? provider.bluetoothPairAndConnectPath : ""
        readonly property bool anotherOperationActive: pendingPath.length > 0
            && hasDevice && pendingPath !== device.dbusPath
        readonly property bool canForget: paired && !connected && !busy && !anotherOperationActive
        readonly property bool canInteract: hasProvider && hasDevice && provider.bluetoothEnabled
            && !busy && !anotherOperationActive
        readonly property string actionText: {
            if (hasDevice && device.state === BluetoothDeviceState.Connecting) return "Connecting";
            if (hasDevice && device.state === BluetoothDeviceState.Disconnecting) return "Disconnecting";
            if (section === "connected") return "Disconnect";
            if (section === "paired") return "Connect";
            return pairing ? "Pairing" : "Pair";
        }
        readonly property string subtitleText: hasProvider && provider.bluetoothDeviceSubtitle
            ? provider.bluetoothDeviceSubtitle(device)
            : ""
        readonly property color iconColor: section === "available" ? CarbonCore.styleTokens.textTertiary : CarbonCore.styleTokens.accent

        width: parent ? parent.width : 0
        height: 56
        radius: 14
        color: primaryMouse.containsMouse && root.canInteract
            ? CarbonCore.styleTokens.moduleHover
            : CarbonCore.styleTokens.transparent
        opacity: root.busy ? 0.68 : 1
        clip: true

        Behavior on color {
            ColorAnimation { duration: CarbonCore.styleTokens.durationFast }
        }

        MouseArea {
            id: primaryMouse
            anchors.fill: parent
            enabled: root.canInteract
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

            onClicked: {
                if (root.provider && root.provider.handleBluetoothDevicePressed)
                    root.provider.handleBluetoothDevicePressed(root.device);
            }
        }

        Item {
            anchors.fill: parent
            anchors.margins: 12

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.hasProvider ? root.provider.bluetoothGlyph : ""
                color: root.iconColor
                font.pixelSize: 14
                font.family: root.iconFontFamily
            }

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 26
                anchors.top: parent.top
                anchors.right: actionRow.left
                anchors.rightMargin: 8
                text: root.hasProvider && root.provider.bluetoothDeviceName
                    ? root.provider.bluetoothDeviceName(root.device)
                    : ""
                color: CarbonCore.styleTokens.textPrimary
                font.pixelSize: 12
                font.family: root.textFontFamily
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 26
                anchors.bottom: parent.bottom
                anchors.right: actionRow.left
                anchors.rightMargin: 8
                text: root.subtitleText
                color: CarbonCore.styleTokens.textMuted
                font.pixelSize: 10
                font.family: root.textFontFamily
                elide: Text.ElideRight
            }

            Row {
                id: actionRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Text {
                    text: "Forget"
                    color: forgetMouse.containsMouse ? CarbonCore.styleTokens.error : CarbonCore.styleTokens.textTertiary
                    font.pixelSize: 10
                    font.family: root.textFontFamily
                    font.weight: Font.Medium
                    visible: root.canForget

                    MouseArea {
                        id: forgetMouse
                        anchors.fill: parent
                        anchors.margins: -6
                        enabled: root.canForget
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.provider && root.device)
                                root.provider.forgetBluetoothDevice(root.device);
                        }
                    }
                }

                Text {
                    id: actionLabel
                    text: root.actionText
                    color: root.connected ? CarbonCore.styleTokens.accentSoft : CarbonCore.styleTokens.textPrimary
                    font.pixelSize: 11
                    font.family: root.textFontFamily
                    font.weight: Font.DemiBold
                }
            }
        }

    }
}
