import QtQuick
import QtTest
import "../services/NmcWeather.js" as Nmc

TestCase {
    name: "NmcWeather"
    readonly property string station: "yGYHR"
    readonly property double published: Date.UTC(2026, 11, 16, 0, 45)

    function sample() {
        return { code: 0, data: {
            real: {
                station: { code: station },
                publish_time: "2026-12-16 08:45",
                weather: { info: "小雨", img: "7", temperature: 4.3, feelst: 3.6, humidity: 100, rain: 0.1, airpressure: 970 },
                wind: { speed: 0, degree: 9999 }
            },
            predict: { detail: [{ day: { weather: { info: "晴" } } }] }
        } }
    }

    function test_condition_data() {
        return [
            ["晴", 7, "113"], ["多云", 0, "116"], ["阴", 0, "122"],
            ["小雨", 0, "296"], ["毛毛雨", 0, "263"], ["中雨", 0, "299"], ["大雨", 0, "305"],
            ["雾", 0, "248"], ["薄雾", 0, "143"], ["霾", 0, "149"],
            ["中度霾", 18, "149"], ["大雾", 53, "248"], ["扬沙", 0, "dust"], ["冰雹", 0, "hail"],
            ["小到中雨", null, "299"], ["阵雪", null, "368"], ["暴雪", 0, "395"],
            ["冻雨", 0, "311"], ["雨夹雪", 0, "317"], ["雷阵雨", 0, "200"],
            ["", 0, "113"], ["未知", "07", "296"], [null, 18, "248"], ["", 53, "149"],
            ["", 32, "248"], ["未知", "49", "248"], [null, 57, "248"], ["", "58", "248"],
            ["", 54, "149"], ["未知", "55", "149"], [null, 56, "149"],
            ["未知", 9999, ""], ["", null, ""], ["", "", ""], ["", "7x", ""], ["未知", [7], ""]
        ].map(([info, img, expected]) => ({ tag: (info || "img") + "-" + img, info, img, expected }))
    }

    function test_condition(data) {
        compare(Nmc.conditionCode(data.info, data.img), data.expected)
    }

    function test_wind_direction() {
        compare(Nmc.windDirection({ speed: 2, direct: "东南风", degree: 175 }), "SE")
        compare(Nmc.windDirection({ degree: 175 }), "S")
        compare(Nmc.windDirection({ speed: "2.5", degree: "0" }), "N")
        compare(Nmc.windDirection({ speed: 0, direct: "东南风", degree: 175 }), "")
        for (const direct of ["静风", "无持续风向"])
            compare(Nmc.windDirection({ speed: 2, direct, degree: 175 }), "", direct)
        compare(Nmc.windDirection({ degree: 9999 }), "")
        compare(Nmc.windDirection(null), "")
    }

    function test_configured_station() {
        const stations = { Chengdu: station, 成都: "A0123" }
        compare(Nmc.stationForCity(stations, " Chengdu "), station)
        compare(Nmc.stationForCity(stations, "成都"), "A0123")
        for (const city of ["chengdu", "Cheng", "Beijing", "toString", ""])
            verify(!Nmc.stationForCity(stations, city), city)
        for (const code of ["abcd", "abcdef", "ab-cd", null])
            verify(!Nmc.stationForCity({ Chengdu: code }, "Chengdu"), String(code))
    }

    function test_real_at_one_hour_limit() {
        const result = Nmc.observation(sample(), station, false, published + 3600000)
        compare(result.publishedAt, published)
        compare(result.fields, {
            wCode: "296", temp: "4.3°C", tempFeelsLike: "3.6°C", humidity: "100%",
            wind: "0 km/h", precip: "0.1 mm", press: "970 hPa"
        })
        compare(result.windDegrees, null)
    }

    function test_us_units_and_numeric_strings() {
        const payload = sample()
        payload.data.real.weather.temperature = "4.3"
        payload.data.real.wind = { speed: "2.5", degree: "0" }
        const result = Nmc.observation(payload, station, true, published)
        compare(result.fields.temp, "39.7°F")
        compare(result.fields.tempFeelsLike, "38.5°F")
        compare(result.fields.wind, "5.6 mph")
        compare(result.windDegrees, 0)
    }

    function test_missing_measurements() {
        const payload = sample()
        payload.data.real.weather = { img: 0, temperature: 0, feelst: null, humidity: "9999" }
        payload.data.real.wind = { speed: 9999 }
        const result = Nmc.observation(payload, station, false, published)
        compare(result.fields, { wCode: "113", temp: "0°C" })
        compare(result.windDegrees, null)
    }

    function test_pressure_priority_and_units() {
        const payload = sample()
        payload.data.passedchart = [{ time: "2026-12-16 08:00", pressure: "969" }]
        for (const [value, expected] of [
            [200, "200 hPa"], ["1150", "1150 hPa"], [199, "969 hPa"],
            [1151, "969 hPa"], [null, "969 hPa"], ["9999", "969 hPa"]
        ]) {
            payload.data.real.weather.airpressure = value
            compare(Nmc.observation(payload, station, false, published).fields.press, expected, String(value))
        }
        delete payload.data.real.weather.airpressure
        compare(Nmc.observation(payload, station, true, published).fields.press, "28.61 inHg")
        compare(Nmc.observation(payload, "YGYHR", false, published), null)
        payload.data.passedchart = [{ time: "2026-12-16 09:00", pressure: 971 }]
        compare(Nmc.observation(payload, station, false, published + 3600001), null)
    }

    function test_latest_hourly_pressure() {
        const payload = sample()
        payload.data.real.weather.airpressure = 9999
        const latest = { time: "2026-12-16 09:00", pressure: 971 }
        payload.data.passedchart = [
            latest,
            { time: "2026-12-16 08:00", pressure: 969 },
            { time: "2026-12-16 08:45", pressure: 972 }
        ]
        const nine = Date.UTC(2026, 11, 16, 1)
        compare(Nmc.observation(payload, station, false, nine - 1).fields.press, "969 hPa")
        compare(Nmc.observation(payload, station, false, nine).fields.press, "971 hPa")
        payload.data.passedchart.reverse()
        compare(Nmc.observation(payload, station, false, nine).fields.press, "971 hPa")
        latest.pressure = 9999
        compare(Nmc.observation(payload, station, false, nine).fields.press, "969 hPa")
    }

    function test_pressure_age_across_midnight() {
        const payload = sample()
        const now = Date.UTC(2026, 11, 15, 16, 30)
        payload.data.real.weather.airpressure = null
        payload.data.real.publish_time = "2026-12-16 00:00"
        payload.data.passedchart = [{ time: "2026-12-15 23:00", pressure: 969 }]
        compare(Nmc.observation(payload, station, false, now).fields.press, "969 hPa")
        payload.data.real.publish_time = "2026-12-16 00:01"
        verify(!("press" in Nmc.observation(payload, station, false, now).fields))
    }

    function test_invalid_hourly_pressure() {
        const payload = sample()
        delete payload.data.real.weather.airpressure
        payload.data.passedchart = [null, { time: "bad", pressure: 970 }, { time: "2026-11-46 08:00", pressure: 970 }]
        for (const pressure of [null, 199, 1151, "9999", "969x", [969]])
            payload.data.passedchart.push({ time: "2026-12-16 08:00", pressure })
        verify(!("press" in Nmc.observation(payload, station, false, published).fields))
    }

    function test_sun_times() {
        const payload = sample()
        payload.data.real.sunriseSunset = { sunrise: "2026-12-16 07:53", sunset: "2026-12-16 18:04" }
        const result = Nmc.observation(payload, station, false, published)
        compare(result.fields.sunrise, "07:53")
        compare(result.fields.sunset, "18:04")
    }

    function dayLabel(date, isToday) {
        return isToday ? "今天" : date
    }

    function test_partial_observation_data() {
        return [
            { tag: "missing temperature", weather: { info: "晴" } },
            { tag: "null temperature", weather: { info: "晴", temperature: null } },
            { tag: "invalid temperature", weather: { info: "晴", temperature: "4.3x" } },
            { tag: "sentinel", weather: { info: "晴", temperature: 9999 } }
        ]
    }

    function test_partial_observation(data) {
        const payload = sample()
        payload.data.real.weather = data.weather
        const result = Nmc.observation(payload, station, false, published)
        compare(result.fields, { wCode: "113", wind: "0 km/h" })
        result.fields.description = "晴"
        const upstream = { wCode: "296", description: "小雨", temp: "5°C", wind: "4 km/h", windDir: "南" }
        const merged = Nmc.mergeData(upstream, result.fields, [], false, dayLabel, published)
        compare(merged.wCode, "113")
        compare(merged.description, "晴")
        compare(merged.temp, "5°C")
        compare(merged.wind, "0 km/h")
        compare(merged.windDir, "南")
    }

    function test_mergeData_preserves_unsupplied_description() {
        const payload = sample()
        payload.data.real.weather = { info: "-", img: "9999", temperature: 4.3, rain: 0, airpressure: "9999" }
        const result = Nmc.observation(payload, station, false, published)
        compare(result.fields, { temp: "4.3°C", precip: "0 mm", wind: "0 km/h" })
        const upstream = { wCode: "116", description: "多云", temp: "5°C", precip: "2 mm", press: "980 hPa" }
        const merged = Nmc.mergeData(upstream, result.fields, [], false, dayLabel, published)
        compare(merged.wCode, "116")
        compare(merged.description, "多云")
        compare(merged.temp, "4.3°C")
        compare(merged.precip, "0 mm")
        compare(merged.press, "980 hPa")
    }

    function test_invalid_observation_data() {
        return [
            { tag: "stale", age: 3600001 },
            { tag: "future", age: -1 },
            { tag: "invalid time", real: { publish_time: "bad" } },
            { tag: "invalid calendar day", real: { publish_time: "2026-11-46 08:45" } },
            { tag: "different station", real: { station: { code: "YGYHR" } } },
            { tag: "no measurements", real: { weather: {}, wind: {} } },
            { tag: "only placeholders", real: { weather: { info: "-", img: "9999", temperature: null }, wind: { speed: 9999 } } }
        ]
    }

    function test_invalid_observation(data) {
        const payload = sample()
        Object.assign(payload.data.real, data.real)
        compare(Nmc.observation(payload, station, false, published + (data.age || 0)), null)
    }

    function test_unusable_response() {
        const payload = sample()
        payload.code = 1
        compare(Nmc.observation(payload, station, false, published), null)
        payload.code = 0
        delete payload.data.real
        compare(Nmc.observation(payload, station, false, published), null)
        compare(Nmc.observation(null, station, false, published), null)
    }

    function hourlyPage() {
        const rows = [
            ["11:00", 0, 7.5], ["14:00", 7, 10], ["17:00", 0, 8.4], ["20:00", 1, 6],
            ["23:00", 0, 4], ["1日02:00", 0, 0], ["05:00", 0, -2], ["08:00", 1, 3]
        ].map(([time, img, temp]) => `
            <div class="hour3 hbg"><div> ${time} </div>
                <div class=hourimg><img src="https://image.nmc.cn/assets/img/w/40x40/3/${img}.png"></div>
                <div> - </div><div class=tmp_lte_10> ${temp}℃ </div><div> 2m/s </div><div> 东北风 </div>
                <div class=hide> 969.4hPa </div><div> 76.5% </div><div class=hide> 0.6% </div>
            </div>`).join("")
        return `<div id=day7><div class=weather><div class=date> 12/31 <br>周四 </div></div></div>
            <div id=hourValues><div id=day0>${rows}</div></div><input type=hidden name=stationId value=yGYHR>`
    }

    function hourlySeries() {
        return [
            { at: Date.UTC(2026, 11, 31, 3), temp: 7.5, code: "113", condition: "晴" },
            { at: Date.UTC(2026, 11, 31, 6), temp: 10, code: "296", condition: "小雨" },
            { at: Date.UTC(2026, 11, 31, 9), temp: 8.4, code: "113", condition: "晴" },
            { at: Date.UTC(2026, 11, 31, 12), temp: 6, code: "116", condition: "多云" },
            { at: Date.UTC(2026, 11, 31, 15), temp: 4, code: "113", condition: "晴" },
            { at: Date.UTC(2026, 11, 31, 18), temp: 0, code: "113", condition: "晴" },
            { at: Date.UTC(2026, 11, 31, 21), temp: -2, code: "113", condition: "晴" },
            { at: Date.UTC(2027, 0, 1, 0), temp: 3, code: "116", condition: "多云" }
        ]
    }

    function test_condition_priority_and_three_hour_window() {
        const obs = { condition: "霾", fields: { sunrise: "07:53", sunset: "18:04" } }
        const hours = hourlySeries()
        const days = [{ date: "2026-12-31", condition: "阴", nightCondition: "多云" }]
        const eleven = Date.UTC(2026, 11, 31, 3)
        compare(Nmc.conditionAt(obs, hours, days, eleven), "霾")
        obs.condition = ""
        compare(Nmc.conditionAt(obs, hours, days, eleven - 1), "晴")
        compare(Nmc.conditionAt(obs, hours, days, eleven), "小雨")
        compare(Nmc.conditionAt(obs, hours.slice(1), days, eleven - 1), "阴")
        compare(Nmc.conditionAt(obs, [], [], eleven), "")
    }

    function test_daily_condition_beijing_time() {
        const obs = { condition: "", fields: { sunrise: "07:53", sunset: "18:04" } }
        const days = [
            { date: "2026-12-15", condition: "小雨", nightCondition: "雾" },
            { date: "2026-12-16", condition: "晴", nightCondition: "阴" }
        ]
        const sunrise = Date.UTC(2026, 11, 15, 23, 53)
        const sunset = Date.UTC(2026, 11, 16, 10, 4)
        compare(Nmc.conditionAt(obs, [], days, sunrise - 1), "阴")
        compare(Nmc.conditionAt(obs, [], days, sunrise), "晴")
        compare(Nmc.conditionAt(obs, [], days, sunset - 1), "晴")
        compare(Nmc.conditionAt(obs, [], days, sunset), "阴")
        compare(Nmc.conditionAt(obs, [], days, Date.UTC(2026, 11, 16, 16)), "")
    }

    function test_hourly_forecast_across_new_year() {
        const noon = Date.UTC(2026, 11, 31, 4)
        const html = hourlyPage()
        compare(Nmc.hourlyForecast(html, station, noon), hourlySeries())
        compare(Nmc.hourlyForecast(html, "YGYHR", noon), [])
        compare(Nmc.hourlyForecast(html.replace("stationId", "other"), station, noon), [])
        compare(Nmc.hourlyForecast(html.replace("hourValues", "other"), station, noon), [])
        compare(Nmc.hourlyForecast("<html>error</html>", station, noon), [])
    }

    function test_forecast_path() {
        const payload = sample()
        const city = payload.data.real.station
        city.url = "/publish/forecast/ASC/chengdu.html"
        compare(Nmc.forecastPath(payload, station), city.url)
        compare(Nmc.forecastPath(payload, "other"), "")
        for (const path of ["//example.org/a", "/publish/forecast/../index.html", "/publish/forecast/ASC/city.html?q=1", null]) {
            city.url = path
            compare(Nmc.forecastPath(payload, station), "")
        }
    }

    function test_partial_hourly_slots() {
        const hours = hourlySeries().slice(5, 7)
        hours[0].code = ""
        hours[1].temp = null
        const data = { temp: "4°C", wCode: "122", hourly: [
            { date: "2026-12-31", label: "02:00", code: "122", temp: "9°" },
            { date: "2027-01-01", label: "02:00", code: "116", temp: "7°" },
            { date: "2027-01-01", label: "05:00", code: "296", temp: "1°" }
        ] }
        const rows = Nmc.upcomingHours(hours, data, false, Date.UTC(2026, 11, 31, 15))
        compare(rows.map(h => [h.temp, h.code]), [["4°", "122"], ["0°", "116"], ["1°", "113"]])
    }

    function test_upcoming_hours() {
        const ten = Date.UTC(2026, 11, 31, 2)
        const hours = hourlySeries()
        const data = { temp: "4.9°C", wCode: "149", hourly: [{ label: "upstream" }] }
        const upcoming = Nmc.upcomingHours(hours, data, false, ten)
        compare(upcoming.map(hour => hour.label), ["10:00", "11:00", "14:00", "17:00", "20:00", "23:00", "02:00", "05:00"])
        compare(upcoming[0], { label: "10:00", temp: "4.9°", code: "149", isNight: false })
        compare(upcoming[1], { label: "11:00", temp: "7.5°", code: "113", isNight: false })
        compare(upcoming[6], { label: "02:00", temp: "0°", code: "113", isNight: true })
        compare(Nmc.upcomingHours(hours, data, false, Date.UTC(2026, 11, 31, 2, 37, 42))[0].label, "10:37")
        const imperial = Nmc.upcomingHours(hours, { temp: "40.8°F", wCode: "149", hourly: [] }, true, hours[0].at)
        compare(imperial.slice(0, 3).map(hour => [hour.label, hour.temp]),
            [["11:00", "40.8°"], ["14:00", "50°"], ["17:00", "47.1°"]])
        compare(Nmc.upcomingHours(hours, data, false, hours[7].at), [{ label: "upstream" }])
    }

    function test_partial_today_updates_summary() {
        const payload = sample()
        payload.data.predict = { station: { code: station }, detail: [
            { date: "2026-12-16", day: { weather: { info: "晴", temperature: null } },
                night: { weather: { temperature: "-1" } } }
        ] }
        const days = Nmc.dailyForecast(payload, station, false, published)
        const upstream = { tempMax: "7°C", tempMin: "2°C", forecast: [
            { date: "2026-12-16", code: "122", hi: "7°C", hiVal: 7, lo: "2°C", loVal: 2, dayName: "今天" }
        ] }
        const merged = Nmc.mergeData(upstream, {}, days, false, dayLabel, published)
        compare([merged.tempMax, merged.tempMin], ["7°C", "-1°C"])
        const today = merged.forecast[0]
        compare([today.code, today.hi, today.hiVal, today.lo, today.loVal], ["113", "7°C", 7, "-1°C", -1])
    }

    function test_daily_merge_by_date() {
        const payload = sample()
        // Dec 17 is only available from upstream. Dec 18 has only a valid NMC low.
        payload.data.predict = { station: { code: station }, detail: [
            { date: "2026-12-15", day: { weather: { info: "阴", temperature: "12" } } },
            { date: "2026-12-16", day: { weather: { info: "晴", img: "0", temperature: "8" } },
                night: { weather: { info: "多云", img: "1", temperature: "3" } } },
            { date: "2026-12-18", day: { weather: { info: "-", img: "9999", temperature: "9999" } },
                night: { weather: { temperature: "0" } } }
        ] }
        for (const day of [19, 20, 21, 22])
            payload.data.predict.detail.push({ date: "2026-12-" + day, day: { weather: { info: "多云", temperature: "10" } },
                night: { weather: { temperature: "2" } } })
        const days = Nmc.dailyForecast(payload, station, false, published)
        compare(days.length, 6)
        const upstream = {
            hourly: [{ label: "09:00" }], uv: "2", visib: "10 km", tempMax: "6°C", tempMin: "1°C",
            forecast: [
                { date: "2026-12-16", code: "122", hi: "6°C", hiVal: 6, lo: "1°C", loVal: 1, dayName: "今天" },
                { date: "2026-12-17", code: "116", hi: "7°C", hiVal: 7, lo: "2°C", loVal: 2, dayName: "周四" },
                { date: "2026-12-18", code: "296", hi: "9°C", hiVal: 9, lo: "4°C", loVal: 4, dayName: "周五" }
            ]
        }
        const merged = Nmc.mergeData(upstream, {}, days, false, dayLabel, published)
        compare(merged.hourly, [{ label: "09:00" }])
        compare(merged.uv, "2")
        compare(merged.visib, "10 km")
        compare(merged.tempMax, "8°C")
        compare(merged.tempMin, "3°C")
        compare(merged.forecast.map(day => day.date), [
            "2026-12-16", "2026-12-17", "2026-12-18", "2026-12-19", "2026-12-20", "2026-12-21", "2026-12-22"
        ])
        const [today, tomorrow, partial] = merged.forecast
        compare([today.code, today.hi, today.hiVal, today.lo, today.loVal], ["113", "8°C", 8, "3°C", 3])
        compare([tomorrow.code, tomorrow.hi, tomorrow.lo], ["116", "7°C", "2°C"])
        compare([partial.code, partial.hi, partial.hiVal, partial.lo, partial.loVal], ["296", "9°C", 9, "0°C", 0])
        compare(merged.forecast[6].dayName, "2026-12-22")
        compare(merged.forecast[6].code, "116")
        compare(Nmc.dailyForecast(payload, "YGYHR", false, published), [])
    }
}
