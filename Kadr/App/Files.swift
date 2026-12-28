import Foundation

extension URL {
    /// A place for a picture that only has to live until it is pasted or read.
    static func temporaryKadrFile(_ name: String) throws -> URL {
        let folder = URL.temporaryDirectory.appending(path: "Kadr")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: name)
    }
}

extension FormatStyle where Self == Date.VerbatimFormatStyle {
    static var fileName: Self {
        Date.VerbatimFormatStyle(
            format: "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) at \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)).\(minute: .twoDigits).\(second: .twoDigits)",
            timeZone: .current, calendar: .current
        )
    }
}
