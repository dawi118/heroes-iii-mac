import AppKit

func runSelfTests() throws {
    setbuf(stdout, nil)
    let fm = FileManager.default
    let root = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent("heroes-pk-tests-" + UUID().uuidString)
    try fm.createDirectory(at: root, withIntermediateDirectories: false); defer { try? fm.removeItem(at: root) }
    try testModImport(in: root); try testWoGRestore(in: root); try testScriptImport(in: root)
    func write(_ value: String, _ path: URL) throws { try fm.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true); try Data(value.utf8).write(to: path) }
    func writePlist(_ data: [String: Any], _ path: URL) throws { try fm.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true); try PropertyListSerialization.data(fromPropertyList: data, format: .xml, options: 0).write(to: path) }
    var refusals = 0
    func refuses(_ action: () throws -> Void) { do { try action(); preconditionFailure("Unsafe Porting Kit fixture accepted") } catch { refusals += 1 } }
    let app = root.appendingPathComponent("Game with spaces.app"), prefix = app.appendingPathComponent("Contents/SharedSupport/prefix"), drive = prefix.appendingPathComponent("drive_c")
    let launcher = app.appendingPathComponent("Contents/MacOS/wineskinlauncher")
    try write("fixture, never executed", launcher); try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: launcher.path)
    let template = app.appendingPathComponent("Contents/Wineskin.app/Contents/Resources/CustomEXE.app")
    let script = template.appendingPathComponent("Contents/MacOS/CustomEXE")
    try write("fixture native template, never executed", script); try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
    try writePlist(["CFBundleExecutable": "CustomEXE"], template.appendingPathComponent("Contents/Info.plist"))
    try writePlist(["Program Name and Path": "/unused", "Program Flags": "", "use start.exe": 0], template.appendingPathComponent("Contents/Info.plist.cexe"))
    let info: [String: Any] = ["CFBundleVersion": "3.0.6_2", "CFBundleExecutable": "wineskinlauncher", "CFBundleIdentifier": "local.fixture", "CLI Custom Commands": ""]
    try writePlist(info, app.appendingPathComponent("Contents/Info.plist"))
    for name in ["system.reg", "user.reg"] { try write("fixture registry", prefix.appendingPathComponent(name)) }
    try write("fixture engine", app.appendingPathComponent("Contents/SharedSupport/wine/version"))
    try fm.createDirectory(at: drive, withIntermediateDirectories: true); try fm.createDirectory(at: prefix.appendingPathComponent("dosdevices"), withIntermediateDirectories: true)
    try fm.createSymbolicLink(atPath: prefix.appendingPathComponent("dosdevices/c:").path, withDestinationPath: "../drive_c")
    let profile = PKProfile(launcherHash: try digest(launcher), shortcutHash: try digest(script), engineVersion: "fixture engine")
    let complete = drive.appendingPathComponent("Games/Complete with spaces"), wog = drive.appendingPathComponent("Games/WoG with spaces")
    for (game, isWoG) in [(complete, false), (wog, true)] {
        for name in [isWoG ? "h3wog.exe" : "Heroes3.exe", isWoG ? "H3WMAPED.EXE" : "h3maped.exe", "HD_Launcher.exe", "H3wUpd.exe", "Data/H3bitmap.lod", "Data/H3sprite.lod", "Data/Heroes3.snd", "Games/Owner save.GM2"] { try write("fixture", game.appendingPathComponent(name)) }
    }
    try write("base game retained by WoG", wog.appendingPathComponent("Heroes3.exe")); try write("base editor retained by WoG", wog.appendingPathComponent("h3maped.exe"))
    let before = try Data(contentsOf: wog.appendingPathComponent("Games/Owner save.GM2"))
    let wrapper = try PKWrapper(app, profile: profile)
    let s = try PKSelection(wrapper: wrapper, game: wog, wog: true)
    let completeCandidates = try wrapper.candidates(wog: false); precondition(completeCandidates.map(\.path) == [complete.path])
    refuses { _ = try wrapper.game(wog, wog: false) }
    let foundGames = try wrapper.candidates(wog: true); precondition(foundGames.map(\.path) == [wog.path])
    refuses { _ = try wrapper.game(drive.appendingPathComponent("GOG Games/Complete"), wog: false) }
    refuses { _ = try wrapper.game(root, wog: true) }
    let linked = drive.appendingPathComponent("Games/Linked")
    try fm.createSymbolicLink(at: linked, withDestinationURL: wog); refuses { _ = try wrapper.game(linked, wog: true) }
    let snapshotAlias = drive.appendingPathComponent("Games/.homm35-backups/before-mod-test/WoG")
    try fm.createDirectory(at: snapshotAlias, withIntermediateDirectories: true); refuses { _ = try wrapper.game(snapshotAlias, wog: true) }
    for action in PKAction.allCases {
        let missing = try findShortcut(selection: s, action: action, profile: profile); precondition(missing == nil, "Unexpected pre-existing shortcut for \(action)")
        let shortcut = try createShortcut(selection: s, action: action, profile: profile)
        try validateShortcut(shortcut, selection: s, wrapper: wrapper, action: action)
        let enumerated = try fm.contentsOfDirectory(at: wrapper.app.appendingPathComponent("Contents"), includingPropertiesForKeys: nil).first { $0.lastPathComponent == shortcut.lastPathComponent }!
        do { try validateShortcut(enumerated, selection: s, wrapper: wrapper, action: action) } catch { throw modError("Enumerated shortcut rejected: \(error.localizedDescription) at \(enumerated.path)") }
        let reused = try createShortcut(selection: s, action: action, profile: profile); let reusedID = try fileIdentity(reused), createdID = try fileIdentity(shortcut); precondition(reusedID == createdID, "Shortcut reuse must return the identical file")
        let configFile = shortcut.appendingPathComponent("Contents/Info.plist.cexe"), original = try Data(contentsOf: configFile)
        var config = try plist(configFile)
        for (key, value) in [("Program Name and Path", "/Games/Wrong/" + action.executable(wog: true)), ("Program Flags", "unexpected"), ("use start.exe", 1)] as [(String, Any)] {
            config = try PropertyListSerialization.propertyList(from: original, format: nil) as! [String: Any]; config[key] = value
            try writePlist(config, configFile); refuses { try validateShortcut(shortcut, selection: s, wrapper: wrapper, action: action) }
        }
        try original.write(to: configFile)
        let otherEdition = try PKSelection(wrapper: wrapper, game: complete, wog: false)
        refuses { try validateShortcut(shortcut, selection: otherEdition, wrapper: wrapper, action: action) }
        let moved = app.appendingPathComponent(shortcut.lastPathComponent); try fm.copyItem(at: shortcut, to: moved)
        refuses { try validateShortcut(moved, selection: s, wrapper: wrapper, action: action) }
        let scriptFile = shortcut.appendingPathComponent("Contents/MacOS/CustomEXE"), scriptBytes = try Data(contentsOf: scriptFile)
        try write("changed script", scriptFile); refuses { try validateShortcut(shortcut, selection: s, wrapper: wrapper, action: action) }; try scriptBytes.write(to: scriptFile)
    }
    var badInfo = info; badInfo["CLI Custom Commands"] = "custom commands"
    try writePlist(badInfo, app.appendingPathComponent("Contents/Info.plist")); refuses { _ = try PKWrapper(app, profile: profile) }
    badInfo = info; badInfo["CFBundleIdentifier"] = "changed.wrapper"; try writePlist(badInfo, app.appendingPathComponent("Contents/Info.plist")); refuses { _ = try s.checked(profile: profile) }
    try writePlist(info, app.appendingPathComponent("Contents/Info.plist"))
    let dataFile = wog.appendingPathComponent("Data/H3bitmap.lod"); try fm.removeItem(at: dataFile); try fm.createSymbolicLink(at: dataFile, withDestinationURL: launcher)
    refuses { _ = try s.checked(profile: profile) }; try fm.removeItem(at: dataFile); try write("fixture", dataFile)
    let badArchive = root.appendingPathComponent("bad.zip"); try write("wrong archive", badArchive)
    let output = root.appendingPathComponent("Must not be created")
    refuses { try prepareWoG(archive: badArchive, wrapper: wrapper, destination: output) }
    precondition(!fm.fileExists(atPath: output.path))
    let after = try Data(contentsOf: wog.appendingPathComponent("Games/Owner save.GM2")); precondition(after == before)
    refuses { try verifyScriptUpdate(badArchive) }
    let registryFile = wrapper.prefix.appendingPathComponent("system.reg")
    let registeredPath = try woGUpdaterPath(game: URL(fileURLWithPath: s.game), bottleDirectory: wrapper.prefix).replacingOccurrences(of: "\\", with: "\\\\")
    let section = "[Software\\\\Wow6432Node\\\\New Life of Heroes\\\\Heroes of Might and Magic III\\\\3.5] 1\n"
    try write("WINE REGISTRY Version 2\n\n" + section + "\"AppPath\"=\"" + registeredPath + "\"\n", registryFile)
    try checkUpdaterTarget(s, profile: profile)
    try write("WINE REGISTRY Version 2\n\n" + section + "\"AppPath\"=\"C:\\\\Other\\\\\"\n", registryFile)
    refuses { try checkUpdaterTarget(s, profile: profile) }
    // Defaults are bounded to this working copy, back up exact original bytes,
    // refuse live/linked targets and preserve the user's later choices.
    func assertDefault(_ value: Bool) { precondition(value) }
    let hdFolder = wog.appendingPathComponent("_HD3_Data/Settings")
    let hd = hdFolder.appendingPathComponent("wog.ini")
    let hdOriginal = "<UI.AdvMgr.SkipMapMsgs> = 1\n<Music Volume> = 8\n<Sound Volume> = 0\n<Other> = retained\n\0"
    try write(hdOriginal, hd)
    let regOriginal = "WINE REGISTRY Version 2\n\n" + section + "\"Music Volume\"=dword:00000000\n\"Sound Volume\"=dword:00000007\n\n[Unrelated]\n\"Keep\"=\"same\"\n"
    try write(regOriginal, registryFile)
    refuses { _ = try prepareWoGDefaults(s, profile: profile, running: { true }) }
    try assertDefault(String(contentsOf: hd) == hdOriginal)
    try assertDefault(prepareWoGDefaults(s, profile: profile, running: { false }))
    let configured = try String(contentsOf: hd)
    precondition(configured.contains("<UI.AdvMgr.SkipMapMsgs> = 0") && configured.contains("<Music Volume> = 8") && configured.contains("<Sound Volume> = 5") && configured.contains("<HD+> = 0") && configured.hasSuffix("\0"))
    let regConfigured = try String(contentsOf: registryFile)
    precondition(regConfigured.contains("\"Music Volume\"=dword:00000005") && regConfigured.contains("\"Sound Volume\"=dword:00000007") && regConfigured.hasSuffix("[Unrelated]\n\"Keep\"=\"same\"\n"))
    let backups = try fm.contentsOfDirectory(at: wog.appendingPathComponent(".homm35"), includingPropertiesForKeys: nil).filter { $0.lastPathComponent.hasPrefix("settings-before-defaults-") }
    precondition(backups.count == 1)
    try assertDefault(String(contentsOf: backups[0].appendingPathComponent("wog.ini")) == hdOriginal)
    try assertDefault(String(contentsOf: backups[0].appendingPathComponent("system.reg")) == regOriginal)
    try write(hdOriginal, hd) // The user may later choose mute or corner messages.
    try assertDefault(!prepareWoGDefaults(s, profile: profile, running: { true }))
    try assertDefault(String(contentsOf: hd) == hdOriginal)
    try fm.removeItem(at: wog.appendingPathComponent(".homm35/wog-defaults-v1.txt"))
    try fm.removeItem(at: hd)
    try fm.createSymbolicLink(at: hd, withDestinationURL: registryFile)
    refuses { _ = try prepareWoGDefaults(s, profile: profile, running: { false }) }
    try fm.removeItem(at: hd)
    try write(hdOriginal, hdFolder.appendingPathComponent("#default#wog.ini"))
    try assertDefault(prepareWoGDefaults(s, profile: profile, running: { false }))
    precondition(fm.fileExists(atPath: hd.path))
    try assertDefault(Data(contentsOf: wog.appendingPathComponent("Games/Owner save.GM2")) == before)
    print("PASS: one-time WoG sound/message defaults; muted/missing profile, positive volumes, exact backups, later choices, live/linked refusal and saves preserved")
    let suite = "local.heroesiii.fixture." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!; defer { defaults.removePersistentDomain(forName: suite) }
    try rememberWrapper(wrapper, defaults: defaults)
    precondition(defaults.data(forKey: "selection.wog") != nil)
    let appB = root.appendingPathComponent("Second app.app"); try fm.copyItem(at: app, to: appB)
    try fm.removeItem(at: appB.appendingPathComponent("Contents/SharedSupport/prefix/drive_c/Games/WoG with spaces"))
    let wrapperB = try PKWrapper(appB, profile: profile); try rememberWrapper(wrapperB, defaults: defaults)
    precondition(defaults.data(forKey: "selection.wog") == nil)
    let b = try JSONDecoder().decode(PKSelection.self, from: defaults.data(forKey: "selection.complete")!)
    precondition(b.wrapper == wrapperB.app.path && defaults.string(forKey: "wrapper.selected") == wrapperB.app.path)
    print("PASS: changing wrappers clears stale/missing edition selections")
    let encoded = try JSONEncoder().encode(s); let decoded = try JSONDecoder().decode(PKSelection.self, from: encoded)
    precondition(decoded.game == s.game && decoded.wrapper == s.wrapper && decoded.identity == s.identity)
    print("PASS: native shortcut creation/reuse, exact edition/folder/action binding, saved association identity, \(refusals) unsafe wrapper/shortcut/archive refusals; owner save unchanged")
}

