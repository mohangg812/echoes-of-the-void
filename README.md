# Теневой вор

[![Godot checks](https://github.com/mohangg812/echoes-of-the-void/actions/workflows/checks.yml/badge.svg)](https://github.com/mohangg812/echoes-of-the-void/actions/workflows/checks.yml)
[![Hygiene & Release Windows Build](https://github.com/mohangg812/echoes-of-the-void/actions/workflows/release-windows.yml/badge.svg)](https://github.com/mohangg812/echoes-of-the-void/actions/workflows/release-windows.yml)

Трёхмерная игра на Godot 4.6.2. Герой живёт на базе в кальдере, выбирает задание на телефоне и возвращается с добычей через город. В Косте 14 контрактов, включая поезд, судно и казино. Деньги начисляются после доставки добычи скупщику.

![Главное меню «Теневого вора»](Documentation/shadow-thief.jpg)

## Запуск

В Godot 4.6.2 откройте `project.godot` из корня репозитория и нажмите F5. Для готовой Windows-сборки запустите `ShadowThief.exe`. В меню нажмите Enter. Начальная точка находится внутри вулкана.

| Действие | Управление |
| --- | --- |
| Движение и бег | WASD и Shift |
| Прыжок, присед, подкат с разбега | Пробел, Ctrl, Shift + Ctrl на ходу |
| Телефон и карта | Tab и M |
| Взаимодействие | E |
| Смена камеры | V |
| Автомобиль | C |

[Руководство по игре](GAME.md) · [Архитектура и шаблоны проектирования](ARCHITECTURE.md) · [Проверки](tests/README.md) · [DevOps и CI/CD](DEVOPS.md)

## Разработка

Для запуска проверок нужны Python 3 и Godot. Из корня репозитория выполните

```powershell
python tools/check_repo_hygiene.py
python tools/run_tests.py --godot godot_console
```

Для сборки Windows x64 установите шаблоны экспорта Godot 4.6.2 и выполните `./tools/build_windows.ps1 -GodotPath godot_console`. Результат появится в `export/ShadowThief.exe`.

## Версии проекта

Эта ветка заменяет пошаговую игру 3D-версией. Учебные документы по прежней версии сохранены в `Documentation/`. Её исходный код доступен в [снимке до замены](https://github.com/mohangg812/echoes-of-the-void/tree/1390ef90606bf80f5c0dbea8ada6f67579dcc04e).

Для новой игры используется отдельная папка профиля. При первом запуске без текущего сохранения игра может прочитать прежний профиль 3D-версии. Исходный файл при этом сохраняется.

## Команда проекта (группа ПО-2409)

* **Арсений Кеда** ([`@arsenigiff-hub`](https://github.com/arsenigiff-hub)) — CEO / Team Lead
* **Илья Гутман** ([`@XXxilusha`](https://github.com/XXxilusha)) — Game Developer
* **Ангелина Ковчур** ([`@angelinakovcur`](https://github.com/angelinakovcur)) — UI/UX Designer
* **Алексей Шишкану** ([`@AlekseyShyshkanu123`](https://github.com/AlekseyShyshkanu123)) — Developer / QA
* **Михаил Бондарчук** ([`@mohangg812`](https://github.com/mohangg812)) — Developer / DevOps ([отчёт DevOps](Documentation/Отчет_DevOps_Бондарчук.md))
