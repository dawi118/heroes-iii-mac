# Compatibility and verification

Version **1.0.0** is the owner-accepted release.

## Supported runtime profile

Porting Kit **7.0.2**, wrapper **3.0.6_2**, engine **wine sikarugir 10.0
(revision 3)**. Complete is the English GOG Windows edition. Classic WoG uses
**3.58f + the October 2006 scripts**, with HD **5.3 R6** and **HD+ off**.
Other engine generations require separate qualification. This does not establish
compatibility with ERA, HotA, VCMI or every WoG option.

| Workflow | Verification scope |
| --- | --- |
| Complete | Menu and playable scenario observed. |
| WoG single player | WoGification, adventure movement, rendered battle, victory, save, full exit and fresh-process reload passed for the checked HD profile. |
| Original Complete and WoG editors | Edit, Save As, full exit, fresh reopen and load/render in the matching game passed. |
| Local TCP/IP | Independent clients joined, exchanged turns and rejoined a saved session. This does not qualify separate physical computers or internet play. |
| WoG network combat | A separate enhanced-Artillery-off duel completed. Enhanced Artillery can produce inconsistent precombat casualties; the original discrepancy remains unresolved. Post-battle save/rejoin is not covered by that duel result. |
| Physical Intel / separate computers / internet play | Not qualified. Universal helper compilation or Rosetta does not establish game compatibility there. |
| Codex-authored mod gameplay | No new mod's off/on/off effect is qualified by static import fixtures. |

## Owner acceptance of presentation and audio

After playing through testing, the owner reported silent audio, a bottom-bar
black corner, smaller town/battle views and suppressed object dialogs. WoG's
stored music/effects and remembered volumes were zero; all four were restored
to 5. Both working-edition HD profiles now use source size 800x600 and
UI.AdvMgr.SkipMapMsgs = 0. Exact settings backups were retained. All 332 checked
save/map files matched before and after these repairs.

The fresh HD run showed a full-width resource/date bar and a town occupying the
whole game canvas. Automated audio capture was unavailable and the battle view
was not independently rechecked during that run. The owner subsequently
confirmed that all works and authorized release. This owner acceptance covers
the reported presentation/audio fixes; it does not erase the distinct enhanced
Artillery network-combat limit recorded above. Original loose resource pickups
continue to use the corner status panel.

## Version 1 launcher

The launcher opens the selected wrapper's native CustomEXE shortcuts through
Launch Services. It does not run raw Wine, replace the wrapper's main target,
install network components or change the wrapper's main launch target.
The first WoG setup applies sound/message defaults while that wrapper is closed,
backing up its exact HD settings and registry. Defaults apply once and later user
preferences are preserved; saves and scripts are not edited.
The checked native wrapper/template identities are explicit; unknown generations
are refused. This is a trusted local wrapper integration, not containment of
hostile applications or adversarial concurrent file replacement.

The native shortcut process may outlive or exit before the actual game. App-open
completion is never used as proof that the game has closed. File-changing actions
check for running processes belonging to the selected wrapper and require the
user to confirm its windows are closed. Other wrappers are not stopped.

WoG's updater can use a registered destination independent of its own EXE path.
Version 1 reads and checks that value before opening the updater, backs up the
whole selected game including saves, and asks the user to review its native
installer destination. A restored folder needs matching registration before
further package installation. Existing games/backups remain intact.

The release review records actual checked WoG extraction and live launcher
acceptance: game-app selection, remembered editions, Complete and WoG menu launches
through their HD shortcuts, and both original editor workspaces. Existing games
and saves were preserved using a disposable test copy. The app-folder chooser fix
and renamed-wrapper confirmation were exercised in the real UI.

Automation covers both helper architectures, native and existing Rosetta
self-tests, explicit wrapper/shortcut target binding, linked/foreign/replaced
input refusal, source/preset/package import, collision refusal, save-preserving
backup and independent restore, extraction checks, UI layouts and package/source
consistency. Final results are recorded in the accompanying release review.
It does not qualify untested gameplay features.

## Downloaded-package review

The published 1.0.0 download passed archive checksums and a strict app-signature
check. The initial DMG, ZIP and app-bundled guides matched. The current deployment
uses online-only Markdown guides and its Installation button opens GitHub. The downloaded app passed layout
checks with isolated preferences: no remembered installation was used. The
revised README and installation guide follow a new user from release download
through the Complete base-game installation and then WoG. A complete fresh Porting Kit/GOG
installation on a clean Mac was not repeated for this documentation review.

## Build and verify

On a Mac with existing Apple developer tools and a dual-architecture macOS 11 SDK:

```sh
bash verify.sh "/private/tmp/heroes-v1-check/Heroes III for Mac.app"
```

This builds the native helper, checks both CPU slices/macOS 11 deployment target,
strict ad-hoc signature, filesystem fixtures and existing Rosetta execution.
Use `--check-wrapper GAME_APP` for a read-only association/shortcut check.
`--validate-script SCRIPT_ERM GAME_FOLDER` performs read-only script preflight.
`--layout-test --layout-output /private/tmp/heroes-layout.png` renders only the
helper's own views using a temporary preference suite set with
`HEROES_MAC_PREFERENCES_SUITE`. It never launches game binaries.


## First-use WoG defaults

Fixtures verify nonzero music/effects defaults in the native WoG registry and HD
profile, central object messages, HD+ off, creation from the bundled HD template,
exact settings backups, preservation of positive volume levels and later user
choices, live-wrapper/linked-path refusal and unchanged saves. The established
runtime settings were previously tested in game; this release automates their
one-time application. A fresh manual installation remains outside that fixture.
