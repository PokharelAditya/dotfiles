pragma ComponentBehavior: Bound

import QtQuick
import ".."

// Expanded Capture Panel: Screenshot & Screen Recording (backed by gpu-screen-recorder)
FocusScope {
    id: root

    Component.onCompleted: forceActiveFocus()
    Keys.onEscapePressed: ShellState.closeOverlay()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Q && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            ShellState.closeOverlay();
            event.accepted = true;
        }
    }

    readonly property bool isRecord: ShellState.captureTab === "record"

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // Header + Tab Switcher (Screenshot | Record)
        Item {
            width: parent.width
            height: 32

            Row {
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
                        border.color: active ? Theme.borderStrong : Theme.transparent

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

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "Capture"
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: Settings.smallFontSize
            }
        }

        // === SCREENSHOT TAB ===
        Column {
            visible: !root.isRecord
            width: parent.width
            spacing: 12

            // 3 Capture Action Cards: Select Region | Select Window | Active Monitor
            Row {
                width: parent.width
                spacing: 10

                Repeater {
                    model: [
                        { id: "region", label: "Select Region", sub: "Drag area", icon: "󰩭" },
                        { id: "window", label: "Select Window", sub: "Click window", icon: "󰖯" },
                        { id: "monitor", label: "Active Monitor", sub: "Full display", icon: "󰍹" }
                    ]

                    Rectangle {
                        required property var modelData
                        width: (parent.width - 20) / 3
                        height: 112
                        radius: 16
                        color: cardMouse.pressed ? Theme.pressed : cardMouse.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1
                        border.color: cardMouse.containsMouse ? Theme.borderStrong : Theme.border

                        Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }

                        Column {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.icon
                                color: Theme.accent
                                font.family: Theme.iconFont
                                font.pixelSize: 28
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
                            onClicked: CaptureService.takeScreenshot(modelData.id)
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
                    color: StateStore.screenshotSave ? Theme.chipActive : Theme.chipSurface
                    border.width: 1
                    border.color: StateStore.screenshotSave ? Theme.borderStrong : Theme.border
                    opacity: (StateStore.screenshotSave && !StateStore.screenshotCopy) ? 0.92 : 1.0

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
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: StateStore.toggleScreenshotSave()
                    }
                }

                // Copy toggle
                Rectangle {
                    width: (parent.width - 10) / 2
                    height: 44
                    radius: 12
                    color: StateStore.screenshotCopy ? Theme.chipActive : Theme.chipSurface
                    border.width: 1
                    border.color: StateStore.screenshotCopy ? Theme.borderStrong : Theme.border
                    opacity: (StateStore.screenshotCopy && !StateStore.screenshotSave) ? 0.92 : 1.0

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
                        anchors.fill: parent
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
                        { id: "monitor", label: "Record Monitor", sub: "Active display -> ~/Videos", icon: "󰍹" },
                        { id: "region", label: "Record Region", sub: "Select area -> ~/Videos", icon: "󰩭" }
                    ]

                    Rectangle {
                        required property var modelData
                        width: (parent.width - 10) / 2
                        height: 112
                        radius: 16
                        color: recCardMouse.pressed ? Theme.pressed : recCardMouse.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1
                        border.color: recCardMouse.containsMouse ? Theme.borderStrong : Theme.border

                        Column {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.icon
                                color: Theme.recording
                                font.family: Theme.iconFont
                                font.pixelSize: 28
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
                            onClicked: CaptureService.startRecording(modelData.id)
                        }
                    }
                }
            }

            Rectangle {
                visible: CaptureService.recording
                width: parent.width
                height: 112
                radius: 16
                color: Qt.alpha(Theme.recording, 0.16)
                border.width: 1
                border.color: Qt.alpha(Theme.recording, 0.5)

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
                    anchors.fill: parent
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
                    color: StateStore.recordAudioOutput ? Theme.chipActive : Theme.chipSurface
                    border.width: 1
                    border.color: StateStore.recordAudioOutput ? Theme.borderStrong : Theme.border

                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Text { text: "󰕾"; color: StateStore.recordAudioOutput ? Theme.accent : Theme.subtle; font.family: Theme.iconFont; font.pixelSize: 15 }
                        Text { text: "System"; color: StateStore.recordAudioOutput ? Theme.foreground : Theme.muted; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium }
                    }
                    MouseArea {
                        anchors.fill: parent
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
                    color: StateStore.recordAudioInput ? Theme.chipActive : Theme.chipSurface
                    border.width: 1
                    border.color: StateStore.recordAudioInput ? Theme.borderStrong : Theme.border

                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Text { text: "󰍬"; color: StateStore.recordAudioInput ? Theme.accent : Theme.subtle; font.family: Theme.iconFont; font.pixelSize: 15 }
                        Text { text: "Mic"; color: StateStore.recordAudioInput ? Theme.foreground : Theme.muted; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium }
                    }
                    MouseArea {
                        anchors.fill: parent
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
                    color: Theme.chipSurface
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: StateStore.recordFps + " FPS"
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        anchors.fill: parent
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
                    color: Theme.chipSurface
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: StateStore.recordQuality === "very_high" ? "High+" : "High"
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        anchors.fill: parent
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
