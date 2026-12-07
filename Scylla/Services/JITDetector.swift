import AppEntitlements
import Darwin
import Foundation

/// Rileva se il JIT è disponibile per il processo corrente.
///
/// Combina indizi e prove pratiche, dal più economico al più diretto:
/// 1. flag di firma del kernel (`csops`): `CS_DEBUGGED` indica che un debugger si è collegato;
/// 2. debugger collegato in questo momento (`sysctl`, `P_TRACED`);
/// 3. entitlement `get-task-allow` e `dynamic-codesigning` nella firma;
/// 4. una pagina scritta e poi resa eseguibile con `mprotect` (la prova decisiva);
/// 5. una pagina `MAP_JIT` scrivibile ed eseguibile;
/// 6. l'esecuzione di una funzione nativa generata a runtime che restituisce un valore casuale.
///
/// Tutte le funzioni sono sincrone, prive di stato e sicure da qualsiasi thread.
enum JITDetector {
    private typealias CSOpsFunction = @convention(c) (pid_t, UInt32, UnsafeMutableRawPointer?, Int) -> Int32
    private typealias CacheFlushFunction = @convention(c) (UnsafeMutableRawPointer?, Int) -> Void
    private typealias GeneratedFunction = @convention(c) () -> Int32

    /// `RTLD_DEFAULT` di `<dlfcn.h>` (`(void *)-2`): cerca il simbolo in tutte le immagini caricate.
    private static var defaultHandle: UnsafeMutableRawPointer? { UnsafeMutableRawPointer(bitPattern: -2) }
    /// `MAP_FAILED` di `<sys/mman.h>` (`(void *)-1`).
    private static var mapFailed: UnsafeMutableRawPointer? { UnsafeMutableRawPointer(bitPattern: -1) }
    /// `CS_OPS_STATUS` di `<sys/codesign.h>`.
    private static let csOpsStatus: UInt32 = 0
    /// `P_TRACED` di `<sys/proc.h>`.
    private static let processTracedFlag: Int32 = 0x0000_0800
    /// `MAP_JIT` di `<sys/mman.h>`.
    private static let mapJITFlag: Int32 = 0x0800

    // MARK: Scansione completa

    static func snapshot(policy: ExecutionPolicy) -> JITSnapshot {
        let codeSigning = readCodeSigningFlags()
        let debuggerAttached = readDebuggerAttached()
        let getTaskAllow = readBooleanEntitlement("get-task-allow")
        let dynamicCodeSigning = readBooleanEntitlement("dynamic-codesigning")
        let mapJIT = probeMapJIT()
        let (writeThenExecute, execution) = probeWriteThenExecute(policy: policy)

        return JITSnapshot(
            date: Date(),
            environment: environment(),
            codeSigning: codeSigning,
            debuggerAttached: debuggerAttached,
            getTaskAllow: getTaskAllow,
            dynamicCodeSigning: dynamicCodeSigning,
            writeThenExecute: writeThenExecute,
            mapJIT: mapJIT,
            execution: execution
        )
    }

    // MARK: Indizi

    /// Flag di firma del processo tramite `csops(getpid(), CS_OPS_STATUS, ...)`.
    /// Il simbolo viene risolto a runtime: se mancasse, la lettura risulta non disponibile
    /// invece di impedire l'avvio dell'app.
    static func readCodeSigningFlags() -> Reading<CodeSigningFlags> {
        guard let symbol = dlsym(defaultHandle, "csops") else {
            return .unavailable("simbolo csops non trovato")
        }
        let csops = unsafeBitCast(symbol, to: CSOpsFunction.self)
        var flags: UInt32 = 0
        let result = withUnsafeMutableBytes(of: &flags) { buffer in
            csops(getpid(), csOpsStatus, buffer.baseAddress, buffer.count)
        }
        guard result == 0 else {
            return .unavailable("csops: \(JITText.errnoDescription(errno))")
        }
        return .value(CodeSigningFlags(rawValue: flags))
    }

