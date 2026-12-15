# DevOps, CI/CD и релизная инфраструктура проекта «Теневой вор»

[![Godot checks](https://github.com/mohangg812/echoes-of-the-void/actions/workflows/checks.yml/badge.svg)](https://github.com/mohangg812/echoes-of-the-void/actions/workflows/checks.yml)
[![Hygiene & Release Windows Build](https://github.com/mohangg812/echoes-of-the-void/actions/workflows/release-windows.yml/badge.svg)](https://github.com/mohangg812/echoes-of-the-void/actions/workflows/release-windows.yml)

**Ответственный инженер (Developer / DevOps & Владелец репозитория):** Михаил Бондарчук ([`@mohangg812`](https://github.com/mohangg812)), группа ПО-2409  
**Репозиторий:** [`github.com/mohangg812/echoes-of-the-void`](https://github.com/mohangg812/echoes-of-the-void)  
**Актуальный релиз:** `2.4.0-costa` (`ShadowThief.exe`, Windows Desktop x86_64)

---

## 1. Архитектура CI/CD конвейера

Инфраструктура проекта автоматизирует полный цикл поставки — от статической проверки ресурсов и контрактов до headless-прогона регрессионных сьютов Godot и выпуска автономного Windows-дистрибутива с контрольными суммами `SHA-256`.

```mermaid
flowchart LR
    A["git push / PR / tag v*"] --> B["Repo Hygiene & Contracts\n(check_repo_hygiene.py,\nvalidate_levels.py)"]
    A --> C["Godot Headless Import\n(--headless --editor --import)"]
    C --> D["Automated Test Suites\n(unit, rules, persistence,\nsession, smoke, replay)"]
    B --> E{"Tag v* or\nManual Dispatch?"}
    D --> E
    E -- "Yes" --> F["Windows x64 Release Export\n(ShadowThief.exe + embedded PCK)"]
    F --> G["ZIP Packaging + SHA256SUMS.txt\n& GitHub Release"]
```

---

## 2. Конвейеры GitHub Actions (`.github/workflows/`)

| Workflow | Триггеры | Назначение и шаги |
| --- | --- | --- |
| [`checks.yml`](.github/workflows/checks.yml) | `push`, `pull_request`, `workflow_dispatch` | Установка Godot в headless-окружении Ubuntu, импорт ресурсов и последовательный прогон всех 6 тестовых наборов (`unit_tests.gd`, `rules_tests.gd`, `persistence_tests.gd`, `session_tests.gd`, `smoke.gd`, `replay.gd`); по запросу — тестовый экспорт `export/ShadowThief.exe`. |
| [`release-windows.yml`](.github/workflows/release-windows.yml) | `push` (`main`, теги `v*`), `pull_request` (`main`), `workflow_dispatch` | Статическая проверка гигиены (`check_repo_hygiene.py`) и маршрутов зданий (`validate_levels.py`). При пуше релизного тега `v*` (или ручном запуске) — сборка `ShadowThief.exe`, генерация `SHA256SUMS.txt`, упаковка `ShadowThief-Windows-x64.zip` и автопубликация **GitHub Release**. |
| [`dependabot.yml`](.github/dependabot.yml) | Ежемесячно (`monthly`) | Автоматический мониторинг и создание PR для обновления версий GitHub Actions с префиксом коммитов `ci:`. |

---

## 3. Инструменты автоматизации и контроля качества (`tools/`)

| Скрипт | Платформа | Описание |
| --- | --- | --- |
| [`tools/check_repo_hygiene.py`](tools/check_repo_hygiene.py) | Python 3 (Cross-platform) | Предсборочный аудит: проверка отсутствия временных lock-файлов (`~$*`, `*.tmp`), валидация всех `.json`, регистрозависимая сверка путей `res://` в `.gd`/`.tscn`/`.godot`/`.gdshader`, проверка таблицы контрактов и целевого пути `export/ShadowThief.exe` в `export_presets.cfg`. |
| [`tools/validate_levels.py`](tools/validate_levels.py) | Python 3 (Cross-platform) | Статическая валидация маршрутов зданий и этапов контрактов (`assets/contracts.json`) до запуска движка. |
| [`tools/run_tests.py`](tools/run_tests.py) | Python 3 (Cross-platform) | Оркестратор регрессионных проверок Godot с контролем маркеров завершения (`SERVICES`, `NOIR`, `CLUB`, `PENALTY`, `ROUTES`), перехватом `SCRIPT ERROR:` и опциональным визуальным прогоном `--visual` (`controls.gd`). |
| [`tools/run_tests.ps1`](tools/run_tests.ps1) / [`tools/run_tests.sh`](tools/run_tests.sh) | Windows PowerShell / Linux Bash | Унифицированные точки входа для локального запуска тестов разработчиками на Windows и Linux/macOS. |
| [`tools/build_windows.ps1`](tools/build_windows.ps1) | Windows PowerShell | Автоматизированный локальный экспорт релизной сборки `export/ShadowThief.exe` (`--import` + `--export-release "Windows Desktop"`) с расчётом и выводом хеша `SHA-256`. |
| [`tools/export_docs.py`](tools/export_docs.py) | Python 3 (`python-docx`) | Автоматическая генерация оформленных Word-документов (`.docx`) из Markdown-источников проектной документации в `Documentation/`. |

---

## 4. Стандарты репозитория и Git-процесс

* **Управление конфигурацией и чистотой дерева:**
  * [`.gitignore`](.gitignore) — исключает кэши движка (`.godot/`, `*.mono`), каталоги сборок (`export/`, `builds/`), диагностические снимки (`shots/`), Python-кэши и временные файлы MS Office (`~$*.docx`, `~$*.xlsx`).
  * [`.editorconfig`](.editorconfig) — фиксирует кодировку `UTF-8`, `LF`-окончания строк, табуляцию для скриптов/сцен Godot (`.gd`, `.tscn`, `.tres`, `.gdshader`) и пробельные отступы для Python/YAML/JSON.
  * [`.gitattributes`](.gitattributes) — предотвращает повреждение бинарных ресурсов (`.png`, `.jpg`, `.wav`, `.glb`, `.ttf`, `.docx`, `.exe`, `.pck`) и нормализует окончания строк между Windows и Linux-раннерами CI (`eol=lf` для исходников, `eol=crlf` для `.ps1`).
* **Командная разработка:**
  * Шаблон Pull Request [`.github/pull_request_template.md`](.github/pull_request_template.md) стандартизирует описание задачи и чек-лист проверок перед слиянием.
  * В репозитории настроены права доступа для всех 5 участников команды (`@arsenigiff-hub`, `@angelinakovcur`, `@XXxilusha`, `@AlekseyShyshkanu123`, `@mohangg812`).

---

## 5. Сводный реестр вклада DevOps-инженера (Михаил Бондарчук / `@mohangg812`)

Ниже перечислены все ключевые работы, выполненные в рамках роли **Developer / DevOps** на протяжении жизненного цикла проекта (от 2D-прототипа до финального 3D-релиза `2.4.0-costa`):

1. **Создание и администрирование репозитория GitHub:**
   * Развёртывание центрального репозитория `mohangg812/echoes-of-the-void`, подключение всех участников команды, организация веток (`main`, `develop`, тематические ветки `devops/*`) и проведение интеграции через Pull Request (`#1`, `#2`, `#4`).
2. **Формирование полной библиотеки графических ассетов 2D-версии (103 спрайта):**
   * Генерация, масштабирование под пиксельную сетку `48×48` (`Nearest Neighbor`) и систематизация 103 игровых спрайтов в 9 категориях (персонаж, охрана и дроны, камеры/турели/лазеры/маски света, тайлы окружения, интерактивные объекты и двери, гаджеты и VFX, интерфейс HUD, портреты, полноэкранные оверлеи) — коммиты `4b4042d`, `aa64f13`, `b690931`, `1c4a6aa` (доступны в архивном снимке 2D-версии [`1390ef9`](https://github.com/mohangg812/echoes-of-the-void/tree/1390ef90606bf80f5c0dbea8ada6f67579dcc04e)).
3. **Построение CI/CD пайплайнов и автоматических Quality Gates:**
   * Внедрение автоматической проверки гигиены репозитория, переносимости путей `res://` (защита от ошибок регистра между Windows и Linux/PCK), схемы уровней/маршрутов контрактов и headless-тестирования Godot в GitHub Actions — коммиты `3acdb27`, `d7fde5a`, `fc18fa4`, `546897b`, `33019ef`.
4. **Автоматизация сборки и релизной упаковки Windows Desktop (`ShadowThief.exe`):**
   * Настройка `export_presets.cfg` (x86_64, встроенный `.pck`, фильтрация тестовых и служебных папок), создание скриптов `tools/build_windows.ps1`, `tools/run_tests.ps1`, `tools/run_tests.sh`, а также настройка автоматического выпуска релизных ZIP-архивов с `SHA256SUMS.txt` в GitHub Releases.
5. **Инженерная и эксплуатационная документация:**
   * Подготовка и актуализация инструкций по сборке, тестированию, структуре ассетов и CI/CD в `README.md`, `GAME.md`, `DEVOPS.md` и итоговом отчёте в `Documentation/`.

---

## 6. Быстрая шпаргалка команд перед сдачей / релизом

```powershell
# 1. Проверить гигиену репозитория, пути res:// и пресет экспорта
python tools/check_repo_hygiene.py

# 2. Проверить маршруты и этапы контрактов
python tools/validate_levels.py

# 3. Запустить полный набор автоматических тестов Godot
./tools/run_tests.ps1 -GodotPath godot_console

# 4. Собрать финальный Windows x64 исполняемый файл с расчётом SHA-256
./tools/build_windows.ps1 -GodotPath godot_console

# 5. Выпустить автоматический GitHub Release через CI (при пуше тега)
git tag v2.4.0
git push origin v2.4.0
```
