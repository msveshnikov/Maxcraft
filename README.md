# MaxCraft: Red Dust

Стратегия в реальном времени на Марсе. Диздок: `GDD.md`. Сейчас сделан этап 1: Корпорация и Колонисты, один игрок против бота, карта «Кратеры».

Играть: https://maxims.top/maxcraft/ (веб), там же `MaxCraft.apk`.

## Устройство
- `data/*.json`: все цифры юнитов, зданий, правил и бота. `locale/texts.csv`: все тексты, русский и английский.
- `scripts/sim/`: правила матча без графики, 10 тактов в секунду; `snapshot()` и `restore()` дают полное сохранение. Бот видит только то, что даёт `player_view.gd`.
- `scripts/view/`: земля, модели, камера и жесты. `scripts/ui/`: меню и кнопки.

## Программы
Godot 4.8 `C:\My-progs\Godot\Godot_v4.8-stable_win64.exe`, Blender 5.2, Python 3 с numpy, pillow и opencv-python.

## Пересборка
```
python tools/make_map.py                 # карта и картинка земли; проверка: tools/check_map.py
blender -b --factory-startup -P blender/scripts/build_models.py     # модели из blender/tripo/raw и иконки
blender -b --factory-startup -P blender/scripts/make_rock.py
python tools/make_ui.py ; python tools/make_sounds.py
```

## Проверки
```
bash tools/simtest.sh                    # правила
bash tools/bots.sh 1 16 [normal] [hard]  # боты друг с другом: победитель и длина
bash tools/test.sh "touch --touch" "mouse" "menu --touch" "match --seed=12" "load"   # игра сама себя проходит, снимки в renders/game
```

## Сборка и выкладка
```
bash tools/build.sh                      # Windows, Web, Android в build/
scp build/web/* build/android/MaxCraft.apk ubuntu@severance.lol:/var/www/maxims/maxcraft/
```