    /// `true` se un debugger è collegato in questo momento. Dopo l'attivazione del JIT molti
    /// strumenti si scollegano: `CS_DEBUGGED` resta, `P_TRACED` no.
    static func readDebuggerAttached() -> Reading<Bool> {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        let mibCount = u_int(mib.count)
        let result = sysctl(&mib, mibCount, &info, &size, nil, 0)
        guard result == 0 else {
            return .unavailable("sysctl: \(JITText.errnoDescription(errno))")
        }
        guard size >= MemoryLayout<kinfo_proc>.size else {
            return .unavailable("sysctl: risposta incompleta")
        }
        return .value((info.kp_proc.p_flag & processTracedFlag) != 0)
    }

    /// Valore booleano di un entitlement nella firma; una chiave assente vale `false`.
    static func readBooleanEntitlement(_ key: String) -> Reading<Bool> {
        do {
            let value: Bool? = try AppEntitlements.getValue(for: key)
            return .value(value ?? false)
        } catch {
            return .unavailable(error.localizedDescription)
        }
    }

    // MARK: Prove pratiche

    /// Chiede una pagina `MAP_JIT` leggibile, scrivibile ed eseguibile. Senza l'entitlement
    /// `dynamic-codesigning` il sistema normalmente la rifiuta: l'esito è informativo.
    static func probeMapJIT() -> MemoryProbe {
        let size = pageSize
        let region = mmap(nil, size, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_PRIVATE | MAP_ANON | mapJITFlag, -1, 0)
        guard let region, region != mapFailed else {
            return .denied(errno: errno)
        }
        _ = munmap(region, size)
        return .allowed
    }

    /// Prova decisiva: scrive una funzione nativa in una pagina anonima, chiede al kernel di
    /// renderla eseguibile (W^X: prima RW, poi RX) e, se la policy lo permette, la esegue.
    ///
    /// L'esecuzione avviene solo dopo che il kernel ha concesso la protezione eseguibile.
    /// Prima di eseguire viene scritto un file sentinella: se l'app venisse terminata durante
    /// l'esecuzione, al prossimo avvio la prova viene sospesa invece di ripetersi.
    static func probeWriteThenExecute(policy: ExecutionPolicy) -> (MemoryProbe, ExecutionProbe) {
        let size = pageSize
        let region = mmap(nil, size, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0)
        guard let region, region != mapFailed else {
            return (.allocationFailed(errno: errno), .skipped(.noExecutableMemory))
        }
        defer { _ = munmap(region, size) }

        let expected = Int32.random(in: 0x100...0x7FFF)
        let codeWritten = GeneratedCode.write(returning: expected, to: region)

        guard mprotect(region, size, PROT_READ | PROT_EXEC) == 0 else {
            return (.denied(errno: errno), .skipped(.noExecutableMemory))
        }

        switch policy {
        case .reuse(let previous):
            return (.allowed, previous)
        case .blocked:
            return (.allowed, .skipped(.blockedAfterInterruption))
        case .run:
            break
        }

        guard codeWritten else {
            return (.allowed, .skipped(.unsupportedArchitecture))
        }
        guard let flushSymbol = dlsym(defaultHandle, "sys_icache_invalidate") else {
            return (.allowed, .skipped(.missingCacheFlush))
        }
        // Le istruzioni appena scritte passano dalla cache dati: va sincronizzata la cache
        // istruzioni prima di eseguirle.
        let flushInstructionCache = unsafeBitCast(flushSymbol, to: CacheFlushFunction.self)
        flushInstructionCache(region, GeneratedCode.length)

        guard ExecutionSentinel.arm() else {
            return (.allowed, .skipped(.sentinelUnavailable))
        }
        let function = unsafeBitCast(region, to: GeneratedFunction.self)
        let returned = function()
        ExecutionSentinel.disarm()

        if returned == expected {
            return (.allowed, .passed(expected: expected))
        }
        return (.allowed, .mismatch(expected: expected, returned: returned))
    }

    // MARK: Ambiente

