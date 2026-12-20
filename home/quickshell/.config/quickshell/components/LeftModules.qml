pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import ".."

// Left side of workspaces (visual order left -> right:
// Weather icon | Date & Time [left=Calendar, right=Timer] | Media [spinning art + cava/marquee])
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
            ? (WeatherService.locationName + "\n" + Math.round(WeatherService.temperature) + "°C · " + WeatherService.conditionText)
            : "Weather"
        onClicked: button => {
            if (button === Qt.LeftButton)
                ShellState.openWeather();
        }
    }

    // 2. Date & Time Pill
    // - Left-click: Dual International + Nepali Calendar
    // - Right-click: Timer / Stopwatch / Screen Time panel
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
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: event => {
                if (event.button === Qt.RightButton)
                    ShellState.openTimer("timer");
                else
                    ShellState.openCalendar();
            }
        }

        Hint {
            target: clockPill
            text: Qt.formatDateTime(Desktop.date, "dddd, d MMMM yyyy")
            shown: clockMouse.containsMouse && !clockMouse.pressed
        }
    }

    // Divider before Media pill (only when a valid media player exists)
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

    // 3. Media Pill (immediately left of Workspaces, synced to most recent player / playerctld!)
    // - Left-click: Media Panel | Right/Middle-click: Play/Pause
    // - Vertical scroll (mouse & touchpad Hyprland direction): Prev/Next track
    // - Horizontal touchpad swipe (+/-1%) or Shift+mouse scroll (+/-5%): Per-app PipeWire volume!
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
                : Theme.transparent

        Behavior on color {
            ColorAnimation { duration: Settings.fastAnimationDuration }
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

            // Visualizer (tight width with no excess gap!) OR Scrolling Title Marquee
            ExpandableSlot {
                expanded: MediaService.isPlaying
                contentWidth: MediaService.visualizerEnabled
                    ? (cavaRow.implicitWidth + 9)
                    : dateRow.implicitWidth

                Item {
                    width: MediaService.visualizerEnabled
                        ? (cavaRow.implicitWidth + 9)
                        : dateRow.implicitWidth
                    height: root.height

                    // A) Cava Visualizer (tight right spacing next to Workspaces!)
                    Row {
                        id: cavaRow
                        visible: MediaService.visualizerEnabled
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 7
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
                        width: Math.max(40, dateRow.implicitWidth - 9)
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
            property double lastTrackWheelMs: 0
            property real tpTrackAcc: 0
            property var appVolWheelState: ({ acc: 0 })

            onClicked: event => {
                if (event.button === Qt.MiddleButton || event.button === Qt.RightButton)
                    MediaService.toggleBarPlaying();
                else
                    ShellState.openMedia();
            }

            onWheel: event => {
                const isTp = Desktop.isTouchpadWheel(event);
                const shiftHeld = !!(event.modifiers & Qt.ShiftModifier);
                const ax = event.angleDelta.x;
                const ay = event.angleDelta.y;
                const px = event.pixelDelta.x;
                const py = event.pixelDelta.y;
                const isHorizontal = Math.abs(px !== 0 || py !== 0 ? px : ax) > Math.abs(px !== 0 || py !== 0 ? py : ay);

                // Horizontal touchpad swipe OR Shift+scroll controls THIS app's PipeWire volume!
                if (shiftHeld || isHorizontal) {
                    if (!isTp) {
                        const raw = ay !== 0 ? ay : ax;
                        if (raw > 0)
                            MediaService.adjustBarAppVolumeBy(Settings.volumeStep);
                        else if (raw < 0)
                            MediaService.adjustBarAppVolumeBy(-Settings.volumeStep);
                    } else {
                        const d = Desktop.consumeLevelWheel(event, appVolWheelState, Settings.volumeStep, Settings.volumeTouchpadStep, 6);
                        if (d !== 0)
                            MediaService.adjustBarAppVolumeBy(d);
                    }
                    event.accepted = true;
                    return;
                }

                // Vertical scroll: same direction as Hyprland for prev/next track!
                // (Mouse up / Touchpad fingers down => angleDelta.y > 0 => Previous)
                // (Mouse down / Touchpad fingers up => angleDelta.y < 0 => Next)
                const now = Date.now();
                if (!isTp) {
                    if (now - lastTrackWheelMs >= 180) {
                        lastTrackWheelMs = now;
                        if (ay > 0)
                            MediaService.barPrevious();
                        else if (ay < 0)
                            MediaService.barNext();
                    }
                } else {
                    const dy = py !== 0 ? py : (ay / 3.0);
                    tpTrackAcc += dy;
                    if (Math.abs(tpTrackAcc) >= 20) {
                        const dir = tpTrackAcc > 0 ? 1 : -1;
                        tpTrackAcc = 0;
                        if (now - lastTrackWheelMs >= 260) {
                            lastTrackWheelMs = now;
                            if (dir > 0)
                                MediaService.barPrevious();
                            else
                                MediaService.barNext();
                        }
                    }
                }
                event.accepted = true;
            }
        }

        Hint {
            target: mediaPill
            text: MediaService.bannerText + "\n" + (MediaService.isPlaying ? "Playing" : "Paused") + " · " + MediaService.playerIdentity
            shown: mediaMouse.containsMouse && !mediaMouse.pressed
        }
    }
}
