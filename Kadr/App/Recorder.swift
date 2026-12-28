import CoreMedia
import KadrKit
import ScreenCaptureKit
import VideoToolbox

/// Records an area of a display as a GIF. Kadr's own windows never get into it.
final class Recorder {
    private static let framesPerSecond: CMTimeScale = 20

    private let area: ScreenArea
    private let (ending, end) = AsyncStream.makeStream(of: Never.self)

    init(_ area: ScreenArea) {
        self.area = area
    }

    func stop() {
        end.finish()
    }

    /// Returns after `stop` or when macOS ends the recording. There is no file if not a single frame has come by then.
    func run() async throws -> URL? {
        let frame = RecordingFrame(around: area)
        frame.orderFrontRegardless()
        defer { frame.orderOut(nil) }

        let configuration = SCStreamConfiguration()
        configuration.sourceRect = area.rect
        configuration.width = Int(area.rect.width)
        configuration.height = Int(area.rect.height)
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: Self.framesPerSecond)
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.colorSpaceName = CGColorSpace.sRGB

        let file = try URL.temporaryKadrFile("Recording \(Date.now.formatted(.fileName)).gif")
        let film = Film(try GIFWriter(file, width: configuration.width, height: configuration.height), end: end)
        let filter = try await Camera.filter(area.display.displayID)
        let stream = SCStream(filter: filter, configuration: configuration, delegate: film)
        try stream.addStreamOutput(film, type: .screen, sampleHandlerQueue: film.queue)
        try await stream.startCapture()
        for await _ in ending {}
        try? await stream.stopCapture()
        return try film.finish() ? file : nil
    }
}

/// Takes frames from the stream on its own queue, the only place where the writer is touched.
private nonisolated final class Film: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    let queue = DispatchQueue(label: "dev.tarikov.kadr.film", qos: .userInitiated)
    private let writer: GIFWriter
    private let end: AsyncStream<Never>.Continuation
    private var failure: (any Error)?

    init(_ writer: GIFWriter, end: AsyncStream<Never>.Continuation) {
        self.writer = writer
        self.end = end
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard failure == nil, let pixels = sample.imageBuffer else { return }
        var image: CGImage?
        VTCreateCGImageFromCVPixelBuffer(pixels, options: nil, imageOut: &image)
        guard let image else { return }
        do {
            try writer.add(image, at: sample.presentationTimeStamp.seconds)
        } catch {
            failure = error
            end.finish()
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: any Error) {
        end.finish()
    }

    /// Says whether there is anything in the file.
    func finish() throws -> Bool {
        try queue.sync {
            if let failure { throw failure }
            try writer.finish(at: CMClock.hostTimeClock.time.seconds)
            return !writer.isEmpty
        }
    }
}
