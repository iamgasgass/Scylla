import AppEntitlements
import Darwin
import Foundation

/// Legge lo stato del JIT del processo corrente senza eseguire codice.
///
/// 1. flag di firma del kernel (`csops`): `CS_DEBUGGED` indica che un debugger si è collegato
///    e quindi che il JIT è attivo;
/// 2. debugger collegato in questo momento (`sysctl`, `P_TRACED`);
/// 3. entitlement `get-task-allow` (necessario per attivare il JIT) e `dynamic-codesigning`.
///
/// Nessuna lettura alloca memoria eseguibile né esegue codice generato: un controllo così
/// non può far terminare l'app. Tutte le funzioni sono sincrone e sicure da qualsiasi thread.
enum JITDetector {
    private typealias CSOpsFunction = @convention(c) (pid_t, UInt32, UnsafeMutableRawPointer?, Int) -> Int32

    /// `RTLD_DEFAULT` di `<dlfcn.h>` (`(void *)-2`): cerca il simbolo in tutte le immagini caricate.
    private static var defaultHandle: UnsafeMutableRawPointer? { UnsafeMutableRawPointer(bitPattern: -2) }
    /// `CS_OPS_STATUS` di `<sys/codesign.h>`.
    private static let csOpsStatus: UInt32 = 0
    /// `P_TRACED` di `<sys/proc.h>`.
    private static let processTracedFlag: Int32 = 0x0000_0800

    // MARK: Controllo completo

    static func snapshot() -> JITSnapshot {
        JITSnapshot(
            date: Date(),
            environment: environment(),
            codeSigning: readCodeSigningFlags(),
            debuggerAttached: readDebuggerAttached(),
            getTaskAllow: readBooleanEntitlement("get-task-allow"),
            dynamicCodeSigning: readBooleanEntitlement("dynamic-codesigning")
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
