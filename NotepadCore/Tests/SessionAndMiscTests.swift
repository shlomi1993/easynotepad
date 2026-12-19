import XCTest

@testable import NotepadCore

final class SessionStoreTests: XCTestCase {
    var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("SessionStoreTests-\(UUID().uuidString)")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testRoundTrip() throws {
        let store = SessionStore(directory: directory)
        let untitled = TabSnapshot(displayName: "Untitled", direction: .rightToLeft, isDirty: true, selectionLocation: 3)
        let saved = TabSnapshot(
            fileBookmark: Data([1, 2, 3]), filePath: "/tmp/a.txt", displayName: "a.txt", encoding: .windows1255,
            lineEnding: .crlf, direction: .leftToRight, isDirty: false, zoomPercent: 150,
            fileModificationDate: Date(timeIntervalSince1970: 1_700_000_000))
        let edited = TabSnapshot(filePath: "/tmp/b.txt", displayName: "b.txt", direction: .rightToLeft, isDirty: true)
        let window = WindowSnapshot(
            tabIDs: [untitled.id, saved.id, edited.id], selectedTabID: saved.id,
            frame: WindowFrame(x: 10, y: 20, width: 800, height: 600))
        let snapshot = SessionSnapshot(windows: [window], tabs: [untitled, saved, edited])
        try store.write(snapshot, texts: [untitled.id: "שלום\nworld", saved.id: "not stored", edited.id: "edited ✓"])

        let loaded = try XCTUnwrap(store.load())
        XCTAssertEqual(loaded.snapshot, snapshot)
        XCTAssertEqual(loaded.texts[untitled.id], "שלום\nworld")
        XCTAssertEqual(loaded.texts[edited.id], "edited ✓")
        XCTAssertNil(loaded.texts[saved.id], "clean file-backed tabs are reloaded from disk, not the session")
        XCTAssertEqual(loaded.snapshot.tab(withID: untitled.id)?.direction, .rightToLeft)
        XCTAssertFalse(loaded.snapshot.isEmpty)
    }

    func testTextsNotResentAreKept() throws {
        let store = SessionStore(directory: directory)
        let tab = TabSnapshot(displayName: "Untitled", isDirty: true)
        let snapshot = SessionSnapshot(windows: [WindowSnapshot(tabIDs: [tab.id])], tabs: [tab])
        try store.write(snapshot, texts: [tab.id: "first"])
        try store.write(snapshot, texts: [:])
        XCTAssertEqual(store.load()?.texts[tab.id], "first")
    }

