import XCTest
@testable import steganography

class RunnerTests: XCTestCase {
  func testPluginInitializes() {
    let plugin = SteganographyPlugin()
    XCTAssertNotNil(plugin)
  }
}
