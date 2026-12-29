import Foundation
import ImageIO
import Testing
@testable import CubeamCore

@Suite struct FeedbackTests {
    /// The window shows these three parts, so nothing else may be in the message.
    @Test func theMessageIsWhatTheWindowShows() {
        let f = Feedback(kind: .bug, text: "  Xarita oçilmadi\n", facts: ["Cubeam 0.7.1, macOS 27.3", "Mac16,1"])
        #expect(f.message == "\(f.heading)\n\nXarita oçilmadi\n\nCubeam 0.7.1, macOS 27.3\nMac16,1")
        #expect(Feedback(kind: .idea, text: "Salom").message.hasSuffix("\n\nSalom"))
    }

    /// The bot keeps the address only when this number says that the window led to the page that speaks of it.
    @Test func theBotHearsThatTheNoticeWasThere() throws {
        let f = Feedback(kind: .bug, text: "Salom", facts: ["Cubeam 0.21.0, macOS 27.3"])
        let sent = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(f.packet)) as? [String: Any])
        #expect(Set(sent.keys) == ["text", "notice"] && sent["text"] as? String == f.message && sent["notice"] as? Int == 5)
        let window = try String(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Sources/Cubeam/FeedbackSheet.swift").standardizedFileURL, encoding: .utf8)
        let writing = try #require(window.range(of: "if !f.isSent {").map { window[$0.upperBound...] }), link = try #require(writing.range(of: "PrivacyLink()"))
        #expect(!writing[..<link.lowerBound].contains("private func"), "the link stands beside the words, not somewhere else in the file")
    }

    /// What a camera writes into a photo stays on the Mac: the place, the camera, the time. The picture itself stays upright without the note that turned it.
    @Test func aPictureCarriesNothingButItself() throws {
        let c = try #require(CGContext(data: nil, width: 400, height: 200, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        c.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
        let file = NSMutableData(), to = try #require(CGImageDestinationCreateWithData(file, "public.jpeg" as CFString, 1, nil))
        let drawn = try #require(c.makeImage())
        CGImageDestinationAddImage(to, drawn, [
            kCGImagePropertyOrientation: 6,
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 41.3, kCGImagePropertyGPSLatitudeRef: "N"],
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifUserComment: "maxfiy", kCGImagePropertyExifDateTimeOriginal: "2026:12:28 10:00:00"],
            kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFModel: "maxfiyKamera"],
        ] as CFDictionary)
        #expect(CGImageDestinationFinalize(to))
        func notes(_ data: Data) throws -> [CFString: Any] {
            let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
            return try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        }
        #expect(try notes(file as Data)[kCGImagePropertyGPSDictionary] != nil)

        let made = try #require(FeedbackPicture(data: file as Data)).jpeg, left = try notes(made)
        #expect(left[kCGImagePropertyGPSDictionary] == nil && left[kCGImagePropertyTIFFDictionary].map { "\($0)" }?.contains("maxfiy") != true)
        #expect(made.range(of: Data("maxfiy".utf8)) == nil && made.range(of: Data("2026:12:28".utf8)) == nil)
        #expect(left[kCGImagePropertyPixelWidth] as? Int == 200 && left[kCGImagePropertyPixelHeight] as? Int == 400)
    }

    @Test func aPictureIsMadeSmallEnough() throws {
        // Noise is the hardest to press.
        var g = SystemRandomNumberGenerator()
        let side = 3000, noise = Data((0..<side * side * 4).lazy.map { _ in UInt8.random(in: 0...255, using: &g) })
        let provider = try #require(CGDataProvider(data: noise as CFData))
        let image = try #require(CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: .init(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                         provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
        #expect(try #require(FeedbackPicture(image: image)).jpeg.count <= FeedbackPicture.bytes)
        #expect(FeedbackPicture(data: Data("salom".utf8)) == nil && FeedbackPicture(file: URL(filePath: "/yöq.png")) == nil)
    }

    /// The bot and the app agree on how many and how big, and nothing is said of the files' names.
    @Test func picturesGoAsTheBotExpects() throws {
        let bot = try String(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../bot/worker.js").standardizedFileURL, encoding: .utf8)
        #expect(bot.contains("const PICTURES = \(FeedbackPicture.most);") && bot.contains("const PICTURE_BYTES = 1_500_000;") && FeedbackPicture.bytes == 1_500_000)
        #expect(Feedback.ticket(URL(string: "https://t.me/cubeam_bot?start=501_ab-C_d")!) == "501_ab-C_d" && Feedback.ticket(URL(string: "https://t.me/cubeam_bot")!) == nil)
        let c = try #require(CGContext(data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        let drawn = try #require(c.makeImage()), p = try #require(FeedbackPicture(image: drawn)), form = Feedback.form([p, p], "chegara")
        #expect(form.starts(with: Data("--chegara\r\nContent-Disposition: form-data; name=\"rasm\"; filename=\"1.jpg\"\r\n".utf8)))
        #expect(form.suffix(15) == Data("\r\n--chegara--\r\n".utf8).suffix(15) && form.range(of: p.jpeg) != nil)
    }

    /// `bot/worker.js` turns away any other first line.
    @Test func theBotKnowsEveryHeading() throws {
        for kind in Feedback.Kind.allCases {
            for language in Language.allCases {
                let heading = "#cubeam \(kind.title.text(in: language))"
                #expect(heading.wholeMatch(of: /#cubeam [^\n#·]{1,40}/) != nil, "\(heading)")
            }
        }
        let bot = try String(contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../bot/worker.js").standardizedFileURL, encoding: .utf8)
        let most = try #require(bot.firstMatch(of: /const MOST = (\d+);/).flatMap { Int($0.1) })
        #expect(bot.contains("/^#(?:cubeam|chinni) [^\\n#·]{1,40}$/"))
        let longest = Feedback(kind: .other, text: String(repeating: "a", count: Feedback.limit), facts: Feedback.facts(version: "10.10.10", section: "Dasturçi axlati", access: .unknown, flow: .init(rate: 60, pause: 10_000)))
        #expect(longest.canGo && longest.message.utf16.count <= most)
    }

    @Test func whatCannotGo() {
        #expect(!Feedback(kind: .bug, text: " \n ").canGo)
        #expect(!Feedback(kind: .bug, text: String(repeating: "a", count: Feedback.limit + 1)).canGo)
        // The bot counts an emoji as several letters.
        #expect(Feedback(kind: .bug, text: String(repeating: "👍", count: Feedback.limit)).excess == Feedback.limit)
    }

    @Test func factsNameNobody() {
        let all = Feedback.facts(version: "0.7.1", section: "Boş sahifa", access: .given, flow: .init(rate: 58, pause: 120)).joined(separator: "\n")
        #expect(all.contains("0.7.1") && all.contains("macOS") && all.contains("58") && all.contains("120"))
        #expect(!all.contains(NSUserName()) && !all.contains(NSFullUserName()) && !all.contains(ProcessInfo.processInfo.hostName))
    }

    @Test func opensOnlyTelegram() {
        func link(_ s: String) -> URL? { Feedback.replyLink(Data(#"{"reply":"\#(s)"}"#.utf8)) }
        #expect(link("https://t.me/cubeam_bot?start=5_ab")?.absoluteString == "https://t.me/cubeam_bot?start=5_ab")
        for bad in ["http://t.me/a", "https://t.me.evil.com/a", "https://evil.com/t.me", "file:///etc/passwd", "tg://resolve?domain=a", ""] { #expect(link(bad) == nil, "\(bad)") }
        #expect(Feedback.replyLink(Data("salom".utf8)) == nil)
    }

    @Test func noAddressMeansNoButton() {
        #expect(Feedback.address(nil) == nil && Feedback.address("") == nil && Feedback.address("salom") == nil && Feedback.address("http://example.com") == nil)
        #expect(Feedback.address("https://cubeam-fikr.sinov.workers.dev") != nil)
    }
}
