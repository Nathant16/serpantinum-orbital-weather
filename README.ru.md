# Орбитальная погода

[English](README.md)

Плагин для [Serpantinum](https://github.com/ilyamiro/serpantinum), который
возвращает орбитальное кольцо почасовой погоды в календарь, сохраняя новую
панель погоды справа (полосу дней с диапазонами температур и карточки
Wind / Humid / Rain / Feels).

![Орбитальная погода](preview.png)

## Что возвращает

В **Serpantinum 2.5.0** в центре календаря было пунктирное эллиптическое
кольцо с восемью почасовыми карточками погоды вокруг часов. Коммит
[`a4827d44`](https://github.com/ilyamiro/serpantinum/commit/a4827d44c95f411b35339e36a8557f7f35a6a30d)
(«feat(dashboard): rework calendar into a bar-attached dashboard...»,
10.11.2026, впервые вышел в **2.5.1**) заменил это кольцо солнечной дугой и
изогнутой почасовой лентой.

Плагин перехватывает открытие встроенного календаря (`DashboardController`),
скрывает его до отрисовки солнечной дуги и показывает тот же календарь:

- **слева** — текущий календарь: переключение месяцев, возврат к сегодня и сетка дней;
- **в центре** — восстановленное кольцо из 2.5.0: пунктирный эллипс, часы с
  датой, восемь почасовых карточек погоды с 3D-масштабом, подсветкой текущего
  часа, лёгким покачиванием и вращением для других дней;
- **справа** — новая панель погоды без изменений: дни с диапазонами температур,
  крупная температура, город и описание, четыре карточки Wind / Humid / Rain / Feels.

Открывается как обычно: кликом по часам или погоде на баре либо командой
`serpantinum msg toggle calendar`. `Esc` или клик снаружи плавно закрывают
панель. Стрелки `←`/`→` переключают день прогноза (или месяц, если курсор над
календарём). При смене дня проигрывается старое «закручивание» из 2.5.0:
старые карточки закручиваются, затухают и уезжают, затем карточки нового дня
раскручиваются на место с `OutBack`, синхронно с текстом панели погоды.

Плагин не изменяет файлы Serpantinum. Если его выключить, вернётся штатный
календарь с солнечной дугой.

## Требования

- Serpantinum **2.8.0** или новее с API плагинов 1.
- Дополнительные программы, модули Python и доступ в сеть не нужны.

## Установка

Из маркетплейса (после одобрения):

```sh
serpantinum plugin install nathant.orbital-weather
```

Напрямую из репозитория (непроверенный плагин):

```sh
serpantinum plugin install Nathant16/serpantinum-orbital-weather
```

Для локальной разработки:

```sh
git clone https://github.com/Nathant16/serpantinum-orbital-weather.git
cd serpantinum-orbital-weather
serpantinum plugin validate .
serpantinum plugin link .
```

После установки ничего дополнительно размещать не нужно: нажмите на часы или
модуль погоды на баре либо выполните `serpantinum msg toggle calendar`.

## Настройки

**Settings → Plugins → Orbital weather**:

- **Gentle wobble** — слегка покачивать кольцо и карточки (включено по умолчанию).
- **Spin other days** — вращать карточки по орбите при выборе другого дня (включено по умолчанию).

## IPC

```sh
serpantinum plugin ipc nathant.orbital-weather status
serpantinum plugin ipc nathant.orbital-weather toggle
serpantinum plugin ipc nathant.orbital-weather open
serpantinum plugin ipc nathant.orbital-weather close
```

## Разрешения

- `weather` — температуры, иконки и почасовой прогноз из данных оболочки (`plugin.weather`).
- `location` — название города под температурой (`plugin.location.city`).

Если любое из разрешений выключить, кольцо и календарь продолжат работать, а
значения погоды будут показываться как `--`. Плагин не сохраняет файлы и не
делает сетевых запросов — только показывает погоду, которую уже загрузила
оболочка.

## Как устроено

`OrbitDashboard.qml` — прозрачное окно слоя, пропускающее клики. Оно слушает
`Shell.DashboardController.isVisible`: когда встроенный календарь собирается
открыться, плагин вызывает `hide()` до отрисовки солнечной дуги и показывает
вместо него `OrbitPanel.qml`, повторяющий размер и положение панели у бара.
`OrbitPanel.qml` адаптирован из `CalendarPopup.qml` Serpantinum 2.8.0, чтобы
календарь и правая панель погоды выглядели идентично; `OrbitCenter.qml`
адаптирован из центрального узла `CalendarPopup.qml` версии 2.5.0. Шейдер
пунктирного эллипса — `dashed_ellipse.frag` / `.qsb` из оболочки.

Плагин использует внутренние компоненты Serpantinum 2.8.x (`qs.reusables`,
`qs.calendar`, `qs.bar.faces.christmas`, синглтоны `qs`/`Shell`), поэтому
привязан к 2.8.x; при изменении календаря в будущих версиях копию панели может
понадобиться обновить. Плагин не запрашивает `exec`, `network`, `ipc` и доступ
к файлам.

## Лицензия

- Код плагина: Copyright (C) 2026 Nathant.
- Содержит код, адаптированный из [Serpantinum](https://github.com/ilyamiro/serpantinum)
  (`CalendarPopup.qml` и `dashed_ellipse.frag`), Copyright (C) 2026 Illia
  Miroshnichenko.

Лицензия: **GNU Affero General Public License version 3 or later**
(`AGPL-3.0-or-later`). См. [LICENSE](LICENSE).
