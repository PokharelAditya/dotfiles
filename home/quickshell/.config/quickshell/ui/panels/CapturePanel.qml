pragma ComponentBehavior: Bound

import QtQuick
import "../.."

// Expanded Capture Panel: Screenshot & Screen Recording (backed by gpu-screen-recorder)
FocusScope {
    id: root

    Component.onCompleted: forceActiveFocus()
    Keys.onPressed: event => {
        if (Keybinds.isClose("capture", event)) {
            ShellState.closeOverlay();
            event.accepted = true;
        }
    }

    readonly property bool isRecord: ShellState.captureTab === "record"
    readonly property string selectedOutput: CaptureService.panelOutput(isRecord)
    readonly property bool micMuted: StateStore.recordAudioInput && Desktop.micMuted

    // Seamless top-edge mode wash (accent for screenshot, recording red for record)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 92
        opacity: 0.14
        z: 0
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: root.isRecord ? Theme.recording : Theme.accent }
            GradientStop { position: 1.0; color: Theme.transparent }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12
        z: 1

        // Header + Tab Switcher (Screenshot | Record)
        Item {
            width: parent.width
            height: 32

            Row {
                id: tabStrip
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Repeater {
                    model: [
                        { id: "screenshot", label: "Screenshot", icon: "󰄀" },
                        { id: "record", label: "Record", icon: "󰑋" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool active: ShellState.captureTab === modelData.id
                        width: tabRow.implicitWidth + 20
                        height: 30
                        radius: 15
                        color: active ? Theme.chipActive : tabMouse.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1
                        border.color: active ? Theme.borderStrong : tabMouse.containsMouse ? Theme.border : Theme.transparent
                        scale: tabMouse.pressed ? Theme.pressedScale : 1

                        Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                        Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                        Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                        Row {
                            id: tabRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: modelData.icon
                                color: (modelData.id === "record" && CaptureService.recording)
                                    ? Theme.recording
                                    : active ? Theme.accent : Theme.muted
                                font.family: Theme.iconFont
                                font.pixelSize: 14
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: modelData.id === "record" && CaptureService.recording ? "Recording · " + CaptureService.recordElapsedText : modelData.label
                                color: active ? Theme.foreground : Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.fontSize - 1
                                font.weight: active ? Font.DemiBold : Font.Medium
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ShellState.captureTab = modelData.id
                        }
                    }
                }
            }

            // Each tab remembers its own target even after the panel closes.
            Rectangle {
                id: outputChip
                visible: !root.isRecord || !CaptureService.recording
                anchors.right: parent.right
                anchors.rightMargin: optionChip.visible ? optionChip.width + 6 : 0
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(outputName.implicitWidth + 38, Math.max(52, parent.width - tabStrip.width - anchors.rightMargin - 6))
                height: 26
                radius: 13
                color: outputMouse.containsMouse ? Theme.hover : Theme.chipSurface
                border.width: 1
                border.color: outputMouse.containsMouse ? Theme.borderStrong : Theme.border

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 9
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰍹"
                    font.family: Theme.iconFont
                    font.pixelSize: 13
                    color: Theme.accent
                }
                Text {
                    id: outputName
                    anchors.left: parent.left
                    anchors.leftMargin: 27
                    anchors.right: parent.right
                    anchors.rightMargin: 9
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideMiddle
                    text: root.selectedOutput
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.smallFontSize
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: outputMouse
                    anchors.fill: parent
                    enabled: CaptureService.outputs.length > 1
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: CaptureService.cycleOutput(root.isRecord)
                }
            }

            // Keep OS mute distinct from whether the mic is included in a recording.
            Rectangle {
                id: optionChip
                visible: !root.isRecord || root.micMuted
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: delayRow.implicitWidth + 16
                height: 26
                radius: 13
                color: root.isRecord ? Theme.dangerSurface : CaptureService.screenshotDelaySec > 0 ? Theme.chipActive : delayMouse.containsMouse ? Theme.hover : Theme.chipSurface
                border.width: 1
                border.color: root.isRecord ? Theme.dangerBorder : CaptureService.screenshotDelaySec > 0 || delayMouse.containsMouse ? Theme.borderStrong : Theme.border
                scale: delayMouse.pressed ? Theme.pressedScale : 1

                Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                Row {
                    id: delayRow
                    anchors.centerIn: parent
                    spacing: 5
                    Text {
                        text: root.isRecord ? "󰍭" : "󱎫"
                        color: root.isRecord ? Theme.critical : CaptureService.screenshotDelaySec > 0 ? Theme.accent : Theme.subtle
                        font.family: Theme.iconFont
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: root.isRecord ? "Unmute mic" : CaptureService.screenshotDelaySec > 0 ? (CaptureService.screenshotDelaySec + "s delay") : "Instant"
                        color: root.isRecord || CaptureService.screenshotDelaySec > 0 ? Theme.foreground : Theme.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: delayMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!root.isRecord)
                            CaptureService.cycleScreenshotDelay();
                        else if (root.micMuted)
                            Desktop.toggleMute(true);
                    }
                }
            }
        }

        // === SCREENSHOT TAB ===
        Column {
            visible: !root.isRecord
            width: parent.width
            spacing: 12

            // 3 Capture Action Cards: Select Region | Select Window | Full Display
            Row {
                width: parent.width
                spacing: 10

                Repeater {
                    model: [
                        { id: "region", label: "Select Region", sub: "Drag area", icon: "󰩭" },
                        { id: "window", label: "Select Window", sub: "Click window", icon: "󰖯" },
                        { id: "monitor", label: "Full Display", sub: "Selected Monitor", icon: "󰍹" }
                    ]

                    Rectangle {
                        required property var modelData
                        width: (parent.width - 20) / 3
                        height: 112
                        radius: 16
                        color: cardMouse.pressed ? Theme.pressed : cardMouse.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1
                        border.color: cardMouse.containsMouse ? Theme.borderStrong : Theme.border
                        scale: cardMouse.pressed ? Theme.pressedScale : cardMouse.containsMouse ? 1.02 : 1

                        Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                        Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                        Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                        Column {
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 42
                                height: 42
                                radius: 13
                                color: Qt.alpha(Theme.accent, cardMouse.containsMouse ? 0.22 : 0.12)
                                Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    color: Theme.accent
                                    font.family: Theme.iconFont
                                    font.pixelSize: 22
                                    scale: cardMouse.containsMouse ? 1.08 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.fontSize
                                font.weight: Font.DemiBold
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.sub
                                color: Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.smallFontSize
                            }
                        }

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: CaptureService.takeScreenshot(modelData.id, root.selectedOutput, CaptureService.screenshotDelaySec)
                        }
                    }
                }
            }

            // Two Toggles: Save to ~/Pictures | Copy to Clipboard (at least one ALWAYS enabled!)
            Row {
                width: parent.width
                spacing: 10

                // Save toggle
                Rectangle {
                    width: (parent.width - 10) / 2
                    height: 44
                    radius: 12
                    color: StateStore.screenshotSave ? Theme.chipActive : saveMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: StateStore.screenshotSave || saveMouse.containsMouse ? Theme.borderStrong : Theme.border
                    opacity: (StateStore.screenshotSave && !StateStore.screenshotCopy) ? 0.92 : 1.0
                    scale: saveMouse.pressed ? Theme.pressedScale : 1

                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            text: StateStore.screenshotSave ? "󰄬" : "󰆓"
                            color: StateStore.screenshotSave ? Theme.accent : Theme.subtle
                            font.family: Theme.iconFont
                            font.pixelSize: 16
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: "Save to ~/Pictures"
                                color: StateStore.screenshotSave ? Theme.foreground : Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.fontSize - 1
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: StateStore.screenshotSave && !StateStore.screenshotCopy ? "Required (at least 1 on)" : "screenshot-date-time.png"
                                color: Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }
                    }

                    MouseArea {
                        id: saveMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: StateStore.toggleScreenshotSave()
                    }
                }

                // Copy toggle
                Rectangle {
                    width: (parent.width - 10) / 2
                    height: 44
                    radius: 12
                    color: StateStore.screenshotCopy ? Theme.chipActive : copyMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: StateStore.screenshotCopy || copyMouse.containsMouse ? Theme.borderStrong : Theme.border
                    opacity: (StateStore.screenshotCopy && !StateStore.screenshotSave) ? 0.92 : 1.0
                    scale: copyMouse.pressed ? Theme.pressedScale : 1

                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            text: StateStore.screenshotCopy ? "󰄬" : "󰅌"
                            color: StateStore.screenshotCopy ? Theme.accent : Theme.subtle
                            font.family: Theme.iconFont
                            font.pixelSize: 16
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: "Copy to Clipboard"
                                color: StateStore.screenshotCopy ? Theme.foreground : Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.fontSize - 1
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: StateStore.screenshotCopy && !StateStore.screenshotSave ? "Required (at least 1 on)" : "Copy image for pasting"
                                color: Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }
                    }

                    MouseArea {
                        id: copyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: StateStore.toggleScreenshotCopy()
                    }
                }
            }
        }

        // === RECORD TAB ===
        Column {
            visible: root.isRecord
            width: parent.width
            spacing: 12

            // Recording Controls: Active Stop card OR Start Monitor / Start Region cards
            Row {
                width: parent.width
                spacing: 10
                visible: !CaptureService.recording

                Repeater {
                    model: [
                        { id: "monitor", label: "Full Display", sub: "Selected Monitor", icon: "󰍹" },
                        { id: "region", label: "Record Region", sub: "Drag area", icon: "󰩭" }
                    ]

                    Rectangle {
                        required property var modelData
                        width: (parent.width - 10) / 2
                        height: 112
                        radius: 16
                        color: recCardMouse.pressed ? Theme.pressed : recCardMouse.containsMouse ? Theme.dangerSurface : Theme.chipSurface
                        border.width: 1
                        border.color: recCardMouse.containsMouse ? Theme.dangerBorder : Theme.border
                        scale: recCardMouse.pressed ? Theme.pressedScale : recCardMouse.containsMouse ? 1.02 : 1

                        Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                        Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                        Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                        Column {
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 42
                                height: 42
                                radius: 13
                                color: Qt.alpha(Theme.recording, recCardMouse.containsMouse ? 0.24 : 0.13)
                                Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    color: Theme.recording
                                    font.family: Theme.iconFont
                                    font.pixelSize: 22
                                    scale: recCardMouse.containsMouse ? 1.08 : 1.0
                                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.label
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.fontSize
                                font.weight: Font.DemiBold
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.sub
                                color: Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.smallFontSize
                            }
                        }

                        MouseArea {
                            id: recCardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: CaptureService.startRecording(modelData.id, root.selectedOutput)
                        }
                    }
                }
            }

            Rectangle {
                visible: CaptureService.recording
                width: parent.width
                height: 112
                radius: 16
                color: stopMouse.pressed
                    ? Qt.alpha(Theme.recording, 0.28)
                    : stopMouse.containsMouse
                        ? Qt.alpha(Theme.recording, 0.22)
                        : Qt.alpha(Theme.recording, 0.16)
                border.width: 1
                border.color: Qt.alpha(Theme.recording, stopMouse.containsMouse ? 0.72 : 0.5)
                scale: stopMouse.pressed ? Theme.pressedScale : 1

                Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                Row {
                    anchors.centerIn: parent
                    spacing: 16

                    Text {
                        text: "󰓛"
                        color: Theme.recording
                        font.family: Theme.iconFont
                        font.pixelSize: 32
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        Text {
                            text: "Stop Recording · " + CaptureService.recordElapsedText
                            color: Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.fontSize + 2
                            font.weight: Font.Bold
                        }
                        Text {
                            text: "Capturing " + CaptureService.recordTargetLabel + " · click to stop and save"
                            color: Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.smallFontSize
                        }
                    }
                }

                MouseArea {
                    id: stopMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        CaptureService.stopRecording();
                        ShellState.closeOverlay();
                    }
                }
            }

            // Recording Options Row: System Audio | Mic | FPS | Quality
            Row {
                width: parent.width
                spacing: 8

                Rectangle {
                    width: (parent.width - 24) / 4
                    height: 44
                    radius: 12
                    color: StateStore.recordAudioOutput ? Theme.chipActive : sysMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: StateStore.recordAudioOutput || sysMouse.containsMouse ? Theme.borderStrong : Theme.border
                    scale: sysMouse.pressed ? Theme.pressedScale : 1

                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Text { text: "󰕾"; color: StateStore.recordAudioOutput ? Theme.accent : Theme.subtle; font.family: Theme.iconFont; font.pixelSize: 15 }
                        Text { text: "System"; color: StateStore.recordAudioOutput ? Theme.foreground : Theme.muted; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium }
                    }
                    MouseArea {
                        id: sysMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            StateStore.recordAudioOutput = !StateStore.recordAudioOutput;
                            StateStore.saveSoon();
                        }
                    }
                }

                Rectangle {
                    width: (parent.width - 24) / 4
                    height: 44
                    radius: 12
                    color: StateStore.recordAudioInput ? Theme.chipActive : micMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: StateStore.recordAudioInput || micMouse.containsMouse ? Theme.borderStrong : Theme.border
                    scale: micMouse.pressed ? Theme.pressedScale : 1

                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Text { text: root.micMuted ? "󰍭" : "󰍬"; color: root.micMuted ? Theme.critical : StateStore.recordAudioInput ? Theme.accent : Theme.subtle; font.family: Theme.iconFont; font.pixelSize: 15 }
                        Text { text: root.micMuted ? "Mic muted" : "Mic"; color: StateStore.recordAudioInput ? Theme.foreground : Theme.muted; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium }
                    }
                    MouseArea {
                        id: micMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            StateStore.recordAudioInput = !StateStore.recordAudioInput;
                            StateStore.saveSoon();
                        }
                    }
                }

                Rectangle {
                    width: (parent.width - 24) / 4
                    height: 44
                    radius: 12
                    color: fpsMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: fpsMouse.containsMouse ? Theme.borderStrong : Theme.border
                    scale: fpsMouse.pressed ? Theme.pressedScale : 1

                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: StateStore.recordFps + " FPS"
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: fpsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            StateStore.recordFps = StateStore.recordFps === 60 ? 30 : 60;
                            StateStore.saveSoon();
                        }
                    }
                }

                Rectangle {
                    width: (parent.width - 24) / 4
                    height: 44
                    radius: 12
                    color: qualityMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: qualityMouse.containsMouse ? Theme.borderStrong : Theme.border
                    scale: qualityMouse.pressed ? Theme.pressedScale : 1

                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on border.color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: StateStore.recordQuality === "very_high" ? "High+" : "High"
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: qualityMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            StateStore.recordQuality = StateStore.recordQuality === "very_high" ? "high" : "very_high";
                            StateStore.saveSoon();
                        }
                    }
                }
            }
        }
    }
}
