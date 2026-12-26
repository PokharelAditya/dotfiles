pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import "../.."

// Expanded Performance Details Panel (merged from left & right performance bars)
FocusScope {
    id: root

    Component.onCompleted: forceActiveFocus()
    Keys.onPressed: event => {
        if (Keybinds.matches("performance", "cycleProfile", event)) {
            if (!event.isAutoRepeat)
                ProfileService.cycle();
            event.accepted = true;
        } else if (Keybinds.isClose("performance", event)) {
            ShellState.closeOverlay();
            event.accepted = true;
        }
    }

    readonly property bool hasGpu: PerfService.dgpuAvailable

    // Seamless top-edge atmospheric wash (follows active profile, zero hard circle edge!)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 110
        opacity: 0.14
        z: 0
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop {
                position: 0.0
                color: ProfileService.profile === "performance"
                    ? Theme.warning
                    : ProfileService.profile === "quiet"
                        ? Theme.tertiary
                        : Theme.accent
            }
            GradientStop { position: 1.0; color: Theme.transparent }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12
        z: 1

        // Header
        Item {
            width: parent.width
            height: 26

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Text {
                    text: "󰘚"
                    color: Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: 16
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: "System Performance"
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize + 1
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Rectangle {
                    visible: ProfileService.available
                    width: profRow.implicitWidth + 14
                    height: 24
                    radius: 12
                    color: profPerfMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: profPerfMouse.containsMouse ? Theme.borderStrong : Theme.border

                    Row {
                        id: profRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text {
                            text: ProfileService.icon
                            color: ProfileService.profile === "performance"
                                ? Theme.warning
                                : ProfileService.profile === "quiet"
                                    ? Theme.tertiary
                                    : Theme.accent
                            font.family: Theme.iconFont
                            font.pixelSize: 12
                        }
                        Text { text: ProfileService.label; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 11; font.weight: Font.Medium }
                    }

                    MouseArea {
                        id: profPerfMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ProfileService.cycle()
                    }
                }

                Rectangle {
                    width: 24; height: 24; radius: 12
                    color: closeM.containsMouse ? Theme.hover : Theme.chipSurface
                    Text { anchors.centerIn: parent; text: "󰅖"; color: Theme.muted; font.family: Theme.iconFont; font.pixelSize: 12 }
                    MouseArea { id: closeM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ShellState.closeOverlay() }
                }
            }
        }

        // Top Row: CPU & dGPU Cards
        Row {
            width: parent.width
            spacing: 10

            // CPU Card
            ClippingRectangle {
                width: root.hasGpu ? (parent.width - 10) / 2 : parent.width
                height: 162
                radius: 16
                color: Theme.chipSurface
                border.width: 1
                border.color: PerfService.cpuUsage >= 85 ? Qt.alpha(Theme.critical, 0.55) : Theme.border
                contentUnderBorder: false

                Behavior on border.color { ColorAnimation { duration: 280 } }

                // Smooth top-edge heat tint clipped pixel-perfectly to card radius
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 44
                    opacity: 0.12 + (PerfService.cpuUsage / 100.0) * 0.18
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: PerfService.cpuUsage >= 85 ? Theme.critical : Theme.accent }
                        GradientStop { position: 1.0; color: Theme.transparent }
                    }
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 9

                    Item {
                        width: parent.width
                        height: 24

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7
                            Rectangle {
                                width: 24; height: 24; radius: 8
                                color: Qt.alpha(PerfService.cpuUsage >= 85 ? Theme.critical : Theme.accent, 0.16)
                                anchors.verticalCenter: parent.verticalCenter
                                Text { anchors.centerIn: parent; text: "󰘚"; color: PerfService.cpuUsage >= 85 ? Theme.critical : Theme.accent; font.family: Theme.iconFont; font.pixelSize: 14 }
                            }
                            Text { text: "CPU"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: PerfService.cpuUsage + "%"
                            color: PerfService.cpuUsage >= 85 ? Theme.critical : Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 20
                            font.weight: Font.Bold
                        }
                    }

                    // Gradient usage bar with subtle leading specular tip
                    ClippingRectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Theme.sliderTrack
                        contentUnderBorder: false

                        Rectangle {
                            id: cpuBarFill
                            readonly property color barTone: PerfService.cpuUsage >= 85 ? Theme.critical : Theme.accent
                            width: Math.max(PerfService.cpuUsage > 0 ? 6 : 0, parent.width * Math.min(1, PerfService.cpuUsage / 100.0))
                            height: parent.height
                            radius: 3
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Qt.alpha(cpuBarFill.barTone, 0.58) }
                                GradientStop { position: 1.0; color: cpuBarFill.barTone }
                            }
                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }
                    }

                    // Metrics grid
                    Grid {
                        width: parent.width
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 8

                        // Temp
                        Row {
                            width: (parent.width - 8) / 2
                            spacing: 5
                            Text { text: "󰔏"; color: PerfService.cpuTemp >= 85 ? Theme.critical : PerfService.cpuTemp >= 70 ? Theme.warning : Theme.accent; font.family: Theme.iconFont; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: PerfService.cpuTemp + "°C"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                        }

                        // Freq
                        Row {
                            width: (parent.width - 8) / 2
                            spacing: 5
                            Text { text: "󰓅"; color: Theme.muted; font.family: Theme.iconFont; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: PerfService.cpuFreqGhz.toFixed(2) + " GHz"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                        }

                        // Wattage
                        Row {
                            width: (parent.width - 8) / 2
                            spacing: 5
                            Text { text: "󱐋"; color: Theme.warning; font.family: Theme.iconFont; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: PerfService.cpuPowerW > 0 ? (PerfService.cpuPowerW.toFixed(1) + " W") : "-- W"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                        }

                        // CPU Fan RPM + %
                        Row {
                            width: (parent.width - 8) / 2
                            spacing: 5
                            Text {
                                text: "󰈐"
                                color: Theme.accent
                                font.family: Theme.iconFont
                                font.pixelSize: 13
                                anchors.verticalCenter: parent.verticalCenter
                                transformOrigin: Item.Center
                                RotationAnimation on rotation {
                                    from: 0; to: 360
                                    duration: Math.max(420, 2600 - Math.min(100, PerfService.cpuFanPct) * 21)
                                    loops: Animation.Infinite
                                    running: true
                                    paused: !root.visible || PerfService.cpuFan <= 0
                                }
                            }
                            Text {
                                width: Math.max(20, parent.width - 18)
                                elide: Text.ElideRight
                                text: PerfService.cpuFan >= 0
                                    ? (width < 110
                                        ? (PerfService.cpuFan + " · " + PerfService.cpuFanPct + "%")
                                        : (PerfService.cpuFan + " RPM (" + PerfService.cpuFanPct + "%)"))
                                    : "--"
                                color: Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    // Symmetrical bottom status row (matches dGPU VRAM row)
                    Row {
                        width: parent.width
                        spacing: 6
                        Text {
                            text: ProfileService.available ? ProfileService.icon : "󰔏"
                            color: PerfService.cpuTemp >= 85
                                ? Theme.critical
                                : PerfService.cpuTemp >= 70
                                    ? Theme.warning
                                    : Theme.accent
                            font.family: Theme.iconFont
                            font.pixelSize: 13
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            width: Math.max(40, parent.width - 19)
                            elide: Text.ElideRight
                            text: (ProfileService.available ? (ProfileService.label + " · ") : "")
                                + (PerfService.cpuTemp >= 85 ? "Thermal high" : PerfService.cpuTemp >= 70 ? "Warm load" : "Thermals cool")
                            color: Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            // dGPU Card (only when dGPU is active/available)
            ClippingRectangle {
                visible: root.hasGpu
                width: (parent.width - 10) / 2
                height: 162
                radius: 16
                color: Theme.chipSurface
                border.width: 1
                border.color: PerfService.gpuUsage >= 85 ? Qt.alpha(Theme.critical, 0.55) : Theme.border
                contentUnderBorder: false

                Behavior on border.color { ColorAnimation { duration: 280 } }

                // Smooth top-edge heat tint clipped pixel-perfectly to card radius
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 44
                    opacity: 0.12 + (PerfService.gpuUsage / 100.0) * 0.18
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: PerfService.gpuUsage >= 85 ? Theme.critical : Theme.tertiary }
                        GradientStop { position: 1.0; color: Theme.transparent }
                    }
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 9

                    Item {
                        width: parent.width
                        height: 24

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7
                            Rectangle {
                                width: 24; height: 24; radius: 8
                                color: Qt.alpha(PerfService.gpuUsage >= 85 ? Theme.critical : Theme.tertiary, 0.16)
                                anchors.verticalCenter: parent.verticalCenter
                                Text { anchors.centerIn: parent; text: "󰢮"; color: PerfService.gpuUsage >= 85 ? Theme.critical : Theme.tertiary; font.family: Theme.iconFont; font.pixelSize: 14 }
                            }
                            Text { text: "dGPU"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 14; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: PerfService.gpuUsage + "%"
                            color: PerfService.gpuUsage >= 85 ? Theme.critical : Theme.tertiary
                            font.family: Theme.fontFamily
                            font.pixelSize: 20
                            font.weight: Font.Bold
                        }
                    }

                    // Gradient usage bar
                    ClippingRectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Theme.sliderTrack
                        contentUnderBorder: false

                        Rectangle {
                            id: gpuBarFill
                            readonly property color barTone: PerfService.gpuUsage >= 85 ? Theme.critical : Theme.tertiary
                            width: Math.max(PerfService.gpuUsage > 0 ? 6 : 0, parent.width * Math.min(1, PerfService.gpuUsage / 100.0))
                            height: parent.height
                            radius: 3
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Qt.alpha(gpuBarFill.barTone, 0.58) }
                                GradientStop { position: 1.0; color: gpuBarFill.barTone }
                            }
                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }
                    }

                    // Metrics grid
                    Grid {
                        width: parent.width
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 8

                        // Temp
                        Row {
                            width: (parent.width - 8) / 2
                            spacing: 5
                            Text { text: "󰔏"; color: PerfService.gpuTemp >= 82 ? Theme.critical : PerfService.gpuTemp >= 70 ? Theme.warning : Theme.tertiary; font.family: Theme.iconFont; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: PerfService.gpuTemp + "°C"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                        }

                        // Freq
                        Row {
                            width: (parent.width - 8) / 2
                            spacing: 5
                            Text { text: "󰓅"; color: Theme.muted; font.family: Theme.iconFont; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: PerfService.gpuFreqMhz + " MHz"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                        }

                        // Wattage
                        Row {
                            width: (parent.width - 8) / 2
                            spacing: 5
                            Text { text: "󱐋"; color: Theme.warning; font.family: Theme.iconFont; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: PerfService.gpuPowerW.toFixed(1) + " W"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
                        }

                        // GPU Fan RPM + %
                        Row {
                            width: (parent.width - 8) / 2
                            spacing: 5
                            Text {
                                text: "󰈐"
                                color: Theme.tertiary
                                font.family: Theme.iconFont
                                font.pixelSize: 13
                                anchors.verticalCenter: parent.verticalCenter
                                transformOrigin: Item.Center
                                RotationAnimation on rotation {
                                    from: 0; to: 360
                                    duration: Math.max(420, 2600 - Math.min(100, PerfService.gpuFanPct) * 21)
                                    loops: Animation.Infinite
                                    running: true
                                    paused: !root.visible || PerfService.gpuFan <= 0
                                }
                            }
                            Text {
                                width: Math.max(20, parent.width - 18)
                                elide: Text.ElideRight
                                text: PerfService.gpuFan >= 0
                                    ? (width < 110
                                        ? (PerfService.gpuFan + " · " + PerfService.gpuFanPct + "%")
                                        : (PerfService.gpuFan + " RPM (" + PerfService.gpuFanPct + "%)"))
                                    : "--"
                                color: Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    // VRAM row
                    Row {
                        width: parent.width
                        spacing: 6
                        Text { text: ""; color: Theme.tertiary; font.family: Theme.iconFont; font.pixelSize: 13; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            width: Math.max(40, parent.width - 19)
                            elide: Text.ElideRight
                            text: "VRAM " + PerfService.gpuVram + "% · " + PerfService.gpuVramUsedGb.toFixed(1) + " / " + PerfService.gpuVramTotalGb.toFixed(1) + " GiB"
                            color: Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }
        }

        // Bottom Section: Memory, Swap, Disk
        Column {
            width: parent.width
            spacing: 8

            Repeater {
                model: [
                    {
                        icon: "",
                        label: "Memory",
                        pct: PerfService.memUsage,
                        detail: PerfService.memUsedGb.toFixed(1) + " / " + PerfService.memTotalGb.toFixed(1) + " GiB",
                        tint: PerfService.memUsage >= 88 ? Theme.critical : Theme.accent
                    },
                    {
                        icon: "󰓡",
                        label: "Swap",
                        pct: PerfService.swapUsage,
                        detail: PerfService.swapTotalGb > 0 ? (PerfService.swapUsedGb.toFixed(1) + " / " + PerfService.swapTotalGb.toFixed(1) + " GiB") : "Disabled",
                        tint: PerfService.swapUsage >= 80 ? Theme.warning : Theme.secondary
                    },
                    {
                        icon: "󰋊",
                        label: "Disk (/)",
                        pct: PerfService.diskUsage,
                        detail: PerfService.diskUsedGb.toFixed(1) + " / " + PerfService.diskTotalGb.toFixed(1) + " GiB",
                        tint: PerfService.diskUsage >= 90 ? Theme.critical : Theme.tertiary
                    }
                ]

                Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 50
                    radius: 13
                    color: Theme.chipSurface
                    border.width: 1
                    border.color: Theme.border

                    Column {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        anchors.topMargin: 8
                        spacing: 6

                        Item {
                            width: parent.width
                            height: 18

                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 7
                                Text { text: modelData.icon; color: modelData.tint; font.family: Theme.iconFont; font.pixelSize: 14 }
                                Text { text: modelData.label; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.DemiBold }
                            }

                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8
                                Text { text: modelData.detail; color: Theme.muted; font.family: Theme.fontFamily; font.pixelSize: 11 }
                                Text { text: modelData.pct + "%"; color: modelData.tint; font.family: Theme.fontFamily; font.pixelSize: 12; font.weight: Font.Bold }
                            }
                        }

                        ClippingRectangle {
                            width: parent.width
                            height: 5
                            radius: 2.5
                            color: Theme.sliderTrack
                            contentUnderBorder: false

                            Rectangle {
                                width: Math.max(modelData.pct > 0 ? 5 : 0, parent.width * Math.min(1, modelData.pct / 100.0))
                                height: parent.height
                                radius: 2.5
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Qt.alpha(modelData.tint, 0.58) }
                                    GradientStop { position: 1.0; color: modelData.tint }
                                }
                                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }
        }
    }
}
