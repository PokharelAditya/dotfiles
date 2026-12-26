pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../.."
import "../widgets"

// Quick Calculator with safe pure-JS expression parser, live preview, keypad,
// and persistent expression + history stored in StateStore (~/.local/state/quickshell).
FocusScope {
    id: root

    property string expr: StateStore.calcExpression
    property string errorText: ""

    readonly property string livePreview: {
        const res = evaluateExpression(expr);
        return res.ok ? res.value : "";
    }

    onExprChanged: {
        StateStore.calcExpression = expr;
        StateStore.saveSoon();
        errorText = "";
    }

    Component.onCompleted: Qt.callLater(() => exprInput.forceActiveFocus())
    Keys.onPressed: event => {
        if (Keybinds.matches("calculator", "commit", event)) {
            root.commit();
            event.accepted = true;
        } else if (Keybinds.isClose("calculator", event)) {
            ShellState.closeOverlay();
            event.accepted = true;
        }
    }

    // Safe recursive-descent math evaluator (no eval!)
    function evaluateExpression(raw: string): var {
        const s = (raw || "").trim();
        if (!s)
            return { ok: false, value: "" };

        // Tokenize
        const tokens = [];
        let i = 0;
        while (i < s.length) {
            const ch = s[i];
            if (/\s/.test(ch)) { i++; continue; }
            if (/[0-9.]/.test(ch)) {
                const match = s.slice(i).match(/^(?:[0-9]+\.?[0-9]*|\.[0-9]+)(?:[eE][+-]?[0-9]+)?/);
                if (!match) return { ok: false, error: "Invalid number" };
                const v = Number(match[0]);
                i += match[0].length;
                tokens.push({ t: "num", v: v });
                continue;
            }
            if (/[a-zA-Z_]/.test(ch)) {
                let id = "";
                while (i < s.length && /[a-zA-Z0-9_]/.test(s[i])) id += s[i++];
                tokens.push({ t: "id", v: id.toLowerCase() });
                continue;
            }
            if ("+-*/%^()".includes(ch)) {
                tokens.push({ t: "op", v: ch });
                i++;
                continue;
            }
            if (ch === "×") { tokens.push({ t: "op", v: "*" }); i++; continue; }
            if (ch === "÷") { tokens.push({ t: "op", v: "/" }); i++; continue; }
            return { ok: false, error: "Unexpected: " + ch };
        }

        let pos = 0;
        const peek = () => tokens[pos] ?? null;
        const next = () => tokens[pos++] ?? null;

        function parseAddSub() {
            let left = parseMulDiv();
            while (peek() && peek().t === "op" && (peek().v === "+" || peek().v === "-")) {
                const op = next().v;
                const right = parseMulDiv();
                left = op === "+" ? left + right : left - right;
            }
            return left;
        }

        function parseMulDiv() {
            let left = parseUnary();
            while (peek() && peek().t === "op" && (peek().v === "*" || peek().v === "/" || peek().v === "%")) {
                const op = next().v;
                const right = parseUnary();
                if (op === "*") left *= right;
                else if (op === "/") left /= right;
                else left %= right;
            }
            return left;
        }

        function parsePow() {
            let base = parsePrimary();
            if (peek() && peek().t === "op" && peek().v === "^") {
                next();
                return Math.pow(base, parseUnary());
            }
            return base;
        }

        function parseUnary() {
            if (peek() && peek().t === "op" && peek().v === "-") {
                next();
                return -parseUnary();
            }
            if (peek() && peek().t === "op" && peek().v === "+") {
                next();
                return parseUnary();
            }
            return parsePow();
        }

        function parsePrimary() {
            const tok = peek();
            if (!tok) throw new Error("Incomplete");
            if (tok.t === "num") {
                next();
                return tok.v;
            }
            if (tok.t === "id") {
                next();
                if (tok.v === "pi") return Math.PI;
                if (tok.v === "e") return Math.E;
                if (tok.v === "ans") return parseFloat(StateStore.calcLastAnswer) || 0;
                if (peek() && peek().t === "op" && peek().v === "(") {
                    next();
                    const arg = parseAddSub();
                    if (!peek() || peek().v !== ")") throw new Error("Missing )");
                    next();
                    if (tok.v === "sqrt") return Math.sqrt(arg);
                    if (tok.v === "abs") return Math.abs(arg);
                    if (tok.v === "sin") return Math.sin(arg);
                    if (tok.v === "cos") return Math.cos(arg);
                    if (tok.v === "tan") return Math.tan(arg);
                    if (tok.v === "log") return Math.log10(arg);
                    if (tok.v === "ln") return Math.log(arg);
                    if (tok.v === "round") return Math.round(arg);
                    if (tok.v === "floor") return Math.floor(arg);
                    if (tok.v === "ceil") return Math.ceil(arg);
                }
                throw new Error("Unknown: " + tok.v);
            }
            if (tok.t === "op" && tok.v === "(") {
                next();
                const val = parseAddSub();
                if (!peek() || peek().v !== ")") throw new Error("Missing )");
                next();
                return val;
            }
            throw new Error("Syntax error");
        }

        try {
            const result = parseAddSub();
            if (pos !== tokens.length || !isFinite(result))
                return { ok: false, error: "Invalid expression" };
            const formatted = Number.isInteger(result) ? String(result) : String(parseFloat(result.toPrecision(12)));
            return { ok: true, value: formatted };
        } catch (err) {
            return { ok: false, error: err.message };
        }
    }

    function commit(): void {
        const res = evaluateExpression(expr);
        if (!res.ok) {
            errorText = res.error || "Invalid expression";
            return;
        }
        StateStore.pushCalcHistory(expr.trim(), res.value);
        expr = res.value;
    }

    function copyText(val: string): void {
        if (!val)
            return;
        Quickshell.execDetached(["wl-copy", "--", val]);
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
            GradientStop { position: 0.0; color: Theme.accent }
            GradientStop { position: 1.0; color: Theme.transparent }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10
        z: 1

        // Header
        Item {
            width: parent.width
            height: 26

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7

                Text {
                    text: "󰃬"
                    color: Theme.accent
                    font.family: Theme.iconFont
                    font.pixelSize: 16
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: "Calculator"
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: Settings.fontSize + 1
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    visible: StateStore.calcHistory.length > 0
                    width: clrTxt.implicitWidth + 14
                    height: 24
                    radius: 12
                    color: clrMouse.containsMouse ? Theme.dangerSurface : Theme.chipSurface
                    border.width: 1
                    border.color: clrMouse.containsMouse ? Theme.dangerBorder : Theme.border

                    Text {
                        id: clrTxt
                        anchors.centerIn: parent
                        text: "Clear"
                        color: clrMouse.containsMouse ? Theme.critical : Theme.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: clrMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            StateStore.clearCalcHistory();
                            root.expr = "";
                        }
                    }
                }

                Rectangle {
                    width: 24; height: 24; radius: 12
                    color: calcClsM.pressed ? Theme.pressed : calcClsM.containsMouse ? Theme.hover : Theme.chipSurface
                    Text { anchors.centerIn: parent; text: "󰅖"; color: Theme.muted; font.family: Theme.iconFont; font.pixelSize: 12 }
                    MouseArea { id: calcClsM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ShellState.closeOverlay() }
                }
            }
        }

        // Display & Input
        Rectangle {
            width: parent.width
            height: 76
            radius: 14
            color: Theme.inputSurface
            border.width: 1
            border.color: root.errorText ? Theme.dangerBorder : exprInput.activeFocus ? Theme.borderStrong : Theme.border

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 4

                TextInput {
                    id: exprInput
                    width: parent.width
                    height: 30
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignRight
                    verticalAlignment: Text.AlignVCenter
                    clip: true
                    text: root.expr
                    onTextEdited: root.expr = text
                    Keys.onPressed: event => {
                        if (Keybinds.matches("calculator", "commit", event)) {
                            root.commit();
                            event.accepted = true;
                        } else if (Keybinds.isClose("calculator", event)) {
                            // Allow typing expressions like "sqrt(...)" where a configured close letter follows "s"
                            const before = text.slice(0, cursorPosition).toLowerCase();
                            const plainLetter = event.text && event.text.length === 1 && /[a-zA-Z]/.test(event.text);
                            if (plainLetter && before.endsWith("s"))
                                return;
                            ShellState.closeOverlay();
                            event.accepted = true;
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 22

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.errorText ? root.errorText : ("ans = " + StateStore.calcLastAnswer)
                        color: root.errorText ? Theme.critical : Theme.subtle
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.livePreview ? ("= " + root.livePreview) : ""
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }

                        Rectangle {
                            visible: root.livePreview !== ""
                            width: 22; height: 22; radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: copyPrevM.pressed ? Theme.pressed : copyPrevM.containsMouse ? Theme.hover : Theme.chipSurface
                            Text { anchors.centerIn: parent; text: "󰆏"; color: copyPrevM.containsMouse ? Theme.accent : Theme.muted; font.family: Theme.iconFont; font.pixelSize: 12 }
                            MouseArea {
                                id: copyPrevM
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.copyText(root.livePreview)
                            }
                        }
                    }
                }
            }
        }

        // Compact Keypad
        Grid {
            width: parent.width
            columns: 5
            spacing: 6

            Repeater {
                model: [
                    "C", "(", ")", "⌫", "÷",
                    "7", "8", "9", "%", "×",
                    "4", "5", "6", "^", "-",
                    "1", "2", "3", "√", "+",
                    "ans", "0", ".", "π", "="
                ]

                Rectangle {
                    required property string modelData
                    readonly property bool isEq: modelData === "="
                    readonly property bool isOp: ["÷", "×", "-", "+", "^", "%", "√", "(", ")"].includes(modelData)
                    readonly property bool isClear: modelData === "C" || modelData === "⌫"

                    width: (parent.width - 24) / 5
                    height: 36
                    radius: 10
                    color: isEq
                        ? Theme.accent
                        : keyMouse.pressed
                            ? Theme.pressed
                            : keyMouse.containsMouse
                                ? Theme.hover
                                : isOp ? Theme.chipActive : Theme.chipSurface
                    border.width: 1
                    border.color: isEq ? Theme.transparent : keyMouse.containsMouse ? Theme.borderStrong : Theme.border
                    scale: keyMouse.pressed ? Theme.pressedScale : 1
                    Behavior on color { ColorAnimation { duration: 100 } }
                    Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: modelData
                        color: isEq ? Theme.accentText : isClear ? Theme.warning : isOp ? Theme.accent : Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: keyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData === "=") root.commit();
                            else if (modelData === "C") root.expr = "";
                            else if (modelData === "⌫") root.expr = root.expr.slice(0, -1);
                            else if (modelData === "√") root.expr += "sqrt(";
                            else if (modelData === "π") root.expr += "pi";
                            else if (modelData === "÷") root.expr += "/";
                            else if (modelData === "×") root.expr += "*";
                            else root.expr += modelData;
                            exprInput.forceActiveFocus();
                        }
                    }
                }
            }
        }

        // History list (click to copy result, right-click to insert expression)
        Item {
            width: parent.width
            height: parent.height - 322

            Text {
                anchors.centerIn: parent
                visible: StateStore.calcHistory.length === 0
                text: "Calculation history appears here"
                color: Theme.subtle
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            ListView {
                anchors.fill: parent
                clip: true
                spacing: 4
                model: StateStore.calcHistory

                TouchpadScrollBoost {}

                delegate: Rectangle {
                    id: histRow
                    required property var modelData
                    width: ListView.view.width
                    height: 30
                    radius: 8
                    color: hMouse.containsMouse ? Theme.hover : Theme.chipSurface

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            width: parent.width * 0.58
                            anchors.verticalCenter: parent.verticalCenter
                            text: histRow.modelData.expr
                            elide: Text.ElideRight
                            color: Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }

                        Text {
                            width: parent.width * 0.42 - 8
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: "= " + histRow.modelData.result
                            elide: Text.ElideRight
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        id: hMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: event => {
                            if (event.button === Qt.RightButton)
                                root.expr = histRow.modelData.expr;
                            else
                                root.copyText(histRow.modelData.result);
                        }
                    }
                }
            }
        }
    }
}
