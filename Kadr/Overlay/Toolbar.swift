import KadrKit
import SwiftUI

struct Toolbar: View {
    let holder: PenHolder
    let isSketchEmpty: Bool
    let perform: (Command) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(Tool.allCases.enumerated()), id: \.element) { index, tool in
                button(tool.title, tool.symbol, key: "\(index + 1)") { perform(.pick(tool)) }
                    .buttonStyle(ToolbarButtonStyle(isOn: holder.pen.tool == tool))
            }
            separator
            ForEach(Ink.allCases, id: \.self) { ink in
                InkButton(ink: ink, isOn: holder.pen.ink == ink) { holder.pen.ink = ink }
            }
            .disabled(holder.pen.tool == .censor)
            separator
            button("Undo", "arrow.uturn.backward", key: "⌘Z") { perform(.undo) }
                .disabled(isSketchEmpty)
            button("Record GIF", "record.circle", key: "⌘R") { perform(.record) }
                .disabled(!isSketchEmpty)
            button("Save", "square.and.arrow.down", key: "⌘S") { perform(.save) }
            button("Close", "xmark", key: "Esc") { perform(.close) }
            button("Copy", "doc.on.doc", key: "⌘C") { perform(.copy) }
                .buttonStyle(ToolbarButtonStyle(isAccented: true))
        }
        .buttonStyle(ToolbarButtonStyle())
        .padding(5)
        .background(Color(white: 0.14), in: .rect(cornerRadius: 11))
        .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(.white.opacity(0.16)) }
        .environment(\.colorScheme, .dark)
        .fixedSize()
    }

    private var separator: some View {
        Rectangle().fill(.white.opacity(0.16)).frame(width: 1, height: 18).padding(.horizontal, 5)
    }

    private func button(_ title: String, _ symbol: String, key: String, action: @escaping () -> Void) -> some View {
        Button(title, systemImage: symbol, action: action).help("\(title) (\(key))")
    }
}

struct SizeLabel: View {
    let pixels: CGSize

    var body: some View {
        Text(verbatim: "\(Int(pixels.width)) × \(Int(pixels.height))")
            .font(.system(size: 11, weight: .medium).monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color(white: 0.14), in: .rect(cornerRadius: 5))
            .fixedSize()
    }
}

private struct InkButton: View {
    let ink: Ink
    let isOn: Bool
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Circle()
                .fill(Color(cgColor: ink.color))
                .frame(width: 14, height: 14)
                .padding(3)
                .overlay { Circle().strokeBorder(.white, lineWidth: isOn ? 1.5 : 0) }
                .frame(width: 24, height: 28)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.3)
        .help(ink.title)
    }
}

private struct ToolbarButtonStyle: ButtonStyle {
    var isOn = false
    var isAccented = false
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.white.opacity(isEnabled ? 1 : 0.3))
            .frame(width: 32, height: 28)
            .background(background(isPressed: configuration.isPressed), in: .rect(cornerRadius: 7))
            .contentShape(.rect)
            .onHover { isHovered = $0 }
    }

    private func background(isPressed: Bool) -> Color {
        if isAccented { return .accentColor.opacity(isPressed ? 0.7 : isHovered ? 0.85 : 1) }
        if isOn { return .white.opacity(0.24) }
        return .white.opacity(isHovered && isEnabled ? isPressed ? 0.18 : 0.1 : 0)
    }
}

private extension Tool {
    var title: String {
        switch self {
        case .arrow: "Arrow"
        case .rectangle: "Rectangle"
        case .censor: "Censor"
        }
    }

    var symbol: String {
        switch self {
        case .arrow: "arrow.up.right"
        case .rectangle: "rectangle"
        case .censor: "checkerboard.rectangle"
        }
    }
}

private extension Ink {
    var title: String {
        switch self {
        case .red: "Red"
        case .yellow: "Yellow"
        case .green: "Green"
        case .blue: "Blue"
        }
    }
}
