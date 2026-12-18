pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: root

    readonly property bool laptop: Settings.isLaptop(screen?.name ?? "")
    readonly property bool compact: (screen?.width ?? 1920) < 1360
    readonly property real sideWidth: Math.max(status.item?.implicitWidth ?? 0, tray.item?.implicitWidth ?? 0)
    readonly property var diagnostics: ({
        output: screen?.name,
        laptop: laptop,
        islandWidth: island.width,
        screenWidth: screen?.width,
        workspaceCenter: workspaces.x + workspaces.width / 2 + island.x,
        workspaces: workspaces.addresses,
        activeSpecial: workspaces.activeSpecial,
        trayVisible: !!tray.item && tray.item.count > 0
    })

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: Settings.topMargin + Settings.islandHeight + Settings.bottomGap
    exclusiveZone: implicitHeight
    color: Theme.transparent
    focusable: false
    WlrLayershell.namespace: "quickshell-island"
    WlrLayershell.layer: WlrLayer.Top

    // Only the capsule receives pointer events; the transparent area outside it
    // remains usable. The same shape requests blur where the compositor supports it.
    mask: Region { item: island; radius: Settings.islandHeight / 2 }
    BackgroundEffect.blurRegion: Region { item: island; radius: Settings.islandHeight / 2 }

    Rectangle {
        id: island
        anchors.horizontalCenter: parent.horizontalCenter
        y: Settings.topMargin
        height: Settings.islandHeight
        width: Math.min(root.width * Settings.maxWidthFraction, root.laptop
            ? Math.max(Settings.laptopMinWidth, workspaces.implicitWidth + 2 * (root.sideWidth + Settings.sectionGap + Settings.islandPadding))
            : workspaces.implicitWidth + 2 * Settings.islandPadding)
        radius: height / 2
        color: Theme.panel
        border.width: 1
        border.color: Theme.border

        Behavior on width {
            NumberAnimation { duration: Settings.animationDuration; easing.type: Easing.OutCubic }
        }

        Workspaces {
            id: workspaces
            anchors.centerIn: parent
            outputName: root.screen?.name ?? ""
            maxWidth: Math.max(Settings.workspaceWidth + 8, Math.min(Settings.workspaceMaxWidth, root.width * (root.laptop ? 0.36 : 0.8)))
        }

        Loader {
            id: status
            anchors.left: parent.left
            anchors.leftMargin: Settings.islandPadding
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, (island.width - workspaces.width) / 2 - Settings.sectionGap - Settings.islandPadding)
            height: Settings.workspaceHeight
            clip: true
            active: root.laptop
            sourceComponent: LaptopStatus { compact: root.compact }
        }

        Loader {
            id: tray
            anchors.left: workspaces.right
            anchors.leftMargin: Settings.sectionGap
            anchors.verticalCenter: parent.verticalCenter
            active: root.laptop && Settings.showTray
            sourceComponent: Tray {
                maxWidth: Math.max(0, (island.width - workspaces.width) / 2 - Settings.sectionGap - Settings.islandPadding)
            }
        }
    }
}
