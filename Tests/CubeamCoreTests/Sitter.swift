import Foundation

/// A program that stands in a folder until the test lets it go.
///
/// It waits for a word that never comes, through a pipe only the tests hold. So it does not end by itself while a busy Mac is still at work on the test
/// (`sleep 30` did, and the folder was rightly called free), and it does not outlive the tests either.
final class Sitter: @unchecked Sendable {
    let process = Process()
    private let line = Pipe()

    init(in folder: URL? = nil, tool: String = "/bin/cat", _ arguments: [String] = []) {
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        process.standardInput = line
        process.standardOutput = FileHandle.nullDevice
        if let folder { process.currentDirectoryURL = folder }
    }

    func sit() throws { try process.run() }
    func leave() {
        guard process.isRunning else { return }
        process.terminate()
        process.waitUntilExit()
    }
}
