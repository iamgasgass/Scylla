import XCTest
@testable import Scylla

final class EntitlementCatalogTests: XCTestCase {
    func testCatalogContainsUniqueKeys() {
        let keys = EntitlementCatalog.definitions.map(\.key)
        XCTAssertEqual(keys.count, Set(keys).count, "Il catalogo non deve ripetere chiavi.")
    }

    func testEveryDefinitionHasTitleAndExplanation() {
        for definition in EntitlementCatalog.definitions {
            XCTAssertFalse(definition.key.isEmpty)
            XCTAssertFalse(definition.title.isEmpty)
            XCTAssertFalse(definition.explanation.isEmpty)
        }
    }

    func testCatalogIsBroadEnoughToBeUseful() {
        XCTAssertGreaterThanOrEqual(EntitlementCatalog.definitions.count, 50)
    }

    func testIncreasedMemoryLimitEntitlementIsCataloguedAsBoolean() {
        let key = "com.apple.developer.kernel.increased-memory-limit"
        let definition = EntitlementCatalog.definitions.first { $0.key == key }

        XCTAssertNotNil(definition, "Scylla deve visualizzare l'entitlement increased-memory-limit.")
        XCTAssertEqual(definition?.kind, .boolean)
    }
}
