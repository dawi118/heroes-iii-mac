# Set up Wake of Gods on Mac

Use the **1.0.0** package and these matching guides. You supply your own game;
the launcher contains no game, Wine engine, vendor installer or save.
Porting Kit is [free and donation-supported](https://paulthetall.itch.io/porting-kit).

## Before you start

Download **HeroesMac-1.0.0.dmg** from the
[1.0.0 release's Assets](https://github.com/dawi118/heroes-iii-mac/releases/tag/v1.0.0).
Open it, drag **Heroes III for Mac.app** onto **Applications**, then eject the
DMG. Keep this online guide open while you install; the launcher's
**Installation** button also opens it. If you choose the
universal ZIP instead, unzip it and drag its app into Applications. You do not
need the source ZIP, Terminal, Xcode or a separate Wine installation.

You will use three different apps:

| App | What it does |
| --- | --- |
| **Porting Kit** | Installs the Windows game and creates its Mac game app. |
| **Your game app**, created by Porting Kit | Contains the Windows game and its Wine environment. This is what **Choose game app…** selects. |
| **Heroes III for Mac**, from this download | Remembers that game app and opens Play and the original editors. |

The route is **Porting Kit → Heroes III Complete → classic WoG → play**.
Complete is WoG's required base game; it stays available as a separate edition.

## Install Complete

### 1. Get Porting Kit and your owned game

1. [Download Porting Kit](https://www.portingkit.com/download) for your Mac's
   processor. If unsure, **Apple menu → About This Mac** shows an Apple chip or
   an Intel processor. Put Porting Kit in **Applications** and open it.
2. In your [GOG library](https://www.gog.com/account), open **Heroes III Complete** →
   **Download offline backup game installers → Windows → English**. Download
   the EXE and **every matching BIN part** into the same Downloads folder.
   Keep their original names. Use the Complete edition, not the separate HD
   Edition or the small Galaxy downloader. You will select the EXE when asked;
   the installer finds the matching BIN files beside it.

### 2. Let Porting Kit install Complete

1. In Porting Kit's game library find **Heroes of Might and Magic 3**, choose
   **GOG**, then **Install**. Give the game app a recognizable name and note
   where Porting Kit saves it, usually your personal **Applications** folder.
2. When asked for the Windows installer, select the GOG **EXE** in Downloads.
   Complete the normal GOG installer. Note its destination; the tested default
   is **`C:\GOG Games\HoMM 3 Complete`**. At the end choose **Exit**, leaving
   Porting Kit to finish its remaining steps.
3. Porting Kit installs HD Mod next. Use **Browse** to check its destination is
   that **same Complete folder**. Finish the installer and wait for Porting
   Kit's success message. Close any game or HD Launcher window that opened.

### 3. Make a separate working copy

This keeps the original install intact. These are ordinary Finder copies, not
another game installation.

1. In Finder locate **the game app Porting Kit just created**. If it is not in
   the main Applications folder, use **Go → Home → Applications**, or the
   location you chose in Porting Kit.
2. Right-click the game app → **Show Package Contents**. Open
   **Contents → SharedSupport → prefix → drive_c**. This `drive_c` folder is
   the game's Windows **C:** drive.
3. Open **GOG Games**, select **HoMM 3 Complete** (or the installed folder name
   you noted), and choose **Edit → Copy**.
4. Return to **drive_c**. Create a folder named **Games** if it is missing,
   open it, and choose **Edit → Paste Item**. Rename the pasted copy
   **Heroes III Complete**. Wait for copying to finish.

The result must be **`drive_c/Games/Heroes III Complete`**, containing
**Heroes3.exe**, **HD_Launcher.exe**, **Data**, **Maps** and the other game files.
Avoid an extra nested folder. Leave the original under **GOG Games** untouched.

### 4. Connect the Mac launcher

1. Open **Heroes III for Mac** from Applications.
2. Select **Complete**, then **Choose game app…**. Select the **Porting Kit-created
   game app itself** and press **Choose Game App**. Do not choose Porting Kit.app,
   this launcher, or the game app's Contents folder.
3. The working folder should appear below the edition selector. If asked to
   choose a folder, select **Games/Heroes III Complete** inside that game app.
4. If the status asks for shortcuts, close that game's windows: use **Quit to
   Desktop** in the game, close HD Launcher with **X**, and use **File → Exit**
   in an editor if one is open. Wait a few seconds, then choose **Create missing
   shortcuts…**. Do not stop another game app or use a global Wine shutdown.

The launcher keeps its native shortcuts inside the game app's **Contents**.
Keep them there. Existing shortcuts and the main game-app target are preserved.

## First launch

1. First check the base game with **Complete** selected. Click this launcher's **Play**. It opens **HD
   Launcher**; this extra Play button is expected.
2. Choose **Heroes3.exe** for Complete. Set **Mode** to **(stretchable) 32-bit
   GDI**, **Source size** to **800×600**, and **Stretch filter** to **Bilinear
   2xSharper**. These give the original-sized town/battle views a consistent
   canvas. [More display and sound settings](#display-sound-and-notifications).
3. Click **Create HD exe** once. Save the generated executable in this working
   Complete folder, then click HD Launcher's **Play**. On later launches reuse
   that HD executable; you do not need to create it again.
4. Click inside the game if it needs focus. Choose **New Game → Single
   Scenario**, pick a map and begin. Check movement and open a town. In
   **System Options**, check your preferred sound levels. Use a new save name
   when testing.

**Complete is now ready.** For normal use: **Heroes III for Mac → Complete →
Play → HD Launcher → Play**. Now continue below to install WoG.

## Add classic WoG

This route uses **3.58f with the 2006 script update**, not modern ERA. Keep
Complete intact. Close the game's windows and Wine session before preparing its
separate working copy.

1. Download these two community packages from their source pages:

   | File | Source |
   | --- | --- |
   | `allinon1.zip` | [Acid Cave: classic WoG 3.58f full install](https://www.vault.acidcave.net/file.php?id=22) |
   | `script_update.wog` | [Acid Cave: 2006 script update](https://www.vault.acidcave.net/file.php?id=65) |

2. In this launcher, keep **Complete** selected with its working game folder
   visible. Click **Prepare WoG installer…**. Choose `allinon1.zip` and the **2006 script_update.wog**, then save to a **new folder in Downloads**.
   The launcher uses the game app's bundled extraction tool, checks the archive
   and resulting files, including the script update, and opens the output in Finder. It does not install WoG.
3. In the game app's `drive_c/Games`, copy **Heroes III Complete** to a new
   **Heroes III WoG** folder. Keep both. Create **Update** inside the WoG copy
   and copy the prepared top-level installer files into it. Copy the files
   themselves, not the outer prepared folder. Keep the **2006 Update** subfolder
   aside for step 5. The destination should contain **Update/Install.exe**.
4. In the game app's Contents, open **Wineskin.app** → **Install Software →
   Choose Setup Executable**. Select the WoG copy's **Update/Install.exe**.
   Choose English; use **Change Path** to select exactly
   **`C:\Games\Heroes III WoG`**. Check the visible destination, then install.
   Follow the installer's own completion prompts before returning to Wineskin.
5. After it finishes, move the initial `.wog` packages from **Update** to a
   **Setup packages backup** folder inside this WoG copy. Keep them. Put only
   the checked **script_update.wog** from the prepared **2006 Update** folder in **Update**.
6. In Wineskin choose **Advanced → Tools → Custom EXE Creator**. Select this
   WoG copy's **H3wUpd.exe**, with no extra flags and **start.exe off**. Keep the
   generated shortcut in the game app's **Contents**, open it, and confirm the
   **2006 Script Update** and the same WoG destination before installing.
7. Return to this launcher. Choose the same game app again to discover the new
   working copy, select **Wake of Gods**, then **Create missing shortcuts…**.
8. Click **Play**. In HD Launcher select **h3wog.exe**, keep **HD+ unchecked**,
   apply the same **800×600 / stretchable 32-bit GDI** display settings, then
   choose **Create HD exe** and save **h3wog HD.exe** in this WoG folder. Click
   **Play**. On later launches reuse this HD executable, with **HD+ off**.
9. Choose **New Game → Single Scenario → WoG Options** to select rules before
   starting a new scenario. Confirm that the menu says **In the Wake of Gods**;
   keep a new test save, then use **Quit to Desktop** when finished.

The prepared folder contains `Install.exe`, `UNRAR.DLL`, `lang.txt`, `main1.wog`
through `main4.wog`, and `main6_optional.wog`, `main7_optional.wog`,
`main8_optional.wog`. The replacement-music/video packages are omitted.

Tested input SHA-256 values:

| File | SHA-256 |
| --- | --- |
| `allinon1.zip` | `8f210d789c8c3f799549bc67a5d48ee346036ded726c298ddfb95301e3cfc41a` |
| `script_update.wog` | `e63a446c6413490521123a21848a07687e527a302d25a403b025a5b86d502332` |

The preparation button checks both downloads and every selected installer output.
These identify tested community archives; they are not vendor signatures.
The app performs the checks, so no Terminal command is needed for setup.

## Play and open the editor

**Play** opens HD Launcher for the selected edition; click its **Play** button.
**Map Editor** opens that edition's original editor. Use **Save As** to keep
original maps, save in that game's **Maps** folder, and select the saved map in
that same edition's Single Scenario screen. No editor download is needed.

Use **HD 5.3 R6** with **HD+ off** for WoG. The checked route uses
**(stretchable) 32-bit GDI**; raw WoG can put options offscreen. Windowed mode
makes switching between local clients easier.

## Display, sound and notifications

1. In HD Launcher choose **(stretchable) 32-bit GDI**, **800×600 source size**,
   **Bilinear 2xSharper**, eight render threads and **System Cursors** on.
   Apply this to the selected edition. Towns and battles now occupy the same
   game canvas as the adventure map, and the resource/date bar has no unfilled
   corner. A higher source size shows more map but leaves original-size views
   smaller. Use 4:3 proportions to preserve undistorted artwork.
2. On the first **Create missing shortcuts…** or **Play** for a WoG working
   copy, the launcher enables muted music/effects at level **5**, restores
   original central artifact/object dialogs and disables HD+. Close that game
   app's programs before this first setup. Original settings are backed up
   inside the selected game's **.homm35** folder.
3. These defaults apply once. You can change volumes in **System Options** or
   message behaviour in HD Launcher's **Tweaks** afterward; later choices are
   preserved. Ordinary loose resource pickups retain the original corner panel.

## Scenario options

Configure rules through WoG Options before starting a new scenario. Network
combat has additional script restrictions; see [compatibility](TESTING.md).

## Where files live

| Item | Location |
| --- | --- |
| This native launcher | Your Applications folder |
| Porting Kit game app | Usually `~/Applications/<your game name>.app` |
| Windows C: | Game app → `Contents/SharedSupport/prefix/drive_c` |
| Working editions | `drive_c/Games/Heroes III Complete` and `Heroes III WoG` |
| Saves / maps | Selected game → `Games` / `Maps` |
| Native shortcuts | Game app → `Contents/*.app` |
| Backups | Beside the selected game → `.homm35-backups` |

## If something stops

- **No game folder:** create a separate working copy as above. Choose the game
  app, not Porting Kit.app. The pristine GOG folder is kept separate.
- **Multiple working copies:** select the intended edition, then Choose game folder.
- **Missing shortcuts:** quit its game, close HD Launcher and use File → Exit in its editor, then wait a few seconds,
  then Create missing shortcuts. Other game apps can remain open.
- **Game app renamed or updated:** choose it again to confirm the current installation.
- **Unsupported wrapper:** version 1 accepts only the checked 3.0.6_2 wrapper and
  Sikarugir 10.0 revision 3 native profile. Unknown versions require qualification;
  the launcher does not guess another runtime or change the game app.
- **Updater targets another folder:** it is blocked before opening. Use the original
  WoG installer through this game app's Wineskin utility to register the intended
  WoG folder. A restored copy can still be played/edited after rebinding shortcuts.
- **Game ignores a click:** click inside the game window to give it focus.
- **File changes blocked:** close game, HD Launcher, editor, updater and that
  wrapper's remaining windows, then wait a few seconds. No shared shutdown is performed by this app.

## Multiplayer

Use independent game apps for two clients, matching game versions and options.
Each app keeps its own saves. Native TCP/IP play on this Mac has bounded results;
[TESTING](TESTING.md) records them. External/public-IP and physical two-Mac play
remain unverified. No network installation or router changes are performed by
this launcher.

The launcher refuses file changes while any process in the selected wrapper
remains. If a hidden program is stuck, save and close normally before retrying;
keep the file-changing action cancelled until that wrapper has exited. Porting
Kit's Tools menu offers a global Wine shutdown; it is unnecessary for normal
launching and would also affect other game apps.
