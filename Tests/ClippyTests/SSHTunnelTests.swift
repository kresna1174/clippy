import Foundation
import Testing
@testable import Clippy

struct SSHTunnelTests {
    @Test func testLocalForwardNeedsAuthenticationAndListener() {
        var readiness = SSHForwardReadiness(type: .local)
        readiness.accept("Authenticated to example.invalid")
        #expect(!readiness.isReady)
        readiness.accept("debug1: Local forwarding listening on 127.0.0.1 port 5432.")
        #expect(readiness.isReady)
    }

    @Test func testRemoteForwardWaitsForServerConfirmation() {
        var readiness = SSHForwardReadiness(type: .remote)
        readiness.accept("Authenticated to example.invalid")
        readiness.accept("debug1: Local forwarding listening on 127.0.0.1 port 5432.")
        #expect(!readiness.isReady)
        readiness.accept("debug1: remote forward success for: listen 5432, connect localhost:5432")
        #expect(readiness.isReady)
    }

    @MainActor
    @Test func testOldProcessExitDoesNotDisconnectReplacement() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let executable = folder.appendingPathComponent("mock-ssh")
        let script = """
        #!/bin/sh
        trap 'exit 0' TERM
        printf '%s\n' 'debug1: Local forwarding listening on 127.0.0.1 port 5432.' 'Authenticated to example.invalid' >&2
        while true; do sleep 0.05; done
        """
        try script.write(to: executable, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: executable.path)

        let manager = SSHTunnelManager(executableURL: executable)
        defer { manager.stopAll() }
        let tunnel = SSHTunnelItem(name: "Test", host: "example.invalid", username: "")
        manager.start(tunnel)
        for _ in 0..<100 {
            if manager.status(for: tunnel.id) == .connected { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        try #require(manager.status(for: tunnel.id) == .connected)
        manager.stop(id: tunnel.id)
        manager.start(tunnel)
        try await Task.sleep(for: .milliseconds(250))
        #expect(manager.status(for: tunnel.id) == .connected)
        manager.stop(id: tunnel.id)
        #expect(manager.status(for: tunnel.id) == .disconnected)
    }
}
