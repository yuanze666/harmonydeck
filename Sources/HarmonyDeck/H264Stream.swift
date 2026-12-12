import AppKit
import AVFoundation
import Foundation
import SwiftUI
import VideoToolbox

// MARK: - H.264 decoding

final class H264Player {
    let displayLayer = AVSampleBufferDisplayLayer()
    var onError: ((String) -> Void)?

    private var formatDescription: CMVideoFormatDescription?
    private var sps: [UInt8]?
    private var pps: [UInt8]?
    private var lastImage: NSImage?

    init() {
        displayLayer.videoGravity = .resize
        displayLayer.backgroundColor = NSColor.black.cgColor
        displayLayer.isOpaque = true
    }

    func reset() {
        formatDescription = nil
        sps = nil
        pps = nil
        lastImage = nil
        displayLayer.flush()
    }

    func displayedImage() -> NSImage? {
        if #available(macOS 14.4, *),
           let pixelBuffer = displayLayer.sampleBufferRenderer.displayedPixelBuffer() {
            let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
            let representation = NSCIImageRep(ciImage: ciImage)
            let image = NSImage(size: representation.size)
            image.addRepresentation(representation)
            lastImage = image
            return image
        }
        return lastImage
    }

    func consume(_ accessUnit: [UInt8]) {
        let nals = Self.annexBNALs(accessUnit)
        guard !nals.isEmpty else { return }
        let hasPicture = nals.contains { (1...5).contains($0[0] & 0x1F) }

        var avcc = Data()
        for nal in nals {
            let type = nal[0] & 0x1F
            if type == 7 { sps = nal; formatDescription = nil }
            if type == 8 { pps = nal; formatDescription = nil }

            var length = UInt32(nal.count).bigEndian
            withUnsafeBytes(of: &length) { avcc.append(contentsOf: $0) }
            avcc.append(contentsOf: nal)
        }

        if formatDescription == nil {
            formatDescription = makeFormatDescription()
        }
        guard hasPicture, let formatDescription else { return }

        var block: CMBlockBuffer?
        let blockStatus = CMBlockBufferCreateWithMemoryBlock(
            allocator: kCFAllocatorDefault,
            memoryBlock: nil,
            blockLength: avcc.count,
            blockAllocator: kCFAllocatorDefault,
            customBlockSource: nil,
            offsetToData: 0,
            dataLength: avcc.count,
            flags: 0,
            blockBufferOut: &block
        )
        guard blockStatus == kCMBlockBufferNoErr, let block else { return }

        let replaceStatus = avcc.withUnsafeBytes {
            CMBlockBufferReplaceDataBytes(
                with: $0.baseAddress!,
                blockBuffer: block,
                offsetIntoDestination: 0,
                dataLength: avcc.count
            )
        }
        guard replaceStatus == kCMBlockBufferNoErr else { return }

        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 60),
            presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
            decodeTimeStamp: .invalid
        )
        var sampleSize = avcc.count
        var sample: CMSampleBuffer?
        let sampleStatus = CMSampleBufferCreateReady(
            allocator: kCFAllocatorDefault,
            dataBuffer: block,
            formatDescription: formatDescription,
            sampleCount: 1,
            sampleTimingEntryCount: 1,
            sampleTimingArray: &timing,
            sampleSizeEntryCount: 1,
            sampleSizeArray: &sampleSize,
            sampleBufferOut: &sample
        )
        guard sampleStatus == noErr, let sample else { return }

        CMSetAttachment(
            sample,
            key: kCMSampleAttachmentKey_DisplayImmediately,
            value: kCFBooleanTrue,
            attachmentMode: kCMAttachmentMode_ShouldPropagate
        )
        if displayLayer.status == .failed {
            displayLayer.flush()
        }
        displayLayer.enqueue(sample)
    }

    private func makeFormatDescription() -> CMVideoFormatDescription? {
        guard let sps, let pps, !sps.isEmpty, !pps.isEmpty else { return nil }
        var description: CMVideoFormatDescription?
        let status = sps.withUnsafeBufferPointer { spsBuffer in
            pps.withUnsafeBufferPointer { ppsBuffer in
                let pointers: [UnsafePointer<UInt8>] = [
                    spsBuffer.baseAddress!,
                    ppsBuffer.baseAddress!
                ]
                let sizes: [Int] = [sps.count, pps.count]
                return CMVideoFormatDescriptionCreateFromH264ParameterSets(
                    allocator: kCFAllocatorDefault,
                    parameterSetCount: 2,
                    parameterSetPointers: pointers,
                    parameterSetSizes: sizes,
                    nalUnitHeaderLength: 4,
                    formatDescriptionOut: &description
                )
            }
        }
        return status == noErr ? description : nil
    }

    private static func annexBNALs(_ data: [UInt8]) -> [[UInt8]] {
        var starts: [Int] = []
        var index = 0
        while index + 3 <= data.count {
            if data[index] == 0, data[index + 1] == 0, data[index + 2] == 1 {
                starts.append(index + 3)
                index += 3
            } else if index + 4 <= data.count,
                      data[index] == 0, data[index + 1] == 0,
                      data[index + 2] == 0, data[index + 3] == 1 {
                starts.append(index + 4)
                index += 4
            } else {
                index += 1
            }
        }

        var nals: [[UInt8]] = []
        for (position, start) in starts.enumerated() {
            var end = data.count
            if position + 1 < starts.count {
                let next = starts[position + 1]
                var startCode = next - 3
                if startCode > 0, data[startCode - 1] == 0 { startCode -= 1 }
                end = max(start, startCode)
            }
            guard start < end else { continue }
            var nal = Array(data[start..<end])
            while nal.last == 0 { nal.removeLast() }
            if !nal.isEmpty { nals.append(nal) }
        }
        return nals
    }
}

