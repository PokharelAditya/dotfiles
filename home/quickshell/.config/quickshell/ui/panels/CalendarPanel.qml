pragma ComponentBehavior: Bound

import QtQuick
import "../.."

// Dual International (Gregorian AD) & Nepali (Bikram Sambat BS) Calendar Panel!
// Supports mouse scroll, touchpad horiz/vert swipe (Hyprland natural direction), h/l, Left/Right, q/Esc,
// with smooth left/right month slide animations!
FocusScope {
    id: root

    property bool nepaliMode: false
    property int adYear: Desktop.date.getFullYear()
    property int adMonth: Desktop.date.getMonth() // 0..11
    property int bsYear: 2083
    property int bsMonth: 0 // 0..11

    // Month slide transition state
    property real monthSlideX: 0
    property real monthOpacity: 1
    property real wheelAcc: 0
    property double lastMonthWheelMs: 0

    // BS month-length data checked against nepali-datetime's calendar_bs.csv (BS 2070..2095)
    readonly property var bsTable: ({
        2070: [31, 31, 31, 32, 31, 31, 29, 30, 30, 29, 30, 30],
        2071: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
        2072: [31, 32, 31, 32, 31, 30, 30, 29, 30, 29, 30, 30],
        2073: [31, 32, 31, 32, 31, 30, 30, 30, 29, 29, 30, 31],
        2074: [31, 31, 31, 32, 31, 31, 30, 29, 30, 29, 30, 30],
        2075: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
        2076: [31, 32, 31, 32, 31, 30, 30, 30, 29, 29, 30, 30],
        2077: [31, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31],
        2078: [31, 31, 31, 32, 31, 31, 30, 29, 30, 29, 30, 30],
        2079: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
        2080: [31, 32, 31, 32, 31, 30, 30, 30, 29, 29, 30, 30],
        2081: [31, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31],
        2082: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
        2083: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
        2084: [31, 31, 32, 31, 31, 30, 30, 30, 29, 30, 30, 30],
        2085: [31, 32, 31, 32, 30, 31, 30, 30, 29, 30, 30, 30],
        2086: [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30],
        2087: [31, 31, 32, 31, 31, 31, 30, 29, 30, 30, 30, 30],
        2088: [30, 31, 32, 32, 30, 31, 30, 30, 29, 30, 30, 30],
        2089: [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30],
        2090: [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30],
        2091: [31, 31, 32, 31, 31, 31, 30, 30, 29, 30, 30, 30],
        2092: [30, 31, 32, 32, 31, 30, 30, 30, 29, 30, 30, 30],
        2093: [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 30, 30],
        2094: [31, 31, 32, 31, 31, 30, 30, 30, 29, 30, 30, 30],
        2095: [31, 31, 32, 31, 31, 31, 30, 29, 30, 30, 30, 30]
    })

    readonly property var adMonths: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var bsMonthsEn: ["Baisakh", "Jestha", "Ashadh", "Shrawan", "Bhadra", "Ashwin", "Kartik", "Mangsir", "Poush", "Magh", "Falgun", "Chaitra"]
    readonly property var bsMonthsNp: ["बैशाख", "जेठ", "असार", "साउन", "भदौ", "असोज", "कार्तिक", "मंसिर", "पुष", "माघ", "फागुन", "चैत"]
    readonly property var daysEn: ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    readonly property var daysNp: ["आइत", "सोम", "मंगल", "बुध", "बिहि", "शुक्र", "शनि"]

    function toDevanagari(num: var): string {
        const digits = ["०", "१", "२", "३", "४", "५", "६", "७", "८", "९"];
        return String(num).replace(/[0-9]/g, d => digits[parseInt(d, 10)]);
    }

    function _utcDay(y: int, m: int, d: int): int {
        return Math.floor(Date.UTC(y, m, d) / 86400000);
    }

    readonly property int _bsEpochUtcDay: _utcDay(2013, 3, 14)

    function adToBs(y: int, m: int, d: int): var {
        let diff = _utcDay(y, m, d) - _bsEpochUtcDay;
        let by = 2070;
        let bm = 0;
        let bd = 1;
        if (diff < 0)
            return { y: 0, m: 0, d: 0 };
        while (bsTable[by]) {
            const months = bsTable[by];
            let yearDays = 0;
            for (let i = 0; i < 12; i++) yearDays += months[i];
            if (diff >= yearDays) {
                diff -= yearDays;
                by += 1;
            } else {
                for (let i = 0; i < 12; i++) {
                    if (diff >= months[i]) {
                        diff -= months[i];
                    } else {
                        bm = i;
                        bd = diff + 1;
                        return { y: by, m: bm, d: bd };
                    }
                }
            }
        }
        return { y: 0, m: 0, d: 0 };
    }

    function bsToAd(by: int, bm: int, bd: int): date {
        if (!bsTable[by]) return new Date(NaN);
        let days = 0;
        for (let y = 2070; y < by; y++) {
            const months = bsTable[y];
            if (!months) break;
            for (let i = 0; i < 12; i++) days += months[i];
        }
        const cur = bsTable[by] || bsTable[2083];
        for (let i = 0; i < bm; i++) days += cur[i];
        days += (bd - 1);
        return new Date((_bsEpochUtcDay + days) * 86400000);
    }

    readonly property var todayAd: ({ y: Desktop.date.getFullYear(), m: Desktop.date.getMonth(), d: Desktop.date.getDate() })
    readonly property var todayBs: adToBs(todayAd.y, todayAd.m, todayAd.d)

    function _playMonthSlide(direction: int): void {
        monthSlideAnim.stop();
        slideOffsetAnim.from = direction * 38;
        monthSlideAnim.restart();
    }

    ParallelAnimation {
        id: monthSlideAnim
        NumberAnimation {
            id: slideOffsetAnim
            target: root
            property: "monthSlideX"
            from: 38
            to: 0
            duration: 210
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "monthOpacity"
            from: 0.28
            to: 1.0
            duration: 190
            easing.type: Easing.OutCubic
        }
    }

    function jumpToday(): void {
        const changed = (adYear !== todayAd.y || adMonth !== todayAd.m || bsYear !== todayBs.y || bsMonth !== todayBs.m);
        adYear = todayAd.y;
        adMonth = todayAd.m;
        bsYear = todayBs.y;
        bsMonth = todayBs.m;
        if (changed)
            _playMonthSlide(0);
    }

    function prevMonth(): void {
        let changed = false;
        if (nepaliMode) {
            if (bsMonth === 0) {
                if (bsTable[bsYear - 1]) {
                    bsYear -= 1;
                    bsMonth = 11;
                    changed = true;
                }
            } else {
                bsMonth -= 1;
                changed = true;
            }
        } else {
            if (adMonth === 0) {
                adYear -= 1;
                adMonth = 11;
            } else {
                adMonth -= 1;
            }
            changed = true;
        }
        if (changed)
            _playMonthSlide(-1);
    }

    function nextMonth(): void {
        let changed = false;
        if (nepaliMode) {
            if (bsMonth === 11) {
                if (bsTable[bsYear + 1]) {
                    bsYear += 1;
                    bsMonth = 0;
                    changed = true;
                }
            } else {
                bsMonth += 1;
                changed = true;
            }
        } else {
            if (adMonth === 11) {
                adYear += 1;
                adMonth = 0;
            } else {
                adMonth += 1;
            }
            changed = true;
        }
        if (changed)
            _playMonthSlide(1);
    }

    // Build 42-cell grid (6 weeks x 7 days) with BOTH primary date & equivalent sub-date!
    readonly property var gridCells: {
        const cells = [];
        if (!nepaliMode) {
            const firstDow = new Date(adYear, adMonth, 1).getDay();
            const daysInMonth = new Date(adYear, adMonth + 1, 0).getDate();
            const prevDays = new Date(adYear, adMonth, 0).getDate();
            for (let i = 0; i < 42; i++) {
                let y = adYear, m = adMonth, d = 1, inMonth = true;
                if (i < firstDow) {
                    inMonth = false;
                    d = prevDays - firstDow + i + 1;
                    m = adMonth === 0 ? 11 : adMonth - 1;
                    y = adMonth === 0 ? adYear - 1 : adYear;
                } else if (i >= firstDow + daysInMonth) {
                    inMonth = false;
                    d = i - firstDow - daysInMonth + 1;
                    m = adMonth === 11 ? 0 : adMonth + 1;
                    y = adMonth === 11 ? adYear + 1 : adYear;
                } else {
                    d = i - firstDow + 1;
                }
                const bs = adToBs(y, m, d);
                const isToday = (y === todayAd.y && m === todayAd.m && d === todayAd.d);
                cells.push({
                    primary: String(d),
                    sub: bs.y ? toDevanagari(bs.d) : "—",
                    inMonth: inMonth,
                    isToday: isToday,
                    isSaturday: (i % 7) === 6
                });
            }
        } else {
            const months = bsTable[bsYear] || bsTable[2083];
            const daysInMonth = months[bsMonth];
            const firstAd = bsToAd(bsYear, bsMonth, 1);
            const firstDow = firstAd.getUTCDay();
            const prevMonths = bsMonth === 0 ? (bsTable[bsYear - 1] || months) : months;
            const prevDays = prevMonths[bsMonth === 0 ? 11 : bsMonth - 1];

            for (let i = 0; i < 42; i++) {
                let by = bsYear, bm = bsMonth, bd = 1, inMonth = true;
                if (i < firstDow) {
                    inMonth = false;
                    bd = prevDays - firstDow + i + 1;
                    bm = bsMonth === 0 ? 11 : bsMonth - 1;
                    by = bsMonth === 0 ? bsYear - 1 : bsYear;
                } else if (i >= firstDow + daysInMonth) {
                    inMonth = false;
                    bd = i - firstDow - daysInMonth + 1;
                    bm = bsMonth === 11 ? 0 : bsMonth + 1;
                    by = bsMonth === 11 ? bsYear + 1 : bsYear;
                } else {
                    bd = i - firstDow + 1;
                }
                const ad = bsToAd(by, bm, bd);
                const isToday = (by === todayBs.y && bm === todayBs.m && bd === todayBs.d);
                cells.push({
                    primary: toDevanagari(bd),
                    sub: isNaN(ad.getTime()) ? "—" : String(ad.getUTCDate()),
                    inMonth: inMonth,
                    isToday: isToday,
                    isSaturday: (i % 7) === 6
                });
            }
        }
        return cells;
    }

    Component.onCompleted: {
        adYear = todayAd.y;
        adMonth = todayAd.m;
        bsYear = todayBs.y;
        bsMonth = todayBs.m;
        forceActiveFocus();
    }

    Keys.onPressed: event => {
        if (Keybinds.matches("calendar", "prevMonth", event)) {
            prevMonth();
            event.accepted = true;
        } else if (Keybinds.matches("calendar", "nextMonth", event)) {
            nextMonth();
            event.accepted = true;
        } else if (Keybinds.matches("calendar", "today", event)) {
            jumpToday();
            event.accepted = true;
        } else if (Keybinds.isClose("calendar", event)) {
            ShellState.closeOverlay();
            event.accepted = true;
        }
    }

    // Whole-panel month wheel handler (Hyprland natural scroll for touchpad, vertical wheel for mouse!)
    WheelHandler {
        acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
        onWheel: event => {
            const cfg = Keybinds.scroll.calendar;
            const now = Date.now();
            if (!Desktop.isTouchpadWheel(event)) {
                const raw = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                if (now - root.lastMonthWheelMs >= cfg.mouseCooldownMs) {
                    root.lastMonthWheelMs = now;
                    if (raw > 0)
                        root.prevMonth();
                    else if (raw < 0)
                        root.nextMonth();
                }
                event.accepted = true;
                return;
            }
            // Touchpad: same natural scroll direction as Hyprland!
            // Swipe LEFT (dx < 0) or UP (dy < 0) -> Next month
            // Swipe RIGHT (dx > 0) or DOWN (dy > 0) -> Previous month
            const px = event.pixelDelta.x;
            const py = event.pixelDelta.y;
            const ax = event.angleDelta.x;
            const ay = event.angleDelta.y;
            const usePx = (px !== 0 || py !== 0);
            const dx = usePx ? px : (ax / cfg.touchpadAngleScale);
            const dy = usePx ? py : (ay / cfg.touchpadAngleScale);
            const primary = Math.abs(dx) >= Math.abs(dy) ? dx : dy;
            root.wheelAcc += primary;
            if (Math.abs(root.wheelAcc) >= cfg.touchpadThreshold) {
                const dir = root.wheelAcc > 0 ? -1 : 1;
                root.wheelAcc = 0;
                if (now - root.lastMonthWheelMs >= cfg.touchpadCooldownMs) {
                    root.lastMonthWheelMs = now;
                    if (dir > 0)
                        root.nextMonth();
                    else
                        root.prevMonth();
                }
            }
            event.accepted = true;
        }
    }

    // Seamless top-edge accent wash (clipped cleanly by Island)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 92
        opacity: 0.13
        z: 0
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: root.nepaliMode ? Theme.tertiary : Theme.accent }
            GradientStop { position: 1.0; color: Theme.transparent }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10
        z: 1

        // Dual Date Header + Calendar Switcher (English AD | नेपाली BS)
        Item {
            width: parent.width
            height: 40

            Column {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                Text {
                    text: root.nepaliMode
                        ? (root.bsMonthsNp[root.bsMonth] + " " + root.toDevanagari(root.bsYear) + " (" + root.bsMonthsEn[root.bsMonth] + ")")
                        : (root.adMonths[root.adMonth] + " " + root.adYear)
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    font.weight: Font.Bold
                }

                Text {
                    text: root.nepaliMode
                        ? ("Today: " + root.todayAd.d + " " + root.adMonths[root.todayAd.m].slice(0, 3) + " " + root.todayAd.y)
                        : ("आज: " + root.bsMonthsNp[root.todayBs.m] + " " + root.toDevanagari(root.todayBs.d) + ", " + root.toDevanagari(root.todayBs.y))
                    color: Theme.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
            }

            // Switcher + Prev/Today/Next
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Rectangle {
                    width: langTxt.implicitWidth + 18
                    height: 28
                    radius: 14
                    color: langM.pressed ? Theme.pressed : langM.containsMouse ? Qt.alpha(Theme.accent, 0.28) : Theme.chipActive
                    border.width: 1
                    border.color: Theme.borderStrong
                    scale: langM.pressed ? Theme.pressedScale : 1
                    Behavior on color { ColorAnimation { duration: Settings.fastAnimationDuration } }
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }

                    Text {
                        id: langTxt
                        anchors.centerIn: parent
                        text: root.nepaliMode ? "नेपाली BS" : "English AD"
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: langM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.nepaliMode = !root.nepaliMode
                    }
                }

                Rectangle {
                    width: 28; height: 28; radius: 14
                    color: prevM.pressed ? Theme.pressed : prevM.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1; border.color: prevM.containsMouse ? Theme.borderStrong : Theme.border
                    scale: prevM.pressed ? Theme.pressedScale : 1
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }
                    Text { anchors.centerIn: parent; text: "󰅁"; color: Theme.foreground; font.family: Theme.iconFont; font.pixelSize: 14 }
                    MouseArea { id: prevM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.prevMonth() }
                }

                Rectangle {
                    width: 28; height: 28; radius: 14
                    color: todayM.pressed ? Theme.pressed : todayM.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1; border.color: todayM.containsMouse ? Theme.borderStrong : Theme.border
                    scale: todayM.pressed ? Theme.pressedScale : 1
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }
                    Text { anchors.centerIn: parent; text: "󰃭"; color: Theme.accent; font.family: Theme.iconFont; font.pixelSize: 13 }
                    MouseArea { id: todayM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.jumpToday() }
                }

                Rectangle {
                    width: 28; height: 28; radius: 14
                    color: nextM.pressed ? Theme.pressed : nextM.containsMouse ? Theme.hover : Theme.chipSurface
                    border.width: 1; border.color: nextM.containsMouse ? Theme.borderStrong : Theme.border
                    scale: nextM.pressed ? Theme.pressedScale : 1
                    Behavior on scale { NumberAnimation { duration: Settings.fastAnimationDuration; easing.type: Easing.OutCubic } }
                    Text { anchors.centerIn: parent; text: "󰅂"; color: Theme.foreground; font.family: Theme.iconFont; font.pixelSize: 14 }
                    MouseArea { id: nextM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.nextMonth() }
                }
            }
        }

        // Weekday Header Row
        Row {
            width: parent.width
            height: 22

            Repeater {
                model: root.nepaliMode ? root.daysNp : root.daysEn
                Text {
                    required property string modelData
                    required property int index
                    width: parent.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: index === 6 ? Theme.critical : Theme.subtle
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }

        // Clipped 6x7 Dual Calendar Grid inside a sleek frosted card!
        Rectangle {
            width: parent.width
            height: 6 * 46 + 5 * 4 + 12
            radius: 14
            color: Qt.alpha(Theme.foreground, 0.04)
            border.width: 1
            border.color: Theme.border
            clip: true

            Grid {
                x: 6 + root.monthSlideX
                y: 6
                width: parent.width - 12
                opacity: root.monthOpacity
                columns: 7
                rowSpacing: 4
                columnSpacing: 0

                Repeater {
                    model: root.gridCells

                    Item {
                        required property var modelData
                        width: parent.width / 7
                        height: 46

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 11
                            color: modelData.isToday
                                ? Theme.accent
                                : cellMouse.containsMouse
                                    ? Theme.hover
                                    : (modelData.isSaturday && modelData.inMonth)
                                        ? Qt.alpha(Theme.critical, 0.06)
                                        : Theme.transparent
                            border.width: modelData.isToday ? 0 : (cellMouse.containsMouse ? 1 : 0)
                            border.color: Theme.borderStrong
                            Behavior on color { ColorAnimation { duration: 110 } }

                            Column {
                                anchors.centerIn: parent
                                spacing: 0

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.primary
                                    color: modelData.isToday
                                        ? Theme.accentText
                                        : !modelData.inMonth
                                            ? Qt.alpha(Theme.subtle, 0.45)
                                            : modelData.isSaturday
                                                ? Theme.critical
                                                : Theme.foreground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    font.weight: modelData.isToday ? Font.Bold : Font.Medium
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.sub
                                    color: modelData.isToday
                                        ? Qt.alpha(Theme.accentText, 0.8)
                                        : Qt.alpha(Theme.subtle, modelData.inMonth ? 0.72 : 0.30)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 9
                                }
                            }

                            MouseArea {
                                id: cellMouse
                                anchors.fill: parent
                                hoverEnabled: true
                            }
                        }
                    }
                }
            }
        }
    }
}
