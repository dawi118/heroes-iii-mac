import Foundation

struct ScriptOption {
    let slot: Int
    let option: Int
    let title: String
    init(_ text: String) throws {
        let fields = text.trimmingCharacters(in: .newlines).components(separatedBy: "\t")
        guard fields.count == 11, let slot = Int(fields[1]), (0...99).contains(slot),
              let page = Int(fields[2]), (0...7).contains(page),
              let group = Int(fields[3]), (0...3).contains(group),
              fields[4] == "-1", fields[5] == "0", fields[6] == "0",
              let option = Int(fields[7]), (11...899).contains(option), !fields[8].isEmpty else {
            throw modError("The companion ERS must have one 11-column tab-separated option: matching script number, page 0–7, group 0–3, item -1, both defaults 0, and option 11–899. This importer installs default-off single-option scripts.")
        }
        self.slot = slot; self.option = option; self.title = fields[8]
    }
}

func scriptText(_ file: URL) throws -> String {
    let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
    guard values.isRegularFile == true, values.isSymbolicLink != true, let size = values.fileSize, (1...2_000_000).contains(size) else {
        throw modError("Script sources must be non-empty regular files smaller than 2 MB; symbolic links are not imported.")
    }
    let data = try Data(contentsOf: file)
    if data.starts(with: [0xef, 0xbb, 0xbf]) || (data.contains(where: { $0 >= 128 }) && String(data: data, encoding: .utf8) != nil) {
        throw modError("Save classic WoG sources as Windows-1252 or ASCII, rather than UTF-8. This prevents garbled in-game text.")
    }
    guard !data.contains(0), let text = String(data: data, encoding: .windowsCP1252) else { throw modError("Classic WoG sources need Windows-1252/ASCII text, without a UTF-16 header or NUL characters.") }
    return text
}

func matches(_ pattern: String, _ text: String) -> [String] {
    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
    let ns = text as NSString
    return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range(at: 1)) }
}

func setupEntries(_ text: String) -> [(slot: Int, option: Int)] {
    // Real ZSETUP records are CRLF-delimited; help fields may contain bare LF.
    let records = text.contains("\r\n") ? text.components(separatedBy: "\r\n") : text.components(separatedBy: "\n")
    return records.compactMap { row in
        let fields = row.components(separatedBy: "\t")
        guard fields.count >= 8, let slot = Int(fields[1]), let option = Int(fields[7]) else { return nil }
        return (slot, option)
    }
}