// MARK: - Player view

final class H264HostView: NSView {
    let playerLayer: AVSampleBufferDisplayLayer

    init(playerLayer: AVSampleBufferDisplayLayer) {
        self.playerLayer = playerLayer
        super.init(frame: .zero)
        wantsLayer = true
        layer = playerLayer
        playerLayer.backgroundColor = NSColor.black.cgColor
        playerLayer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        playerLayer.frame = bounds
        CATransaction.commit()
    }
}

struct H264VideoView: NSViewRepresentable {
    let playerLayer: AVSampleBufferDisplayLayer

    func makeNSView(context: Context) -> H264HostView {
        H264HostView(playerLayer: playerLayer)
    }

    func updateNSView(_ nsView: H264HostView, context: Context) {
        nsView.needsLayout = true
    }
}

// MARK: - Local 60 fps bridge

enum H264StreamError: LocalizedError {
    case devEcoMissing
    case javaMissing
    case helperMissing
    case launch(String)
    case timeout(String)

    var errorDescription: String? {
        switch self {
        case .devEcoMissing:
            return "未找到 DevEco Studio 的 screen-mirroring 组件"
        case .javaMissing:
            return "未找到可用的 Java 运行时"
        case .helperMissing:
            return "未找到 HosStream.class，请用 scripts/build-app.sh 重新打包"
        case .launch(let message):
            return "60fps 桥接启动失败：\(message)"
        case .timeout(let log):
            return "60fps 流启动超时。\(log)"
        }
    }
}

final class H264StreamController {
    let player = H264Player()

    var onFPS: ((Double) -> Void)?
    var onExit: ((String) -> Void)?
    var onError: ((String) -> Void)?
    var onInputLatency: ((Int) -> Void)?

    private let parseQueue = DispatchQueue(label: "com.harmonydeck.h264-parse")
    private var buffer = Data()
    private var sawMagic = false
    private var process: Process?
    private var stdoutPipe: Pipe?
    private var stderrPipe: Pipe?
    private var stdinPipe: Pipe?
    private let inputQueue = DispatchQueue(label: "com.harmonydeck.h264-input")
    private let flickLock = NSLock()
    private var flickGeneration = 0
    private var moveInFlight = false
    private var lastMoveSent = Date.distantPast
    private var stderrTail = ""
    private var stderrLineBuffer = ""
    private var frames = 0
    private var fpsStart = Date()
    private var readyContinuation: CheckedContinuation<Void, Error>?
    private(set) var running = false
    var nativeSize = CGSize.zero

    var onFrame: ((NSImage, CGSize) -> Void)?

    private let magic = Data("HDEC0001".utf8)

    init() {
        player.onError = { [weak self] message in
            DispatchQueue.main.async { self?.onError?(message) }
        }
    }

