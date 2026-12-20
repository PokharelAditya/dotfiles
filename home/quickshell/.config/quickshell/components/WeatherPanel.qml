pragma ComponentBehavior: Bound

import QtQuick
import ".."

// Expanded Weather Box (Open-Meteo current + hourly + 5-day forecast + city picker)
// Uses dynamic desiredHeight so bottom padding below weekdays always matches top/sides cleanly!
FocusScope {
    id: root

    property bool editingCity: false
    readonly property real desiredHeight: Math.ceil(mainCol.implicitHeight + 32)

    Component.onCompleted: forceActiveFocus()
    Keys.onEscapePressed: {
        if (editingCity)
            editingCity = false;
        else
            ShellState.closeOverlay();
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

    Column {
        id: mainCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 16
        spacing: 12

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
                    Keys.onReturnPressed: {
                        WeatherService.setCity(text);
                        root.editingCity = false;
                    }
                    Keys.onEnterPressed: {
                        WeatherService.setCity(text);
                        root.editingCity = false;
                    }
                    Keys.onEscapePressed: root.editingCity = false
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
                    Text { anchors.centerIn: parent; text: "󰑐"; color: WeatherService.loading ? Theme.accent : Theme.muted; font.family: Theme.iconFont; font.pixelSize: 14 }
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
        Rectangle {
            width: parent.width
            height: 92
            radius: 16
            color: Theme.chipSurface
            border.width: 1
            border.color: Theme.border

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14

                Text {
                    text: WeatherService.currentIcon
                    color: Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: 44
                    anchors.verticalCenter: parent.verticalCenter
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
                            : (WeatherService.conditionText + " · Feels " + Math.round(WeatherService.apparentTemp) + "°")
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

        // Hourly strip (hidden cleanly if empty)
        Flickable {
            visible: WeatherService.hourly.length > 0
            width: parent.width
            height: 70
            contentWidth: hourlyRow.implicitWidth
            clip: true
            flickableDirection: Flickable.HorizontalFlick

            Row {
                id: hourlyRow
                spacing: 8

                Repeater {
                    model: WeatherService.hourly

                    Rectangle {
                        required property var modelData
                        width: 52
                        height: 70
                        radius: 12
                        color: Theme.chipSurface
                        border.width: 1
                        border.color: Theme.border

                        Column {
                            anchors.centerIn: parent
                            spacing: 3

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.time
                                color: Theme.subtle
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: WeatherService.iconForCode(modelData.code, true)
                                color: Theme.accent
                                font.family: Theme.iconFont
                                font.pixelSize: 16
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.temp + "°"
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

        // 5-Day Forecast (exact height, no excess blank space underneath!)
        Column {
            visible: WeatherService.daily.length > 0
            width: parent.width
            spacing: 5

            Repeater {
                model: WeatherService.daily

                Item {
                    required property var modelData
                    required property int index
                    width: parent.width
                    height: 22

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: index === 0 ? "Today" : root.shortDayName(modelData.date)
                        color: index === 0 ? Theme.foreground : Theme.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: index === 0 ? Font.DemiBold : Font.Normal
                        width: 60
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 76
                        anchors.verticalCenter: parent.verticalCenter
                        text: WeatherService.iconForCode(modelData.code, true)
                        color: Theme.accent
                        font.family: Theme.iconFont
                        font.pixelSize: 15
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 106
                        anchors.verticalCenter: parent.verticalCenter
                        text: WeatherService.labelForCode(modelData.code)
                        color: Theme.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            text: modelData.min + "°"
                            color: Theme.subtle
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }
                        Text {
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