    static func environment() -> JITEnvironment {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let systemVersion = "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"

        #if targetEnvironment(simulator)
        let isSimulator = true
        let machine = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? hardwareMachine()
        #else
        let isSimulator = false
        let machine = hardwareMachine()
        #endif

        #if arch(arm64)
        let architecture = "arm64"
        #elseif arch(x86_64)
        let architecture = "x86_64"
        #else
        let architecture = "sconosciuta"
        #endif

        return JITEnvironment(
            isSimulator: isSimulator,
            machine: machine,
            systemVersion: systemVersion,
            architecture: architecture,
            pageSize: pageSize,
            processID: getpid()
        )
    }

    private static var pageSize: Int { Int(getpagesize()) }

    private static func hardwareMachine() -> String {
        var systemInfo = utsname()
        guard uname(&systemInfo) == 0 else { return "sconosciuto" }
        return withUnsafeBytes(of: &systemInfo.machine) { buffer in
            String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}

// MARK: - Codice generato

/// Funzione nativa minima `int32_t f(void) { return value; }` scritta byte per byte.
enum GeneratedCode {
    /// Byte occupati dalla funzione più lunga (x86_64: 6 byte; arm64: 8 byte).
    static let length = 8

    /// Scrive la funzione in `region`; `false` se l'architettura non è supportata.
    /// `value` deve stare in 16 bit senza segno (arm64 usa `MOVZ`).
    @discardableResult
    static func write(returning value: Int32, to region: UnsafeMutableRawPointer) -> Bool {
        guard let bytes = bytes(returning: value) else { return false }
        bytes.withUnsafeBytes { buffer in
            region.copyMemory(from: buffer.baseAddress!, byteCount: buffer.count)
        }
        return true
    }

    /// Codifica macchina della funzione per l'architettura corrente.
    static func bytes(returning value: Int32) -> [UInt8]? {
        precondition((0...0xFFFF).contains(value), "Il valore deve stare in 16 bit")
        #if arch(arm64)
        return arm64Bytes(returning: value)
        #elseif arch(x86_64)
        return x86_64Bytes(returning: value)
        #else
        return nil
        #endif
    }

    /// `MOVZ W0, #value` + `RET` (little-endian).
    static func arm64Bytes(returning value: Int32) -> [UInt8] {
        let movz: UInt32 = 0x5280_0000 | (UInt32(value & 0xFFFF) << 5)
        let ret: UInt32 = 0xD65F_03C0
        return littleEndianBytes(movz) + littleEndianBytes(ret)
    }

    /// `MOV EAX, value` + `RET`.
    static func x86_64Bytes(returning value: Int32) -> [UInt8] {
        [0xB8] + littleEndianBytes(UInt32(bitPattern: value)) + [0xC3]
    }

    private static func littleEndianBytes(_ word: UInt32) -> [UInt8] {
        (0..<4).map { UInt8(truncatingIfNeeded: word >> (8 * $0)) }
    }
}

// MARK: - Sentinella della prova di esecuzione

/// File scritto subito prima di eseguire il codice generato e rimosso subito dopo.
/// Se all'avvio esiste ancora, l'esecuzione precedente non è terminata (l'app è stata chiusa
/// dal sistema): la prova viene sospesa per non ripetere un'esecuzione pericolosa.
enum ExecutionSentinel {
    static var url: URL {
        URL.applicationSupportDirectory
            .appending(path: "Scylla", directoryHint: .isDirectory)
            .appending(path: "jit-execution-probe.inflight", directoryHint: .notDirectory)
    }

    /// Scrive la sentinella in modo sincrono e atomico; `false` se non è stato possibile.
    static func arm() -> Bool {
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data("\(getpid())".utf8).write(to: url, options: [.atomic])
            return true
        } catch {
            return false
        }
    }

    static func disarm() {
        try? FileManager.default.removeItem(at: url)
    }

    /// `true` se una sentinella di un processo precedente era rimasta; in ogni caso la rimuove.
    static func consumeLeftover() -> Bool {
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else {
            return false
        }
        let owner = (try? String(contentsOf: url, encoding: .utf8)).flatMap { Int32($0) }
        disarm()
        return owner != getpid()
    }
}
