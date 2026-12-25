import XCTest
@testable import mSCUMMCore

final class GameVariantsTests: XCTestCase {
    func testOneEntryPerGameAndFolder() {
        let out = """
        GameID Description Language Platform Path
        ------------------------------ ---------------------------------------------------------- ----
        sci:gk1cd                      Gabriel Knight (CD/DOS/French)                             /g/gk
        sci:gk1cd                      Gabriel Knight (CD/Windows/French)                         /g/gk
        bladerunner:bladerunner-final  Blade Runner (Windows/French)                              /g/br
        bladerunner:bladerunner        Blade Runner (Windows/French)                              /g/br
        scumm:monkey                   Monkey Island (CD/DOS/French)                              /g/pack
        scumm:monkey2                  Monkey Island 2 (DOS/French)                               /g/pack
        """
        let found = GameDetector.parseDetectOutput(out)
        XCTAssertEqual(found.map(\.gameID), ["gk1cd", "bladerunner", "monkey", "monkey2"])
        XCTAssertEqual(found.first?.platform, "windows")
    }
}
