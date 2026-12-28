import AppKit

extension NSApplication {
    /// Kadr comes to the front only for its own dialog and then gives the focus back to the app under it.
    @discardableResult
    func inFront<Answer>(_ dialog: () -> Answer) -> Answer {
        activate()
        defer { hide(nil) }
        return dialog()
    }
}

/// macOS ignores cursor changes from an app that is not active, and the overlay never activates Kadr.
/// Only a private function lifts that; without it the overlay keeps the plain arrow and works all the same.
func allowCursorChangesInBackground() {
    typealias MainConnection = @convention(c) () -> Int32
    typealias SetProperty = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
    let everyLibrary = UnsafeMutableRawPointer(bitPattern: -2)
    guard let mainConnection = dlsym(everyLibrary, "CGSMainConnectionID"),
          let setProperty = dlsym(everyLibrary, "CGSSetConnectionProperty")
    else { return }
    let connection = unsafeBitCast(mainConnection, to: MainConnection.self)()
    _ = unsafeBitCast(setProperty, to: SetProperty.self)(
        connection, connection, "SetsCursorInBackground" as CFString, kCFBooleanTrue
    )
}
