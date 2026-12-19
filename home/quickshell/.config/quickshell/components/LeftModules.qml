pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import ".."

// Left side of workspaces (visual order left -> right:
// Weather icon | Date & Time [symmetrical auto-expand when media not playing] | Media [spinning art + cava/marquee])
Row {
    id: root

    spacing: 4
    height: Settings.workspaceHeight + 4

    // 1. Weather Icon (click opens Weather Box)
    BarButton {
        id: weatherBtn
        icon: WeatherService.currentIcon
        iconColor: Theme.muted
        horizontalPadding: 6
        tooltip: WeatherService.ready
            ? (WeatherService.locationName + "\n" + Math.round(WeatherService.temperature) + "°C · " + WeatherService.conditionText + "\nClick for forecast")
            : "Weather · Click to load"
        onClicked: button => {
            if (button === Qt.LeftButton)
                ShellState.openWeather();
        }
    }

    // 2. Date & Time Pill
    // - When media is NOT playing (visualizer/title hidden): date/week stays EXPANDED by default for symmetry!
    // - When media IS playing: date/week shrinks cleanly, and still expands smoothly on hover!
    // - Clicking opens the Dual International + Nepali Calendar!
    Rectangle {
        id: clockPill
        implicitWidth: clockRow.implicitWidth + 14
        implicitHeight: root.height
        radius: height / 2
        color: clockMouse.pressed ? Theme.pressed : clockMouse.containsMouse ? Theme.hover : Theme.transparent

        Behavior on color {
            ColorAnimation { duration: Settings.fastAnimationDuration }
        }

        Row {
            id: clockRow
            anchors.centerIn: parent
            spacing: 0

            // Date/week slot: expanded by default when media isn't playing, or on hover anytime!
            ExpandableSlot {
                expanded: !MediaService.isPlaying || clockMouse.containsMouse
                alignRight: true
                contentWidth: dateRow.implicitWidth

                Row {
                    id: dateRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5

                    Text {
                        text: Qt.formatDateTime(Desktop.date, Settings.dateFormat)
                        textFormat: Text.PlainText
                        color: Theme.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.fontSize
                        font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: "·"
                        color: Theme.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.fontSize
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Item { width: 2; height: 1 }
                }
            }

            Text {
                text: Qt.formatDateTime(Desktop.date, Settings.timeFormat)
                textFormat: Text.PlainText
                color: Theme.foreground
                font.family: Theme.fontFamily
                font.pixelSize: Settings.fontSize
                font.weight: Font.DemiBold
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: clockMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ShellState.openCalendar()
        }

        Hint {
            target: clockPill
            text: Qt.formatDateTime(Desktop.date, "dddd, d MMMM yyyy") + "\nClick for English / Nepali Calendar"
            shown: clockMouse.containsMouse && !clockMouse.pressed
        }
    }

    // Divider before Media pill (only when a media player exists)
    Item {
        visible: MediaService.hasMedia
        width: 5
        height: root.height

        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: 12
            color: Theme.separator
        }
    }

    // 3. Media Pill (immediately left of Workspaces)
    // - Playing: spinning circular album art + Cava visualizer (or scrolling title marquee if visualizer off)
    // - Paused/inactive: non-spinning circular album art/icon ONLY
    // - Click: opens expanded Media Panel with all players & controls
    Rectangle {
        id: mediaPill
        visible: MediaService.hasMedia
        implicitWidth: mediaRow.implicitWidth + 10
        implicitHeight: root.height
        radius: height / 2
        color: mediaMouse.pressed
            ? Theme.pressed
            : mediaMouse.containsMouse
                ? Theme.hover
                : mediaPulseHighlight
                    ? Theme.chipActive
                    : Theme.transparent

        property bool mediaPulseHighlight: false

        Connections {
            target: ShellState
            function onMediaPulseRevisionChanged(): void {
                mediaPill.mediaPulseHighlight = true;
                pulseOffTimer.restart();
            }
        }

        Timer {
            id: pulseOffTimer
            interval: 650
            onTriggered: mediaPill.mediaPulseHighlight = false
        }

        Behavior on color {
            ColorAnimation { duration: 220 }
        }

        Row {
            id: mediaRow
            anchors.centerIn: parent
            spacing: 0

            // Circular album art / music disc (spins smoothly ONLY while playing!)
            Item {
                width: 22
                height: 22
                anchors.verticalCenter: parent.verticalCenter

                ClippingRectangle {
                    id: discClip
                    anchors.fill: parent
                    radius: 11
                    color: Theme.chipSurface
                    border.width: 1
                    border.color: MediaService.isPlaying ? Theme.borderStrong : Theme.border

                    Image {
                        id: artImg
                        anchors.fill: parent
                        source: MediaService.trackArtUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        visible: status === Image.Ready
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: artImg.status !== Image.Ready
                        text: "󰎈"
                        color: MediaService.isPlaying ? Theme.accent : Theme.muted
                        font.family: Theme.iconFont
                        font.pixelSize: 12
                    }

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 9000
                        loops: Animation.Infinite
                        running: true
                        paused: !(MediaService.isPlaying && ShellState.barsVisible && !ShellState.locked)
                    }
                }
            }

            // Visualizer OR Scrolling Title Marquee (equivalent width to Date/Week for symmetry!)
            ExpandableSlot {
                expanded: MediaService.isPlaying
                contentWidth: dateRow.implicitWidth

                Item {
                    width: dateRow.implicitWidth
                    height: root.height

                    // A) Cava Visualizer (when visualizer enabled)
                    Row {
                        id: cavaRow
                        visible: MediaService.visualizerEnabled
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        spacing: 3
                        height: 16

                        Repeater {
                            model: 8

                            Rectangle {
                                required property int index
                                readonly property int level: MediaService.cavaBars[index] ?? 0
                                width: 5
                                height: Math.max(3, Math.round(3 + (level / 100.0) * 13))
                                radius: 2.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: Qt.lighter(Theme.accent, 1.0 + (level / 320.0))

                                Behavior on height {
                                    NumberAnimation { duration: 48; easing.type: Easing.OutQuad }
                                }
                            }
                        }
                    }

                    // B) Smooth right-to-left scrolling title banner (when visualizer off)
                    Item {
                        id: marqueeClip
                        visible: !MediaService.visualizerEnabled
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 7
                        width: dateRow.implicitWidth - 9
                        height: root.height
                        clip: true

                        property real offset: 0
                        readonly property real textW: marqueeText.implicitWidth
                        readonly property bool needsScroll: textW > width

                        Text {
                            id: marqueeText
                            anchors.verticalCenter: parent.verticalCenter
                            x: marqueeClip.needsScroll ? -marqueeClip.offset : 0
                            text: MediaService.bannerText
                            textFormat: Text.PlainText
                            color: Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.smallFontSize + 1
                            font.weight: Font.Medium
                        }

                        Text {
                            visible: marqueeClip.needsScroll
                            anchors.verticalCenter: parent.verticalCenter
                            x: marqueeText.x + marqueeClip.textW + 24
                            text: MediaService.bannerText
                            textFormat: Text.PlainText
                            color: Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.smallFontSize + 1
                            font.weight: Font.Medium
                        }

                        NumberAnimation {
                            target: marqueeClip
                            property: "offset"
                            from: 0
                            to: marqueeClip.textW + 24
                            duration: Math.max(3000, Math.round((marqueeClip.textW + 24) * 38))
                            loops: Animation.Infinite
                            running: marqueeClip.visible && marqueeClip.needsScroll && MediaService.isPlaying && ShellState.barsVisible
                        }
                    }
                }
            }
        }

        MouseArea {
            id: mediaMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: event => {
                if (event.button === Qt.MiddleButton || event.button === Qt.RightButton)
                    MediaService.togglePlaying();
                else
                    ShellState.openMedia();
            }
            onWheel: event => {
                if (event.angleDelta.y > 0)
                    MediaService.previous();
                else if (event.angleDelta.y < 0)
                    MediaService.next();
                event.accepted = true;
            }
        }

        Hint {
            target: mediaPill
            text: MediaService.bannerText + "\n" + (MediaService.isPlaying ? "Playing" : "Paused") + " · Click for Media Controls"
            shown: mediaMouse.containsMouse && !mediaMouse.pressed
        }
    }
}
