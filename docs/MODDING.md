# Configure WoG and add maps

This setup targets **classic WoG 3.58f with the 2006 script update**. A package
for ERA, HotA or VCMI is not automatically compatible. Check the author's stated
requirements before adding it. Keep Complete and WoG in separate folders.

## Turn installed features on or off

1. Open WoG through its HD Launcher, with **HD+ off**.
2. Choose **New Game → Single Scenario → WoG Options**.
3. Tick the installed features you want and clear those you do not want.
   Right-click an option to read its explanation.
4. Use the native **Save** control for your preset, or **Load** to restore one.
   Review the loaded settings, accept with the large checkmark, and start a
   **new scenario**.

A preset selects installed features; it does not install scripts or remove a
package's resources. Changes are not a promise of hot-swapping an existing
save. The checked Arrogance test used options **132** and **195** off; see
[the recorded display and scenario profile](INSTALL.md#play-and-open-the-editor).

## Add a map

Close the game/editor, keep the original file, and copy a compatible `.h3m` map
into the **Maps** folder of the edition you intend to play. Open that edition
and choose the map through **Single Scenario**. Use **Save As** under a new name
when editing. Both original editors passed a bounded edit/save/reopen/game-load
round trip on the tested Mac; see [testing scope](TESTING.md).

## Add a classic package

Use only a package explicitly made for classic 3.58f and follow its author's
instructions. Before installation, close the game/editor and make a separate
copy of the whole WoG folder, including its **Games** saves.

The native classic package mechanism is the selected game's **Update** folder
and **H3wUpd.exe**. Queue one intended `.wog` package, run that game's updater
through its [native shortcut](INSTALL.md#add-classic-wog), and review the package
name and game destination before installing. Keep unrelated pending packages
out of Update. Test in a new scenario before continuing important saves.

The official 2006 update was verified through this mechanism. That does not
certify any other community package. For rollback, restore the separate game
copy you made before the change; a checkbox cannot undo arbitrary file changes.

## Create a mod with Codex

Ask for a feature specifically targeting **classic WoG 3.58f + 2006 scripts**.
Supply the installed scripting references and relevant existing scripts, and
request editable source, the intended loader/registration steps, a default-off
configuration and a clear restore procedure. The installed
`Data/s/Usage358f.txt` and actual script IDs matter; avoid conflicting IDs.

A generated ERM file is not a verified mod merely because it was copied into a
folder. No newly authored Codex mod with a demonstrated on/off gameplay effect
is qualified by the current Porting Kit test. Prove the disabled state, enabled
effect, disabled state again and save/load behaviour in a disposable game copy
before calling it ready. The launcher’s Maps & Mods menu imports maps, presets and one pending classic
package, or installs a numbered default-off ERM/ERS source set without replacing
occupied slots. Static identifier checks do not prove gameplay compatibility.
Use WoG Options for the native on/off checkboxes. File changes are blocked while
the selected game app is running; close its Wine session normally first.

## Launcher controls

Use **Maps & Mods → Import map / preset / package…** for `.h3m`, `.dat` or
classic `.wog` files. Imports do not replace existing filenames or active
options. A package is staged, not installed. **WoG Setup / Updates…** first
checks the registered updater destination and backs up the whole game, including
saves, before opening its native shortcut. Review the updater’s destination.

**Install Codex script…** accepts a `script00.erm`–`script99.erm` with matching
ERS and optional ERT beside it. Sources are retained under **Workshop/Mod Sources**.
A supported ERS defines one default-off checkbox; obvious slot/option/function
collisions are refused. Test the actual checkbox/effect in a disposable copy.

**Back up game and saves…** makes an independent snapshot. **Restore WoG backup…**
creates a new working folder and holds pending packages aside. It preserves the
old game and snapshot. Select the restored folder and create its shortcuts before
playing. Updater registration must match before installing further packages.