    func testClosedTabsTextIsRemoved() throws {
        let store = SessionStore(directory: directory)
        let a = TabSnapshot(displayName: "A", isDirty: true)
        let b = TabSnapshot(displayName: "B", isDirty: true)
        try store.write(SessionSnapshot(windows: [WindowSnapshot(tabIDs: [a.id, b.id])], tabs: [a, b]), texts: [a.id: "a", b.id: "b"])
        try store.write(SessionSnapshot(windows: [WindowSnapshot(tabIDs: [a.id])], tabs: [a]), texts: [:])
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.textURL(for: b.id).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.textURL(for: a.id).path))
    }

    func testMissingOrCorruptSessionLoadsNil() throws {
        let store = SessionStore(directory: directory)
        XCTAssertNil(store.load())
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("{ not json".utf8).write(to: store.sessionURL)
        XCTAssertNil(store.load())
    }

    func testFutureVersionIsIgnored() throws {
        let store = SessionStore(directory: directory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(#"{"version": 99, "windows": [], "tabs": []}"#.utf8).write(to: store.sessionURL)
        XCTAssertNil(store.load())
    }

    func testOldSnapshotWithMissingKeysDecodes() throws {
        let id = UUID()
        let json =
            #"{"version":1,"windows":[{"id":"\#(UUID().uuidString)","tabIDs":["\#(id.uuidString)"]}],"tabs":[{"id":"\#(id.uuidString)","encoding":"bogus"}]}"#
        let store = SessionStore(directory: directory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(json.utf8).write(to: store.sessionURL)
        let tab = try XCTUnwrap(store.load()?.snapshot.tabs.first)
        XCTAssertEqual(tab.displayName, "Untitled")
        XCTAssertEqual(tab.encoding, .utf8)
        XCTAssertEqual(tab.lineEnding, .lf)
        XCTAssertEqual(tab.direction, .leftToRight)
        XCTAssertEqual(tab.zoomPercent, 100)
        XCTAssertFalse(tab.isDirty)
    }

    func testClear() throws {
        let store = SessionStore(directory: directory)
        try store.write(SessionSnapshot(), texts: [:])
        store.clear()
        XCTAssertNil(store.load())
        XCTAssertTrue(SessionSnapshot().isEmpty)
    }

    func testDefaultDirectoryIsUnderApplicationSupport() {
        let url = SessionStore.defaultDirectory()
        XCTAssertTrue(url.path.contains("Application Support"))
        XCTAssertEqual(url.lastPathComponent, "Session")
    }
}

final class MiscTests: XCTestCase {
    func testZoomSteps() {
        XCTAssertEqual(Zoom.actualSize.zoomedIn().percent, 110)
        XCTAssertEqual(Zoom.actualSize.zoomedOut().percent, 90)
        XCTAssertEqual(Zoom(percent: 105).zoomedIn().percent, 110)
        XCTAssertEqual(Zoom(percent: 105).zoomedOut().percent, 100)
        XCTAssertEqual(Zoom(percent: 10).zoomedOut().percent, 10)
        XCTAssertEqual(Zoom(percent: 500).zoomedIn().percent, 500)
        XCTAssertEqual(Zoom(percent: 9999).percent, 500)
        XCTAssertEqual(Zoom(percent: 0).percent, 10)
        XCTAssertEqual(Zoom(percent: 150).label, "150%")
        XCTAssertEqual(Zoom(percent: 150).factor, 1.5)
        XCTAssertEqual(Zoom(percent: 200).scaled(13), 26)
        XCTAssertEqual(Zoom(percent: 10).scaled(5), 1, "never below 1 pt")
    }

    func testDateStamp() {
        let date = Date(timeIntervalSince1970: 1_797_700_000)  // 2026-12-19
        let utc = TimeZone(identifier: "UTC")!
        let stamp = DateStamp.string(for: date, locale: Locale(identifier: "en_US"), timeZone: utc)
        XCTAssertTrue(stamp.hasSuffix("12/19/26") || stamp.hasSuffix("12/19/2026"), stamp)
        XCTAssertTrue(stamp.contains("PM") || stamp.contains("AM"), stamp)
        let hebrewStamp = DateStamp.string(for: date, locale: Locale(identifier: "he_IL"), timeZone: utc)
        XCTAssertTrue(hebrewStamp.contains("19"), hebrewStamp)
    }

    func testLogDocument() {
        XCTAssertTrue(DateStamp.isLogDocument(".LOG\nentry"))
        XCTAssertFalse(DateStamp.isLogDocument(".log\nentry"))
        XCTAssertFalse(DateStamp.isLogDocument(" .LOG"))
        let date = Date(timeIntervalSince1970: 0)
        let utc = TimeZone(identifier: "UTC")!
        let en = Locale(identifier: "en_US")
        let a = DateStamp.logAppendix(for: ".LOG", date: date, locale: en, timeZone: utc)
        XCTAssertTrue(a.hasPrefix("\n"))
        XCTAssertTrue(a.hasSuffix("\n"))
        let b = DateStamp.logAppendix(for: ".LOG\n", date: date, locale: en, timeZone: utc)
        XCTAssertFalse(b.hasPrefix("\n"))
    }

    func testRecentFiles() {
        var recent = RecentFiles(capacity: 3)
        recent.add(RecentFile(path: "/a.txt"))
        recent.add(RecentFile(path: "/b.txt"))
        recent.add(RecentFile(path: "/a.txt"))
        XCTAssertEqual(recent.entries.map(\.path), ["/a.txt", "/b.txt"])
        recent.add(RecentFile(path: "/c.txt"))
        recent.add(RecentFile(path: "/d.txt"))
        XCTAssertEqual(recent.entries.map(\.path), ["/d.txt", "/c.txt", "/a.txt"])
        recent.remove(path: "/c.txt")
        XCTAssertEqual(recent.entries.map(\.displayName), ["d.txt", "a.txt"])
        XCTAssertEqual(recent.entries.first?.id, "/d.txt")
        recent.clear()
        XCTAssertTrue(recent.entries.isEmpty)
        let seeded = RecentFiles(capacity: 1, entries: [RecentFile(path: "/x"), RecentFile(path: "/y")])
        XCTAssertEqual(seeded.entries.count, 1)
    }

    func testRecentFilesCodable() throws {
        var recent = RecentFiles()
        recent.add(RecentFile(path: "/שלום.txt", bookmark: Data([9])))
        let data = try JSONEncoder().encode(recent)
        XCTAssertEqual(try JSONDecoder().decode(RecentFiles.self, from: data), recent)
    }

    func testShortcutSpecDescriptionAndDefaults() {
        XCTAssertEqual(ShortcutSpec.defaultLeftToRight.description, "⌃⌘L")
        XCTAssertEqual(ShortcutSpec.defaultRightToLeft.description, "⌃⌘R")
        XCTAssertEqual(ShortcutSpec.defaultToggleDirection.description, "⌃⌘T")
        XCTAssertEqual(ShortcutSpec(key: "left", modifiers: [.option, .shift]).description, "⌥⇧←")
        XCTAssertEqual(ShortcutSpec(key: "L", modifiers: [.command]).key, "l")
    }

    func testDefaultShortcutsAreValidAndDistinct() {
        let defaults = [ShortcutSpec.defaultLeftToRight, .defaultRightToLeft, .defaultToggleDirection]
        for (index, spec) in defaults.enumerated() {
            var others = defaults
            others.remove(at: index)
            XCTAssertNil(spec.validate(against: others), "\(spec)")
        }
    }

    func testShortcutValidation() {
        XCTAssertEqual(ShortcutSpec(key: "a", modifiers: []).validate(against: []), .needsModifier)
        XCTAssertEqual(ShortcutSpec(key: "a", modifiers: [.shift]).validate(against: []), .needsModifier)
        XCTAssertNil(ShortcutSpec(key: "f6", modifiers: []).validate(against: []), "function keys may stand alone")
        XCTAssertEqual(ShortcutSpec(key: "q", modifiers: [.command]).validate(against: []), .reservedBySystem)
        XCTAssertEqual(ShortcutSpec(key: "space", modifiers: [.control]).validate(against: []), .reservedBySystem)
        XCTAssertEqual(ShortcutSpec(key: "left", modifiers: [.control]).validate(against: []), .reservedBySystem)
        XCTAssertEqual(ShortcutSpec(key: "f", modifiers: [.control, .command]).validate(against: []), .reservedBySystem)
        let taken = ShortcutSpec(key: "j", modifiers: [.control, .command])
        XCTAssertEqual(taken.validate(against: [taken]), .duplicate)
        XCTAssertNil(taken.validate(against: []))
    }

    func testShortcutSpecCodable() throws {
        let spec = ShortcutSpec(key: "r", modifiers: [.control, .option, .command])
        let data = try JSONEncoder().encode(spec)
        XCTAssertEqual(try JSONDecoder().decode(ShortcutSpec.self, from: data), spec)
    }

    func testSearchOptionsCodable() throws {
        let options = SearchOptions(matchCase: true, wholeWord: true, useRegex: false, wrapAround: false)
        let data = try JSONEncoder().encode(options)
        XCTAssertEqual(try JSONDecoder().decode(SearchOptions.self, from: data), options)
    }
}
