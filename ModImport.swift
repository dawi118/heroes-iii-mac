import Foundation

func modError(_ message: String) -> NSError {
    NSError(domain: "HeroesMac.ModImport", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
}

struct ImportedFile {
    let url: URL
    let instructions: String
}

func woGUpdaterPath(game: URL, bottleDirectory: URL) throws -> String {
    let drive = bottleDirectory.appendingPathComponent("drive_c").resolvingSymlinksInPath().path
    let path = game.resolvingSymlinksInPath().path
    guard path.hasPrefix(drive + "/") else {
        throw modError("For classic WoG package installation, keep the working game inside the selected Porting Kit prefix's drive_c folder. This prevents the original updater from targeting another installation. See the installation guide.")
    }
    let relative = String(path.dropFirst(drive.count + 1))
    guard relative.rangeOfCharacter(from: .controlCharacters) == nil, !relative.contains("\\"), relative.rangeOfCharacter(from: CharacterSet(charactersIn: "<>:\"|?*")) == nil else {
        throw modError("The game folder contains characters that cannot be represented in a Windows path. Choose a simple local folder such as C:\\Games\\Heroes III WoG.")
    }
    return "C:\\" + relative.replacingOccurrences(of: "/", with: "\\") + "\\"
}

func gameRegistryFile(key: String, path: String) throws -> Data {
    guard key.rangeOfCharacter(from: .newlines) == nil, path.rangeOfCharacter(from: .controlCharacters) == nil else { throw modError("Invalid registry path.") }
    let escaped = path.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    let text = "Windows Registry Editor Version 5.00\r\n\r\n[HKEY_LOCAL_MACHINE\\Software\\\(key)]\r\n\"AppPath\"=\"\(escaped)\"\r\n"
    return Data([0xff, 0xfe]) + text.data(using: .utf16LittleEndian)!
}

// Copy supported files only. WoG itself reads presets and installs its archives.
// Never extract an archive here or change the active options file on import.
func importGameFile(_ source: URL, into game: URL, isWoG: Bool) throws -> ImportedFile {
    try requireWorkingCopy(game)
    let fm = FileManager.default
    let values = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
    guard values.isRegularFile == true, values.isSymbolicLink != true, (values.fileSize ?? 0) > 0 else {
        throw modError("Choose a non-empty regular file, rather than a folder or symbolic link.")
    }
    let ext = source.pathExtension.lowercased()
    let directory: String
    let instructions: String
    switch ext {
    case "dat":
        guard isWoG else { throw modError("WoG option presets need the WoG installation.") }
        directory = "Presets"
        instructions = "Preset copied, without changing your active options. In WoG Options, use Load and select this file in the Presets folder. WoG checks the preset's format/version. It selects options for installed scripts; it does not install missing mods. Start a new scenario to test it."
    case "wog":
        guard isWoG else { throw modError("Classic .wog packages need the WoG installation.") }
        let handle = try FileHandle(forReadingFrom: source)
        defer { try? handle.close() }
        // Classic H3wUpd uses an old UnRAR library; RAR5 and option files with
        // a .wog extension are deliberately not treated as installable archives.
        guard try handle.read(upToCount: 7) == Data([0x52, 0x61, 0x72, 0x21, 0x1a, 0x07, 0x00]) else {
            throw modError("This is not a classic RAR-format .wog installation package. A WoG option file can also use .wog as its extension; import a copy named .dat for that. RAR5, ERA and VCMI packages are not supported here.")
        }
        directory = "Update"
        instructions = "Package staged, not installed. Use WoG Setup / Updates to make a full game-folder backup, then review and install it with the original updater. Only use packages documented for classic WoG 3.58f. Installed resources cannot generally be undone with an options checkbox."
    case "h3m":
        directory = "Maps"
        instructions = "Map copied. Open it with Map Editor or select it in a new scenario. Its features must match the selected game version. A separate .dat file, if supplied, is an option preset."
    default:
        throw modError("Supported imports are .dat WoG option presets, classic .wog installation packages, and .h3m maps. Codex scripts use numbered .erm/.ers/.ert sources; check their script and option numbers before installing them. ZIP, ERA and VCMI packages need their own installation instructions.")
    }
    let root = game.resolvingSymlinksInPath()
    // Derive missing destinations from the same resolved base as the boundary.
    let destinationFolder = root.appendingPathComponent(directory)
    guard destinationFolder.resolvingSymlinksInPath().path.hasPrefix(root.path + "/") else {
        throw modError("The destination folder points outside this game installation. Choose an independent working copy.")
    }
    try fm.createDirectory(at: destinationFolder, withIntermediateDirectories: true)
    if ext == "wog" {
        let pending = try fm.contentsOfDirectory(at: destinationFolder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension.lowercased() == "wog" }
        guard pending.isEmpty else { throw modError("Update already contains a pending .wog package. Install it or move it aside before adding another, so the updater's selection stays clear.") }
    }
    var destination = destinationFolder.appendingPathComponent(source.lastPathComponent)
    if fm.fileExists(atPath: destination.path) {
        destination = destinationFolder.appendingPathComponent(source.deletingPathExtension().lastPathComponent + "-" + UUID().uuidString + "." + ext)
    }
    try fm.copyItem(at: source, to: destination)
    return ImportedFile(url: destination, instructions: instructions)
}

func backupGameFolder(_ game: URL) throws -> URL {
    try requireWorkingCopy(game)
    let fm = FileManager.default
    let root = game.resolvingSymlinksInPath()
    let parent = root.deletingLastPathComponent().appendingPathComponent(".homm35-backups")
    guard !parent.resolvingSymlinksInPath().path.hasPrefix(root.path + "/") else {
        throw modError("The backup directory must be outside the game folder.")
    }
    let destination = parent.appendingPathComponent("before-mod-" + UUID().uuidString).appendingPathComponent(root.lastPathComponent)
    try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
    // Foundation uses the platform's copy facilities; no shell, deletion or
    // hard links. Saves and current settings are included in this snapshot.
    try fm.copyItem(at: root, to: destination)
    return destination
}

struct RestoredWoGBackup {
    let game: URL
    let heldPackages: URL?
    let packageCount: Int
}

// Compare components, never a loose prefix (drive_c-other is not drive_c).
private func isInside(_ child: URL, _ parent: URL) -> Bool {
    let base = parent.standardizedFileURL.pathComponents
    let parts = child.standardizedFileURL.pathComponents
    return parts.count > base.count && Array(parts.prefix(base.count)) == base
}

// Snapshot restoration is deliberately narrower than ordinary folder selection.
// Reject links even when they point inside the bottle: the new copy must have
// independent writable files, not aliases into a retained snapshot or live game.
private func requireRestoreDirectory(_ directory: URL) throws {
    let values = try directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
    guard values.isDirectory == true, values.isSymbolicLink != true else {
        throw modError("Backup restoration needs ordinary folders without symbolic links: \(directory.path)")
    }
}

func restoreWoGBackup(_ snapshot: URL, bottleDirectory: URL) throws -> RestoredWoGBackup {
    let fm = FileManager.default
    let bottle = bottleDirectory.resolvingSymlinksInPath()
    let drive = bottle.appendingPathComponent("drive_c")
    try requireRestoreDirectory(drive)
    let source = snapshot.resolvingSymlinksInPath()
    guard isInside(source, drive) else {
        throw modError("Choose a before-mod backup inside the selected bottle's drive_c folder. Backups from another bottle or an outside folder cannot be restored here.")
    }
    guard !source.pathComponents.contains(where: { $0.lowercased() == "gog games" }) else {
        throw modError("Keep the pristine GOG installation unchanged. Choose a pre-package backup from a separate WoG working game, not a folder inside GOG Games.")
    }
    // Inspect the chosen spelling as well as the resolved source. Stop at this
    // bottle's drive_c so normal system ancestors such as /tmp remain usable.
    var ancestor = snapshot.standardizedFileURL
    while true {
        try requireRestoreDirectory(ancestor)
        if ancestor.resolvingSymlinksInPath() == drive { break }
        let parent = ancestor.deletingLastPathComponent()
        guard parent != ancestor else { throw modError("Could not validate the backup's bottle boundary.") }
        ancestor = parent
    }
    let record = source.deletingLastPathComponent()
    let backups = record.deletingLastPathComponent()
    guard backups.lastPathComponent == ".homm35-backups",
          record.lastPathComponent.hasPrefix("before-mod-"),
          record.lastPathComponent.count > "before-mod-".count,
          !backups.deletingLastPathComponent().pathComponents.contains(".homm35-backups") else {
        throw modError("Select the inner game folder in .homm35-backups/before-mod-<id>, containing h3wog.exe. A live game or the outer backup folder is not a restore source.")
    }
    let executable = try? source.appendingPathComponent("h3wog.exe").resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
    guard executable?.isRegularFile == true, executable?.isSymbolicLink != true, (executable?.fileSize ?? 0) > 0 else {
        throw modError("The selected backup needs a non-empty regular h3wog.exe. Choose its complete inner WoG game folder.")
    }
    var enumerationError: Error?
    guard let entries = fm.enumerator(at: source, includingPropertiesForKeys: [.isSymbolicLinkKey, .isRegularFileKey, .isDirectoryKey], options: [], errorHandler: { _, error in
        enumerationError = error; return false
    }) else { throw modError("Could not inspect the backup folder.") }
    for case let entry as URL in entries {
        let values = try entry.resourceValues(forKeys: [.isSymbolicLinkKey, .isRegularFileKey, .isDirectoryKey])
        guard values.isSymbolicLink != true, values.isRegularFile == true || values.isDirectory == true else {
            throw modError("The backup contains a symbolic link or special file. Restore requires independent ordinary files: \(entry.path)")
        }
    }
    if let enumerationError { throw enumerationError }
    let games = drive.appendingPathComponent("Games")
    guard isInside(games.resolvingSymlinksInPath(), drive) else {
        throw modError("The selected bottle's Games folder points outside drive_c. Use an ordinary local Games folder before restoring.")
    }
    if fm.fileExists(atPath: games.path) { try requireRestoreDirectory(games) }
    else { try fm.createDirectory(at: games, withIntermediateDirectories: false) }
    let destination = games.appendingPathComponent("Heroes III WoG Restored-" + UUID().uuidString)
    // Reserve this invocation's directory before copying so cleanup can never
    // remove a pre-existing game, even if directory creation itself fails.
    try fm.createDirectory(at: destination, withIntermediateDirectories: false)
    do {
        for item in try fm.contentsOfDirectory(at: source, includingPropertiesForKeys: nil) {
            try fm.copyItem(at: item, to: destination.appendingPathComponent(item.lastPathComponent))
        }
        let update = destination.appendingPathComponent("Update")
        let pending: [URL]
        if fm.fileExists(atPath: update.path) {
            try requireRestoreDirectory(update)
            pending = try fm.contentsOfDirectory(at: update, includingPropertiesForKeys: nil).filter { $0.pathExtension.lowercased() == "wog" }
        } else { pending = [] }
        var held: URL?
        if !pending.isEmpty {
            let metadata = destination.appendingPathComponent(".homm35")
            if fm.fileExists(atPath: metadata.path) { try requireRestoreDirectory(metadata) }
            let packages = metadata.appendingPathComponent("held-packages-" + UUID().uuidString)
            try fm.createDirectory(at: packages, withIntermediateDirectories: true)
            for package in pending { try fm.moveItem(at: package, to: packages.appendingPathComponent(package.lastPathComponent)) }
            held = packages
        }
        return RestoredWoGBackup(game: destination, heldPackages: held, packageCount: pending.count)
    } catch {
        do { try fm.removeItem(at: destination) }
        catch let cleanupError {
            throw modError("Restore failed: \(error.localizedDescription)\n\nThe incomplete new copy could not be removed: \(destination.path)\n\(cleanupError.localizedDescription)\nYour retained backup and previous game were not changed.")
        }
        throw modError("Restore failed: \(error.localizedDescription)\nCheck available disk space and folder permissions, then try again. Your retained backup and previous game were not changed.")
    }
}

func testModImport(in temporaryFolder: URL) throws {
    let fm = FileManager.default
    let game = temporaryFolder.appendingPathComponent("Game with spaces")
    try fm.createDirectory(at: game.appendingPathComponent("Games"), withIntermediateDirectories: true)
    let save = game.appendingPathComponent("Games/Owner save.gm1")
    try Data("save untouched".utf8).write(to: save)
    let preset = temporaryFolder.appendingPathComponent("My settings.dat")
    let content = Data([1, 2, 3]) // Copy fixture, not a purported valid WoG preset.
    try content.write(to: preset)
    let first = try importGameFile(preset, into: game, isWoG: true)
    let second = try importGameFile(preset, into: game, isWoG: true)
    precondition(first.url != second.url)
    let importedContent = try Data(contentsOf: first.url)
    precondition(importedContent == content)
    precondition(!fm.fileExists(atPath: game.appendingPathComponent("WoG.ini").path))
    let archive = temporaryFolder.appendingPathComponent("Example.wog")
    try Data([0x52, 0x61, 0x72, 0x21, 0x1a, 0x07, 0x00, 0]).write(to: archive)
    _ = try importGameFile(archive, into: game, isWoG: true)
    var refusedPending = false
    do { _ = try importGameFile(archive, into: game, isWoG: true) } catch { refusedPending = true }
    precondition(refusedPending)
    var refusedComplete = false
    do { _ = try importGameFile(preset, into: game, isWoG: false) } catch { refusedComplete = true }
    precondition(refusedComplete)
    let invalid = temporaryFolder.appendingPathComponent("Not an archive.wog")
    try Data("option file or unsupported archive".utf8).write(to: invalid)
    var refusedInvalid = false
    do { _ = try importGameFile(invalid, into: game, isWoG: true) } catch { refusedInvalid = true }
    precondition(refusedInvalid)
    let backup = try backupGameFolder(game)
    let savedContent = try Data(contentsOf: save)
    let backupSave = backup.appendingPathComponent("Games/Owner save.gm1")
    let before = try Data(contentsOf: backupSave)
    precondition(before == savedContent)
    try Data("changed after backup".utf8).write(to: save)
    let after = try Data(contentsOf: backupSave)
    precondition(after == Data("save untouched".utf8))
    let linked = temporaryFolder.appendingPathComponent("Linked game")
    try fm.createDirectory(at: linked, withIntermediateDirectories: true)
    try fm.createSymbolicLink(at: linked.appendingPathComponent("Presets"), withDestinationURL: temporaryFolder)
    var refusedLink = false
    do { _ = try importGameFile(preset, into: linked, isWoG: true) } catch { refusedLink = true }
    precondition(refusedLink)
    // Exercise both macOS temporary-path spellings with absent destinations.
    let aliasFixture = URL(fileURLWithPath: "/private/tmp/heroes-file-import-" + UUID().uuidString)
    try fm.createDirectory(at: aliasFixture, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: aliasFixture) }
    let spellings = [aliasFixture, URL(fileURLWithPath: "/tmp").appendingPathComponent(aliasFixture.lastPathComponent)]
    let map = temporaryFolder.appendingPathComponent("Example.h3m")
    try content.write(to: map)
    for (index, base) in spellings.enumerated() {
        for (input, directory) in [(preset, "Presets"), (map, "Maps"), (archive, "Update")] {
            let expected = try Data(contentsOf: input)
            let fresh = base.appendingPathComponent("Fresh \(index) " + directory)
            try fm.createDirectory(at: fresh, withIntermediateDirectories: false)
            precondition(!fm.fileExists(atPath: fresh.appendingPathComponent(directory).path))
            let imported = try importGameFile(input, into: fresh, isWoG: true)
            let copied = try Data(contentsOf: imported.url)
            precondition(copied == expected)
            let outside = base.appendingPathComponent("Fresh \(index) " + directory + "-outside")
            try fm.createDirectory(at: outside, withIntermediateDirectories: false)
            let marker = outside.appendingPathComponent("untouched")
            try content.write(to: marker)
            try fm.removeItem(at: fresh.appendingPathComponent(directory))
            try fm.createSymbolicLink(at: fresh.appendingPathComponent(directory), withDestinationURL: outside)
            var refusedEscape = false
            do { _ = try importGameFile(input, into: fresh, isWoG: true) }
            catch { refusedEscape = error.localizedDescription.contains("outside this game installation") }
            precondition(refusedEscape)
            let unchanged = try Data(contentsOf: input)
            let markerAfter = try Data(contentsOf: marker)
            let outsideFiles = try fm.contentsOfDirectory(atPath: outside.path)
            precondition(unchanged == expected && markerAfter == content && outsideFiles == ["untouched"])
        }
    }
    print("PASS: /private/tmp and /tmp imports create missing Presets/Maps/Update; escaping children refused and sources preserved")
    let bottle = temporaryFolder.appendingPathComponent("Bottle")
    let inside = bottle.appendingPathComponent("drive_c/Games/Heroes III WoG")
    let mapped = try woGUpdaterPath(game: inside, bottleDirectory: bottle)
    precondition(mapped == "C:\\Games\\Heroes III WoG\\")
    let registryData = try gameRegistryFile(key: "New World Computing\\Heroes of Might and Magic® III\\1.0", path: mapped)
    precondition(registryData.prefix(2) == Data([0xff, 0xfe]))
    let registry = String(data: registryData.dropFirst(2), encoding: .utf16LittleEndian)!
    precondition(registry.contains("Magic® III") && registry.contains("\"AppPath\"=\"C:\\\\Games\\\\Heroes III WoG\\\\\"\r\n"))
    var refusedOutside = false
    do { _ = try woGUpdaterPath(game: game, bottleDirectory: bottle) } catch { refusedOutside = true }
    precondition(refusedOutside)
    print("PASS: imports do not overwrite presets or active options; pending packages/version mismatch/escaping symlinks refused; independent backup preserves saves")
    print("PASS: updater target follows the selected bottle's working folder; outside-bottle targets refused")
    print("PASS: registry import preserves Unicode keys, spaces and the trailing path separator")
}