func testLayout(_ launcher: Launcher) throws {
    let picker=makeGameAppPicker()
    precondition(picker.canChooseDirectories && !picker.canChooseFiles && picker.treatsFilePackagesAsDirectories)
    precondition(picker.allowedFileTypes == nil && !picker.allowsMultipleSelection && picker.prompt == "Choose Game App")
    let window = NSWindow(contentRect: NSRect(x: -20000, y: -20000, width: 760, height: 680), styleMask: [.titled, .resizable], backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    window.contentView = launcher.buildInterface()
    var actions = Set<String>()
    func inspect(_ view: NSView) {
        if let button = view as? NSButton, !button.isHiddenOrHasHiddenAncestor {
            precondition(button.frame.width >= button.intrinsicContentSize.width - 1, "Clipped button: " + button.title)
            if let action = button.action { actions.insert(NSStringFromSelector(action)) }
            for item in button.menu?.items ?? [] { if let action = item.action { actions.insert(NSStringFromSelector(action)) } }
        }
        view.subviews.forEach(inspect)
    }
    for size in [NSSize(width: 650, height: 600), NSSize(width: 760, height: 680), NSSize(width: 1100, height: 900)] {
        window.setContentSize(size); window.contentView?.setFrameSize(size); window.contentView?.layoutSubtreeIfNeeded()
        for wog in [false, true] { launcher.edition.selectedSegment = wog ? 1 : 0; launcher.refresh(); window.contentView?.layoutSubtreeIfNeeded(); inspect(window.contentView!) }
    }
    for action in [#selector(Launcher.play), #selector(Launcher.editor), #selector(Launcher.chooseApp), #selector(Launcher.chooseFolder), #selector(Launcher.importFile), #selector(Launcher.installScript), #selector(Launcher.backup), #selector(Launcher.restore), #selector(Launcher.updater), #selector(Launcher.prepareInstaller), #selector(Launcher.guide)] { precondition(actions.contains(NSStringFromSelector(action)), "Missing action") }
    if let index = CommandLine.arguments.firstIndex(of: "--layout-output"), CommandLine.arguments.count > index + 1 {
        window.setContentSize(NSSize(width: 760, height: 680)); window.setFrameOrigin(NSPoint(x: -20000, y: -20000)); window.orderBack(nil)
        window.contentView?.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        let view = window.contentView!; guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw modError("No layout bitmap") }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
    }
    window.close(); print("PASS: three launcher sizes, both editions and visible/menu action reachability")
}
