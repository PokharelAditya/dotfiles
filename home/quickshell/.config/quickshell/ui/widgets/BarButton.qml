pragma ComponentBehavior: Bound

import QtQuick
import "../.."

Rectangle {
    id: root

    property string icon: ""
    property string text: ""
    property string tooltip: ""
    property color foreground: Theme.foreground
    property color iconColor: Theme.muted
    property color restingColor: Theme.transparent
    property int horizontalPadding: 7
    property bool interactive: true
    property bool scrollable: false
    property bool customWheel: false
    property real wheelRemainder: 0
    readonly property bool hovered: mouse.containsMouse

    signal clicked(int button)
    signal scrolled(int steps)
    signal wheelEvent(var event)

    implicitWidth: content.implicitWidth + horizontalPadding * 2
    implicitHeight: Settings.workspaceHeight + 4
    radius: height / 2
    color: mouse.pressed ? Theme.pressed : hovered ? Theme.hover : restingColor
    scale: mouse.pressed ? Theme.pressedScale : 1

    Behavior on color {
        ColorAnimation { duration: Settings.fastAnimationDuration }
    }
    Behavior on scale {
        NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic }
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: (root.icon !== "" && root.text !== "") ? 5 : 0

        Text {
            visible: root.icon !== ""
            text: root.icon
            color: root.iconColor
            font.family: Theme.iconFont
            font.pixelSize: Settings.iconSize
            width: visible ? 17 : 0
            height: 18
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        Text {
            visible: root.text !== ""
            text: root.text
            textFormat: Text.PlainText
            color: root.foreground
            font.family: Theme.fontFamily
            font.pixelSize: Settings.fontSize
            font.weight: Font.Medium
            height: Math.max(18, implicitHeight)
            verticalAlignment: Text.AlignVCenter
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: root.interactive ? Qt.LeftButton | Qt.RightButton | Qt.MiddleButton : Qt.NoButton
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: event => root.clicked(event.button)
        onWheel: event => {
            if (!root.scrollable) {
                event.accepted = false;
                return;
            }
            if (root.customWheel) {
                root.wheelEvent(event);
                event.accepted = true;
                return;
            }
            root.wheelRemainder += event.angleDelta.y / 120;
            const steps = Math.trunc(root.wheelRemainder);
            if (steps !== 0) {
                root.wheelRemainder -= steps;
                root.scrolled(steps);
            }
            event.accepted = true;
        }
    }

    Hint {
        target: root
        text: root.tooltip
        shown: root.hovered && !mouse.pressed
    }
}
