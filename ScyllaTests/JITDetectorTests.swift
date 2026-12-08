import XCTest
@testable import Scylla

final class JITVerdictTests: XCTestCase {
    private func verdict(_ flags: CodeSigningFlags, getTaskAllow: Reading<Bool> = .value(true)) -> JITVerdict {
        JITVerdict.evaluate(codeSigning: .value(flags), getTaskAllow: getTaskAllow)
    }

    func testDebuggedProcessIsActive() {
        XCTAssertEqual(verdict([.valid, .getTaskAllow, .debugged]), .active)
        XCTAssertTrue(JITVerdict.active.isJITAvailable)
        XCTAssertFalse(JITVerdict.active.canRequestActivation)
    }

    func testDebuggedWinsEvenWithoutEntitlementReading() {
        XCTAssertEqual(verdict([.valid, .debugged], getTaskAllow: .unavailable("errore")), .active)
    }

    func testNotDebuggedWithGetTaskAllowIsReady() {
        XCTAssertEqual(verdict([.valid, .getTaskAllow]), .ready)
        XCTAssertFalse(JITVerdict.ready.isJITAvailable)
        XCTAssertTrue(JITVerdict.ready.canRequestActivation)
    }

    func testNotDebuggedWithoutGetTaskAllowIsUnavailable() {
        XCTAssertEqual(verdict([.valid], getTaskAllow: .value(false)), .unavailable)
        XCTAssertFalse(JITVerdict.unavailable.canRequestActivation)
    }

    func testKernelFlagIsUsedWhenEntitlementIsUnreadable() {
        XCTAssertEqual(verdict([.valid, .getTaskAllow], getTaskAllow: .unavailable("errore")), .ready)
        XCTAssertEqual(verdict([.valid], getTaskAllow: .unavailable("errore")), .unavailable)
    }

    func testUnreadableFlagsAreUndetermined() {
        let result = JITVerdict.evaluate(codeSigning: .unavailable("csops"), getTaskAllow: .value(true))
        XCTAssertEqual(result, .undetermined)
        XCTAssertTrue(result.canRequestActivation)
    }
}

final class CodeSigningFlagsTests: XCTestCase {
    func testKnownFlagValuesMatchXNU() {
        XCTAssertEqual(CodeSigningFlags.valid.rawValue, 0x0000_0001)
        XCTAssertEqual(CodeSigningFlags.getTaskAllow.rawValue, 0x0000_0004)
        XCTAssertEqual(CodeSigningFlags.runtime.rawValue, 0x0001_0000)
        XCTAssertEqual(CodeSigningFlags.platformBinary.rawValue, 0x0400_0000)
        XCTAssertEqual(CodeSigningFlags.debugged.rawValue, 0x1000_0000)
    }

    func testCatalogHasUniqueSingleBitFlags() {
        let values = CodeSigningFlagInfo.all.map(\.flag.rawValue)
        XCTAssertEqual(values.count, Set(values).count)
        for value in values {
            XCTAssertEqual(value.nonzeroBitCount, 1, "Ogni flag deve occupare un solo bit")
        }
    }

    func testDecodingActiveAndUnknownFlags() {
        let flags = CodeSigningFlags(rawValue: 0x1000_0005 | 0x0000_0040)
        XCTAssertEqual(flags.activeFlags.map(\.name), ["CS_VALID", "CS_GET_TASK_ALLOW", "CS_DEBUGGED"])
        XCTAssertEqual(flags.unknownBits, 0x0000_0040)
        XCTAssertEqual(flags.hexDescription, "0x10000045")
    }

    func testJITRelevantFlagsAreDebuggedAndGetTaskAllow() {
        let relevant = Set(CodeSigningFlagInfo.all.filter(\.isJITRelevant).map(\.name))
        XCTAssertEqual(relevant, ["CS_DEBUGGED", "CS_GET_TASK_ALLOW"])
    }
}

final class JITActivationTests: XCTestCase {
    /// Il formato deve coincidere con quello letto da StikDebug in `handleExternalURL`:
    /// host `enable-jit`, parametri `bundle-id` e `pid`.
    func testRequestURLMatchesStikDebugFormat() throws {
        let url = try XCTUnwrap(JITActivation.requestURL(bundleID: "com.iamgasgass.scylla", processID: 4321))
        XCTAssertEqual(url.absoluteString, "stikdebug://enable-jit?bundle-id=com.iamgasgass.scylla&pid=4321")

        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.scheme, "stikdebug")
        XCTAssertEqual(url.host()?.lowercased(), "enable-jit")
        let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) })
        XCTAssertEqual(items["bundle-id"], "com.iamgasgass.scylla")
        XCTAssertEqual(items["pid"], "4321")
    }

    func testCurrentProcessRequestUsesOwnPID() throws {
        let url = try XCTUnwrap(JITActivation.requestURLForCurrentProcess())
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let pid = components.queryItems?.first { $0.name == "pid" }?.value
        XCTAssertEqual(pid, String(ProcessInfo.processInfo.processIdentifier))
    }
}

final class JITDetectorLiveTests: XCTestCase {
    func testLiveSnapshotIsReadable() {
        let snapshot = JITDetector.snapshot()
        XCTAssertGreaterThan(snapshot.environment.pageSize, 0)
        XCTAssertEqual(snapshot.environment.processID, getpid())
        if case .unavailable(let reason) = snapshot.codeSigning {
            XCTFail("csops dovrebbe essere leggibile: \(reason)")
        }
        XCTAssertNotEqual(snapshot.verdict, .undetermined)
    }

    /// Un controllo legge soltanto: ripeterlo non cambia nulla nel processo.
    func testRepeatedChecksHaveNoSideEffects() {
        let first = JITDetector.snapshot()
        for _ in 0..<20 {
            let next = JITDetector.snapshot()
            XCTAssertEqual(next.codeSigning, first.codeSigning)
            XCTAssertEqual(next.verdict, first.verdict)
        }
    }

    func testReportMentionsVerdictAndEveryCheck() {
        let snapshot = JITDetector.snapshot()
        let report = JITText.report(for: snapshot, revealDate: nil)
        XCTAssertTrue(report.contains(snapshot.verdict.title))
        for label in ["CS_DEBUGGED", "P_TRACED", "get-task-allow", "dynamic-codesigning"] {
            XCTAssertTrue(report.contains(label), "Manca \(label) nel rapporto")
        }
    }
}
