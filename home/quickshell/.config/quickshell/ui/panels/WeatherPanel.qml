pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import "../.."

// Expanded Weather Box (Open-Meteo current + scrollable hourly + 5-day forecast + city picker)
// Hourly strip scrolls with mouse vertical wheel, touchpad horizontal/vertical (Hyprland natural),
// and h/l or Left/Right keys!
FocusScope {
    id: root

    property bool editingCity: false
    readonly property real desiredHeight: Math.ceil(mainCol.implicitHeight + 32)

    Component.onCompleted: forceActiveFocus()

    function scrollHourlyBy(deltaPx: real, animate: bool): void {
        const maxX = Math.max(0, hourlyFlick.contentWidth - hourlyFlick.width);
        if (maxX <= 0)
            return;
        const target = Math.max(0, Math.min(maxX, hourlyFlick.contentX + deltaPx));
        if (animate) {
            hourlyScrollAnim.stop();
            hourlyScrollAnim.to = target;
            hourlyScrollAnim.restart();
        } else {
            hourlyScrollAnim.stop();
            hourlyFlick.contentX = target;
        }
    }

    NumberAnimation {
        id: hourlyScrollAnim
        target: hourlyFlick
        property: "contentX"
        duration: 170
        easing.type: Easing.OutCubic
    }

    Keys.onPressed: event => {
        if (editingCity)
            return;
        const step = Keybinds.scroll.weather.keyStepPx;
        if (Keybinds.matches("weather", "prevHour", event)) {
            scrollHourlyBy(-step, true);
            event.accepted = true;
        } else if (Keybinds.matches("weather", "nextHour", event)) {
            scrollHourlyBy(step, true);
            event.accepted = true;
        } else if (Keybinds.isClose("weather", event)) {
            ShellState.closeOverlay();
            event.accepted = true;
        }
    }

    function shortDayName(isoDate: string): string {
        if (!isoDate)
            return "";
        const parts = isoDate.split("-");
        if (parts.length !== 3)
            return isoDate;
        const d = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10));
        return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.getDay()];
    }

    function _parseMinutes(hhmm: string, fallbackMin: int): int {
        if (!hhmm || !hhmm.includes(":"))
            return fallbackMin;
        const p = hhmm.split(":");
        const h = parseInt(p[0], 10);
        const m = parseInt(p[1], 10);
        if (isNaN(h))
            return fallbackMin;
        return h * 60 + (isNaN(m) ? 0 : m);
    }

    function isHourDay(timeStr: string): bool {
        const min = _parseMinutes(timeStr, 720);
        const rise = _parseMinutes(WeatherService.sunrise, 390);
        const set = _parseMinutes(WeatherService.sunset, 1080);
        return min >= rise && min < set;
    }

    function colorForCode(code: int, day: bool): color {
        if (code === 0 || code === 1)
            return day ? Theme.warning : Theme.tertiary;
        if (code >= 51)
            return Theme.tertiary;
        return Theme.accent;
    }

    function _handleHourlyWheel(event: var): bool {
        if (editingCity || WeatherService.hourly.length === 0)
            return false;
        const step = Keybinds.scroll.weather.keyStepPx;
        const wcfg = Keybinds.scroll.weather;
        if (!Desktop.isTouchpadWheel(event)) {
            const raw = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
            if (raw > 0)
                scrollHourlyBy(-step, true);
            else if (raw < 0)
                scrollHourlyBy(step, true);
            return true;
        }
        // Touchpad: same natural scroll direction as Hyprland!
        // Swipe LEFT (dx < 0) or UP (dy < 0) -> content moves left -> later hours (+contentX)
        // Swipe RIGHT (dx > 0) or DOWN (dy > 0) -> content moves right -> earlier hours (-contentX)
        const px = event.pixelDelta.x;
        const py = event.pixelDelta.y;
        const ax = event.angleDelta.x;
        const ay = event.angleDelta.y;
        const usePx = (px !== 0 || py !== 0);
        const dx = usePx ? px : (ax / wcfg.touchpadAngleScale);
        const dy = usePx ? py : (ay / wcfg.touchpadAngleScale);
        const primary = Math.abs(dx) >= Math.abs(dy) ? dx : dy;
        scrollHourlyBy(-primary * wcfg.touchpadMultiplier, false);
        return true;
    }

    // Seamless atmospheric top wash synced to current sky condition (clipped cleanly by Island)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 108
        opacity: 0.14
        z: 0
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: root.colorForCode(WeatherService.weatherCode ?? 0, WeatherService.isDay) }
            GradientStop { position: 1.0; color: Theme.transparent }
        }
    }

    Column {
        id: mainCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 16
        spacing: 12
        z: 1

        // Panel-wide wheel handler (mouse wheel / touchpad Hyprland natural scroll over any card)
        WheelHandler {
            enabled: !root.editingCity && WeatherService.hourly.length > 0
            acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
            onWheel: event => {
                if (root._handleHourlyWheel(event))
                    event.accepted = true;
            }
        }

        // Header: Location + City Search + Refresh + Close
        Item {
            width: parent.width
            height: 30

            Row {
                visible: !root.editingCity
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text { text: "󰍎"; color: Theme.accent; font.family: Theme.iconFont; font.pixelSize: 15; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    text: WeatherService.locationName || (WeatherService.loading ? "Locating..." : "Weather")
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Inline city input
            Rectangle {
                visible: root.editingCity
                anchors.left: parent.left
                anchors.right: actionBtns.left
                anchors.rightMargin: 8
                height: 30
                radius: 15
                color: Theme.inputSurface
                border.width: 1
                border.color: Theme.borderStrong

                TextInput {
                    id: cityInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: Text.AlignVCenter
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    text: StateStore.weatherCity
                    Keys.onPressed: event => {
                        if (Keybinds.matches("weather", "commitCity", event)) {
                            WeatherService.setCity(text);
                            root.editingCity = false;
                            root.forceActiveFocus();
                            event.accepted = true;
                        } else if (Keybinds.matches("weather", "cancelCity", event)) {
                            root.editingCity = false;
                            root.forceActiveFocus();
                            event.accepted = true;
                        }
                    }
                }
            }

            Row {
                id: actionBtns
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    width: 28; height: 28; radius: 14
                    color: editM.containsMouse ? Theme.hover : Theme.chipSurface
                    Text { anchors.centerIn: parent; text: root.editingCity ? "󰄬" : "󰏫"; color: Theme.muted; font.family: Theme.iconFont; font.pixelSize: 13 }
                    MouseArea {
                        id: editM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.editingCity) {
                                WeatherService.setCity(cityInput.text);
                                root.editingCity = false;
                                root.forceActiveFocus();
                            } else {
                                root.editingCity = true;
                                cityInput.text = StateStore.weatherCity;
                                cityInput.forceActiveFocus();
                            }
                        }
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 14
                    color: refM.containsMouse ? Theme.hover : Theme.chipSurface
                    Text {
                        anchors.centerIn: parent
                        text: "󰑐"
                        color: WeatherService.loading ? Theme.accent : Theme.muted
                        font.family: Theme.iconFont
                        font.pixelSize: 14
                        RotationAnimation on rotation {
                            from: 0; to: 360
                            duration: 900
                            loops: Animation.Infinite
                            running: WeatherService.loading && root.visible
                        }
                    }
                    MouseArea { id: refM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: WeatherService.refresh() }
                }

                Rectangle {
                    width: 28; height: 28; radius: 14
                    color: clsM.containsMouse ? Theme.hover : Theme.chipSurface
                    Text { anchors.centerIn: parent; text: "󰅖"; color: Theme.muted; font.family: Theme.iconFont; font.pixelSize: 13 }
                    MouseArea { id: clsM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ShellState.closeOverlay() }
                }
            }
        }

        // Current conditions hero card
        ClippingRectangle {
            width: parent.width
            height: 94
            radius: 16
            color: Theme.chipSurface
            border.width: 1
            border.color: Theme.border
            contentUnderBorder: false

            // Smooth atmospheric top-edge sky tint clipped cleanly to hero card corners
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 54
                opacity: 0.18
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop {
                        position: 0.0
                        color: root.colorForCode(WeatherService.weatherCode ?? 0, WeatherService.isDay)
                    }
                    GradientStop { position: 1.0; color: Theme.transparent }
                }
            }

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14

                Text {
                    id: heroGlyph
                    text: WeatherService.currentIcon
                    color: root.colorForCode(WeatherService.weatherCode ?? 0, WeatherService.isDay)
                    font.family: Theme.iconFont
                    font.pixelSize: 44
                    anchors.verticalCenter: parent.verticalCenter

                    transform: Translate {
                        id: heroFloat
                        y: 0
                    }

                    SequentialAnimation {
                        running: root.visible && WeatherService.ready
                        loops: Animation.Infinite
                        NumberAnimation { target: heroFloat; property: "y"; to: -3; duration: 2200; easing.type: Easing.InOutSine }
                        NumberAnimation { target: heroFloat; property: "y"; to: 3; duration: 2200; easing.type: Easing.InOutSine }
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: WeatherService.ready ? (Math.round(WeatherService.temperature) + "°C") : "--°C"
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: 30
                        font.weight: Font.Bold
                    }

                    Text {
                        text: WeatherService.errorText !== ""
                            ? WeatherService.errorText
                            : (WeatherService.conditionText + " · Feels " + Math.round(WeatherService.apparentTemp) + "°C")
                        color: WeatherService.errorText !== "" ? Theme.critical : Theme.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                }
            }

            Column {
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Row {
                    anchors.right: parent.right
                    spacing: 6
                    Text { text: "󰖎"; color: Theme.tertiary; font.family: Theme.iconFont; font.pixelSize: 13 }
                    Text { text: WeatherService.humidity + "%"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 12 }
                }
                Row {
                    anchors.right: parent.right
                    spacing: 6
                    Text { text: "󰖝"; color: Theme.muted; font.family: Theme.iconFont; font.pixelSize: 13 }
                    Text { text: Math.round(WeatherService.windSpeed) + " km/h"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 12 }
                }
                Row {
                    visible: WeatherService.sunrise !== ""
                    anchors.right: parent.right
                    spacing: 6
                    Text { text: "󰖜"; color: Theme.warning; font.family: Theme.iconFont; font.pixelSize: 13 }
                    Text { text: WeatherService.sunrise + " / " + WeatherService.sunset; color: Theme.subtle; font.family: Theme.fontFamily; font.pixelSize: 11 }
                }
            }
        }

        // Hourly strip (scrollable by mouse, touchpad, h/l, Left/Right!)
        Flickable {
            id: hourlyFlick
            visible: WeatherService.hourly.length > 0
            width: parent.width
            height: 70
            contentWidth: hourlyRow.implicitWidth
            clip: true
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds

            // Dedicated wheel handler on the strip itself so touchpad horizontal swipe is boosted (not 0.25x slow!)
            WheelHandler {
                acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
                onWheel: event => {
                    if (root._handleHourlyWheel(event))
                        event.accepted = true;
                }
            }

            Row {
                id: hourlyRow
                spacing: 8

                Repeater {
                    model: WeatherService.hourly

                    Rectangle {
                        id: hourTile
                        required property var modelData
                        required property int index
                        readonly property bool daySlot: root.isHourDay(modelData.time)
                        width: 54
                        height: 70
                        radius: 13
                        color: index === 0 ? Qt.alpha(Theme.accent, 0.16) : Theme.chipSurface
                        border.width: 1
                        border.color: index === 0 ? Theme.borderStrong : Theme.border

                        Column {
                            anchors.centerIn: parent
                            spacing: 3

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: hourTile.index === 0 ? "Now" : hourTile.modelData.time
                                color: hourTile.index === 0 ? Theme.accent : Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: hourTile.index === 0 ? Font.Bold : Font.Normal
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: WeatherService.iconForCode(hourTile.modelData.code, hourTile.daySlot)
                                color: root.colorForCode(hourTile.modelData.code, hourTile.daySlot)
                                font.family: Theme.iconFont
                                font.pixelSize: 17
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: hourTile.modelData.temp + "°"
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }
        }

        // 5-Day Forecast card with proportional temperature range bars
        Rectangle {
            visible: WeatherService.daily.length > 0
            width: parent.width
            height: dailyCol.implicitHeight + 16
            radius: 14
            color: Theme.chipSurface
            border.width: 1
            border.color: Theme.border

            Column {
                id: dailyCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 8
                spacing: 4

                readonly property real weekMin: {
                    let m = 999;
                    for (const d of WeatherService.daily) m = Math.min(m, Number(d.min));
                    return m < 999 ? m : 0;
                }
                readonly property real weekMax: {
                    let m = -999;
                    for (const d of WeatherService.daily) m = Math.max(m, Number(d.max));
                    return m > -999 ? m : 1;
                }
                readonly property real weekSpan: Math.max(1, weekMax - weekMin)

                Repeater {
                    id: dailyRep
                    model: WeatherService.daily

                    Item {
                        id: dailyRow
                        required property var modelData
                        required property int index
                        width: parent.width
                        height: 24

                        readonly property real lowRatio: Math.max(0, Math.min(1, (Number(modelData.min) - dailyCol.weekMin) / dailyCol.weekSpan))
                        readonly property real highRatio: Math.max(lowRatio + 0.08, Math.min(1, (Number(modelData.max) - dailyCol.weekMin) / dailyCol.weekSpan))

                        Rectangle {
                            visible: dailyRow.index > 0
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: Qt.alpha(Theme.separator, 0.55)
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: index === 0 ? "Today" : root.shortDayName(modelData.date)
                            color: index === 0 ? Theme.foreground : Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: index === 0 ? Font.DemiBold : Font.Normal
                            width: 48
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 54
                            anchors.verticalCenter: parent.verticalCenter
                            text: WeatherService.iconForCode(modelData.code, true)
                            color: root.colorForCode(modelData.code, true)
                            font.family: Theme.iconFont
                            font.pixelSize: 15
                        }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 80
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(40, parent.width - 246)
                            elide: Text.ElideRight
                            text: WeatherService.labelForCode(modelData.code)
                            color: Theme.subtle
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7

                            Text {
                                width: 28
                                horizontalAlignment: Text.AlignRight
                                text: modelData.min + "°"
                                color: Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                            }

                            // Proportional min-to-max temperature range capsule
                            ClippingRectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 78
                                height: 5
                                radius: 2.5
                                color: Theme.sliderTrack
                                contentUnderBorder: false

                                Rectangle {
                                    x: parent.width * dailyRow.lowRatio
                                    width: Math.max(6, parent.width * (dailyRow.highRatio - dailyRow.lowRatio))
                                    height: parent.height
                                    radius: 2.5
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: Theme.tertiary }
                                        GradientStop { position: 1.0; color: Theme.warning }
                                    }
                                }
                            }

                            Text {
                                width: 28
                                horizontalAlignment: Text.AlignLeft
                                text: modelData.max + "°"
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }
        }
    }
}
