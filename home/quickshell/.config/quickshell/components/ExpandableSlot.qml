pragma ComponentBehavior: Bound

import QtQuick
import ".."

Item {
    id: root

    property bool expanded: false
    property real contentWidth: container.childrenRect.width
    default property alias content: container.data

    implicitWidth: expanded ? contentWidth : 0
    implicitHeight: Settings.workspaceHeight + 4
    clip: true
    visible: width > 0.5 || expanded

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Settings.animationDuration
            easing.type: Easing.OutCubic
        }
    }

    Item {
        id: container
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        width: root.contentWidth
        height: root.height
        opacity: root.expanded ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Settings.fastAnimationDuration
                easing.type: Easing.OutCubic
            }
        }
    }
}
