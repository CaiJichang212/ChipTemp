import XCTest
@testable import MacWatchApp

final class FirstRunGuideContextTests: XCTestCase {
    func testMac16_12IsRecognizedAsMacBookAirTargetModel() {
        let context = FirstRunGuideContext(
            modelIdentifier: "Mac16,12",
            chipName: "Apple M4",
            isAppleSilicon: true,
            isMacBookAir: FirstRunGuideContext.isMacBookAirModelIdentifier("Mac16,12")
        )

        XCTAssertTrue(context.isMacBookAir)
        XCTAssertTrue(context.isSupportedTargetMachine)
    }

    func testAppleSiliconMacBookAirModelIdentifiersAreRecognizedAcrossMSeries() {
        let identifiers = [
            "MacBookAir10,1",
            "Mac14,2",
            "Mac14,15",
            "Mac15,12",
            "Mac15,13",
            "Mac16,12",
            "Mac16,13",
            "Mac17,3",
            "Mac17,4",
        ]

        for identifier in identifiers {
            XCTAssertTrue(
                FirstRunGuideContext.isMacBookAirModelIdentifier(identifier),
                "\(identifier) should be treated as an MVP MacBook Air target"
            )
        }
    }

    func testLegacyMacBookAirIdentifierIsRecognizedByName() {
        XCTAssertTrue(FirstRunGuideContext.isMacBookAirModelIdentifier("MacBookAir10,1"))
    }

    func testNonAirIdentifierIsNotRecognizedAsMacBookAir() {
        XCTAssertFalse(FirstRunGuideContext.isMacBookAirModelIdentifier("Mac15,7"))
    }

    func testFriendlyModelNameMapsKnownIdentifiersAndFallsBackGracefully() {
        XCTAssertEqual(FirstRunGuideContext.friendlyModelName(for: "Mac16,12"), "MacBook Air 13\"")
        XCTAssertEqual(FirstRunGuideContext.friendlyModelName(for: "Mac16,13"), "MacBook Air 15\"")
        XCTAssertEqual(FirstRunGuideContext.friendlyModelName(for: "Mac16,1"), "MacBook Pro 14\"")
        XCTAssertEqual(FirstRunGuideContext.friendlyModelName(for: "Mac16,10"), "Mac mini")
        XCTAssertEqual(FirstRunGuideContext.friendlyModelName(for: "MacBookAir9,1"), "MacBook Air")
        XCTAssertEqual(FirstRunGuideContext.friendlyModelName(for: "Mac99,1"), "Mac99,1")
        XCTAssertNil(FirstRunGuideContext.friendlyModelName(for: nil))

        let context = FirstRunGuideContext(
            modelIdentifier: "Mac16,12",
            chipName: "Apple M4",
            isAppleSilicon: true,
            isMacBookAir: true
        )
        XCTAssertEqual(context.readableModelName, "MacBook Air 13\"")
        XCTAssertEqual(context.modelHelpText, "MacBook Air 13\" (Mac16,12)")
    }
}
