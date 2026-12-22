pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Pam
import Quickshell.Wayland
import ".."
import "widgets"

Scope {
    id: root

    property string currentInput: ""
    property string pendingPassword: ""
    property bool authenticating: false
    property bool unlocking: false
    property string errorText: ""
    property int shakeCount: 0
    readonly property string username: Quickshell.env("USER") || "adityaarch"

    function submit(): void {
        if (authenticating || unlocking || currentInput.length === 0)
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

    function beginUnlockMorph(): void {
        unlocking = true;
        unlockFinishTimer.restart();
    }

    Connections {
        target: ShellState
        function onLockedChanged(): void {
            if (ShellState.locked) {
                unlockFinishTimer.stop();
                root.currentInput = "";
                root.pendingPassword = "";
                root.authenticating = false;
                root.unlocking = false;
                root.errorText = "";
            } else {
                unlockFinishTimer.stop();
                root.unlocking = false;
            }
        }
    }

    // Wait for the reverse morph back into the top bar pill before releasing session lock
    Timer {
        id: unlockFinishTimer
        interval: 370
        onTriggered: ShellState.unlockScreen()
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
                root.beginUnlockMorph();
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
            color: Theme.transparent

            // Wait until the compositor configures real surface dimensions (> 0)
            // so the card snaps to the exact top-center bar pill BEFORE animations enable!
            readonly property real viewW: surface.width > 0 ? surface.width : (surface.screen?.width ?? 1920)
            readonly property real viewH: surface.height > 0 ? surface.height : (surface.screen?.height ?? 1080)
            readonly property bool configured: surface.width > 0 && surface.height > 0 && !!surface.screen?.name
            property bool readyForAnim: false
            property bool entered: false
            readonly property bool isExpanded: entered && !root.unlocking
            readonly property bool isLaptopScreen: ShellState.isMainMonitor(surface.screen?.name ?? "")


            // Exact bar pill geometry on this screen (origin & destination of morph!)
            readonly property real originW: isLaptopScreen
                ? Math.min(viewW - 24, Math.max(240, ShellState.barWidth))
                : 150
            readonly property real originH: ShellState.barHeight
            readonly property real originX: isLaptopScreen
                ? Math.max(Settings.edgeMargin, Math.min(viewW - originW - Settings.edgeMargin, ShellState.barX))
                : (viewW - originW) / 2
            readonly property real originY: ShellState.barY
            readonly property real originR: ShellState.barRadius

            // Expanded glass lock box geometry
            readonly property real targetW: Math.min(viewW - 48, 390)
            readonly property real targetH: cardCol.implicitHeight + 60
            readonly property real targetX: (viewW - targetW) / 2
            readonly property real targetY: (viewH - targetH) / 2

            Item {
                anchors.fill: parent

                // Associate the frame clock with this surface's content item.
                // Paint the configured bar geometry before enabling its morph.
                FrameAnimation {
                    property int frames: 0
                    running: surface.configured && !surface.entered
                    onTriggered: {
                        frames += 1;
                        if (frames >= 2 && ShellState.locked && !root.unlocking) {
                            surface.readyForAnim = true;
                            surface.entered = true;
                        }
                    }
                }

                // Translucent glass backdrop veil (fades in/out smoothly with the morph)
                Rectangle {
                    anchors.fill: parent
                    color: Theme.lockScrim
                    opacity: surface.isExpanded ? 1 : 0

                    Behavior on opacity {
                        enabled: surface.readyForAnim
                        NumberAnimation {
                            duration: surface.isExpanded ? 340 : 240
                            easing.type: Easing.OutCubic
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.alpha(Theme.black, 0.16) }
                            GradientStop { position: 0.5; color: Theme.transparent }
                            GradientStop { position: 1.0; color: Qt.alpha(Theme.black, 0.34) }
                        }
                    }
                }

                // Morphing Bar -> Glass Lock Card (and exact mirror reverse on unlock!)
                Rectangle {
                    id: card
                    x: surface.isExpanded ? surface.targetX : surface.originX
                    y: surface.isExpanded ? surface.targetY : surface.originY
                    width: surface.isExpanded ? surface.targetW : surface.originW
                    height: surface.isExpanded ? surface.targetH : surface.originH
                    radius: surface.isExpanded ? 28 : surface.originR
                    color: surface.isExpanded ? Theme.lockCard : Theme.panel
                    border.width: 1
                    border.color: root.errorText !== ""
                        ? Theme.dangerBorder
                        : surface.isExpanded
                            ? Theme.lockCardBorder
                            : Theme.border
                    clip: true

                    Behavior on x {
                        enabled: surface.readyForAnim
                        NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
                    }
                    Behavior on y {
                        enabled: surface.readyForAnim
                        NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
                    }
                    Behavior on width {
                        enabled: surface.readyForAnim
                        NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
                    }
                    Behavior on height {
                        enabled: surface.readyForAnim
                        NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
                    }
                    Behavior on radius {
                        enabled: surface.readyForAnim
                        NumberAnimation { duration: 360; easing.type: Easing.OutCubic }
                    }
                    Behavior on color {
                        enabled: surface.readyForAnim
                        ColorAnimation { duration: 280 }
                    }

                    // Subtle bar-state ghost clock visible right at the start/end of morph
                    Text {
                        anchors.centerIn: parent
                        text: Qt.formatDateTime(Desktop.date, Settings.timeFormat)
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.fontSize
                        font.weight: Font.DemiBold
                        opacity: surface.isExpanded ? 0 : 0.85
                        visible: opacity > 0.02

                        Behavior on opacity {
                            enabled: surface.readyForAnim
                            NumberAnimation { duration: 130 }
                        }
                    }

                    Column {
                        id: cardCol
                        anchors.centerIn: parent
                        width: surface.targetW - 64
                        spacing: 18
                        opacity: surface.isExpanded ? 1 : 0
                        scale: surface.isExpanded ? 1 : 0.92

                        Behavior on opacity {
                            enabled: surface.readyForAnim
                            NumberAnimation {
                                duration: surface.isExpanded ? 260 : 120
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on scale {
                            enabled: surface.readyForAnim
                            NumberAnimation {
                                duration: 300
                                easing.type: Easing.OutCubic
                            }
                        }

                        // Clock & Date
                        Column {
                            width: parent.width
                            spacing: 2

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 8

                                Text {
                                    id: lockClockTxt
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
                                    anchors.baseline: lockClockTxt.baseline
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
                                    target: surface
                                    function onIsExpandedChanged(): void {
                                        if (surface.isExpanded)
                                            passInput.forceActiveFocus();
                                    }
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
                                            enabled: !root.authenticating && !root.unlocking
                                            clip: true
                                            text: root.currentInput
                                            onTextEdited: {
                                                root.currentInput = text;
                                                if (root.errorText !== "")
                                                    root.errorText = "";
                                            }
                                            Keys.onPressed: event => {
                                                if (Keybinds.matches("lock", "submit", event)) {
                                                    root.submit();
                                                    event.accepted = true;
                                                } else if (Keybinds.matches("lock", "clear", event)) {
                                                    root.currentInput = "";
                                                    root.errorText = "";
                                                    event.accepted = true;
                                                }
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

                // Bottom glass status + quick power pill (slides/fades gently with morph)
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: surface.isExpanded ? 28 : 10
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: 40
                    width: bottomRow.implicitWidth + 24
                    radius: 20
                    color: Theme.lockCard
                    border.width: 1
                    border.color: Theme.lockCardBorder
                    opacity: surface.isExpanded ? 1 : 0

                    Behavior on anchors.bottomMargin {
                        enabled: surface.readyForAnim
                        NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                    }
                    Behavior on opacity {
                        enabled: surface.readyForAnim
                        NumberAnimation { duration: surface.isExpanded ? 280 : 140 }
                    }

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

                // Clicking anywhere keeps focus on password input
                MouseArea {
                    anchors.fill: parent
                    z: -1
                    onClicked: passInput.forceActiveFocus()
                }
            }
        }
    }
}
