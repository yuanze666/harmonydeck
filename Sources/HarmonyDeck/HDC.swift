import Foundation

struct HDCResult {
    let code: Int32
    let out: String
    let err: String
    let seconds: TimeInterval

    var combined: String {
        [out, err]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
}

enum HDCError: LocalizedError {
    case hdcNotFound
    case launch(String)
    case timeout(String, TimeInterval)
    case commandFailed(String, Int32, String)
    case remote(String, String)

    var errorDescription: String? {
        switch self {
        case .hdcNotFound:
            return "未找到 hdc。请安装 DevEco Studio，或手动选择 hdc 可执行文件。"
        case .launch(let detail):
            return "无法启动 hdc：\(detail)"
        case .timeout(let command, let seconds):
            return "命令超时（\(Int(seconds))s）：\(command)"
        case .commandFailed(let command, let code, let message):
            return "hdc 执行失败（\(code)）：\(command)\n\(message)"
        case .remote(let command, let message):
            return "设备执行失败：\(command)\n\(message)"
        }
    }
}

private final class AtomicFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var flag = false

    func set() {
        lock.lock()
        flag = true
        lock.unlock()
    }

    /// Returns true exactly once.
    func setIfUnset() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if flag { return false }
        flag = true
        return true
    }

    var value: Bool {
        lock.lock()
        defer { lock.unlock() }
        return flag
    }
}

private final class ProcessHandle: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var cancelRequested = false

    func attach(_ process: Process) {
        lock.lock()
        self.process = process
        let shouldCancel = cancelRequested
        lock.unlock()
        if shouldCancel { process.terminate() }
    }

    func cancel() {
        lock.lock()
        cancelRequested = true
        let process = self.process
        lock.unlock()
        process?.terminate()
    }
}

/// Runs a subprocess without using pipes (which can block when the child keeps
/// inherited descriptors open). Output is collected through temporary files.
func runProcess(executable: URL, arguments: [String], timeout: TimeInterval) async throws -> HDCResult {
    let started = Date()
    let token = UUID().uuidString
    let tmp = FileManager.default.temporaryDirectory
    let outURL = tmp.appendingPathComponent("harmonydeck-\(token).out")
    let errURL = tmp.appendingPathComponent("harmonydeck-\(token).err")

    guard FileManager.default.createFile(atPath: outURL.path, contents: nil),
          FileManager.default.createFile(atPath: errURL.path, contents: nil),
          let outHandle = try? FileHandle(forWritingTo: outURL),
          let errHandle = try? FileHandle(forWritingTo: errURL) else {
        throw HDCError.launch("无法创建临时输出文件")
    }

    defer {
        try? FileManager.default.removeItem(at: outURL)
        try? FileManager.default.removeItem(at: errURL)
    }

    let handle = ProcessHandle()

    return try await withTaskCancellationHandler {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<HDCResult, Error>) in
            let process = Process()
            process.executableURL = executable
            process.arguments = arguments
            process.standardOutput = outHandle
            process.standardError = errHandle

            let finished = AtomicFlag()
            let timedOut = AtomicFlag()

            process.terminationHandler = { proc in
                try? outHandle.close()
                try? errHandle.close()
                guard finished.setIfUnset() else { return }

                let out = (try? String(contentsOf: outURL, encoding: .utf8)) ?? ""
                let err = (try? String(contentsOf: errURL, encoding: .utf8)) ?? ""

                if timedOut.value {
                    continuation.resume(
                        throwing: HDCError.timeout(
                            arguments.joined(separator: " "),
                            timeout
                        )
                    )
                } else {
                    continuation.resume(
                        returning: HDCResult(
                            code: proc.terminationStatus,
                            out: out,
                            err: err,
                            seconds: Date().timeIntervalSince(started)
                        )
                    )
                }
            }

            do {
                try process.run()
            } catch {
                try? outHandle.close()
                try? errHandle.close()
                if finished.setIfUnset() {
                    continuation.resume(throwing: HDCError.launch(error.localizedDescription))
                }
                return
            }

            handle.attach(process)

            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout) {
                if process.isRunning {
                    timedOut.set()
                    process.terminate()
                }
            }
        }
    } onCancel: {
        handle.cancel()
    }
}

struct HDCClient: Sendable {
    let executable: URL

    // MARK: - Discovery

    static func discover(preferred: String? = nil) -> URL? {
        var candidates: [String] = []
        if let preferred, !preferred.isEmpty { candidates.append(preferred) }
        if let env = ProcessInfo.processInfo.environment["HDC"], !env.isEmpty {
            candidates.append(env)
        }

        let home = FileManager.default.homeDirectoryForCurrentUser.path
        candidates += [
            "/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc",
            home + "/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc",
            home + "/Library/Huawei/Sdk/openharmony/toolchains/hdc",
            "/opt/homebrew/bin/hdc",
            "/usr/local/bin/hdc"
        ]

        let sdkRoot = URL(fileURLWithPath: home).appendingPathComponent("Library/Huawei/Sdk")
        if let versions = try? FileManager.default.contentsOfDirectory(
            at: sdkRoot,
            includingPropertiesForKeys: nil
        ) {
            for version in versions {
                candidates.append(version.appendingPathComponent("openharmony/toolchains/hdc").path)
            }
        }

        if let path = ProcessInfo.processInfo.environment["PATH"] {
            for directory in path.split(separator: ":") {
                candidates.append(String(directory) + "/hdc")
            }
        }

        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        return nil
    }