// Synthetic filesystem fixtures only: these executables/packages are never run.
func testWoGRestore(in temporaryFolder: URL) throws {
    let fm = FileManager.default
    let root = temporaryFolder.appendingPathComponent("Restore fixtures")
    let bottle = root.appendingPathComponent("Bottle")
    let current = bottle.appendingPathComponent("drive_c/Games/WoG")
    func write(_ value: String, _ path: URL) throws {
        try fm.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(value.utf8).write(to: path)
    }
    func bytes(_ path: URL) throws -> Data { try Data(contentsOf: path) }
    func refuse(_ source: URL, _ selectedBottle: URL) throws {
        let games = selectedBottle.appendingPathComponent("drive_c/Games")
        let before = Set((try? fm.contentsOfDirectory(atPath: games.path)) ?? [])
        var refused = false
        do { _ = try restoreWoGBackup(source, bottleDirectory: selectedBottle) } catch { refused = true }
        precondition(refused, "Unexpectedly restored: \(source.path)")
        let after = Set((try? fm.contentsOfDirectory(atPath: games.path)) ?? [])
        precondition(before == after, "Failed restore left a new destination")
    }
    try write("not an executable", current.appendingPathComponent("h3wog.exe"))
    try write("old save", current.appendingPathComponent("Games/Test.gm1"))
    try write("old settings", current.appendingPathComponent("WoG.ini"))
    try write("script", current.appendingPathComponent("Data/s/script88.erm"))
    try write("map", current.appendingPathComponent("Maps/Test.h3m"))
    try write("setup record", current.appendingPathComponent(".homm35/record.txt"))
    try write("pending one", current.appendingPathComponent("Update/One.wog"))
    try write("pending two", current.appendingPathComponent("Update/Two.WoG"))
    try write("installed", current.appendingPathComponent("Update/Installed.wdn"))
    try write("readme", current.appendingPathComponent("Update/readme.txt"))
    try write("nested remains", current.appendingPathComponent("Update/Subfolder/Nested.wog"))
    let snapshot = try backupGameFolder(current)
    try write("newer save", current.appendingPathComponent("Games/Test.gm1"))
    let first = try restoreWoGBackup(snapshot, bottleDirectory: bottle)
    precondition(first.game != snapshot && first.game != current && first.packageCount == 2)
    precondition(first.game.deletingLastPathComponent() == current.deletingLastPathComponent())
    guard let held = first.heldPackages else { preconditionFailure("Pending packages not held") }
    for name in ["One.wog", "Two.WoG"] {
        let retained = try bytes(snapshot.appendingPathComponent("Update/" + name))
        let staged = try bytes(current.appendingPathComponent("Update/" + name))
        let moved = try bytes(held.appendingPathComponent(name))
        precondition(retained == moved && staged == moved)
    }
    let pending = try fm.contentsOfDirectory(at: first.game.appendingPathComponent("Update"), includingPropertiesForKeys: nil).filter { $0.pathExtension.lowercased() == "wog" }
    precondition(pending.isEmpty)
    for path in ["Update/Installed.wdn", "Update/readme.txt", "Update/Subfolder/Nested.wog", "Data/s/script88.erm", "Maps/Test.h3m", ".homm35/record.txt", "Games/Test.gm1", "WoG.ini"] {
        let restored = try bytes(first.game.appendingPathComponent(path))
        let retained = try bytes(snapshot.appendingPathComponent(path))
        precondition(restored == retained)
    }
    try write("restored save changed", first.game.appendingPathComponent("Games/Test.gm1"))
    try write("restored settings changed", first.game.appendingPathComponent("WoG.ini"))
    let snapshotSave = try bytes(snapshot.appendingPathComponent("Games/Test.gm1"))
    let currentSave = try bytes(current.appendingPathComponent("Games/Test.gm1"))
    let snapshotSettings = try bytes(snapshot.appendingPathComponent("WoG.ini"))
    let currentSettings = try bytes(current.appendingPathComponent("WoG.ini"))
    precondition(snapshotSave == Data("old save".utf8) && currentSave == Data("newer save".utf8))
    precondition(snapshotSettings == Data("old settings".utf8) && currentSettings == snapshotSettings)
    let second = try restoreWoGBackup(snapshot, bottleDirectory: bottle)
    precondition(second.game != first.game && second.packageCount == 2)
    // Empty and absent queues both succeed without creating a held directory.
    let emptyGame = bottle.appendingPathComponent("drive_c/Games/Empty")
    try write("fixture", emptyGame.appendingPathComponent("h3wog.exe"))
    let absentSnapshot = try backupGameFolder(emptyGame)
    let absent = try restoreWoGBackup(absentSnapshot, bottleDirectory: bottle)
    precondition(absent.heldPackages == nil && absent.packageCount == 0)
    try fm.createDirectory(at: emptyGame.appendingPathComponent("Update"), withIntermediateDirectories: false)
    let emptySnapshot = try backupGameFolder(emptyGame)
    let empty = try restoreWoGBackup(emptySnapshot, bottleDirectory: bottle)
    precondition(empty.heldPackages == nil && empty.packageCount == 0)
    try refuse(current, bottle)
    try refuse(snapshot.deletingLastPathComponent(), bottle)
    try refuse(snapshot, root.appendingPathComponent("Other bottle"))
    let other = root.appendingPathComponent("Other bottle/drive_c/Games/.homm35-backups/before-mod-test/WoG")
    try write("fixture", other.appendingPathComponent("h3wog.exe"))
    try refuse(other, bottle)
    let sibling = bottle.appendingPathComponent("drive_c-other/Games/.homm35-backups/before-mod-test/WoG")
    try write("fixture", sibling.appendingPathComponent("h3wog.exe"))
    try refuse(sibling, bottle)
    let pristine = bottle.appendingPathComponent("drive_c/GOG Games/.homm35-backups/before-mod-test/WoG")
    try write("fixture", pristine.appendingPathComponent("h3wog.exe"))
    try refuse(pristine, bottle)
    let malformed = bottle.appendingPathComponent("drive_c/Games/.homm35-backups/before-mod-/WoG")
    try write("fixture", malformed.appendingPathComponent("h3wog.exe"))
    try refuse(malformed, bottle)
    let missing = bottle.appendingPathComponent("drive_c/Games/.homm35-backups/before-mod-missing/WoG")
    try fm.createDirectory(at: missing, withIntermediateDirectories: true)
    try refuse(missing, bottle)
    try write("", missing.appendingPathComponent("h3wog.exe"))
    try refuse(missing, bottle)
    try fm.removeItem(at: missing.appendingPathComponent("h3wog.exe"))
    try fm.createSymbolicLink(at: missing.appendingPathComponent("h3wog.exe"), withDestinationURL: current.appendingPathComponent("h3wog.exe"))
    try refuse(missing, bottle)
    let link = snapshot.deletingLastPathComponent().appendingPathComponent("Linked WoG")
    try fm.createSymbolicLink(at: link, withDestinationURL: snapshot)
    try refuse(link, bottle)
    let linkedEntry = snapshot.appendingPathComponent("Linked settings")
    try fm.createSymbolicLink(at: linkedEntry, withDestinationURL: current.appendingPathComponent("WoG.ini"))
    try refuse(snapshot, bottle)
    try fm.removeItem(at: linkedEntry)
    let linkedParent = bottle.appendingPathComponent("drive_c/Alias")
    try fm.createSymbolicLink(at: linkedParent, withDestinationURL: snapshot.deletingLastPathComponent().deletingLastPathComponent())
    try refuse(linkedParent.appendingPathComponent(snapshot.deletingLastPathComponent().lastPathComponent).appendingPathComponent(snapshot.lastPathComponent), bottle)
    // A snapshot elsewhere in the bottle is valid, but Games cannot escape it.
    let outsideSnapshot = bottle.appendingPathComponent("drive_c/Retained/.homm35-backups/before-mod-safe/WoG")
    try write("fixture", outsideSnapshot.appendingPathComponent("h3wog.exe"))
    let games = bottle.appendingPathComponent("drive_c/Games")
    let originalGames = bottle.appendingPathComponent("drive_c/Original Games")
    try fm.moveItem(at: games, to: originalGames)
    try fm.createSymbolicLink(at: games, withDestinationURL: root)
    try refuse(outsideSnapshot, bottle)
    try fm.removeItem(at: games)
    try fm.createSymbolicLink(at: games, withDestinationURL: originalGames)
    try refuse(outsideSnapshot, bottle)
    try fm.removeItem(at: games)
    try fm.moveItem(at: originalGames, to: games)
    // Force a failure after copying to exercise invocation-owned cleanup.
    let invalidMetadata = outsideSnapshot.appendingPathComponent(".homm35")
    try write("not a directory", invalidMetadata)
    try write("pending", outsideSnapshot.appendingPathComponent("Update/Pending.wog"))
    try refuse(outsideSnapshot, bottle)
    let stillSource = try bytes(outsideSnapshot.appendingPathComponent("Update/Pending.wog"))
    precondition(stillSource == Data("pending".utf8))
    print("PASS: WoG restore copies whole snapshots independently; old/new saves and settings preserved; direct pending packages held without changing .wdn, scripts or nested files")
    print("PASS: repeat/empty/missing-queue restores; outside/wrong-bottle/live/pristine/malformed/missing-executable/linked-source/escaping-Games refusals; post-copy failure cleanup leaves existing destinations intact")
}
