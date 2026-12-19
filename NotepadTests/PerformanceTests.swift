import AppKit
import NotepadCore
import XCTest

@testable import Notepad

/// The brief's targets: typing under 16 ms in a 10 MB file, find in 50 MB
/// under a second, and opening 100 MB without freezing.
/// Shared CI machines are slower; CI sets TEST_RUNNER_NP_PERF_SCALE to widen
/// the budgets. The numbers in the README come from a local run at scale 1.
final class PerformanceTests: XCTestCase {
    private static let scale = Double(ProcessInfo.processInfo.environment["NP_PERF_SCALE"] ?? "") ?? 1

    private static func text(megabytes: Int) -> String {
        let line = "The quick brown fox jumps over the lazy dog. השועל החום המהיר קופץ מעל הכלב 0123456789\n"
        let lineBytes = line.utf8.count
        return String(repeating: line, count: megabytes * 1_048_576 / lineBytes)
    }

    func testTypingLatencyIn10MBFile() {
        let h = TabHarness(text: Self.text(megabytes: 10), direction: .rightToLeft)
        h.select(h.string.length / 2)
        var samples: [Double] = []
        for i in 0..<50 {
            let start = CACurrentMediaTime()
            h.textView.insertText(i % 10 == 9 ? "\n" : "א", replacementRange: h.textView.selectedRange())
            h.layout()
            h.textView.displayIfNeeded()
            samples.append((CACurrentMediaTime() - start) * 1000)
        }
        samples.sort()
        let median = samples[samples.count / 2]
        let p95 = samples[Int(Double(samples.count) * 0.95)]
        print("PERF typing 10MB: median \(String(format: "%.2f", median)) ms, p95 \(String(format: "%.2f", p95)) ms")
        XCTAssertLessThan(median, 16 * Self.scale)
    }

    func testFindIn50MBFile() throws {
        let text = (Self.text(megabytes: 50) + "NEEDLE") as NSString
        let engine = try SearchEngine(pattern: "needle", options: SearchOptions())
        let start = CACurrentMediaTime()
        let match = engine.find(in: text, from: NSRange(location: 0, length: 0), direction: .forward)
        let elapsed = (CACurrentMediaTime() - start) * 1000
        print("PERF find 50MB (literal): \(String(format: "%.0f", elapsed)) ms")
        XCTAssertNotNil(match)
        XCTAssertLessThan(elapsed, 1000 * Self.scale)

        let regex = try SearchEngine(pattern: "NEED\\w+", options: SearchOptions(matchCase: true, useRegex: true))
        let regexStart = CACurrentMediaTime()
        XCTAssertNotNil(regex.find(in: text, from: NSRange(location: 0, length: 0), direction: .forward))
        let regexElapsed = (CACurrentMediaTime() - regexStart) * 1000
        print("PERF find 50MB (regex): \(String(format: "%.0f", regexElapsed)) ms")
        XCTAssertLessThan(regexElapsed, 1000 * Self.scale)
    }

    func testOpen100MBFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("perf-100mb.txt")
        try Data(Self.text(megabytes: 100).utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let h = TabHarness()
        let start = CACurrentMediaTime()
        let (decoded, modified) = try FileAccess.read(url, defaultLineEnding: .lf)
        let decodedAt = CACurrentMediaTime()
        h.tab.load(decoded, from: url, modificationDate: modified)
        h.window.contentView?.layoutSubtreeIfNeeded()
        h.textView.display()
        let end = CACurrentMediaTime()
        print(
            "PERF open 100MB: read+decode \(String(format: "%.0f", (decodedAt - start) * 1000)) ms, install+first draw \(String(format: "%.0f", (end - decodedAt) * 1000)) ms"
        )
        XCTAssertEqual(h.tab.encoding, .utf8)
        XCTAssertLessThan(end - start, 10 * Self.scale, "opens in seconds, not minutes")

        // Switching direction on a 100 MB document is one attribute run.
        let switchStart = CACurrentMediaTime()
        h.tab.setDirection(.rightToLeft)
        print("PERF direction switch 100MB: \(String(format: "%.0f", (CACurrentMediaTime() - switchStart) * 1000)) ms")
    }

    func testDirectionSwitchIn10MBFile() {
        let h = TabHarness(text: Self.text(megabytes: 10))
        let start = CACurrentMediaTime()
        h.tab.setDirection(.rightToLeft)
        h.layout()
        let elapsed = (CACurrentMediaTime() - start) * 1000
        print("PERF direction switch 10MB (incl. full layout): \(String(format: "%.0f", elapsed)) ms")
    }
}