func importScript(_ source: URL, into game: URL, dryRun: Bool = false) throws -> ImportedFile {
    try requireWorkingCopy(game)
    let fm = FileManager.default
    let name = source.deletingPathExtension().lastPathComponent.lowercased()
    guard source.pathExtension.lowercased() == "erm", matches("^script([0-9]{2})$", name).count == 1,
          let slot = Int(name.suffix(2)) else { throw modError("Select a numbered script00.erm–script99.erm and keep its matching .ers and optional .ert beside it.") }
    let siblings = try fm.contentsOfDirectory(at: source.deletingLastPathComponent(), includingPropertiesForKeys: nil)
    var files: [URL] = []
    for ext in ["erm", "ers", "ert"] {
        let candidates = siblings.filter { $0.lastPathComponent.lowercased() == "\(name).\(ext)" }
        guard candidates.count <= 1 else { throw modError("The source folder has duplicate script filenames differing only in case.") }
        if let file = candidates.first { files.append(file) }
        else if ext != "ert" { throw modError("Keep \(name).erm and \(name).ers together. The ERS adds the native WoG checkbox.") }
    }
    let contents = try files.map { try scriptText($0) }
    guard contents[0].hasPrefix("ZVSE") else { throw modError("The ERM source must start with the classic WoG ZVSE marker.") }
    let option = try ScriptOption(contents[1])
    guard slot == option.slot else { throw modError("The ERS script number does not match the filename.") }
    let referencedOptions = Set(matches("UN\\s*:\\s*P\\s*([0-9]+)", contents[0]).compactMap(Int.init))
    guard referencedOptions.contains(option.option) else { throw modError("The script does not read its ERS option with UN:P. Its effect must check the checkbox before running.") }
    let functions = Set(matches("!\\?FU\\s*([0-9]+)", contents[0]))
    let root = game.resolvingSymlinksInPath()
    let folders = SuiteFolders(game: root)
    // Resolve the existing base before deriving missing folders. Also inspect
    // Workshop itself: Foundation may leave a missing child of a link unresolved.
    for directory in [folders.scripts, folders.sources.deletingLastPathComponent(), folders.sources] {
        guard directory.resolvingSymlinksInPath().path.hasPrefix(root.path + "/") else { throw modError("The script or source folder points outside this game. Choose an independent working copy.") }
    }
    guard fm.fileExists(atPath: root.appendingPathComponent("h3wog.exe").path), fm.fileExists(atPath: folders.scripts.path) else { throw modError("Choose a complete classic WoG installation with h3wog.exe and Data/s first.") }
    let installed = try fm.contentsOfDirectory(at: folders.scripts, includingPropertiesForKeys: nil)
    guard !installed.contains(where: { $0.deletingPathExtension().lastPathComponent.lowercased() == name && ["erm", "ers", "ert"].contains($0.pathExtension.lowercased()) }) else { throw modError("Script slot \(slot) is already occupied. No files were replaced. Ask Codex to choose another free slot and check its identifiers.") }
    let zsetup = root.appendingPathComponent("Data/ZSETUP01.TXT")
    if fm.fileExists(atPath: zsetup.path) {
        let entries = setupEntries(try scriptText(zsetup))
        guard !entries.contains(where: { $0.slot == slot || $0.option == option.option }) else { throw modError("The script slot or checkbox option already has a ZSETUP01 entry. No duplicate checkbox was installed.") }
    }
    for file in installed where ["erm", "ers"].contains(file.pathExtension.lowercased()) {
        let text = try scriptText(file)
        if file.pathExtension.lowercased() == "ers", setupEntries(text).contains(where: { $0.option == option.option || $0.slot == slot }) {
            throw modError("An installed ERS already uses this script/option number: \(file.lastPathComponent).")
        }
        if file.pathExtension.lowercased() == "erm" {
            guard Set(matches("!\\?FU\\s*([0-9]+)", text)).intersection(functions).isEmpty else { throw modError("An installed script defines one of the same numbered functions: \(file.lastPathComponent).") }
            guard !Set(matches("UN\\s*:\\s*P\\s*([0-9]+)", text).compactMap(Int.init)).contains(option.option) else { throw modError("An installed script already references option \(option.option): \(file.lastPathComponent).") }
        }
    }
    if dryRun { return ImportedFile(url: folders.sources, instructions: "Validation passed for script slot \(slot), option \(option.option): \(option.title). No files were written. Actual checkbox and gameplay tests remain required.") }
    // A new slot requires no replacement or game-wide snapshot. Preserve the
    // exact source set, then roll back every new file if any copy fails.
    let archive = folders.sources.appendingPathComponent(name + "-" + UUID().uuidString)
    var created: [URL] = []
    do {
        try fm.createDirectory(at: archive, withIntermediateDirectories: true)
        created.append(archive)
        for (index, file) in files.enumerated() {
            let canonicalName = name + "." + file.pathExtension.lowercased()
            let data = try Data(contentsOf: file)
            guard data == contents[index].data(using: .windowsCP1252) else { throw modError("The source changed during validation. No script was installed.") }
            try data.write(to: archive.appendingPathComponent(canonicalName), options: .withoutOverwriting)
            let destination = folders.scripts.appendingPathComponent(canonicalName)
            try data.write(to: destination, options: .withoutOverwriting)
            created.append(destination)
        }
    } catch {
        for file in created.reversed() { try? fm.removeItem(at: file) }
        throw error
    }
    return ImportedFile(url: archive, instructions: "Installed \(option.title), default off. In WoG Options find its checkbox, then test a new WoGified scenario with it off, on, then off again. Save/Load .dat presets there. Editable sources are preserved here; runtime copies are in Data/s.\n\nIdentifier checks catch obvious static collisions, not dynamic ERM references or all compatibility errors. Read Usage358f.txt before editing. Do not remove scripts while a save using them is in use.")
}

