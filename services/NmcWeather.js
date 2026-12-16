.pragma library

// NMC's img numbers are neither WMO codes nor the codes used by our panels.
// Prefer the reported phenomenon. The icon is less specific for some conditions.
const icons = {
    0: "晴", 1: "多云", 2: "阴", 3: "阵雨", 4: "雷阵雨", 5: "雷阵雨伴有冰雹",
    6: "雨夹雪", 7: "小雨", 8: "中雨", 9: "大雨", 10: "暴雨", 11: "大暴雨",
    12: "特大暴雨", 13: "阵雪", 14: "小雪", 15: "中雪", 16: "大雪", 17: "暴雪",
    18: "雾", 19: "冻雨", 20: "沙尘暴", 21: "小到中雨", 22: "中到大雨", 23: "大到暴雨",
    24: "暴雨到大暴雨", 25: "大暴雨到特大暴雨", 26: "小到中雪", 27: "中到大雪",
    28: "大到暴雪", 29: "浮尘", 30: "扬沙", 31: "强沙尘暴", 32: "浓雾", 33: "雪",
    49: "强浓雾", 53: "霾", 54: "中度霾", 55: "重度霾", 56: "严重霾", 57: "大雾",
    58: "特强浓雾", 301: "雨", 302: "雪"
}

const conditions = {
    "晴": "113", "晴天": "113", "多云": "116", "阴": "122",
    "轻雾": "143", "薄雾": "143", "雾": "248", "大雾": "248", "浓雾": "248", "强浓雾": "248", "特强浓雾": "248",
    "霾": "149", "轻度霾": "149", "中度霾": "149", "重度霾": "149", "严重霾": "149",
    "浮尘": "dust", "扬沙": "dust", "沙尘暴": "dust", "强沙尘暴": "dust",
    "雨": "rain", "降雨": "rain", "雪": "snow", "降雪": "snow",
    "毛毛雨": "263", "小雨": "296", "中雨": "299", "大雨": "305",
    "暴雨": "308", "大暴雨": "308", "特大暴雨": "308",
    "小到中雨": "299", "中到大雨": "305", "大到暴雨": "308", "暴雨到大暴雨": "308", "大暴雨到特大暴雨": "308",
    "阵雨": "353", "强阵雨": "359", "冻雨": "311", "雨夹雪": "317", "阵性雨夹雪": "362",
    "雷阵雨": "200", "雷暴": "200", "强雷阵雨": "200", "雷阵雨伴有冰雹": "389", "冰雹": "hail",
    "阵雪": "368", "小雪": "326", "中雪": "329", "大雪": "338", "暴雪": "395", "冰粒": "350",
    "小到中雪": "329", "中到大雪": "338", "大到暴雪": "395"
}

function conditionName(info, img) {
    const name = typeof info === "string" ? info.trim() : ""
    if (Object.prototype.hasOwnProperty.call(conditions, name)) return name
    if (typeof img !== "number" && typeof img !== "string") return ""
    const icon = String(img).trim()
    return /^(?:\d{1,2}|30[12])$/.test(icon) ? (icons[Number(icon)] ?? "") : ""
}

function conditionCode(info, img) {
    return conditions[conditionName(info, img)] ?? ""
}

function stationForCity(stations, city) {
    const name = city.trim()
    if (!name || !stations || !Object.prototype.hasOwnProperty.call(stations, name)) return ""
    const code = stations[name]
    return typeof code === "string" && /^[A-Za-z0-9]{5}$/.test(code) ? code : ""
}

function reading(value, min, max) {
    if (typeof value === "string" && /^-?\d+(\.\d+)?$/.test(value.trim())) value = Number(value)
    return Number.isFinite(value) && value >= min && value <= max ? value : null
}

const compass = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
const directions = ["北", "北东北", "东北", "东东北", "东", "东东南", "东南", "南东南",
    "南", "南西南", "西南", "西西南", "西", "西西北", "西北", "北西北"]

function windDirection(wind) {
    if (reading(wind?.speed, 0, 150) === 0) return ""
    const direct = typeof wind?.direct === "string" ? wind.direct.trim() : ""
    if (["静风", "无风", "无持续风向", "风向不定"].includes(direct)) return ""
    const name = direct.replace(/风$/, "").replace(/^([东西][南北])偏([东西南北])$/, "$2$1")
    const index = directions.indexOf(name)
    if (index >= 0) return compass[index]
    const degrees = reading(wind?.degree, 0, 360)
    return degrees === null ? "" : compass[Math.round(degrees / 22.5) % 16]
}

function isFresh(publishedAt, now) {
    return publishedAt <= now && now - publishedAt <= 60 * 60 * 1000
}

function chinaDate(now) {
    return new Date(now + 8 * 3600000).toISOString().slice(0, 10)
}

function stationTime(stamp) {
    if (typeof stamp !== "string" || !/^\d{4}-\d\d-\d\d \d\d:\d\d$/.test(stamp)) return NaN
    const iso = stamp.replace(" ", "T")
    const at = Date.parse(iso + ":00+08:00")
    if (!Number.isFinite(at) || new Date(at + 8 * 3600000).toISOString().slice(0, 16) !== iso) return NaN
    return at
}

