// SPDX-License-Identifier: Apache-2.0
// THROWAWAY SPIKE (portview-w3-probe): never merged.
import XCTest

/// Sends real key events to each capture arrangement in the simulator. It asserts only that the
/// app survives; the log it leaves behind is read afterwards to see what each source recorded.
final class KeyDeliveryUITests: XCTestCase {
    func testKeysReachEveryArrangement() {
        for step in ["PV-K02", "PV-K13", "PV-K14", "PV-K15", "PV-K16", "PV-K17", "PV-K18"] {
            let app = XCUIApplication()
            app.launchArguments = ["-jumpTo", step]
            app.launch()
            XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 10), step)
            app.typeKey("k", modifierFlags: [])
            app.typeKey("K", modifierFlags: .shift)
            app.typeKey(.return, modifierFlags: [])
            app.typeKey(.delete, modifierFlags: [])
            app.typeKey(.tab, modifierFlags: [])
            app.typeKey(.escape, modifierFlags: [])
            app.typeKey(.leftArrow, modifierFlags: [])
            app.typeKey(.leftArrow, modifierFlags: .option)
            app.typeKey("c", modifierFlags: .command)
            app.typeKey("z", modifierFlags: .command)
            app.typeKey("e", modifierFlags: .option)
            app.typeKey("e", modifierFlags: [])
            app.buttons.element(boundBy: 0).tap()
            app.typeKey("n", modifierFlags: .command)
            Thread.sleep(forTimeInterval: 1)
            XCTAssertEqual(app.state, .runningForeground, step)
            app.terminate()
        }
    }
}
