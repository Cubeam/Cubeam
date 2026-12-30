import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// A picture that goes with feedback, already as it will be sent: drawn anew and small enough. The place, the camera, the dates and whatever else was in the file stay on this Mac.
public struct FeedbackPicture: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let jpeg: Data

    /// `bot/worker.js` turns away more pictures and bigger ones than this.
    public static let most = 3
    public static let bytes = 1_500_000

    public init?(file: URL) {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        self.init(source)
    }
    public init?(data: Data) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        self.init(source)
    }
    private init?(_ source: CGImageSource) {
        self.init { side in
            // Turned the way the camera was held: that note goes with all the others.
            CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: side] as CFDictionary)
        }
    }
    public init?(image: CGImage) { self.init { _ in image } }

    private init?(at size: (Int) -> CGImage?) {
        for (side, quality) in [(2400, 0.85), (2400, 0.6), (1600, 0.6), (1200, 0.4)] {
            guard let image = size(side), let flat = Self.draw(image, within: side), let jpeg = Self.jpeg(flat, quality) else { return nil }
            if jpeg.count <= Self.bytes { self.jpeg = jpeg; return }
        }
        return nil
    }

    /// Only the points are carried over. What is see-through, such as the corners of a window, turns white.
    private static func draw(_ image: CGImage, within side: Int) -> CGImage? {
        let scale = min(1, Double(side) / Double(max(image.width, image.height, 1)))
        let size = CGRect(x: 0, y: 0, width: max(1, (Double(image.width) * scale).rounded()), height: max(1, (Double(image.height) * scale).rounded()))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let c = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.setFillColor(CGColor(gray: 1, alpha: 1))
        c.fill(size)
        c.interpolationQuality = .high
        c.draw(image, in: size)
        return c.makeImage()
    }

    private static func jpeg(_ image: CGImage, _ quality: Double) -> Data? {
        let data = NSMutableData()
        guard let to = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(to, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(to) ? data as Data : nil
    }
}

extension Feedback {
    /// The pictures follow the words in a journey of their own, so that nothing that happens to them can hold the words up, and a bot that knows no pictures still takes the words.
    /// `reply` is the link that came back for the words: only whoever wrote them has it.
    public static func send(_ pictures: [FeedbackPicture], after reply: URL, to address: URL, progress: @escaping @Sendable (Double) -> Void) async throws(Trouble) {
        guard let ticket = ticket(reply) else { throw .refused }
        let mark = "cubeam-\(UUID().uuidString)"
        // Idle for so long, not altogether: three pictures take a while on a slow line.
        var request = URLRequest(url: address.appending(path: "rasm"), timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(mark)", forHTTPHeaderField: "Content-Type")
        request.setValue(ticket, forHTTPHeaderField: "X-Fikr")
        request.setValue("Cubeam", forHTTPHeaderField: "User-Agent")
        request.setValue("*", forHTTPHeaderField: "Accept-Language")
        let session = AIClient.session()
        defer { session.finishTasksAndInvalidate() }
        guard let (_, response) = try? await session.upload(for: request, from: form(pictures, mark), delegate: Upload(progress)) else { throw .offline }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return
        case 403: throw .blocked
        default: throw .refused
        }
    }

    /// The journal goes after the words too, and exactly as `JournalText` shows it.
    public static func send(_ journal: JournalText, after reply: URL, to address: URL) async throws(Trouble) {
        guard let ticket = ticket(reply), let body = try? JSONEncoder().encode(["text": journal.text]) else { throw .refused }
        var request = URLRequest(url: address.appending(path: "jurnal"), timeoutInterval: 30)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(ticket, forHTTPHeaderField: "X-Fikr")
        request.setValue("Cubeam", forHTTPHeaderField: "User-Agent")
        request.setValue("*", forHTTPHeaderField: "Accept-Language")
        let session = AIClient.session()
        defer { session.finishTasksAndInvalidate() }
        guard let (_, response) = try? await session.data(for: request) else { throw .offline }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return
        case 403: throw .blocked
        default: throw .refused
        }
    }

    static func ticket(_ reply: URL) -> String? {
        URLComponents(url: reply, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "start" }?.value.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// The names of the files are not in it, only the order.
    static func form(_ pictures: [FeedbackPicture], _ mark: String) -> Data {
        var body = Data()
        for (i, p) in pictures.enumerated() {
            body += Data("--\(mark)\r\nContent-Disposition: form-data; name=\"rasm\"; filename=\"\(i + 1).jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8) + p.jpeg + Data("\r\n".utf8)
        }
        return body + Data("--\(mark)--\r\n".utf8)
    }

    private final class Upload: NSObject, URLSessionTaskDelegate {
        let progress: @Sendable (Double) -> Void
        init(_ progress: @escaping @Sendable (Double) -> Void) { self.progress = progress }
        func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64, totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
            if totalBytesExpectedToSend > 0 { progress(Double(totalBytesSent) / Double(totalBytesExpectedToSend)) }
        }
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest) async -> URLRequest? { nil }
    }
}
