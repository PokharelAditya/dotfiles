pragma Singleton

import QtQuick
import Quickshell
import ".."

// Tiny JSONC parser helper (allows // and /* */ comments in user config files).
Singleton {
    id: root

    function stripComments(raw: string): string {
        let out = "";
        let inString = false;
        let escaped = false;
        for (let i = 0; i < raw.length; i++) {
            const ch = raw.charAt(i);
            if (inString) {
                out += ch;
                if (escaped)
                    escaped = false;
                else if (ch === "\\")
                    escaped = true;
                else if (ch === "\"")
                    inString = false;
                continue;
            }
            if (ch === "\"") {
                inString = true;
                out += ch;
                continue;
            }
            if (ch === "/" && raw.charAt(i + 1) === "/") {
                while (i < raw.length && raw.charAt(i) !== "\n")
                    i++;
                out += "\n";
                continue;
            }
            if (ch === "/" && raw.charAt(i + 1) === "*") {
                i += 2;
                while (i < raw.length && !(raw.charAt(i) === "*" && raw.charAt(i + 1) === "/"))
                    i++;
                i++;
                continue;
            }
            out += ch;
        }
        return out;
    }

    function parse(raw: string): var {
        if (!raw)
            return null;
        return JSON.parse(stripComments(raw));
    }
}
