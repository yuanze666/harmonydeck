import Foundation

/// Headless checks for the hdc bridge and the local mock. Run with:
///   .build/debug/HarmonyDeck --self-test
@MainActor
enum SelfTest {
    static func run() -> Never {
        var failures = 0

        print("HarmonyDeck self-test")
        print("---------------------")

        if let url = HDCClient.discover() {
            print("hdc: \(url.path)")
            let semaphore = DispatchSemaphore(value: 0)
            Task.detached {
                let client = HDCClient(executable: url)
                if let version = try? await client.version() {
                    print("version: \(version)")
                } else {
                    print("version: unavailable")
                }
                do {
                    let devices = try await client.listTargets()
                    if devices.isEmpty {
                        print("devices: none connected (ok)")
                    } else {
                        for device in devices {
                            print("device: \(device.id) · \(device.transport) · \(device.state)")
                        }
                    }
                } catch {
                    print("devices: error · \(error.localizedDescription)")
                }
                let fakeURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                    .appendingPathComponent("scripts/fake-hdc")
                if FileManager.default.isExecutableFile(atPath: fakeURL.path) {
                    let fake = HDCClient(executable: fakeURL)
                    do {
                        _ = try await fake.shell(
                            device: "FAKE123",
                            "snapshot_display -f /data/local/tmp/harmonydeck_selftest.jpeg"
                        )
                        let local = FileManager.default.temporaryDirectory
                            .appendingPathComponent("harmonydeck-selftest-\(UUID().uuidString).jpg")
                        try await fake.recv(
                            device: "FAKE123",
                            remote: "/data/local/tmp/harmonydeck_selftest.jpeg",
                            local: local
                        )
                        let attrs = try? FileManager.default.attributesOfItem(atPath: local.path)
                        let size = (attrs?[.size] as? NSNumber)?.intValue ?? 0
                        print("fake: capture + recv ...... \(size > 1000 ? "ok" : "FAILED") (\(size) bytes)")
                        try? FileManager.default.removeItem(at: local)

                        _ = try await fake.shell(device: "FAKE123", "uitest uiInput click 100 200")
                        let logURL = URL(fileURLWithPath: "/tmp/harmonydeck-fake-hdc/actions.log")
                        let log = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
                        print("fake: input command ....... \(log.contains("uitest uiInput click 100 200") ? "ok" : "FAILED")")
                    } catch {
                        print("fake: bridge .............. FAILED (\(error.localizedDescription))")
                    }
                } else {
                    print("fake: bridge .............. skipped")
                }

                semaphore.signal()
            }
            semaphore.wait()
        } else {
            print("hdc: not found")
        }

        let sample = """
        127.0.0.1:5555\tTCP\tConnected\tlocalhost
        TESTDEVICE000000\tUSB\tConnected\tTESTDEVICE000000
        TESTDEVICE\tUSB\tUnauthorized
        """
        let parsed = HDCClient.parseTargets(sample)
        if parsed.count == 3,
           parsed[0].transport == "TCP",
           parsed[0].isConnected,
           !parsed[2].isConnected {
            print("parse: hdc targets ......... ok")
        } else {
            print("parse: hdc targets ......... FAILED (\(parsed.count))")
            failures += 1
        }
        if HDCClient.parseTargets("[Empty]").isEmpty {
            print("parse: empty list .......... ok")
        } else {
            print("parse: empty list .......... FAILED")
            failures += 1
        }

        let phone = MockPhone()
        phone.tap(CGPoint(x: 518, y: 672))
        if phone.page == .settings {
            print("mock: open Settings ......... ok")
        } else {
            print("mock: open Settings ......... FAILED (\(phone.page))")
            failures += 1
        }

        phone.press(.back)
        if phone.page == .home {
            print("mock: back to Home .......... ok")
        } else {
            print("mock: back to Home .......... FAILED")
            failures += 1
        }

        phone.tap(CGPoint(x: 282, y: 982))
        if phone.page == .notes {
            print("mock: open Notes ............ ok")
        } else {
            print("mock: open Notes ............ FAILED (\(phone.page))")
            failures += 1
        }

        phone.input("自检通过")
        if phone.note.contains("自检通过") {
            print("mock: text input ............ ok")
        } else {
            print("mock: text input ............ FAILED")
            failures += 1
        }

        phone.swipe(from: CGPoint(x: 200, y: 1600), to: CGPoint(x: 1100, y: 1600))
        if phone.page == .home {
            print("mock: swipe back ............ ok")
        } else {
            print("mock: swipe back ............ FAILED (\(phone.page))")
            failures += 1
        }

        print("---------------------")
        print(failures == 0 ? "result: PASS" : "result: FAIL (\(failures))")
        exit(failures == 0 ? 0 : 1)
    }
}
