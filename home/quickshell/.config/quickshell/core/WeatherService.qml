pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Lightweight Open-Meteo weather service (no API key, cached in ~/.cache/quickshell/weather.json,
// refreshes gently every 30 minutes).
Singleton {
    id: root

    property bool ready: false
    property bool loading: false
    property string locationName: ""
    property real temperature: 0
    property real apparentTemp: 0
    property int humidity: 0
    property real windSpeed: 0
    property int weatherCode: 0
    property bool isDay: true
    property string conditionText: "Weather"
    property string sunrise: ""
    property string sunset: ""
    property var hourly: []   // [{ time, temp, code }]
    property var daily: []    // [{ day, min, max, code }]
    property string errorText: ""

    readonly property string cachePath: StateStore.cacheDir + "/weather.json"
    readonly property int refreshMs: 30 * 60 * 1000
    readonly property bool inUse: StateStore.loaded && ShellState.barsVisible && !ShellState.locked && !ProfileService.sleeping
    property double lastFetchMs: 0
    property string cachedCity: ""

    function scheduleRefresh(): void {
        if (!inUse || loading) {
            refreshTimer.stop();
            return;
        }
        const remaining = cachedCity === (StateStore.weatherCity || "Kathmandu") ? lastFetchMs + refreshMs - Date.now() : 0;
        refreshTimer.interval = Math.max(2500, Math.min(refreshMs, remaining));
        refreshTimer.restart();
    }

    onInUseChanged: scheduleRefresh()

    function iconForCode(code: int, day: bool): string {
        if (code === 0)
            return day ? "󰖙" : "󰖔";
        if (code === 1 || code === 2)
            return day ? "󰖕" : "󰼱";
        if (code === 3)
            return "󰖐";
        if (code === 45 || code === 48)
            return "󰖑";
        if (code >= 51 && code <= 57)
            return "󰖗";
        if ((code >= 61 && code <= 67) || (code >= 80 && code <= 82))
            return "󰖖";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86)
            return "󰖘";
        if (code >= 95)
            return "󰖓";
        return day ? "󰖕" : "󰖔";
    }

    function labelForCode(code: int): string {
        if (code === 0) return "Clear sky";
        if (code === 1) return "Mainly clear";
        if (code === 2) return "Partly cloudy";
        if (code === 3) return "Overcast";
        if (code === 45 || code === 48) return "Foggy";
        if (code >= 51 && code <= 55) return "Drizzle";
        if (code === 56 || code === 57) return "Freezing drizzle";
        if (code >= 61 && code <= 65) return "Rain";
        if (code === 66 || code === 67) return "Freezing rain";
        if (code >= 71 && code <= 77) return "Snow";
        if (code >= 80 && code <= 82) return "Rain showers";
        if (code === 85 || code === 86) return "Snow showers";
        if (code >= 95) return "Thunderstorm";
        return "Clear";
    }

    readonly property string currentIcon: ready ? iconForCode(weatherCode, isDay) : "󰖕"

    function _applyData(d: var): void {
        if (!d || typeof d !== "object")
            return;
        lastFetchMs = Number(d.fetchedAt) || 0;
        cachedCity = d.city || "";
        locationName = d.locationName || "";
        temperature = Number(d.temperature ?? 0);
        apparentTemp = Number(d.apparentTemp ?? 0);
        humidity = Math.round(Number(d.humidity ?? 0));
        windSpeed = Number(d.windSpeed ?? 0);
        weatherCode = Number(d.weatherCode ?? 0);
        isDay = d.isDay !== false;
        conditionText = labelForCode(weatherCode);
        sunrise = d.sunrise || "";
        sunset = d.sunset || "";
        hourly = Array.isArray(d.hourly) ? d.hourly : [];
        daily = Array.isArray(d.daily) ? d.daily : [];
        errorText = "";
        ready = true;
        scheduleRefresh();
    }

    function setCity(city: string): void {
        StateStore.weatherCity = city.trim();
        StateStore.saveSoon();
        refresh();
    }

    function refresh(): void {
        if (fetchProc.running)
            return;
        refreshTimer.stop();
        loading = true;
        errorText = "";
        fetchProc.exec([
            "python3", "-c",
            "import json, os, sys, time, urllib.parse, urllib.request\n" +
            "city = sys.argv[1].strip()\n" +
            "cache_path = sys.argv[2]\n" +
            "def get_json(url):\n" +
            "    req = urllib.request.Request(url, headers={'User-Agent': 'QuickshellWeather/1.0'})\n" +
            "    with urllib.request.urlopen(req, timeout=8) as r:\n" +
            "        return json.loads(r.read().decode('utf-8'))\n" +
            "try:\n" +
            "    lat = lon = None\n" +
            "    loc_name = city\n" +
            "    if city:\n" +
            "        g = get_json('https://geocoding-api.open-meteo.com/v1/search?count=1&name=' + urllib.parse.quote(city))\n" +
            "        res = (g.get('results') or [None])[0]\n" +
            "        if res:\n" +
            "            lat, lon = res['latitude'], res['longitude']\n" +
            "            loc_name = res.get('name', city) + (', ' + res['country_code'] if res.get('country_code') else '')\n" +
            "        else:\n" +
            "            raise ValueError('City not found; enter a nearby city name')\n" +
            "    if lat is None:\n" +
            "        lat, lon, loc_name = 27.7172, 85.3240, 'Kathmandu, NP'\n" +
            "    url = (f'https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}'\n" +
            "           '&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m'\n" +
            "           '&hourly=temperature_2m,weather_code&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset'\n" +
            "           '&timezone=auto&forecast_days=6')\n" +
            "    w = get_json(url)\n" +
            "    cur = w['current']\n" +
            "    cur_t = cur.get('time', '')\n" +
            "    h_times = w.get('hourly', {}).get('time', [])\n" +
            "    h_temps = w.get('hourly', {}).get('temperature_2m', [])\n" +
            "    h_codes = w.get('hourly', {}).get('weather_code', [])\n" +
            "    start_idx = 0\n" +
            "    for i, t in enumerate(h_times):\n" +
            "        if t >= cur_t[:13]:\n" +
            "            start_idx = i\n" +
            "            break\n" +
            "    hourly = []\n" +
            "    for i in range(start_idx, min(start_idx + 24, len(h_times))):\n" +
            "        hourly.append({'time': h_times[i][11:16], 'temp': round(h_temps[i]), 'code': int(h_codes[i])})\n" +
            "    d_obj = w.get('daily', {})\n" +
            "    daily = []\n" +
            "    for i in range(min(5, len(d_obj.get('time', [])))):\n" +
            "        daily.append({'date': d_obj['time'][i], 'min': round(d_obj['temperature_2m_min'][i]), 'max': round(d_obj['temperature_2m_max'][i]), 'code': int(d_obj['weather_code'][i])})\n" +
            "    sr = (d_obj.get('sunrise') or [''])[0]\n" +
            "    ss = (d_obj.get('sunset') or [''])[0]\n" +
            "    out = {\n" +
            "        'city': city, 'fetchedAt': int(time.time() * 1000),\n" +
            "        'locationName': loc_name,\n" +
            "        'temperature': round(cur['temperature_2m'], 1),\n" +
            "        'apparentTemp': round(cur['apparent_temperature'], 1),\n" +
            "        'humidity': int(cur['relative_humidity_2m']),\n" +
            "        'windSpeed': round(cur['wind_speed_10m'], 1),\n" +
            "        'weatherCode': int(cur['weather_code']),\n" +
            "        'isDay': bool(cur.get('is_day', 1)),\n" +
            "        'sunrise': sr[11:16] if len(sr) >= 16 else '',\n" +
            "        'sunset': ss[11:16] if len(ss) >= 16 else '',\n" +
            "        'hourly': hourly,\n" +
            "        'daily': daily\n" +
            "    }\n" +
            "    os.makedirs(os.path.dirname(cache_path), exist_ok=True)\n" +
            "    with open(cache_path, 'w') as f:\n" +
            "        json.dump(out, f)\n" +
            "    print(json.dumps(out))\n" +
            "except Exception as e:\n" +
            "    print(json.dumps({'error': str(e)}))\n",
            StateStore.weatherCity || "Kathmandu", cachePath
        ]);
    }

    FileView {
        id: cacheFile
        path: root.cachePath
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (parsed && !parsed.error)
                    root._applyData(parsed);
            } catch (e) {}
        }
    }

    Process {
        id: fetchProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                const raw = text.trim();
                if (!raw)
                    return;
                try {
                    const d = JSON.parse(raw);
                    if (d.error)
                        root.errorText = d.error;
                    else
                        root._applyData(d);
                } catch (e) {
                    root.errorText = "Failed to parse weather";
                }
            }
        }
        onExited: {
            root.loading = false;
            if (root.inUse) {
                refreshTimer.interval = root.refreshMs;
                refreshTimer.restart();
            }
        }
    }

    Component.onCompleted: scheduleRefresh()
    Timer {
        id: refreshTimer
        onTriggered: { if (root.inUse) root.refresh(); }
    }
}
