#!/usr/bin/env python3
"""Run Weather.qml offscreen with fixture responses instead of network access."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from datetime import datetime, timedelta, timezone


repo = Path(__file__).resolve().parent.parent
data = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
qs = os.environ.get("QS_BIN", data / "inir/runtime/current/bin/qs")

with tempfile.TemporaryDirectory(prefix="inir-weather-") as directory:
    path = Path(directory)
    for name in ("services/Weather.qml", "services/NmcWeather.js", "modules/common/ConfigOptions.qml"):
        (path / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(repo / name, path / name)
    for name, properties in {
        "services/Network": "property bool online: true",
        "services/Translation": 'property string languageCode: "en_US"; property var locale: Qt.locale("en_US"); function tr(k) { return k }',
        "modules/common/Directories": 'property string weatherCachePath: Quickshell.env("HOME") + "/weather.json"',
        "modules/common/Config": "property bool ready: false; property ConfigOptions options: ConfigOptions {}",
    }.items():
        (path / (name + ".qml")).write_text("pragma Singleton\nimport Quickshell\nSingleton { " + properties + " }")

    now = datetime.now(timezone(timedelta(hours=8)))
    next_hour = (now + timedelta(hours=1)).replace(minute=0, second=0, microsecond=0)
    real = dict(station={"code": "yGYHR"}, publish_time=now.strftime("%Y-%m-%d %H:%M"),
                weather=dict(temperature=4.5, humidity=100, info="-", img="9999", rain=0, airpressure=9999))
    day = dict(date=now.date().isoformat(), pt=now.strftime("%Y-%m-%d %H:00"),
               day={"weather": {"info": "晴", "temperature": "8"}},
               night={"weather": {"temperature": "3", "info": "晴"}})
    full = dict(real, station={"code": "yGYHR", "url": "/publish/forecast/ASC/chengdu.html"},
                weather=dict(real["weather"], feelst=3.9, airpressure=969),
                wind=dict(direct="东南风", degree=175, speed=0.4),
                sunriseSunset=dict(sunrise=now.strftime("%Y-%m-%d 07:53"), sunset=now.strftime("%Y-%m-%d 18:04")))
    days = [dict(day, date=(now.date() + timedelta(days=i)).isoformat()) for i in range(7)]
    fixtures = {
        "nmc": dict(code=0, data=dict(real=real, predict={"detail": [day]})),
        "rain": dict(code=0, data=dict(real=dict(real, weather=dict(real["weather"], info="小雨", img="7")),
                                      predict={"detail": [day]})),
        "hourlyPressure": dict(code=0, data=dict(real=dict(real, weather=dict(real["weather"], img="12")),
            passedchart=[dict(time=now.strftime("%Y-%m-%d %H:00"), pressure=969)], predict={"detail": [day]})),
        "withPage": dict(code=0, data=dict(real=full, predict={"detail": days})),
        "calm": dict(code=0, data=dict(real=dict(full, wind=dict(speed=0, direct="9999", degree=9999)),
                                       predict={"detail": days})),
        "geo": [dict(lat="30.66", lon="104.07", display_name="Chengdu", address={"country_code": "cn"})],
        "wttr": dict(current_condition=[dict(temp_C="2", weatherCode="149", winddir16Point="S", pressure="1030", visibility="1", uvIndex="2")]),
        "meteo": dict(current=dict(temperature_2m=2.2, weather_code=3, pressure_msl=1025)),
        "air": dict(current=dict(european_aqi=42)),
    }
    fixtures["wttr"]["weather"] = [dict(date=day["date"], maxtempC="6", mintempC="2", hourly=[]),
        dict(date=days[1]["date"], maxtempC="6", mintempC="2", hourly=[dict(time="200", tempC="5", weatherCode="122")])]
    for key, payload in fixtures.items():
        (path / key).write_text(json.dumps(payload))
    cells = "".join(f"""
        <div class="hour3 hbg"><div>{next_hour + timedelta(hours=i * 3):%d日%H:00}</div>
        <div class="hourimg"><img src="https://image.nmc.cn/assets/img/w/40x40/3/1.png"></div>
        <div>-</div><div class="tmp_lte_10">7.5℃</div></div>""" for i in range(8))
    (path / "page").write_text(f"""
        <div id="day7"><div class="date">{now:%m/%d}<br></div></div>
        <div id="hourValues">{cells}</div><input type=hidden name="stationId" value="yGYHR">""")
    curl = path / "curl"
    curl.write_text("""#!/bin/sh
for url do :; done
case "$url" in
    https://www.nmc.cn/rest/weather?stationid=yGYHR) name=nmc ;;
    https://www.nmc.cn/publish/forecast/ASC/chengdu.html) name=page ;;
    https://nominatim.openstreetmap.org/search*) name=geo ;;
    https://wttr.in/*) name=wttr ;;
    https://api.open-meteo.com/v1/forecast*) name=meteo ;;
    https://air-quality-api.open-meteo.com/*) name=air ;;
    *) name=unexpected ;;
