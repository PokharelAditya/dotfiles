pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Widgets
import ".."

// Expanded Media Panel: shows all active MPRIS players, album art, seek bar,
// playback controls, and Cava Visualizer toggle!
FocusScope {
    id: root

    property real displayPosition: MediaService.activePlayer?.position ?? 0

    Component.onCompleted: forceActiveFocus()
    Keys.onEscapePressed: ShellState.closeOverlay()

    // Smooth seek-bar ticker ONLY while this panel is open and playing (zero background overhead!)
    Timer {
        interval: 1000
        repeat: true
        running: !!MediaService.activePlayer?.isPlaying
        onTriggered: {
            if (MediaService.activePlayer)
                root.displayPosition = MediaService.activePlayer.position;
        }
    }

    Connections {
        target: MediaService
        function onActivePlayerChanged(): void {
            root.displayPosition = MediaService.activePlayer?.position ?? 0;
        }
        function onTrackTitleChanged(): void {
            root.displayPosition = MediaService.activePlayer?.position ?? 0;
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // Top Row: Player Switcher Pills + Visualizer Toggle
        Item {
            width: parent.width
            height: 28

            Flickable {
                anchors.left: parent.left
                anchors.right: vizToggle.left
                anchors.rightMargin: 8
                height: 28
                contentWidth: playerRow.implicitWidth
                clip: true
                flickableDirection: Flickable.HorizontalFlick

                Row {
                    id: playerRow
                    spacing: 6

                    Repeater {
                        model: MediaService.players

                        Rectangle {
                            required property MprisPlayer modelData
                            required property int index
                            readonly property bool active: MediaService.activePlayer === modelData
                            width: pRow.implicitWidth + 16
                            height: 26
                            radius: 13
                            color: active ? Theme.chipActive : Theme.chipSurface
                            border.width: 1
                            border.color: active ? Theme.borderStrong : Theme.transparent

                            Row {
                                id: pRow
                                anchors.centerIn: parent
                                spacing: 5

                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: modelData.isPlaying ? Theme.accent : Theme.subtle
                                    anchors.verticalCenter: parent.verticalCenter
                                }

                                Text {
                                    text: modelData.identity || "Player"
                                    color: active ? Theme.foreground : Theme.muted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.weight: active ? Font.DemiBold : Font.Normal
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MediaService.selectPlayer(index)
                            }
                        }
                    }
                }
            }

            // Visualizer permanent toggle button
            Rectangle {
                id: vizToggle
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: vizRow.implicitWidth + 14
                height: 26
                radius: 13
                color: StateStore.visualizerEnabled ? Theme.chipActive : Theme.chipSurface
                border.width: 1
                border.color: StateStore.visualizerEnabled ? Theme.borderStrong : Theme.border

                Row {
                    id: vizRow
                    anchors.centerIn: parent
                    spacing: 5
                    Text { text: "󰺢"; color: StateStore.visualizerEnabled ? Theme.accent : Theme.subtle; font.family: Theme.iconFont; font.pixelSize: 13 }
                    Text { text: StateStore.visualizerEnabled ? "Viz On" : "Title"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 11 }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: StateStore.toggleVisualizer()
                }
            }
        }

        // Empty state
        Item {
            visible: !MediaService.hasMedia
            width: parent.width
            height: 180

            Text {
                anchors.centerIn: parent
                text: "No active media players"
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: Settings.fontSize + 1
            }
        }

        // Main Player Card
        Row {
            visible: MediaService.hasMedia
            width: parent.width
            spacing: 14

            // Album Art
            ClippingRectangle {
                width: 96
                height: 96
                radius: 16
                color: Theme.chipSurface
                border.width: 1
                border.color: Theme.border

                Image {
                    id: bigArt
                    anchors.fill: parent
                    source: MediaService.trackArtUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    visible: bigArt.status !== Image.Ready
                    text: "󰎈"
                    color: Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: 36
                }
            }

            // Metadata + Controls
            Column {
                width: parent.width - 110
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Text {
                    width: parent.width
                    text: MediaService.trackTitle || "Unknown Title"
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.Bold
                }

                Text {
                    width: parent.width
                    visible: MediaService.trackArtist !== ""
                    text: MediaService.trackArtist
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                }

                Text {
                    width: parent.width
                    visible: MediaService.trackAlbum !== ""
                    text: MediaService.trackAlbum
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                Item { width: 1; height: 6 }

                // Transport buttons
                Row {
                    spacing: 10

                    Rectangle {
                        width: 34; height: 34; radius: 17
                        color: prevMouse.containsMouse ? Theme.hover : Theme.chipSurface
                        Text { anchors.centerIn: parent; text: "󰒮"; color: Theme.foreground; font.family: Theme.iconFont; font.pixelSize: 16 }
                        MouseArea { id: prevMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: MediaService.previous() }
                    }

                    Rectangle {
                        width: 42; height: 34; radius: 17
                        color: Theme.accent
                        Text { anchors.centerIn: parent; text: MediaService.isPlaying ? "󰏤" : "󰐊"; color: Theme.accentText; font.family: Theme.iconFont; font.pixelSize: 18 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: MediaService.togglePlaying() }
                    }

                    Rectangle {
                        width: 34; height: 34; radius: 17
                        color: nextMouse.containsMouse ? Theme.hover : Theme.chipSurface
                        Text { anchors.centerIn: parent; text: "󰒭"; color: Theme.foreground; font.family: Theme.iconFont; font.pixelSize: 16 }
                        MouseArea { id: nextMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: MediaService.next() }
                    }

                    // Shuffle button
                    Rectangle {
                        visible: !!MediaService.activePlayer?.shuffleSupported
                        width: 32; height: 34; radius: 16
                        color: MediaService.activePlayer?.shuffle ? Theme.chipActive : Theme.chipSurface
                        Text { anchors.centerIn: parent; text: "󰒟"; color: MediaService.activePlayer?.shuffle ? Theme.accent : Theme.subtle; font.family: Theme.iconFont; font.pixelSize: 14 }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (MediaService.activePlayer)
                                    MediaService.activePlayer.shuffle = !MediaService.activePlayer.shuffle;
                            }
                        }
                    }
                }
            }
        }

        // Interactive Seek Progress Bar
        Column {
            visible: MediaService.hasMedia && !!MediaService.activePlayer?.lengthSupported && (MediaService.activePlayer?.length ?? 0) > 0
            width: parent.width
            spacing: 4

            Item {
                id: seekBar
                width: parent.width
                height: 16

                readonly property real lengthSec: MediaService.activePlayer?.length ?? 1
                readonly property real ratio: Math.max(0, Math.min(1, root.displayPosition / Math.max(1, lengthSec)))

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 5
                    radius: 2.5
                    color: Theme.sliderTrack

                    Rectangle {
                        width: parent.width * seekBar.ratio
                        height: parent.height
                        radius: 2.5
                        color: Theme.accent
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: event => {
                        if (!MediaService.activePlayer?.canSeek)
                            return;
                        const target = Math.max(0, Math.min(seekBar.lengthSec, (event.x / seekBar.width) * seekBar.lengthSec));
                        MediaService.activePlayer.position = target;
                        root.displayPosition = target;
                    }
                }
            }

            Item {
                width: parent.width
                height: 16

                Text {
                    anchors.left: parent.left
                    text: MediaService.formatTime(root.displayPosition)
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                Text {
                    anchors.right: parent.right
                    text: MediaService.formatTime(MediaService.activePlayer?.length ?? 0)
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }
            }
        }
    }
}
