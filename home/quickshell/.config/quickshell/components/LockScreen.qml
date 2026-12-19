pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Pam
import Quickshell.Wayland
import ".."

Scope {
    id: root

    property string currentInput: ""
    property string pendingPassword: ""
    property bool authenticating: false
    property string errorText: ""
    property int shakeCount: 0
    readonly property string username: Quickshell.env("USER") || "adityaarch"

    function submit(): void {
        if (authenticating || currentInput.length === 0)
            return;
        pendingPassword = currentInput;
        currentInput = "";
        errorText = "";
        authenticating = true;
        if (!pam.start()) {
            authenticating = false;
            pendingPassword = "";
            errorText = "Unable to start authentication";
            shakeCount += 1;
        }
    }

    Connections {
        target: ShellState
        function onLockedChanged(): void {
            if (ShellState.locked) {
                root.currentInput = "";
                root.pendingPassword = "";
                root.authenticating = false;
                root.errorText = "";
            }
        }
    }

    PamContext {
        id: pam
        config: Settings.pamConfig
        user: root.username

        onPamMessage: {
            if (responseRequired) {
                const secret = root.pendingPassword;
                root.pendingPassword = "";
                respond(secret);
            }
        }

        onCompleted: result => {
            root.authenticating = false;
            root.pendingPassword = "";
            if (result === PamResult.Success) {
                root.currentInput = "";
                root.errorText = "";
                ShellState.unlockScreen();
            } else {
                root.errorText = pam.message && pam.messageIsError ? pam.message : "Incorrect password";
                root.shakeCount += 1;
            }
        }

        onError: err => {
            root.authenticating = false;
            root.pendingPassword = "";
            root.errorText = "Authentication error (" + PamError.toString(err) + ")";
            root.shakeCount += 1;
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: ShellState.locked

        WlSessionLockSurface {
            id: surface
            color: Theme.lockScrim

            Item {
                anchors.fill: parent

                // Subtle vignette / radial tint for depth over blurred desktop
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.alpha(Theme.black, 0.16) }
                        GradientStop { position: 0.5; color: Theme.transparent }
                        GradientStop { position: 1.0; color: Qt.alpha(Theme.black, 0.34) }
                    }
                }

                // Centered Frosted Glass Lock Card
                Rectangle {
                    id: card
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 48, 390)
                    height: cardCol.implicitHeight + 60
                    radius: 28
                    color: Theme.lockCard
                    border.width: 1
                    border.color: root.errorText !== "" ? Theme.dangerBorder : Theme.lockCardBorder

                    Column {
                        id: cardCol
                        anchors.centerIn: parent
                        width: parent.width - 64
                        spacing: 18

                        // Clock & Date
                        Column {
                            width: parent.width
                            spacing: 2

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 8

                                Text {
                                    text: Qt.formatDateTime(Desktop.date, "h:mm")
                                    color: Theme.foreground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 64
                                    font.weight: Font.Light
                                }

                                Text {
                                    text: Qt.formatDateTime(Desktop.date, "AP")
                                    color: Theme.accent
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 18
                                    font.weight: Font.DemiBold
                                    anchors.baseline: parent.children[0].baseline
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatDateTime(Desktop.date, "dddd, d MMMM")
                                color: Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                                font.weight: Font.Medium
                            }
                        }

                        // User Pill
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 8

                            Rectangle {
                                width: 28
                                height: 28
                                radius: 14
                                color: Theme.chipActive
                                border.width: 1
                                border.color: Theme.border

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰀄"
                                    color: Theme.accent
                                    font.family: Theme.iconFont
                                    font.pixelSize: 15
                                }
                            }

                            Text {
                                text: root.username
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        // Glass Password Field with shake animation
                        Item {
                            width: parent.width
                            height: 46

                            Rectangle {
                                id: inputPill
                                width: parent.width
                                height: 46
                                radius: 23
                                color: Theme.lockInput
                                border.width: 1
                                border.color: root.errorText !== ""
                                    ? Theme.dangerBorder
                                    : passInput.activeFocus
                                        ? Theme.borderStrong
                                        : Theme.border

                                SequentialAnimation {
                                    id: shakeAnim
                                    NumberAnimation { target: inputPill; property: "x"; to: -10; duration: 45 }
                                    NumberAnimation { target: inputPill; property: "x"; to: 10; duration: 55 }
                                    NumberAnimation { target: inputPill; property: "x"; to: -6; duration: 45 }
                                    NumberAnimation { target: inputPill; property: "x"; to: 6; duration: 45 }
                                    NumberAnimation { target: inputPill; property: "x"; to: 0; duration: 40 }
                                }

                                Connections {
                                    target: root
                                    function onShakeCountChanged(): void {
                                        shakeAnim.restart();
                                        passInput.forceActiveFocus();
                                    }
                                }

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 6
                                    spacing: 8

                                    Text {
                                        text: "󰌾"
                                        color: root.authenticating ? Theme.accent : Theme.subtle
                                        font.family: Theme.iconFont
                                        font.pixelSize: 15
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Item {
                                        width: parent.width - 66
                                        height: parent.height

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: passInput.text.length === 0
                                            text: root.authenticating ? "Unlocking..." : "Enter password"
                                            color: Theme.subtle
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Settings.fontSize
                                        }

                                        TextInput {
                                            id: passInput
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            echoMode: TextInput.Password
                                            passwordCharacter: "•"
                                            color: Theme.foreground
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Settings.fontSize + 1
                                            enabled: !root.authenticating
                                            clip: true
                                            text: root.currentInput
                                            onTextEdited: {
                                                root.currentInput = text;
                                                if (root.errorText !== "")
                                                    root.errorText = "";
                                            }
                                            Keys.onReturnPressed: root.submit()
                                            Keys.onEnterPressed: root.submit()
                                            Keys.onEscapePressed: {
                                                root.currentInput = "";
                                                root.errorText = "";
                                            }
                                            Component.onCompleted: forceActiveFocus()
                                        }
                                    }

                                    Rectangle {
                                        width: 34
                                        height: 34
                                        radius: 17
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: root.currentInput.length > 0 && !root.authenticating
                                            ? Theme.accent
                                            : Theme.chipSurface

                                        Text {
                                            anchors.centerIn: parent
                                            text: root.authenticating ? "󰑐" : "󰁔"
                                            color: root.currentInput.length > 0 && !root.authenticating
                                                ? Theme.accentText
                                                : Theme.subtle
                                            font.family: Theme.iconFont
                                            font.pixelSize: 16
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.submit()
                                        }
                                    }
                                }
                            }
                        }

                        // Error / hint line
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: root.errorText !== ""
                                ? root.errorText
                                : root.authenticating
                                    ? "Verifying..."
                                    : "Press Enter to unlock"
                            color: root.errorText !== "" ? Theme.lockError : Theme.subtle
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.smallFontSize + 1
                        }
                    }
                }

                // Bottom glass status + quick power pill
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 28
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 40
                    width: bottomRow.implicitWidth + 24
                    radius: 20
                    color: Theme.lockCard
                    border.width: 1
                    border.color: Theme.lockCardBorder

                    Row {
                        id: bottomRow
                        anchors.centerIn: parent
                        spacing: 12

                        Row {
                            visible: Desktop.batteryPresent
                            spacing: 6
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                text: Desktop.batteryIcon
                                color: Desktop.batteryCritical ? Theme.critical : Desktop.charging ? Theme.accent : Theme.muted
                                font.family: Theme.iconFont
                                font.pixelSize: 15
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: Desktop.batteryPercent + "%"
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.fontSize
                                font.weight: Font.Medium
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle {
                            visible: Desktop.batteryPresent
                            width: 1
                            height: 14
                            color: Theme.separator
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Row {
                            spacing: 4
                            anchors.verticalCenter: parent.verticalCenter

                            BarButton {
                                icon: "󰤄"
                                iconColor: Theme.muted
                                horizontalPadding: 6
                                onClicked: Quickshell.execDetached(Settings.hibernateCommand)
                            }

                            BarButton {
                                icon: "󰜉"
                                iconColor: Theme.muted
                                horizontalPadding: 6
                                onClicked: Quickshell.execDetached(Settings.rebootCommand)
                            }

                            BarButton {
                                icon: "󰐥"
                                iconColor: Theme.critical
                                horizontalPadding: 6
                                onClicked: Quickshell.execDetached(Settings.poweroffCommand)
                            }
                        }
                    }
                }

                // Clicking anywhere on lock surface keeps focus on password input
                MouseArea {
                    anchors.fill: parent
                    z: -1
                    onClicked: passInput.forceActiveFocus()
                }
            }
        }
    }
}
