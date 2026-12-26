pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import Quickshell.Widgets
import "../.."
import "../widgets"

// Expanded Clipboard & Emoji Picker (Text | Images | Emojis)
// Uses cliphist + wl-clipboard for text/images, and wtype for direct emoji typing!
FocusScope {
    id: root

    property string query: ""
    property string emojiCategory: "All"
    property bool rapidEmojiMode: true // Keeps keyboard focus on active window so wtype pastes repeatedly!
    property bool searchFocused: searchInput.activeFocus
    property bool searchRequested: false

    // Exposed to Island so Island can release Exclusive focus in Rapid Emoji mode!
    readonly property bool allowPassThroughFocus: ShellState.clipboardTab === "emojis" && rapidEmojiMode && !searchRequested

    readonly property var filteredTexts: {
        if (ShellState.clipboardTab !== "text")
            return [];
        const q = query.trim().toLowerCase();
        const items = ClipboardService.textItems;
        if (!q)
            return items;
        return items.filter(it => (it.preview || "").toLowerCase().includes(q));
    }

    readonly property var filteredEmojis: {
        if (ShellState.clipboardTab !== "emojis")
            return [];
        const q = query.trim().toLowerCase();
        const items = ClipboardService.emojis;
        return items.filter(it => {
            if (emojiCategory !== "All" && it.c !== emojiCategory)
                return false;
            if (!q)
                return true;
            return it.n.toLowerCase().includes(q) || it.e.includes(q);
        });
    }

    function onOpen(): void {
        query = "";
        searchRequested = ShellState.clipboardTab !== "emojis" || !rapidEmojiMode;
        if (ShellState.clipboardTab !== "emojis" || !rapidEmojiMode)
            searchInput.forceActiveFocus();
    }

    Component.onCompleted: Qt.callLater(onOpen)

    Connections {
        target: ShellState
        function onClipboardOpenRevisionChanged(): void {
            Qt.callLater(root.onOpen);
        }
    }

    Keys.onPressed: event => {
        if (Keybinds.isClose("clipboard", event)) {
            ShellState.closeOverlay();
            event.accepted = true;
        }
    }

    // Seamless top-edge accent wash (clipped cleanly by Island)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 84
        opacity: 0.13
        z: 0
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: ShellState.clipboardTab === "emojis" ? Theme.warning : ShellState.clipboardTab === "images" ? Theme.tertiary : Theme.accent }
            GradientStop { position: 1.0; color: Theme.transparent }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10
        z: 1

        // Top Bar: Tabs (Text | Images | Emojis) + Clear / Close
        Item {
            width: parent.width
            height: 32

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Repeater {
                    model: [
                        { id: "text", label: "Text", icon: "󰅌" },
                        { id: "images", label: "Images", icon: "󰋩" },
                        { id: "emojis", label: "Emojis", icon: "󰞅" }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool active: ShellState.clipboardTab === modelData.id
                        width: tabRow.implicitWidth + 14
                        height: 28
                        radius: 14
                        color: active ? Theme.chipActive : tabHover.containsMouse ? Theme.hover : Theme.chipSurface
                        border.width: 1
                        border.color: active ? Theme.borderStrong : Theme.transparent

                        Row {
                            id: tabRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: modelData.icon
                                color: active ? Theme.accent : Theme.muted
                                font.family: Theme.iconFont
                                font.pixelSize: 14
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                text: modelData.label
                                color: active ? Theme.foreground : Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: Settings.fontSize - 1
                                font.weight: active ? Font.DemiBold : Font.Medium
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: tabHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ShellState.clipboardTab = modelData.id;
                                root.query = "";
                                if (modelData.id === "emojis" && root.rapidEmojiMode) {
                                    root.searchRequested = false;
                                    searchInput.focus = false;
                                }
                            }
                        }
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                // Rapid multi-paste toggle (Emoji tab only)
                Rectangle {
                    visible: ShellState.clipboardTab === "emojis"
                    width: rapidRow.implicitWidth + 14
                    height: 26
                    radius: 13
                    color: root.rapidEmojiMode ? Theme.chipActive : Theme.chipSurface
                    border.width: 1
                    border.color: root.rapidEmojiMode ? Theme.borderStrong : Theme.border

                    Row {
                        id: rapidRow
                        anchors.centerIn: parent
                        spacing: 4
                        Text { text: "󰌌"; color: root.rapidEmojiMode ? Theme.accent : Theme.subtle; font.family: Theme.iconFont; font.pixelSize: 13 }
                        Text { text: root.rapidEmojiMode ? "Multi-paste" : "Auto-close"; color: Theme.foreground; font.family: Theme.fontFamily; font.pixelSize: 11 }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.rapidEmojiMode = !root.rapidEmojiMode;
                            if (root.rapidEmojiMode) {
                                root.searchRequested = false;
                                searchInput.focus = false;
                            }
                        }
                    }
                }

                // Clear button
                Rectangle {
                    width: clearTxt.implicitWidth + 16
                    height: 26
                    radius: 13
                    color: clearMouse.containsMouse ? Theme.dangerSurface : Theme.chipSurface
                    border.width: 1
                    border.color: clearMouse.containsMouse ? Theme.dangerBorder : Theme.border

                    Text {
                        id: clearTxt
                        anchors.centerIn: parent
                        text: ShellState.clipboardTab === "emojis" ? "Clear Recent" : "Clear All"
                        color: clearMouse.containsMouse ? Theme.critical : Theme.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (ShellState.clipboardTab === "emojis")
                                StateStore.clearRecentEmojis();
                            else
                                ClipboardService.clearAll();
                        }
                    }
                }

                // Close button (especially helpful in Rapid Emoji mode!)
                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: closeMouse.containsMouse ? Theme.hover : Theme.chipSurface

                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        color: Theme.muted
                        font.family: Theme.iconFont
                        font.pixelSize: 13
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ShellState.closeOverlay()
                    }
                }
            }
        }

        // Search box (Text & Emojis tabs)
        Rectangle {
            visible: ShellState.clipboardTab !== "images"
            width: parent.width
            height: 36
            radius: 18
            color: Theme.inputSurface
            border.width: 1
            border.color: searchInput.activeFocus ? Theme.borderStrong : Theme.border

            Row {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Text {
                    text: "󰍉"
                    color: Theme.subtle
                    font.family: Theme.iconFont
                    font.pixelSize: 15
                    anchors.verticalCenter: parent.verticalCenter
                }

                Item {
                    width: parent.width - 28
                    height: parent.height

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: searchInput.text.length === 0
                        text: ShellState.clipboardTab === "emojis"
                            ? "Search emojis..."
                            : "Filter copied text..."
                        color: Theme.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.fontSize - 1
                    }

                    TextInput {
                        id: searchInput
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: Settings.fontSize
                        clip: true
                        text: root.query
                        TapHandler {
                            onPressedChanged: {
                                if (pressed) {
                                    root.searchRequested = true;
                                    Qt.callLater(() => searchInput.forceActiveFocus());
                                }
                            }
                        }
                        onTextEdited: root.query = text
                        Keys.onPressed: event => {
                            if (Keybinds.matches("clipboard", "clearSearch", event)) {
                                if (text.length > 0) {
                                    root.query = "";
                                    text = "";
                                    event.accepted = true;
                                } else if (ShellState.clipboardTab === "emojis" && root.rapidEmojiMode) {
                                    root.searchRequested = false;
                                    focus = false;
                                    event.accepted = true;
                                } else if (Keybinds.isClose("clipboard", event)) {
                                    ShellState.closeOverlay();
                                    event.accepted = true;
                                }
                            } else if (Keybinds.isClose("clipboard", event)) {
                                ShellState.closeOverlay();
                                event.accepted = true;
                            }
                        }
                    }
                }
            }
        }

        // === 1. TEXT TAB ===
        Item {
            visible: ShellState.clipboardTab === "text"
            width: parent.width
            height: parent.height - 88

            Text {
                anchors.centerIn: parent
                visible: root.filteredTexts.length === 0
                text: ClipboardService.loading ? "Loading clipboard..." : "No copied text yet"
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: Settings.fontSize
            }

            ListView {
                anchors.fill: parent
                clip: true
                spacing: 6
                model: root.filteredTexts

                TouchpadScrollBoost {}

                delegate: Rectangle {
                    id: textCard
                    required property var modelData
                    width: ListView.view.width
                    height: 42
                    radius: 11
                    color: itemMouse.pressed ? Theme.pressed : itemMouse.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1
                    border.color: itemMouse.containsMouse ? Theme.border : Theme.transparent

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            width: parent.width - 32
                            anchors.verticalCenter: parent.verticalCenter
                            text: textCard.modelData.preview
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            color: Theme.foreground
                            font.family: Theme.fontFamily
                            font.pixelSize: Settings.fontSize - 1
                        }

                        Rectangle {
                            width: 24
                            height: 24
                            radius: 12
                            anchors.verticalCenter: parent.verticalCenter
                            color: delMouse.containsMouse ? Theme.dangerSurface : Theme.transparent

                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                color: delMouse.containsMouse ? Theme.critical : Theme.subtle
                                font.family: Theme.iconFont
                                font.pixelSize: 12
                            }

                            MouseArea {
                                id: delMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ClipboardService.deleteEntry(textCard.modelData.id)
                            }
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        anchors.rightMargin: 34
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ClipboardService.copyEntry(textCard.modelData.id, false)
                    }
                }
            }
        }

        // === 2. IMAGES TAB ===
        Item {
            visible: ShellState.clipboardTab === "images"
            width: parent.width
            height: parent.height - 46

            Text {
                anchors.centerIn: parent
                visible: ClipboardService.imageItems.length === 0
                text: ClipboardService.loading ? "Loading images..." : "No copied images yet"
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: Settings.fontSize
            }

            GridView {
                anchors.fill: parent
                clip: true
                cellWidth: Math.floor(width / 3)
                cellHeight: 118
                model: ShellState.clipboardTab === "images" ? ClipboardService.imageItems : []

                TouchpadScrollBoost {}

                delegate: Item {
                    id: imgCell
                    required property var modelData
                    width: GridView.view.cellWidth
                    height: GridView.view.cellHeight

                    // Only visible GridView delegates request a thumbnail.
                    property bool thumbnailReady: modelData.cached === true
                    Process {
                        command: ["python3", ClipboardService.script, "thumbnail", imgCell.modelData.id]
                        running: !imgCell.thumbnailReady
                        onExited: code => { if (code === 0) imgCell.thumbnailReady = true; }
                    }

                    ClippingRectangle {
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: 12
                        color: Theme.chipSurface
                        border.width: 1
                        border.color: imgMouse.containsMouse ? Theme.borderStrong : Theme.border
                        contentUnderBorder: false

                        Image {
                            anchors.fill: parent
                            source: imgCell.thumbnailReady ? imgCell.modelData.thumb : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            sourceSize.width: 300
                            sourceSize.height: 200
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 22
                            color: Qt.alpha(Theme.black, 0.58)

                            Text {
                                anchors.centerIn: parent
                                width: parent.width - 10
                                text: imgCell.modelData.meta
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                                color: Theme.foreground
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        MouseArea {
                            id: imgMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ClipboardService.copyEntry(imgCell.modelData.id, true)
                        }

                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 5
                            width: 22
                            height: 22
                            radius: 11
                            color: imgDel.containsMouse ? Theme.criticalContainer : Qt.alpha(Theme.black, 0.65)

                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                color: imgDel.containsMouse ? Theme.critical : Theme.foreground
                                font.family: Theme.iconFont
                                font.pixelSize: 11
                            }

                            MouseArea {
                                id: imgDel
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ClipboardService.deleteEntry(imgCell.modelData.id)
                            }
                        }
                    }
                }
            }
        }

        // === 3. EMOJIS TAB ===
        Column {
            visible: ShellState.clipboardTab === "emojis"
            width: parent.width
            height: parent.height - 88
            spacing: 8

            // Recent Emojis Strip (persisted across reboots!)
            Row {
                visible: StateStore.recentEmojis.length > 0 && root.query.trim() === ""
                width: parent.width
                height: 32
                spacing: 4

                Text {
                    text: "Recent"
                    color: Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    anchors.verticalCenter: parent.verticalCenter
                }

                Flickable {
                    width: parent.width - 44
                    height: 32
                    contentWidth: recentRow.implicitWidth
                    clip: true
                    flickableDirection: Flickable.HorizontalFlick

                    TouchpadScrollBoost { horizontal: true }

                    Row {
                        id: recentRow
                        spacing: 4
                        Repeater {
                            model: StateStore.recentEmojis
                            Rectangle {
                                required property string modelData
                                width: 32
                                height: 32
                                radius: 9
                                color: recEmojiMouse.containsMouse ? Theme.hover : Theme.chipSurface

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: Theme.emojiFont
                                    font.pixelSize: 18
                                }

                                MouseArea {
                                    id: recEmojiMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.searchRequested = false;
                                        searchInput.focus = false;
                                        ClipboardService.typeEmoji(modelData, !root.rapidEmojiMode);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Category chips
            Flickable {
                width: parent.width
                height: 26
                contentWidth: catRow.implicitWidth
                clip: true
                flickableDirection: Flickable.HorizontalFlick

                TouchpadScrollBoost { horizontal: true }

                Row {
                    id: catRow
                    spacing: 5
                    Repeater {
                        model: ["All", "Smileys", "Gestures", "Hearts", "Symbols", "Nature", "Animals", "Food", "Objects"]
                        Rectangle {
                            required property string modelData
                            readonly property bool active: root.emojiCategory === modelData
                            width: catTxt.implicitWidth + 16
                            height: 24
                            radius: 12
                            color: active ? Theme.chipActive : Theme.chipSurface
                            border.width: 1
                            border.color: active ? Theme.borderStrong : Theme.transparent

                            Text {
                                id: catTxt
                                anchors.centerIn: parent
                                text: modelData
                                color: active ? Theme.foreground : Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: active ? Font.DemiBold : Font.Normal
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.emojiCategory = modelData
                            }
                        }
                    }
                }
            }

            // Emoji Grid
            GridView {
                width: parent.width
                height: parent.height - ((StateStore.recentEmojis.length > 0 && root.query.trim() === "") ? 74 : 34)
                clip: true
                cellWidth: Math.floor(width / 10)
                cellHeight: 42
                model: root.filteredEmojis

                TouchpadScrollBoost {}

                delegate: Item {
                    id: eCell
                    required property var modelData
                    width: GridView.view.cellWidth
                    height: GridView.view.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 10
                        color: eMouse.pressed ? Theme.pressed : eMouse.containsMouse ? Theme.hover : Theme.transparent

                        Text {
                            anchors.centerIn: parent
                            text: eCell.modelData.e
                            font.family: Theme.emojiFont
                            font.pixelSize: 22
                        }

                        MouseArea {
                            id: eMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.searchRequested = false;
                                searchInput.focus = false;
                                ClipboardService.typeEmoji(eCell.modelData.e, !root.rapidEmojiMode);
                            }
                        }
                    }
                }
            }
        }
    }
}
