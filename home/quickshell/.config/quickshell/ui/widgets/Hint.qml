pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../.."

PopupWindow {
    id: root

    required property Item target
    property string text: ""
    property bool shown: false

    // Measure unwrapped natural width without circular dependency on root.width!
    Text {
        id: measure
        visible: false
        text: root.text
        textFormat: Text.PlainText
        font.family: Theme.fontFamily
        font.pixelSize: Settings.smallFontSize + 1
    }

    readonly property real textMaxW: Math.max(16, Math.min(280, Math.ceil(measure.implicitWidth)))

    visible: false
    color: Theme.transparent
    implicitWidth: textMaxW + 20
    implicitHeight: Math.ceil(label.implicitHeight) + 12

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
        id: card
        anchors.fill: parent
        radius: 10
        color: Theme.popup
        border.color: Theme.popupBorder
        border.width: 1
        opacity: root.visible ? 1 : 0
        scale: root.visible ? 1 : 0.94

        Behavior on opacity {
            NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 190; easing.type: Easing.OutQuart }
        }

        Text {
            id: label
            x: 10
            y: 6
            width: root.textMaxW
            text: root.text
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            color: Theme.foreground
            font.family: Theme.fontFamily
            font.pixelSize: Settings.smallFontSize + 1
        }
    }
}
