import Foundation

/// Attivazione del JIT tramite StikDebug, lo stesso meccanismo usato dalle app che sfruttano
/// il JIT (ad esempio Husk).
///
/// Su iOS un'app non può accendere il JIT da sola: serve un debugger che si colleghi al
/// processo, così il kernel lo segna `CS_DEBUGGED`. StikDebug fa da debugger direttamente sul
/// dispositivo (con file di abbinamento e VPN locale già configurati) e accetta richieste da
/// altre app tramite il proprio URL scheme:
///
///     stikdebug://enable-jit?bundle-id=<bundle>&pid=<pid>
///
/// Se è presente `pid`, StikDebug si collega a quel processo già in esecuzione (ha la
/// precedenza su `bundle-id`): Scylla resta aperta, nessun riavvio. Al ritorno nell'app il
/// rilevamento automatico vede `CS_DEBUGGED` e lo segnala.
enum JITActivation {
    /// Schema registrato da StikDebug (`CFBundleURLSchemes`).
    static let scheme = "stikdebug"
    /// Azione di StikDebug che collega il debugger e attiva il JIT.
    static let enableJITHost = "enable-jit"
    /// Pagina del progetto StikDebug, per chi non lo ha ancora installato.
    static let projectURL = URL(string: "https://github.com/StikDebug/StikDebug")!

    /// URL che chiede a StikDebug di attivare il JIT per il processo indicato.
    static func requestURL(bundleID: String, processID: Int32) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = enableJITHost
        components.queryItems = [
            URLQueryItem(name: "bundle-id", value: bundleID),
            URLQueryItem(name: "pid", value: String(processID)),
        ]
        return components.url
    }

    /// Richiesta per questo processo, con l'identificatore e il PID correnti.
    static func requestURLForCurrentProcess() -> URL? {
        guard let bundleID = Bundle.main.bundleIdentifier else { return nil }
        return requestURL(bundleID: bundleID, processID: ProcessInfo.processInfo.processIdentifier)
    }
}
