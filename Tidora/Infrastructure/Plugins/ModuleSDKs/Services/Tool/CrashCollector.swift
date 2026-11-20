//
//  CrashCollector.swift
//  Tidora
//
//  Swift port of KFCrashManager: persists native crash stacks under Caches and
//  hands them to ToolModule.installCrash (type 1 collect, type 2 upload).
//

import Foundation

final class CrashCollector {
    static let shared = CrashCollector()

    private enum CrashKind: String {
        case signal = "singal"
        case exception
        case uni
    }

    private enum TransferType: Int {
        case collect = 1
        case upload = 2
    }

    private static let folderName = "HWCrashes"
    private static let watchedSignals: [Int32] = [SIGHUP, SIGINT, SIGQUIT, SIGABRT, SIGILL, SIGSEGV, SIGFPE, SIGBUS, SIGPIPE]
    private static var previousSignalHandlers: [Int32: sig_t] = [:]
    private static var previousExceptionHandler: (@convention(c) (NSException) -> Void)?
    private static var didInstall = false

    var callback: (([String: Any]) -> Void)?

    private init() {}

    static var directory: String {
        let caches = NSSearchPathForDirectoriesInDomains(.cachesDirectory, .userDomainMask, true).first ?? NSTemporaryDirectory()
        return (caches as NSString).appendingPathComponent(folderName)
    }

    /// Previous handlers (e.g. Bugly) are restored and re-raised so other reporters still receive the crash.
    static func installHandlers() {
        guard !didInstall else { return }
        didInstall = true

        for sig in watchedSignals {
            if let previous = signal(sig, { signalNumber in
                CrashCollector.handleSignal(signalNumber)
            }) {
                previousSignalHandlers[sig] = previous
            }
        }

        previousExceptionHandler = NSGetUncaughtExceptionHandler()
        NSSetUncaughtExceptionHandler { exception in
            CrashCollector.handleException(exception)
        }
    }

    private static func handleSignal(_ signalNumber: Int32) {
        let stack = "Stack:\n" + Thread.callStackSymbols.joined(separator: "\n")
        shared.save(stack, kind: .signal)
        shared.notifyCollected(stack)

        signal(signalNumber, previousSignalHandlers[signalNumber] ?? SIG_DFL)
        raise(signalNumber)
    }

    private static func handleException(_ exception: NSException) {
        let info = "Exception reason: \(exception.reason ?? "")\nException name: \(exception.name.rawValue)\nException stack: \(exception.callStackSymbols)"
        shared.save(info, kind: .exception)
        shared.notifyCollected(info)
        previousExceptionHandler?(exception)
    }

    func checkShouldUploadCrashes() {
        let manager = FileManager.default
        let directory = Self.directory
        guard let names = try? manager.contentsOfDirectory(atPath: directory), !names.isEmpty else { return }

        var contents: [String] = []
        for (index, name) in names.enumerated() {
            let path = (directory as NSString).appendingPathComponent(name)
            if index < 5 {
                if let content = try? String(contentsOfFile: path, encoding: .utf8), !content.isEmpty {
                    contents.append(content)
                }
            } else {
                try? manager.removeItem(atPath: path)
            }
        }

        let joined = contents.joined(separator: "|")
        guard !joined.isEmpty, let callback else { return }
        callback(["stack": joined, "type": TransferType.upload.rawValue])
    }

    func saveUniInfo(_ options: NSDictionary?) {
        guard let options,
              let data = try? JSONSerialization.data(withJSONObject: options),
              let text = String(data: data, encoding: .utf8) else {
            return
        }
        save(text, kind: .uni)
    }

    func deleteAllCrashFiles() {
        let manager = FileManager.default
        let directory = Self.directory
        guard let names = try? manager.contentsOfDirectory(atPath: directory) else { return }
        for name in names {
            try? manager.removeItem(atPath: (directory as NSString).appendingPathComponent(name))
        }
    }

    func deleteCrashFile(atPath path: String) {
        guard !path.isEmpty, FileManager.default.fileExists(atPath: path) else { return }
        try? FileManager.default.removeItem(atPath: path)
    }

    // MARK: - Test crashes (KFCrashManager testSingalCrash / testOCExceptionCrash)

    static func testSignalCrash() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            raise(SIGSEGV)
        }
    }

    static func testExceptionCrash() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            NSException(name: .rangeException, reason: "index 5 beyond bounds [0 .. 2]", userInfo: nil).raise()
        }
    }

    private func notifyCollected(_ stack: String) {
        callback?(["stack": stack, "type": TransferType.collect.rawValue])
    }

    private func save(_ text: String, kind: CrashKind) {
        let manager = FileManager.default
        let directory = Self.directory
        if !manager.fileExists(atPath: directory) {
            try? manager.createDirectory(atPath: directory, withIntermediateDirectories: true)
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-M-d-HH-mm"
        let path = (directory as NSString).appendingPathComponent("\(kind.rawValue)-error-\(formatter.string(from: Date())).log")
        try? text.write(toFile: path, atomically: true, encoding: .utf8)
    }
}
