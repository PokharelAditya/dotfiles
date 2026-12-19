pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import ".."

PopupWindow {
    id: root

    required property Item target
    property string text: ""
    property bool shown: false

    visible: false
    color: Theme.transparent
    implicitWidth: Math.min(340, label.implicitWidth + 24)
    implicitHeight: label.implicitHeight + 18

    anchor.item: target
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.margins.top: 8

    onShownChanged: {
        if (!shown)
            visible = false;
    }

    Timer {
        interval: Settings.tooltipDelay
        running: root.shown && root.text.length > 0
        onTriggered: root.visible = true
    }

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: Theme.popup
        border.color: Theme.popupBorder
        border.width: 1

        Text {
            id: label
            x: 12
            y: 9
            width: root.width - 24
            text: root.text
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: Theme.foreground
            font.family: Theme.fontFamily
            font.pixelSize: Settings.smallFontSize + 1
        }
    }
}