    // MARK: - Primitives

    func run(_ arguments: [String], timeout: TimeInterval = 20) async throws -> HDCResult {
        let result = try await runProcess(executable: executable, arguments: arguments, timeout: timeout)
        let command = arguments.joined(separator: " ")

        if result.code != 0 {
            throw HDCError.commandFailed(command, result.code, result.combined)
        }

        let trimmed = result.out.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("[Fail]") || trimmed.contains("\n[Fail]") {
            throw HDCError.remote(command, trimmed)
        }
        return result
    }

    func version() async throws -> String {
        let result = try await run(["-v"], timeout: 8)
        return result.out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func listTargets() async throws -> [Device] {
        let result = try await run(["list", "targets", "-v"], timeout: 8)
        return Self.parseTargets(result.out)
    }

    func shell(device: String, _ command: String, timeout: TimeInterval = 20) async throws -> String {
        let result = try await run(["-t", device, "shell", command], timeout: timeout)
        let text = result.out.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("[Fail]") {
            throw HDCError.remote(command, text)
        }
        return text
    }

    func recv(device: String, remote: String, local: URL, timeout: TimeInterval = 30) async throws {
        _ = try await run(["-t", device, "file", "recv", remote, local.path], timeout: timeout)
        let attributes = try? FileManager.default.attributesOfItem(atPath: local.path)
        let size = (attributes?[.size] as? NSNumber)?.intValue ?? 0
        if size == 0 {
            throw HDCError.remote("file recv \(remote)", "接收到的文件为空")
        }
    }

    func connect(_ address: String) async throws -> String {
        let result = try await run(["tconn", address], timeout: 20)
        return result.combined
    }

    /// The phone is the default gateway when the Mac is joined to its
    /// personal hotspot. This only detects the network; joining the hotspot
    /// itself is still a macOS Wi-Fi action.
    static func defaultGateway() async -> String? {
        guard let result = try? await runProcess(
            executable: URL(fileURLWithPath: "/sbin/route"),
            arguments: ["-n", "get", "default"],
            timeout: 4
        ) else { return nil }

        for line in result.out.split(whereSeparator: \.isNewline) {
            let text = line.trimmingCharacters(in: .whitespaces)
            guard text.hasPrefix("gateway:") else { continue }
            let value = text.replacingOccurrences(of: "gateway:", with: "")
                .trimmingCharacters(in: .whitespaces)
            if !value.isEmpty { return value }
        }
        return nil
    }

    /// Remove a TCP target from the local hdc server. A USB unplug/rebuild can
    /// leave the target as Unknown/Offline; removing it lets the next `tconn`
    /// report the real phone-side state instead of "connected, repeat
    /// operation". This only changes local hdc state, not the phone.
    func disconnect(_ address: String) async {
        _ = try? await run(["tconn", address, "-remove"], timeout: 8)
        try? await Task.sleep(nanoseconds: 400_000_000)
    }

    /// Recycle the Mac-side hdc server. `hdc tconn` can keep returning
    /// "connected, repeat operation" for a target that is actually Offline;
    /// removing the target is not enough, the server must be restarted.
    /// `list targets` lazily starts a fresh server (avoid `hdc start`, which
    /// can block when the old daemon is wedged).
    func restartServer() async {
        _ = try? await run(["kill"], timeout: 3)
        try? await Task.sleep(nanoseconds: 500_000_000)
        _ = try? await run(["list", "targets", "-v"], timeout: 8)
        try? await Task.sleep(nanoseconds: 800_000_000)
    }

    // MARK: - Parsing

    static func parseTargets(_ output: String) -> [Device] {
        var devices: [Device] = []

        for raw in output.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }

            let lower = line.lowercased()
            if lower.contains("[empty]") || lower.hasPrefix("list of") { continue }
            if line.hasPrefix("[") { continue }

            let parts = line
                .split(whereSeparator: { $0 == "\t" || $0 == " " })
                .map(String.init)
            guard let id = parts.first, !id.isEmpty else { continue }
            let lowerID = id.lowercased()
            if lowerID == "hdc" || lowerID == "empty" || lowerID == "server" {
                continue
            }
            if !id.contains(":") && id.contains("[") {
                continue
            }

            var transport = parts.count > 1 ? parts[1] : ""
            var state = parts.count > 2 ? parts[2] : "Connected"
            if parts.count == 2 {
                let second = parts[1].lowercased()
                if second.contains("connect") || second.contains("offline") || second.contains("unauthorized") {
                    transport = ""
                    state = parts[1]
                }
            }

            let upper = transport.uppercased()
            let kind: DeviceKind
            switch upper {
            case "USB": kind = .usb
            case "TCP": kind = .wifi
            case "DEMO": kind = .demo
            default:
                kind = id.contains(":") ? .wifi : .usb
            }

            let device = Device(id: id, transport: transport, state: state, kind: kind)
            if let index = devices.firstIndex(where: { $0.id == id }) {
                if !devices[index].isConnected && device.isConnected {
                    devices[index] = device
                }
                continue
            }
            devices.append(device)
        }

        return devices
    }
}
