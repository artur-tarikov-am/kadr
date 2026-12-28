import AppKit

// invoices                  shows a made-up window behind all others and prints its id
// letter [<picture>]        the same with a message, before or after the picture is pasted into it
// copied <folder>           writes the PNG that ⌘C gives
// movie <folder>            writes the raw frames of the animation
// rounded <picture>         writes the picture with the white corners of its window cut off
let arguments = Array(CommandLine.arguments.dropFirst())
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.finishLaunching()

switch arguments.first {
case "invoices":
    show(InvoicesWindow(), title: "Invoices", size: NSSize(width: 900, height: 486))
case "letter":
    let picture = arguments.dropFirst().first.flatMap(NSImage.init(contentsOfFile:))
    show(LetterWindow(picture: picture), title: "New Message", size: NSSize(width: 312, height: 358))
case "copied":
    write(Demo(folder: URL(filePath: arguments[1])).copied())
case "movie":
    Demo(folder: URL(filePath: arguments[1])).play()
case "rounded":
    write(try rounded(URL(filePath: arguments[1])))
default:
    fatalError("make.sh shows how to call it")
}

func write(_ data: Data) {
    try? FileHandle.standardOutput.write(contentsOf: data)
}