// The station can publish a new temperature between hourly pressure readings.
function hourlyPressure(chart, publishedAt, now) {
    if (!Array.isArray(chart)) return null
    let latest = -Infinity
    let pressure = null
    for (const row of chart) {
        const at = stationTime(row?.time)
        if (at % 3600000 !== 0 || at > now || at < publishedAt - 3600000 || at <= latest) continue
        const value = reading(row.pressure, 200, 1150)
        if (value === null) continue
        latest = at
        pressure = value
    }
    return pressure
}

// Missing measurements must not invalidate other fields from the same report.
function observation(payload, station, useUSCS, now) {
    const real = payload?.data?.real
    if (payload?.code !== 0 || !station || real?.station?.code !== station) return null
    const publishedAt = stationTime(real.publish_time)
    if (!isFresh(publishedAt, now)) return null

    const weather = real.weather ?? {}
    const fields = {}
    const condition = conditionName(weather.info, weather.img)
    if (condition) fields.wCode = conditions[condition]
    const formatTemp = c => useUSCS ? Math.round((c * 1.8 + 32) * 10) / 10 + "°F" : c + "°C"
    const temp = reading(weather.temperature, -100, 70)
    const feels = reading(weather.feelst, -120, 100)
    const humidity = reading(weather.humidity, 0, 100)
    const rain = reading(weather.rain, 0, 3000)
    const pressure = reading(weather.airpressure, 200, 1150) ?? hourlyPressure(payload.data.passedchart, publishedAt, now)
    const speed = reading(real.wind?.speed, 0, 150)
    const windDegrees = reading(real.wind?.degree, 0, 360)
    if (temp !== null) fields.temp = formatTemp(temp)
    if (feels !== null) fields.tempFeelsLike = formatTemp(feels)
    if (humidity !== null) fields.humidity = humidity + "%"
    if (rain !== null) fields.precip = useUSCS ? Math.round(rain / 25.4 * 1000) / 1000 + " in" : rain + " mm"
    if (pressure !== null) fields.press = useUSCS ? Math.round(pressure / 33.8639 * 100) / 100 + " inHg" : pressure + " hPa"
    if (speed !== null)
        fields.wind = Math.round(speed * (useUSCS ? 2.236936 : 3.6) * 10) / 10 + (useUSCS ? " mph" : " km/h")

    for (const key of ["sunrise", "sunset"]) {
        const time = real.sunriseSunset?.[key]
        if (typeof time === "string" && time.startsWith(chinaDate(now) + " ") && /^(?:[01]\d|2[0-3]):[0-5]\d$/.test(time.slice(11)))
            fields[key] = time.slice(11)
    }
    const windDir = windDirection(real.wind)
    if (!Object.keys(fields).length && !windDir) return null
    return { publishedAt, fields, windDegrees, windDir, condition }
}

function dailyForecast(payload, station, useUSCS, now) {
    const data = payload?.data
    const predict = data?.predict
    if (payload?.code !== 0 || !station || (predict?.station?.code ?? data?.real?.station?.code) !== station
            || !Array.isArray(predict?.detail)) return []
    const days = []
    const today = chinaDate(now)
    const end = chinaDate(now + 7 * 86400000)
    for (const item of predict.detail.slice(0, 8)) {
        const date = item?.date
        if (typeof date !== "string" || !/^\d{4}-\d\d-\d\d$/.test(date) || date < today || date >= end) continue
        const day = item.day?.weather
        const high = reading(day?.temperature, -100, 70)
        const low = reading(item.night?.weather?.temperature, -100, 70)
        const night = item.night?.weather
        const condition = conditionName(day?.info, day?.img)
        const nightCondition = conditionName(night?.info, night?.img)
        if (!condition && !nightCondition && high === null && low === null) continue
        const row = { date, condition, nightCondition }
        if (condition) row.code = conditions[condition]
        if (high !== null) row.hiVal = useUSCS ? high * 1.8 + 32 : high
        if (low !== null) row.loVal = useUSCS ? low * 1.8 + 32 : low
        days.push(row)
    }
    return days
}

// Only request a city page on the same NMC host. The station URL comes from JSON.
function forecastPath(payload, station) {
    const site = payload?.data?.real?.station
    const path = site?.url
    return payload?.code === 0 && site?.code === station && typeof path === "string"
        && /^\/publish\/forecast\/[A-Za-z0-9]+\/[A-Za-z0-9_-]+\.html$/.test(path) ? path : ""
}

