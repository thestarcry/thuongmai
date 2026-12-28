import XCTest

final class RunnerTests: XCTestCase {
  func testTripConfiguration() {
    let info = Bundle.main.infoDictionary ?? [:]
    XCTAssertEqual(info["CFBundleDisplayName"] as? String, "ABC Trips")
    XCTAssertEqual(info["FlutterDeepLinkingEnabled"] as? Bool, false)
    XCTAssertNotNil(info["NSLocationWhenInUseUsageDescription"])
    XCTAssertTrue((info["UIBackgroundModes"] as? [String])?.contains("remote-notification") == true)
  }
}
