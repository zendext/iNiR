#!/usr/bin/env node
// Check the panel descriptions and icons used by wttr.in and NMC observations.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const weather = read('services/Weather.qml');
const icons = read('modules/common/Icons.qml');
const describe = weather.match(/function describeWeather\(code, night\): string \{([\s\S]*?)\n    \}/)[1];
const iconMap = icons.match(/property var weatherIconMap: (\(\{[\s\S]*?\}\))/)[1];
const icon = icons.match(/function getWeatherIcon\(code, isNight\) \{([\s\S]*?)\n    \}/)[1];
const getWeatherIcon = vm.runInNewContext(`const weatherIconMap = ${iconMap}; (code, isNight) => {${icon}}`);

const nmc = vm.createContext({});
vm.runInContext(read('services/NmcWeather.js').replace(/^\.pragma library/, ''), nmc);
const conditions = [
    ['小雨', 'Light rain', '小雨', 'rainy'],
    ['毛毛雨', 'Light drizzle', '毛毛雨', 'rainy'],
    ['薄雾', 'Mist', '薄雾', 'foggy'],
    ['雾', 'Fog', '雾', 'foggy'],
    ['霾', 'Smoky haze', '烟霾', 'foggy'],
    ['浮尘', 'Dust', '沙尘', 'foggy'],
    ['冰雹', 'Hail', '冰雹', 'weather_hail'],
    ['雨', 'Rain', '雨', 'rainy'],
    ['雪', 'Snow', '雪', 'weather_snowy'],
    ['特大暴雨', 'Heavy rain', '大雨', 'rainy'],
];
for (const [locale, expected] of [['en_US', 'Smoky haze'], ['zh_CN', '烟霾']]) {
    const catalog = JSON.parse(read(`translations/${locale}.json`));
    const describeWeather = vm.runInNewContext(`(code, night) => {${describe}}`, {
        Translation: { tr: key => catalog[key] }
    });
    for (const [code, night] of [['149', false], [149, true]]) {
        assert.equal(describeWeather(code, night), expected);
        assert.equal(getWeatherIcon(code, night), 'foggy');
    }
    for (const [info, en, zh, glyph] of conditions) {
        const code = nmc.conditionCode(info);
        assert.equal(describeWeather(code, false), locale === 'zh_CN' ? zh : en);
        assert.equal(getWeatherIcon(code, false), glyph);
    }
    for (const img of [...Array(34).keys(), 49, 53, 54, 55, 56, 57, 58, 301, 302]) {
        const code = nmc.conditionCode('', img);
        assert.ok(getWeatherIcon(code, false), `NMC icon ${img}`);
        assert.ok(describeWeather(code, false) && describeWeather(code, false) !== catalog.Unknown, `NMC label ${img}`);
    }
}
for (const [img, name] of [['00', '晴'], ['01', '多云'], [12, '特大暴雨'], [32, '浓雾'], [33, '雪'],
    [49, '强浓雾'], [54, '中度霾'], [55, '重度霾'], [56, '严重霾'], [57, '大雾'], [58, '特强浓雾'],
    [301, '雨'], [302, '雪'], [99, ''], [9999, '']]) {
    assert.equal(nmc.conditionName('-', img), name);
}
assert.equal(nmc.conditionName(' 大暴雨 ', 12), '大暴雨');
console.log('Weather: wttr.in smoky haze and NMC panel descriptions and icons passed');
