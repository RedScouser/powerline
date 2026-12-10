import Foundation
import Testing
@testable import Powerline

struct UpdateCheckerVersionTests {
    @Test func comparesNumerically() {
        #expect(UpdateChecker.isNewer("v1.0.5", than: "1.0.4"))
        #expect(UpdateChecker.isNewer("1.0.10", than: "1.0.9"))
        #expect(UpdateChecker.isNewer("2.0", than: "1.9.9"))
        #expect(!UpdateChecker.isNewer("v1.0.4", than: "1.0.4"))
        #expect(!UpdateChecker.isNewer("1.0", than: "1.0.0"))
        #expect(!UpdateChecker.isNewer("1.0.3", than: "1.0.4"))
    }
}
