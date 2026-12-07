import XCTest
@testable import Scylla

final class JITVerdictTests: XCTestCase {
    private let debugged = Reading<CodeSigningFlags>.value([.valid, .getTaskAllow, .debugged])
    private let notDebugged = Reading<CodeSigningFlags>.value([.valid, .getTaskAllow])

    func testExecutedCodeIsVerified() {
        let verdict = JITVerdict.evaluate(
            codeSigning: debugged,
            writeThenExecute: .allowed,
            mapJIT: .denied(errno: EPERM),
            execution: .passed(expected: 0x1234)
        )
        XCTAssertEqual(verdict, .verified)
        XCTAssertTrue(verdict.isJITAvailable)
    }

    func testExecutableMemoryWithoutExecutionIsEnabled() {
        let verdict = JITVerdict.evaluate(
            codeSigning: debugged,
            writeThenExecute: .allowed,
            mapJIT: .denied(errno: EPERM),
            execution: .skipped(.blockedAfterInterruption)
        )
        XCTAssertEqual(verdict, .enabled)
        XCTAssertTrue(verdict.isJITAvailable)
    }

    func testDebuggedButMemoryDeniedIsRestricted() {
        let verdict = JITVerdict.evaluate(
            codeSigning: debugged,
            writeThenExecute: .denied(errno: EPERM),
            mapJIT: .denied(errno: EPERM),
            execution: .skipped(.noExecutableMemory)
        )
        XCTAssertEqual(verdict, .restricted)
        XCTAssertFalse(verdict.isJITAvailable)
    }

    func testNoDebuggerAndMemoryDeniedIsDisabled() {
        let verdict = JITVerdict.evaluate(
            codeSigning: notDebugged,
            writeThenExecute: .denied(errno: EPERM),
            mapJIT: .denied(errno: EPERM),
            execution: .skipped(.noExecutableMemory)
        )
        XCTAssertEqual(verdict, .disabled)
    }

    func testPracticalProofWinsOverMissingFlags() {
        // Flag illeggibili ma memoria eseguibile concessa ed esecuzione riuscita: JIT verificato.
        let verdict = JITVerdict.evaluate(
            codeSigning: .unavailable("test"),
            writeThenExecute: .allowed,
            mapJIT: .denied(errno: EPERM),
            execution: .passed(expected: 0x100)
        )
        XCTAssertEqual(verdict, .verified)
    }

    func testMapJITAloneCountsAsExecutableMemory() {
        let verdict = JITVerdict.evaluate(
            codeSigning: notDebugged,
            writeThenExecute: .denied(errno: EPERM),
            mapJIT: .allowed,
            execution: .skipped(.noExecutableMemory)
        )
        XCTAssertEqual(verdict, .enabled)
    }

    func testWrongReturnValueIsNeverReportedAsActive() {
        let verdict = JITVerdict.evaluate(
            codeSigning: debugged,
            writeThenExecute: .allowed,
            mapJIT: .denied(errno: EPERM),
            execution: .mismatch(expected: 0x100, returned: 0x200)
        )
        XCTAssertEqual(verdict, .undetermined)
    }

    func testAllocationFailureWithoutFlagsIsUndetermined() {
        let verdict = JITVerdict.evaluate(
            codeSigning: .unavailable("test"),
            writeThenExecute: .allocationFailed(errno: ENOMEM),
            mapJIT: .denied(errno: EPERM),
            execution: .skipped(.noExecutableMemory)
        )
        XCTAssertEqual(verdict, .undetermined)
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

final class GeneratedCodeTests: XCTestCase {
    func testARM64EncodingIsMovzAndRet() {
        // MOVZ W0, #0x2A = 0x52800540 ; RET = 0xD65F03C0 (little-endian)
        XCTAssertEqual(GeneratedCode.arm64Bytes(returning: 0x2A), [0x40, 0x05, 0x80, 0x52, 0xC0, 0x03, 0x5F, 0xD6])
        // MOVZ W0, #0x7FFF = 0x528FFFE0
        XCTAssertEqual(GeneratedCode.arm64Bytes(returning: 0x7FFF), [0xE0, 0xFF, 0x8F, 0x52, 0xC0, 0x03, 0x5F, 0xD6])
    }

    func testX86EncodingIsMovEaxAndRet() {
        XCTAssertEqual(GeneratedCode.x86_64Bytes(returning: 0x1234), [0xB8, 0x34, 0x12, 0x00, 0x00, 0xC3])
    }

    func testLengthCoversEveryEncoding() {
        XCTAssertGreaterThanOrEqual(GeneratedCode.length, GeneratedCode.arm64Bytes(returning: 1).count)
        XCTAssertGreaterThanOrEqual(GeneratedCode.length, GeneratedCode.x86_64Bytes(returning: 1).count)
    }
}

final class JITDetectorLiveTests: XCTestCase {
    func testLiveSnapshotIsInternallyConsistent() {
        let snapshot = JITDetector.snapshot(policy: .run)

        XCTAssertGreaterThan(snapshot.environment.pageSize, 0)
        XCTAssertEqual(snapshot.environment.processID, getpid())
        if case .unavailable(let reason) = snapshot.codeSigning {
            XCTFail("csops dovrebbe essere leggibile: \(reason)")
        }
        // L'esecuzione può riuscire solo se il sistema ha concesso la memoria eseguibile.
        if snapshot.execution.hasPassed {
            XCTAssertTrue(snapshot.writeThenExecute.isAllowed)
        }
        if !snapshot.writeThenExecute.isAllowed {
            XCTAssertEqual(snapshot.execution, .skipped(.noExecutableMemory))
        }
        // La sentinella non deve mai sopravvivere a una prova conclusa.
        XCTAssertFalse(FileManager.default.fileExists(atPath: ExecutionSentinel.url.path(percentEncoded: false)))
    }

    func testReusedExecutionIsNotRunAgain() {
        let previous = ExecutionProbe.passed(expected: 0x4242)
        let snapshot = JITDetector.snapshot(policy: .reuse(previous))
        if snapshot.writeThenExecute.isAllowed {
            XCTAssertEqual(snapshot.execution, previous)
        }
    }

    func testBlockedPolicyNeverExecutes() {
        let snapshot = JITDetector.snapshot(policy: .blocked)
        XCTAssertFalse(snapshot.execution.hasPassed)
    }

    func testLeftoverSentinelFromAnotherProcessIsDetectedOnce() throws {
        let url = ExecutionSentinel.url
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("999999".utf8).write(to: url, options: .atomic)

        XCTAssertTrue(ExecutionSentinel.consumeLeftover())
        XCTAssertFalse(ExecutionSentinel.consumeLeftover(), "La sentinella va rimossa alla prima lettura")
    }

    func testReportMentionsVerdictAndEveryProbe() {
        let snapshot = JITDetector.snapshot(policy: .blocked)
        let report = JITText.report(for: snapshot, revealDate: nil)
        XCTAssertTrue(report.contains(snapshot.verdict.title))
        for label in ["CS_DEBUGGED", "P_TRACED", "get-task-allow", "dynamic-codesigning", "mprotect", "MAP_JIT", "Esecuzione"] {
            XCTAssertTrue(report.contains(label), "Manca \(label) nel rapporto")
        }
    }
}
