<div align="center">

<img src="docs/cover.jpg" alt="MaxCraft: Red Dust. The white and blue base of the Corporation and the rusty camp of the Colonists face each other on the red ground of Mars" width="100%">

# 🔴 MaxCraft: Red Dust · Красная пыль

**Two sides, one canyon, and not enough iron for both.**

A real-time strategy game on Mars for the phone, the browser and the PC: mine, build, scout through the fog and storm the enemy base.

[![Play in browser](https://img.shields.io/badge/▶_play-in_browser-f39c12?style=for-the-badge)](https://maxims.top/maxcraft/)
[![Release](https://img.shields.io/github/v/release/msveshnikov/Maxcraft?style=for-the-badge&color=e8b923&label=release)](https://github.com/msveshnikov/Maxcraft/releases/latest)
[![Windows](https://img.shields.io/badge/Windows-.exe-0078d4?style=for-the-badge&logo=windows&logoColor=white)](https://github.com/msveshnikov/Maxcraft/releases/latest/download/MaxCraft.exe)
[![Android](https://img.shields.io/badge/Android-.apk-3ddc84?style=for-the-badge&logo=android&logoColor=white)](https://github.com/msveshnikov/Maxcraft/releases/latest/download/MaxCraft.apk)

![Version 0.4.0](https://img.shields.io/badge/version-0.4.0_prototype-c0392b)
![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478cbf?logo=godotengine&logoColor=white)
![Blender 5.2](https://img.shields.io/badge/Blender-5.2-e87d0d?logo=blender&logoColor=white)
![Languages](https://img.shields.io/badge/lang-EN_%7C_RU-8e44ad)
![Free, no ads](https://img.shields.io/badge/free-no_ads-2ecc71)

</div>

---

![Colonist buggies and snipers storm the base of the Corporation](docs/storm_corp.jpg)

The **Corporation** drops its buildings from orbit and sends robots. The **Colonists** hide under the ground, dig tunnels
and shoot from far away. You take one side, a bot takes the other, and the match ends when one of them has nothing left.

This is the first playable prototype: two sides, one map, one player against a bot.

## 📸 Screenshots

![The middle of the map: a volcano between canyon walls, with rich iron and ice around it](docs/map.jpg)

<table>
  <tr>
    <td width="50%"><img src="docs/base_corp.jpg" alt="Base of the Corporation: the Orbital Module, solar panels, two Assembly Modules and turrets"><br><sub>The Corporation: panels, drones and two Assembly Modules</sub></td>
    <td width="50%"><img src="docs/tunnel.jpg" alt="Colonist militia comes out of a tunnel next to the Shelter"><br><sub>The Colonists: a squad comes out of a tunnel</sub></td>
  </tr>
  <tr>
    <td><img src="docs/storm_col.jpg" alt="Combat Robots break into the camp of the Colonists"><br><sub>Robots break into the Colonist camp</sub></td>
    <td><img src="docs/choose.jpg" alt="Choice of the side and of the bot difficulty"><br><sub>Choose a side and the difficulty of the bot</sub></td>
  </tr>
  <tr>
    <td><img src="docs/phone_battle.jpg" alt="A battle with the large touch buttons"><br><sub>Touch layout: large buttons under both thumbs</sub></td>
    <td><img src="docs/phone_build.jpg" alt="The list of buildings in the touch layout"><br><sub>Touch layout: the list of buildings</sub></td>
  </tr>
</table>

## ⚔️ The two sides

| | 🔵 Corporation | 🟠 Colonists |
|---|---|---|
| **Building** | drops from orbit, only near your own buildings | drillers build by hand, anywhere |
| **Energy** | solar panels, +8 each, on any flat ground | boreholes, +20 each, only on warm spots |
| **Strength** | sturdy robots, turrets that find hidden enemies | the base is seen only from six cells away |
| **Trick** | drones float, no driller to lose at a building site | tunnels move a squad across the map |

### Units

| | Unit | Side | Health | Range | What it is for |
|---|---|---|:-:|:-:|---|
| 🛸 | Worker Drone | Corporation | 40 | – | mines iron and ice, fast and fragile |
| 🤖 | Combat Robot | Corporation | 140 | 5 | the backbone of the army |
| 🦾 | Exo Trooper | Corporation | 165 | 4 | half as much damage again against machines |
| ⛏️ | Driller | Colonists | 60 | 1 | mines, builds, and can hit back |
| 🪖 | Militiaman | Colonists | 75 | 4 | cheap and quick to train |
| 🎯 | Sniper | Colonists | 55 | 9 | unseen while standing still, strong against infantry |
| 🏎️ | Buggy | Colonists | 130 | 5 | the fastest thing on Mars, sees far |

## 🎮 How to play

1. Your workers already dig. **Iron** pays for everything, **ice** for the better units, **energy** limits the size of the army.
2. Corporation: solar panels, then the Assembly Module, then robots. Colonists: a borehole on a warm spot, then the Den.
3. Scout. The map is under fog, and you see only what your units and buildings see.
4. Gather a squad, press **Attack** and tap the enemy base.

The bot has three levels: Easy takes its time, Normal plays fair, Hard mines 15% more.
**Hints** show a newcomer the next step: the button to press blinks, and a tap on the hint does it. They can be turned off in the settings.
A match against the bot is saved, and **Continue** in the menu brings it back.

### Controls

| | Phone | Mouse and keyboard |
|---|---|---|
| Move the map | one finger, or two | screen edges, `W A S D`, arrows, hold the wheel |
| Zoom | two fingers | wheel |
| Select | tap; double tap takes all of this kind | left click; double click takes all of this kind |
| Selection box | hold and drag | drag with the left button |
| Go, attack, mine | tap | right click |
| Attack-move | **Attack**, then tap | `A` or `F`, then click |
| Squads | hold **1–4** to save, tap to select | `Ctrl`+`1…9` to save, `1…9` to select |
| Fighters: opens the building that makes them | button | `T` |
| Whole army, idle worker | buttons | `Q`, `E` |
| Build, stop, place of attack | buttons | `B`, `X`, `Space` |

## 🛠️ How it is made

| Stage | Tool | Result |
|---|---|---|
| Concept art | ChatGPT | `concept/` |
| Music | Suno, two takes for the menu and two for the battle | `assets/audio/music/` |
| Units, buildings, iron, ice, cliffs and wrecks | Tripo from the concept art, then a Blender script | `assets/models/` |
| Voices of the units (RU, EN) | ElevenLabs, cut by a script | `voice/`, `assets/audio/voice/` |
| Map, rocks, icons, sounds | Python scripts | `tools/`, `blender/scripts/` |
| Game | Godot 4.8, GDScript, interface built in code | `scripts/`, `shaders/` |

- `data/*.json` holds every number of the units, buildings, rules and the bot. `locale/texts.csv` holds every text.
- `scripts/sim/` is the match without graphics, ten ticks per second. The bot sees only what a player would see.
- `scripts/view/` draws the ground, the models and the camera. `scripts/ui/` is the menu and the buttons.
- `GDD.md` is the design document (in Russian), `decisions.md` and `issues.md` are the work log.

### Rebuild
```
python tools/make_tiles.py
python tools/make_map.py
blender -b --factory-startup -P blender/scripts/build_models.py
blender -b --factory-startup -P blender/scripts/make_rock.py
python tools/make_ui.py
python tools/make_sounds.py
python tools/cut_voices.py
```

### Test
```
bash tools/simtest.sh                    # the rules
bash tools/bots.sh 1 16 normal normal    # bots against each other: winner and length
bash tools/test.sh "touch --touch" "mouse" "menu --touch" "match --seed=12" "load" "resume"
GDR=mobile RES=1920x1080 bash tools/test.sh "promo --part=corp --lang=en" "promo --part=col --lang=en" "promo --part=phone --touch --lang=en"
```
The last line makes the pictures of this page in `renders/game/`.

### Build and deploy
```
bash tools/build.sh                      # Windows, Web and Android into build/
scp build/web/* build/android/MaxCraft.apk build/windows/MaxCraft.exe ubuntu@severance.lol:/var/www/maxims/maxcraft/
```

## 📜 Credits

Fonts: Russo One and Rubik, SIL Open Font License 1.1. The full list is in [assets/CREDITS.md](assets/CREDITS.md).