    func start(hdcPath: String, serial: String, bitRate: Int = 40_000_000) async throws {
        guard !running else { return }
        let runtime = try prepareRuntime()

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            readyContinuation = continuation
            do {
                try launch(runtime: runtime, hdcPath: hdcPath, serial: serial, bitRate: bitRate)
            } catch {
                readyContinuation = nil
                continuation.resume(throwing: error)
                return
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 25) { [weak self] in
                guard let self, self.readyContinuation != nil else { return }
                let log = self.stderrTail.trimmingCharacters(in: .whitespacesAndNewlines)
                self.readyContinuation = nil
                self.stop()
                continuation.resume(throwing: H264StreamError.timeout(log))
            }
        }
    }

    func stop() {
        running = false
        stdoutPipe?.fileHandleForReading.readabilityHandler = nil
        stderrPipe?.fileHandleForReading.readabilityHandler = nil
        try? stdinPipe?.fileHandleForWriting.close()
        process?.terminate()
        process = nil
        stdoutPipe = nil
        stderrPipe = nil
        stdinPipe = nil
        if let continuation = readyContinuation {
            readyContinuation = nil
            continuation.resume(throwing: CancellationError())
        }
        player.reset()
    }

    // MARK: - Low-latency touch

    func touchDown(_ point: CGPoint) {
        cancelFlick()
        let x = Int(point.x)
        let y = Int(point.y)
        inputQueue.async { [weak self] in
            guard let self else { return }
            self.moveInFlight = false
            self.sendTouch("D", x, y)
        }
    }

    func touchMove(_ point: CGPoint) {
        let x = Int(point.x)
        let y = Int(point.y)
        inputQueue.async { [weak self] in
            guard let self else { return }
            // The agent replies once per event. Do not queue a second move
            // while the previous one is still in flight; otherwise a fast
            // drag builds a backlog and the phone keeps moving after the
            // mouse has stopped. A 80 ms stale timeout prevents a lost reply
            // from freezing the drag permanently.
            let now = Date()
            if self.moveInFlight, now.timeIntervalSince(self.lastMoveSent) < 0.08 {
                return
            }
            self.moveInFlight = true
            self.lastMoveSent = now
            self.sendTouch("M", x, y)
        }
    }

    func touchUp(_ point: CGPoint) {
        cancelFlick()
        let x = Int(point.x)
        let y = Int(point.y)
        inputQueue.async { [weak self] in
            guard let self else { return }
            self.moveInFlight = false
            self.sendTouch("U", x, y)
        }
    }

    func flick(at point: CGPoint, velocity: CGVector) {
        let speed = hypot(velocity.dx, velocity.dy)
        guard speed > 150 else {
            touchMove(point)
            touchUp(point)
            return
        }
        let token = beginFlick()
        inputQueue.async { [weak self] in
            guard let self, self.isCurrentFlick(token) else { return }
            let maxX = self.nativeSize.width > 0 ? self.nativeSize.width - 1 : 100_000
            let maxY = self.nativeSize.height > 0 ? self.nativeSize.height - 1 : 100_000
            var x = min(max(point.x, 0), maxX)
            var y = min(max(point.y, 0), maxY)
            self.sendTouch("M", Int(x), Int(y))

            // The uitest agent does not preserve release velocity into a
            // native fling, so draw a short decaying tail ourselves. A slow
            // drag skips this branch entirely.
            var vx = velocity.dx
            var vy = velocity.dy
            for _ in 0..<20 {
                guard self.isCurrentFlick(token) else { return }
                x = min(max(x + vx * 0.10, 0), maxX)
                y = min(max(y + vy * 0.10, 0), maxY)
                self.sendTouch("M", Int(x), Int(y))
                vx *= 0.86
                vy *= 0.86
                Thread.sleep(forTimeInterval: 0.016)
            }
            // A short stationary hold before lifting prevents the system
            // from adding a second, uncontrolled fling.
            Thread.sleep(forTimeInterval: 0.025)
            guard self.isCurrentFlick(token) else { return }
            self.sendTouch("U", Int(x), Int(y))
        }
    }

    func tap(_ point: CGPoint) {
        cancelFlick()
        let x = Int(point.x)
        let y = Int(point.y)
        inputQueue.async { [weak self] in
            self?.sendTouch("D", x, y)
            Thread.sleep(forTimeInterval: 0.02)
            self?.sendTouch("U", x, y)
        }
    }

    func doubleTap(_ point: CGPoint) {
        cancelFlick()
        let x = Int(point.x)
        let y = Int(point.y)
        inputQueue.async { [weak self] in
            for _ in 0..<2 {
                self?.sendTouch("D", x, y)
                Thread.sleep(forTimeInterval: 0.02)
                self?.sendTouch("U", x, y)
                Thread.sleep(forTimeInterval: 0.09)
            }
        }
    }

    func longPress(_ point: CGPoint, durationMS: Int = 700) {
        cancelFlick()
        let x = Int(point.x)
        let y = Int(point.y)
        inputQueue.async { [weak self] in
            self?.sendTouch("D", x, y)
            Thread.sleep(forTimeInterval: Double(durationMS) / 1000)
            self?.sendTouch("U", x, y)
        }
    }

    func swipe(from start: CGPoint, to end: CGPoint, durationMS: Int) {
        cancelFlick()
        let fromX = Int(start.x)
        let fromY = Int(start.y)
        let toX = Int(end.x)
        let toY = Int(end.y)
        let steps = 8
        let duration = max(0.06, Double(durationMS) / 1000)
        inputQueue.async { [weak self] in
            self?.sendTouch("D", fromX, fromY)
            for step in 1...steps {
                let progress = Double(step) / Double(steps)
                let x = Int(Double(fromX) + Double(toX - fromX) * progress)
                let y = Int(Double(fromY) + Double(toY - fromY) * progress)
                Thread.sleep(forTimeInterval: duration / Double(steps))
                self?.sendTouch("M", x, y)
            }
            // Release while still moving so the system can apply its own
            // fling/inertia instead of a 1:1 scroll.
            self?.sendTouch("U", toX, toY)
        }
    }

    private func beginFlick() -> Int {
        flickLock.lock()
        defer { flickLock.unlock() }
        flickGeneration += 1
        return flickGeneration
    }

    private func cancelFlick() {
        flickLock.lock()
        flickGeneration += 1
        flickLock.unlock()
    }

    private func isCurrentFlick(_ token: Int) -> Bool {
        flickLock.lock()
        defer { flickLock.unlock() }
        return token == flickGeneration
    }

    private func sendTouch(_ code: String, _ x: Int, _ y: Int) {
        guard let stdinPipe else { return }
        let line = "\(code) \(x) \(y)\n"
        if let data = line.data(using: .utf8) {
            try? stdinPipe.fileHandleForWriting.write(contentsOf: data)
        }
    }

    // MARK: - Process

    private struct Runtime {
        let java: URL
        let classpath: String
    }

    private func prepareRuntime() throws -> Runtime {
        let devEco = URL(fileURLWithPath: "/Applications/DevEco-Studio.app")
        let sourceJar = devEco.appendingPathComponent(
            "Contents/plugins/screen-mirroring/lib/hosScrcpy-1.0.20-beta.jar"
        )
        let libs = devEco.appendingPathComponent("Contents/plugins/harmony/lib")
        let guava = devEco.appendingPathComponent("Contents/lib/intellij.libraries.guava.jar")
        guard FileManager.default.fileExists(atPath: sourceJar.path) else {
            throw H264StreamError.devEcoMissing
        }

        let javaCandidates = [
            "/usr/bin/java",
            devEco.appendingPathComponent("Contents/jbr/Contents/Home/bin/java").path
        ]
        guard let javaPath = javaCandidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            throw H264StreamError.javaMissing
        }

        let helperDirectory: URL
        if let resourceURL = Bundle.main.resourceURL {
            let bundled = resourceURL.appendingPathComponent("java")
            if FileManager.default.fileExists(atPath: bundled.appendingPathComponent("HosStream.class").path) {
                helperDirectory = bundled
            } else {
                helperDirectory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                    .appendingPathComponent("bridge")
            }
        } else {
            helperDirectory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("bridge")
        }
        guard FileManager.default.fileExists(atPath: helperDirectory.appendingPathComponent("HosStream.class").path) else {
            throw H264StreamError.helperMissing
        }

        let runtimeDirectory: URL
        if let override = ProcessInfo.processInfo.environment["HARMONYDECK_RUNTIME_DIR"], !override.isEmpty {
            runtimeDirectory = URL(fileURLWithPath: override)
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            runtimeDirectory = base.appendingPathComponent("HarmonyDeck/runtime", isDirectory: true)
        }
        try FileManager.default.createDirectory(at: runtimeDirectory, withIntermediateDirectories: true)

        let patchedJar = runtimeDirectory.appendingPathComponent("hosScrcpy-patched.jar")
        let sourceDate = (try? FileManager.default.attributesOfItem(atPath: sourceJar.path)[.modificationDate] as? Date) ?? .distantPast
        let patchedDate = (try? FileManager.default.attributesOfItem(atPath: patchedJar.path)[.modificationDate] as? Date) ?? .distantPast
        if !FileManager.default.fileExists(atPath: patchedJar.path) || sourceDate > patchedDate {
            try? FileManager.default.removeItem(at: patchedJar)
            try FileManager.default.copyItem(at: sourceJar, to: patchedJar)
            let zip = Process()
            zip.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
            zip.arguments = ["-q", "-d", patchedJar.path, "META-INF/services/io.grpc.*"]
            try? zip.run()
            zip.waitUntilExit()
        }

        let classpath = [
            patchedJar.path,
            helperDirectory.path,
            libs.appendingPathComponent("*").path,
            guava.path
        ].joined(separator: ":")

        return Runtime(java: URL(fileURLWithPath: javaPath), classpath: classpath)
    }

    private func launch(runtime: Runtime, hdcPath: String, serial: String, bitRate: Int) throws {
        let port = Int.random(in: 5100...5900)
        let process = Process()
        process.executableURL = runtime.java
        process.arguments = [
            "-Dcom.google.protobuf.use_unsafe_pre22_gencode=true",
            "-cp", runtime.classpath,
            "HosStream", hdcPath, serial, String(port), "120", "1", String(bitRate)
        ]

        let stdout = Pipe()
        let stderr = Pipe()
        let stdin = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stderr
        self.process = process
        self.stdoutPipe = stdout
        self.stderrPipe = stderr
        self.stdinPipe = stdin
        self.running = true
        self.buffer.removeAll()
        self.sawMagic = false
        self.frames = 0
        self.fpsStart = Date()
        self.stderrTail = ""

        stdout.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let self else { return }
            self.parseQueue.async { self.consume(data) }
        }
        stderr.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let self else { return }
            let text = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async {
                self.stderrTail.append(text)
                if self.stderrTail.count > 12000 {
                    self.stderrTail = String(self.stderrTail.suffix(12000))
                }
                self.stderrLineBuffer.append(text)
                while let newline = self.stderrLineBuffer.firstIndex(of: "\n") {
                    let line = String(self.stderrLineBuffer[..<newline])
                    self.stderrLineBuffer.removeSubrange(...newline)
                    if line.hasPrefix("TOUCH ") {
                        let parts = line.split(separator: " ")
                        if parts.count >= 2, parts[1] == "touchMove" {
                            self.inputQueue.async { [weak self] in
                                self?.moveInFlight = false
                            }
                        } else if parts.count >= 2,
                                  let last = parts.last,
                                  let ms = Int(last.dropLast(2)) {
                            self.onInputLatency?(ms)
                        }
                    }
                }
            }
        }
        process.terminationHandler = { [weak self] process in
            DispatchQueue.main.async {
                guard let self else { return }
                self.running = false
                if let continuation = self.readyContinuation {
                    self.readyContinuation = nil
                    let log = self.stderrTail.trimmingCharacters(in: .whitespacesAndNewlines)
                    continuation.resume(throwing: H264StreamError.launch(log.isEmpty ? "进程已退出" : log))
                    return
                }
                if self.process != nil {
                    self.process = nil
                    self.onExit?(self.stderrTail)
                }
            }
        }

        do {
            try process.run()
        } catch {
            self.running = false
            throw H264StreamError.launch(error.localizedDescription)
        }
    }

    // MARK: - Binary framing

    private func consume(_ data: Data) {
        buffer.append(data)

        if !sawMagic {
            guard let range = buffer.range(of: magic) else {
                if buffer.count > 4096 {
                    buffer.removeSubrange(0..<(buffer.count - 4096))
                }
                return
            }
            buffer.removeSubrange(0..<range.upperBound)
            sawMagic = true
            DispatchQueue.main.async { [weak self] in
                guard let self, let continuation = self.readyContinuation else { return }
                self.readyContinuation = nil
                continuation.resume()
            }
        }

        while buffer.count >= 4 {
            let length = buffer.prefix(4).reduce(0) { ($0 << 8) | Int($1) }
            guard length > 0, length < 8 * 1024 * 1024 else {
                buffer.removeAll()
                return
            }
            guard buffer.count >= 4 + length else { return }
            let frame = buffer.subdata(in: 4..<(4 + length))
            buffer.removeSubrange(0..<(4 + length))
            let bytes = [UInt8](frame)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.player.consume(bytes)
                self.tickFPS()
            }
        }
    }

    private func tickFPS() {
        frames += 1
        let now = Date()
        let elapsed = now.timeIntervalSince(fpsStart)
        if elapsed >= 1.0 {
            onFPS?(Double(frames) / elapsed)
            frames = 0
            fpsStart = now
        }
    }
}