// The city page embeds forecast cells in #hourValues. Read their own times,
// anchored to the first daily card, never the placeholder in #selectdate.
function hourlyForecast(html, station, now) {
    if (typeof html !== "string" || !station || html.length > 524288) return []
    const id = html.match(/<input\b[^>]*\bname=["']?stationId\b[^>]*\bvalue=["']?(\w+)/i)
    if (id?.[1] !== station) return []
    const start = html.search(/\bid=["']?day7\b/i)
    const grid = html.search(/\bid=["']?hourValues\b/i)
    if (start < 0 || grid < start) return []
    const first = html.slice(start, grid).match(/\bclass=["']?date\b[^>]*>\s*(\d\d)\/(\d\d)/i)
    if (!first) return []
    const date = [chinaDate(now), chinaDate(now - 86400000)].find(d => d.slice(5) === first[1] + "-" + first[2])
    if (!date) return []
    let midnight = stationTime(date + " 00:00")
    const cells = html.slice(grid).split(/<div\b[^>]*\bclass=["']?hour3\b[^>]*>/i, 57)
    const hours = []
    for (const cell of cells.slice(1)) {
        const time = cell.match(/^\s*<div\b[^>]*>\s*(?:(\d{1,2})日)?(\d{1,2}):00\s*<\/div>/i)
        if (!time || Number(time[2]) > 23) return []
        if (time[1] && Number(time[1]) !== Number(chinaDate(midnight).slice(-2))) {
            midnight += 86400000
            if (Number(time[1]) !== Number(chinaDate(midnight).slice(-2))) return []
        }
        const at = midnight + Number(time[2]) * 3600000
        if (hours.length && at <= hours[hours.length - 1].at) return []
        const img = cell.match(/<img\b[^>]*\bsrc=[^>]*?\/(\d+)\.png\b/i)
        const value = cell.match(/<div\b[^>]*>\s*(-?\d+(?:\.\d+)?)\s*(?:℃|°C)\s*<\/div>/i)
        const condition = conditionName("", img?.[1])
        hours.push({ at, temp: reading(value?.[1], -100, 70), condition, code: conditions[condition] ?? "" })
    }
    return hours
}

// A forecast can fill a missing phenomenon, but never replace the measurements.
function conditionAt(observation, hours, days, now) {
    if (observation?.condition) return observation.condition
    const slot = hours.find(row => row.at > now && row.at <= now + 3 * 3600000)
    if (slot?.condition) return slot.condition
    const day = days.find(row => row.date === chinaDate(now))
    if (!day) return ""
    const clock = new Date(now + 8 * 3600000).toISOString().slice(11, 16)
    const night = clock < (observation?.fields.sunrise ?? "06:00") || clock >= (observation?.fields.sunset ?? "18:00")
    return (night ? day.nightCondition : day.condition) || ""
}

function needsUpstream(report, now) {
    const fields = report.observation?.fields
    if (!fields || ["temp", "tempFeelsLike", "humidity", "wind", "precip", "press", "sunrise", "sunset"]
            .some(key => !fields[key])) return true
    if (report.days.length < 7 || report.days.some(day => !day.code || day.hiVal === undefined || day.loVal === undefined)) return true
    const future = report.hours.filter(row => row.at > now && row.at <= now + 86400000).slice(0, 7)
    return future.length < 7 || future.some(row => !row.code || row.temp === null)
}

function upcomingHours(hours, data, useUSCS, now) {
    // Island reserves the first slot for "Now". Keep observation and forecast separate.
    const clock = at => new Date(at + 8 * 3600000).toISOString().slice(11, 16)
    const night = label => label < "06:00" || label >= "19:00"
    const current = clock(now)
    const rows = [{ label: current, temp: String(data.temp ?? "--").replace(/°[CF]$/, "°"), code: data.wCode, isNight: night(current) }]
    const upstream = Array.isArray(data.hourly) ? data.hourly : []
    for (const slot of hours) {
        if (slot.at <= now || slot.at > now + 86400000) continue
        const label = clock(slot.at)
        const fallback = upstream.find(row => row.label === label && row.date === chinaDate(slot.at))
        const code = slot.code || fallback?.code
        const temp = slot.temp === null ? fallback?.temp : (useUSCS ? Math.round(slot.temp * 18 + 320) / 10 : slot.temp) + "°"
        if (temp && code) rows.push({ label, temp, code, isNight: night(label) })
        if (rows.length === 8) break
    }
    if (rows.length > 1) return rows
    // A fallback forecast must not put the provider's first prediction in the "Now" slot.
    const future = upstream.filter(row => stationTime(row.date + " " + row.label) > now)
    return future.length ? rows.concat(future.slice(0, 7)) : upstream
}

// The providers' first rows can be different dates. Join by calendar day.
function mergeData(upstream, fields, days, useUSCS, dayLabel, now) {
    const result = Object.assign({}, upstream, fields)
    if (!days.length) return result
    const rows = {}
    for (const row of upstream.forecast ?? []) {
        if (row.date) rows[row.date] = row
    }
    for (const row of days) rows[row.date] = Object.assign({}, rows[row.date], row)

    const unit = useUSCS ? "°F" : "°C"
    result.forecast = []
    for (let i = 0; i < 7; i++) {
        const date = chinaDate(now + i * 86400000)
        const row = rows[date]
        if (!row) continue
        const hi = Number.isFinite(row.hiVal) ? Math.round(row.hiVal) + unit : "--"
        const lo = Number.isFinite(row.loVal) ? Math.round(row.loVal) + unit : "--"
        result.forecast.push(Object.assign({}, row, { dayName: dayLabel(date, i === 0), hi, lo }))
        if (i === 0) {
            result.tempMax = hi
            result.tempMin = lo
        }
    }
    return result
}
