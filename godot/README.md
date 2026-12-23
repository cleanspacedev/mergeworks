# MergeWorks 2.0

The Godot version of MergeWorks, built with Godot 4.8. It updates the released app (App Store 1.01,
`com.mergeworks.mergeworks`). The Flutter game that 1.01 was built from is still in the folders beside this one.

## Where things are

| What | Where |
| --- | --- |
| Relic names, prices, quests, rewards, chapters and their colors | `scripts/core/catalog.gd` |
| What 2.0 saves, energy, streaks, quests | `scripts/core/save.gd` |
| Purchases | `scripts/core/store.gd` |
| Online copy, and 1.0's progress | `scripts/core/cloud.gd`, `scripts/core/legacy.gd` |
| Rules of the table, the daily recipe | `scripts/game/board.gd`, `scripts/game/recipe.gd` |
| The 3D table, light and effects | `scripts/game/table.gd`, `shaders/` |
| Menus and buttons | `scripts/ui/` |
| The relics (each one is a few lines of Python) | `tools/relics.py` |
| The iPhone add-on: App Store, Game Center, keychain, vibration | `native/` |

After changing a model or picture: `python3 tools/relics.py t11`, then `res://tests/icons.tscn` for its flat icon,
then `python3 tools/fix_imports.py`, then open the project once.

## Old progress

1.0 kept a player's progress only online, under an anonymous sign-in that sits in the phone's keychain.
At the first start 2.0 reads that sign-in, fetches the old progress and carries on from it.

- 1.0's fields online are never written. 2.0 keeps its own copy in one new field, `v2`.
- Nothing is saved online until a real load has worked.
- The phone always has the latest save, so 2.0 plays without a connection.

This only works while the bundle ID and the Apple team stay the same as 1.0's.

## Building

- iPhone and iPad: Codemagic, `codemagic.yaml` at the top of the repository.
- Windows: export the preset `Windows`. The shop is a free stand-in outside the iPhone, and nothing goes online.

## Tests

    godot --headless --path . res://tests/unit.tscn -- rules        (also: save, store)
    python3 tests/mock_firebase.py 8899 tests/data/old_player.json  (then: unit.tscn -- cloud)
    godot --headless --path . res://tests/play.tscn -- 1 200        (plays by touch, then presses at random)
    godot --path . res://tests/shot.tscn -- /tmp/pic play shop      (pictures of the screens)

None of them touch the live Firebase data.