esac
echo "$name" >> "$HOME/requests"
[ "$name" != "$FAIL" ] || exit 22
if [ "$name" = nmc ] && [ "$FAIL" = rain ]; then name=rain; fi
if [ "$name" = nmc ] && [ "$FAIL" = hourlyPressure ]; then name=hourlyPressure; fi
if [ "$name" = nmc ] && [ "$FAIL" = calm ]; then name=calm; fi
if [ "$name" = nmc ] && { [ "$FAIL" = withPage ] || [ "$FAIL" = page ]; }; then name=withPage; fi
cat "$HOME/$name"
""")
    curl.chmod(0o700)
    (path / "shell.qml").write_text("""
import QtQuick
import Quickshell
import qs.modules.common
import qs.services
ShellRoot {
    Component.onCompleted: {
        if (Quickshell.env("FAIL") === "hourlyPressure") Translation.languageCode = "zh_CN"
        Config.options.weather.city = "Chengdu"
        if (!Quickshell.env("UNMAPPED")) Config.options.weather.nmcStations = {Chengdu: "yGYHR"}
        Weather.getData()
    }
    Timer {
        property bool secondRefresh: false
        running: true
        repeat: true
        interval: 50
        onTriggered: {
            if (!Weather.airQuality.available || Weather.hasRunningRequests()) return
            if (Quickshell.env("FAIL") === "withPage" && !secondRefresh) {
                secondRefresh = true
                Weather.getData()
                return
            }
            console.log("RESULT " + JSON.stringify(Weather.data))
            Qt.quit()
        }
    }
}
""")
    for failure, order in [
        ("", "nmc geo wttr air"),
        ("rain", "nmc geo wttr air"),
        ("hourlyPressure", "nmc geo wttr air"),
        ("withPage", "nmc page geo air nmc air"),
        ("calm", "nmc page geo air"),
        ("page", "nmc page geo wttr air"),
        ("nmc", "nmc geo wttr air"),
        ("wttr", "nmc geo wttr meteo air"),
        ("unmapped", "geo wttr air"),
    ]:
        (path / "requests").write_text("")
        (path / "weather.json").write_text("{}")
        env = dict(os.environ, PATH=directory + os.pathsep + os.environ["PATH"], HOME=directory, FAIL=failure,
                   UNMAPPED="1" if failure == "unmapped" else "", QT_QPA_PLATFORM="offscreen",
                   XDG_RUNTIME_DIR=directory, XDG_CACHE_HOME=directory, DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent")
        run = subprocess.run([qs, "-p", directory, "--no-color"], env=env, timeout=8, text=True,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        assert run.returncode == 0 and "RESULT " in run.stdout and "ERROR" not in run.stdout, run.stdout
        requests = (path / "requests").read_text().split()
        assert requests == order.split(), (requests, run.stdout)
        result = json.loads(run.stdout.split("RESULT ")[1].splitlines()[0])
        assert "uv" not in result and "visib" not in result, result
        if failure in ("nmc", "unmapped"):
            assert result["temp"] == "2°C" and result["wCode"] == "149", result
        else:
            assert result["temp"] == "4.5°C" and result["precip"] == "0 mm", result
            assert result["tempMax"] == "8°C" and result["forecast"][0]["code"] == "113", result
            if failure == "rain":
                assert result["wCode"] == "296" and result["description"] == "Light rain", result
                assert result["press"] == "1030 hPa", result
            elif failure == "hourlyPressure":
                assert result["wCode"] == "308" and result["description"] == "特大暴雨", result
                assert result["press"] == "969 hPa", result
            elif failure in ("withPage", "calm"):
                assert result["wCode"] == "116" and result["description"] == "Partly cloudy (forecast)", result
                assert result["press"] == "969 hPa", result
                assert result["windDir"] == ("" if failure == "calm" else "SE"), result
                assert result["wind"] == ("0 km/h" if failure == "calm" else "1.4 km/h"), result
                current, future = result["hourly"][:2]
                assert (current["temp"], current["code"]) == ("4.5°", "116"), result
                assert (future["label"], future["temp"], future["code"]) == (next_hour.strftime("%H:00"), "7.5°", "116"), result
            else:
                assert result["wCode"] == "113" and result["description"] in ("Sunny (forecast)", "Clear skies (forecast)"), result
                assert result["press"] == {"wttr": "1025 hPa", "page": "969 hPa"}.get(failure, "1030 hPa"), result
                assert result["windDir"] == ("SE" if failure == "page" else ""), result
                if failure == "page":
                    current, future = result["hourly"]
                    assert (current["temp"], current["code"]) == ("4.5°", "113"), result
                    assert (future["label"], future["code"]) == ("02:00", "122"), result
        print("Weather provider order passed:", order, failure or "partial observation")