func testScriptImport(in root: URL) throws {
    let fm = FileManager.default
    let source = root.appendingPathComponent("Script source")
    let game = root.appendingPathComponent("Script game")
    try fm.createDirectory(at: source, withIntermediateDirectories: true)
    try fm.createDirectory(at: game.appendingPathComponent("Data/s"), withIntermediateDirectories: true)
    try Data().write(to: game.appendingPathComponent("h3wog.exe"))
    let erm = source.appendingPathComponent("script88.erm")
    try "ZVSE\r\n!?PI;\r\n!!UN:P588/?y-1;\r\n!!IF&y-1=1:M^Original workshop test.^;\r\n".write(to: erm, atomically: true, encoding: .windowsCP1252)
    let ers = source.appendingPathComponent("script88.ers")
    let metadata = "Workshop test\t88\t6\t0\t-1\t0\t0\t588\tWorkshop test\tA test\tDefault off\r\n"
    try metadata.write(to: ers, atomically: true, encoding: .windowsCP1252)
    let zsetup = game.appendingPathComponent("Data/ZSETUP01.TXT")
    try "Other\t1\t0\t0\t-1\t0\t0\t588\tOther\tHint\tHelp\r\n".write(to: zsetup, atomically: true, encoding: .windowsCP1252)
    func refused() -> Bool { do { _ = try importScript(erm, into: game); return false } catch { return true } }
    precondition(refused())
    try fm.removeItem(at: zsetup)
    let conflicting = game.appendingPathComponent("Data/s/script02.erm")
    try "ZVSE\n!!UN:P588/?v1;\n".write(to: conflicting, atomically: true, encoding: .windowsCP1252)
    precondition(refused()); try fm.removeItem(at: conflicting)
    try metadata.replacingOccurrences(of: "\t0\t0\t588", with: "\t1\t1\t588").write(to: ers, atomically: true, encoding: .windowsCP1252)
    precondition(refused()); try metadata.write(to: ers, atomically: true, encoding: .windowsCP1252)
    let originalCode = try String(contentsOf: erm, encoding: .windowsCP1252)
    try (originalCode + "!?FU15088;\r\n").write(to: erm, atomically: true, encoding: .windowsCP1252)
    try "ZVSE\r\n!?FU15088;\r\n".write(to: conflicting, atomically: true, encoding: .windowsCP1252)
    precondition(refused()); try fm.removeItem(at: conflicting)
    let ert = source.appendingPathComponent("script88.ert")
    try "Original optional text\r\n".write(to: ert, atomically: true, encoding: .windowsCP1252)
    _ = try importScript(erm, into: game, dryRun: true)
    precondition(!fm.fileExists(atPath: game.appendingPathComponent("Workshop").path))
    let result = try importScript(erm, into: game)
    precondition(fm.fileExists(atPath: result.url.appendingPathComponent("script88.ers").path))
    precondition(refused())
    precondition(fm.fileExists(atPath: game.appendingPathComponent("Data/s/script88.ert").path))
    let installed = try Data(contentsOf: game.appendingPathComponent("Data/s/script88.erm"))
    let original = try Data(contentsOf: erm)
    precondition(installed == original)
    precondition(!fm.fileExists(atPath: game.appendingPathComponent("Games").path))
    let sourceFiles = [erm, ers, ert]
    let sourceBytes = try sourceFiles.map { try Data(contentsOf: $0) }
    let aliasFixture = URL(fileURLWithPath: "/private/tmp/heroes-script-import-" + UUID().uuidString)
    try fm.createDirectory(at: aliasFixture, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: aliasFixture) }
    let spellings = [aliasFixture, URL(fileURLWithPath: "/tmp").appendingPathComponent(aliasFixture.lastPathComponent)]
    for (index, base) in spellings.enumerated() {
        let fresh = base.appendingPathComponent("Fresh \(index)")
        try fm.createDirectory(at: fresh.appendingPathComponent("Data/s"), withIntermediateDirectories: true)
        try Data("fixture, never executed".utf8).write(to: fresh.appendingPathComponent("h3wog.exe"))
        _ = try importScript(erm, into: fresh, dryRun: true)
        precondition(!fm.fileExists(atPath: fresh.appendingPathComponent("Workshop").path))
        let imported = try importScript(erm, into: fresh)
        for (file, expected) in zip(sourceFiles, sourceBytes) {
            let runtime = try Data(contentsOf: fresh.appendingPathComponent("Data/s/" + file.lastPathComponent))
            let archived = try Data(contentsOf: imported.url.appendingPathComponent(file.lastPathComponent))
            precondition(runtime == expected && archived == expected)
        }
        // Include an escaping Workshop parent whose Mod Sources does not exist.
        for child in ["Data/s", "Workshop", "Workshop/Mod Sources"] {
            let escaped = base.appendingPathComponent("Escaped \(index) " + child.replacingOccurrences(of: "/", with: "-"))
            try fm.createDirectory(at: escaped.appendingPathComponent("Data/s"), withIntermediateDirectories: true)
            try Data("fixture, never executed".utf8).write(to: escaped.appendingPathComponent("h3wog.exe"))
            let link = escaped.appendingPathComponent(child)
            if fm.fileExists(atPath: link.path) { try fm.removeItem(at: link) }
            try fm.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
            let outside = URL(fileURLWithPath: escaped.path + "-outside")
            try fm.createDirectory(at: outside, withIntermediateDirectories: false)
            let marker = outside.appendingPathComponent("untouched")
            try sourceBytes[0].write(to: marker)
            try fm.createSymbolicLink(at: link, withDestinationURL: outside)
            for dryRun in [true, false] {
                var refusedEscape = false
                do { _ = try importScript(erm, into: escaped, dryRun: dryRun) }
                catch { refusedEscape = error.localizedDescription.contains("outside this game") }
                precondition(refusedEscape)
            }
            let outsideFiles = try fm.contentsOfDirectory(atPath: outside.path)
            let markerAfter = try Data(contentsOf: marker)
            precondition(outsideFiles == ["untouched"] && markerAfter == sourceBytes[0])
        }
    }
    let sourcesAfter = try sourceFiles.map { try Data(contentsOf: $0) }
    precondition(sourcesAfter == sourceBytes)
    print("PASS: /private/tmp and /tmp scripts create missing source archives; escaping script/source/Workshop links refused and all sources preserved")
    print("PASS: default-off ERM/ERS sources preserved and installed without overwriting; duplicate slots/options/functions and unsafe metadata refused; no save or preset mutations")
}

func runScriptValidationCLIIfRequested() {
    guard let index = CommandLine.arguments.firstIndex(of: "--validate-script") else { return }
    guard CommandLine.arguments.count > index + 2 else { fputs("Usage: HeroesMac --validate-script SCRIPT_ERM GAME_FOLDER\n", stderr); exit(2) }
    do {
        let result = try importScript(URL(fileURLWithPath: CommandLine.arguments[index + 1]), into: URL(fileURLWithPath: CommandLine.arguments[index + 2]), dryRun: true)
        print(result.instructions); exit(0)
    } catch { fputs(error.localizedDescription + "\n", stderr); exit(1) }
}
