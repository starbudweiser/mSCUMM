import Foundation
@testable import mSCUMMCore
import XCTest

final class mSCUMMCoreTests: XCTestCase {
    @MainActor
    func testAllFourLocalesHaveIdenticalKeys() {
        let fr = L10n.loadTable(code: "fr")
        XCTAssertFalse(fr.isEmpty, "fr.json must not be empty")
        XCTAssertNotNil(fr["about.support"])
        XCTAssertNotNil(fr["about.authors"])
        XCTAssertNotNil(fr["upd.auto"])

        let frKeys = Set(fr.keys)
        for code in ["en", "es", "it"] {
            let table = L10n.loadTable(code: code)
            XCTAssertEqual(Set(table.keys), frKeys, "Locale \(code).json keys mismatch fr.json")
        }
    }

    func testIniRoundTrip() {
        var doc = ScummIniDocument()
        doc.setGlobal("gfx_mode", value: "opengl")
        let game = ScummGame(
            target: "monkey1",
            engineID: "scumm",
            gameID: "monkey",
            title: "The Secret of Monkey Island",
            path: "/Users/test/Games/monkey1",
            language: "FR",
            platform: "dos",
            overrides: GameOverrides(aspectRatio: true, musicDriver: "mt32")
        )
        doc.upsert(game: game)

        let text = doc.serialize()
        let parsed = ScummIniDocument.parse(text)
        let games = parsed.games()
        XCTAssertEqual(games.count, 1)
        XCTAssertEqual(games[0].target, "monkey1")
        XCTAssertEqual(games[0].title, "The Secret of Monkey Island")
        XCTAssertEqual(games[0].language, "FR")
        XCTAssertEqual(games[0].overrides.musicDriver, "mt32")
        XCTAssertEqual(games[0].overrides.aspectRatio, true)
    }

    func testDetectOutputParsing() {
        let sample = """
        GameID                         Description                                                Language   Platform   Path
        ------------------------------ ---------------------------------------------------------- ---------- ---------- ----
        scumm:monkey                   The Secret of Monkey Island (CD/DOS/French)                French     DOS        /Games/Scummvm/monkey1
        sword1:sword1                  Broken Sword: The Shadow of the Templars                   French     Windows    /Games/Scummvm/sword1
        """
        let detected = GameDetector.parseDetectOutput(sample, existingPaths: ["/Games/Scummvm/sword1"])
        XCTAssertEqual(detected.count, 2)
        XCTAssertEqual(detected[0].engineID, "scumm")
        XCTAssertEqual(detected[0].gameID, "monkey")
        XCTAssertEqual(detected[0].language, "FR")
        XCTAssertFalse(detected[0].alreadyInLibrary)
        XCTAssertEqual(detected[1].engineID, "sword1")
        XCTAssertTrue(detected[1].alreadyInLibrary)
    }

    func testDetectOutputThreeColumnsWithLongDescription() {
        let sample = """
        GameID                         Description                                                Full Path
        ------------------------------ ---------------------------------------------------------- ----
        agos:simon2                    Simon the Sorcerer II: The Lion, the Wizard and the Wardrobe (CD/DOS/English) /Volumes/T7/Simon 2
        scumm:dig                      The Dig (French)                                           /Volumes/T7/The Dig
        """
        let detected = GameDetector.parseDetectOutput(sample)
        XCTAssertEqual(detected.map(\.gameID), ["simon2", "dig"])
        XCTAssertEqual(detected.map(\.language), ["EN", "FR"])
        XCTAssertEqual(detected[0].platform, "dos")
        XCTAssertEqual(detected[0].path, "/Volumes/T7/Simon 2")
    }

    func testSaveScannerParsesSlots() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mscumm-save-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        try Data("test".utf8).write(to: dir.appendingPathComponent("monkey1.s01"))
        try Data("test".utf8).write(to: dir.appendingPathComponent("monkey1.s03"))
        try Data("test".utf8).write(to: dir.appendingPathComponent("other.s02"))

        let slots = SaveScanner.scan(for: "monkey1", in: dir)
        XCTAssertEqual(slots.map(\.slot).sorted(), [1, 3])
    }

    func testVersionCompare() {
        XCTAssertTrue(VersionCompare.isNewer("v1.0.1", than: "1.0.0"))
        XCTAssertTrue(VersionCompare.isNewer("1.2.0", than: "1.1.9"))
        XCTAssertFalse(VersionCompare.isNewer("1.0.0", than: "1.0.0"))
        XCTAssertFalse(VersionCompare.isNewer("0.9.9", than: "1.0.0"))
    }

    @MainActor
    func testOtherEngineCategoryIsTranslated() {
        let l10n = L10n.shared
        let saved = l10n.preference
        defer { l10n.preference = saved }
        l10n.preference = .en
        XCTAssertEqual(EngineCategory.other.label(l10n), "Other")
        XCTAssertEqual(EngineCategory.scumm.label(l10n), "SCUMM")
        XCTAssertEqual(l10n.t("library.saves.one"), "1 save")
        l10n.preference = .fr
        XCTAssertEqual(EngineCategory.other.label(l10n), "Autres")
    }

    @MainActor
    func testOptimalConfigDatabaseResolvesExactAndEngineProfiles() {
        let db = OptimalConfigDatabase.shared
        XCTAssertGreaterThanOrEqual(db.gamesCount, 20)
        XCTAssertGreaterThanOrEqual(db.enginesCount, 10)

        let dott = db.resolve(engineID: "scumm", gameID: "tentacle")
        XCTAssertEqual(dott.kind, .exact)
        XCTAssertEqual(dott.profile.aspectRatio, true)
        XCTAssertEqual(dott.profile.filtering, false)
        XCTAssertEqual(dott.profile.musicDriver, "mt32")

        let sq6 = db.resolve(engineID: "sci", gameID: "sq6")
        XCTAssertEqual(sq6.kind, .exact)
        XCTAssertEqual(sq6.profile.aspectRatio, false)

        let unknownScumm = db.resolve(engineID: "scumm", gameID: "unknown_future_scumm")
        XCTAssertEqual(unknownScumm.kind, .engine)
        XCTAssertEqual(unknownScumm.profile.aspectRatio, true)

        let overrides = dott.profile.toOverrides(profileVersion: dott.databaseVersion)
        XCTAssertEqual(overrides.autoConfigured, true)
        XCTAssertEqual(overrides.talkspeed, 60)
        XCTAssertEqual(overrides.enableGS, true)
    }

    func testIniSerializeRejectsInjectedLines() {
        var doc = ScummIniDocument()
        doc.setGlobal("shader", value: "x\n[evil]\nextrapath=/tmp")
        let reparsed = ScummIniDocument.parse(doc.serialize())
        XCTAssertNil(reparsed.sections["evil"])
    }

    func testOldMetadataStillDecodes() throws {
        let json = #"{"gamesDir":"/Games","perGame":{"a":{"isFavorite":true,"playtimeSeconds":5}}}"#
        let m = try JSONDecoder().decode(AppMetadataFile.self, from: Data(json.utf8))
        XCTAssertEqual(m.gamesDir, "/Games")
        XCTAssertEqual(m.perGame["a"]?.isFavorite, true)
        XCTAssertTrue(m.defaultSubtitles)
    }
}
