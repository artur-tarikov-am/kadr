import SwiftUI

/// An invoice whose total forgets the discount.
struct InvoicesWindow: View {
    private struct Invoice: Identifiable, Hashable {
        let id: Int
        let client, amount, state: String
    }

    private static let invoices = [
        Invoice(id: 1042, client: "Harbor Bakery", amount: "$480.00", state: "Due Jan 15"),
        Invoice(id: 1041, client: "Blue Heron Studio", amount: "$1,240.00", state: "Paid Dec 21"),
        Invoice(id: 1040, client: "Kestrel Logistics", amount: "$3,075.00", state: "Paid Dec 18"),
        Invoice(id: 1039, client: "Paper Lantern", amount: "$96.00", state: "Paid Dec 9"),
        Invoice(id: 1038, client: "North Quay Rowing", amount: "$640.00", state: "Paid Dec 2"),
        Invoice(id: 1037, client: "Harbor Bakery", amount: "$360.00", state: "Paid Nov 27"),
    ]

    @State private var selection: Invoice? = invoices[0]

    var body: some View {
        NavigationSplitView {
            List(Self.invoices, selection: $selection) { invoice in
                VStack(alignment: .leading, spacing: 3) {
                    line(invoice.client, invoice.amount).fontWeight(.medium)
                    line("No. \(String(invoice.id))", invoice.state).font(.caption).foregroundStyle(.secondary)
                }
                .padding(.vertical, 5)
                .tag(invoice)
            }
            .navigationSplitViewColumnWidth(262)
        } detail: {
            detail
        }
        .toolbar {
            ToolbarItemGroup {
                Button("Print", systemImage: "printer") {}
                Button("Share", systemImage: "square.and.arrow.up") {}
                Button("New invoice", systemImage: "plus") {}
            }
        }
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Invoice 1042").font(.system(size: 26, weight: .bold))
                Spacer()
                Text("Due Jan 15, 2027").foregroundStyle(.secondary)
            }
            .padding(.bottom, 22)
            Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 9) {
                field("Client", "Harbor Bakery")
                field("Contact", "maria.lindqvist@harborbakery.example")
                field("Card on file", "4242 4242 4242 4242")
            }
            .padding(.bottom, 26)
            VStack(spacing: 0) {
                row("Menu design", "8 h × $45.00", "$360.00")
                Divider()
                row("Printed menus", "40 × $3.00", "$120.00")
                Divider()
                row("Subtotal", "", "$480.00")
                Divider()
                row("Returning client discount", "10%", "−$48.00")
                Divider()
                row("Total", "", "$480.00").font(.system(size: 17, weight: .semibold))
            }
            .padding(.horizontal, 16)
            .background(.background, in: .rect(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.separator) }
            Spacer(minLength: 0)
        }
        .font(.system(size: 14))
        .padding(28)
    }

    private func line(_ left: String, _ right: String) -> some View {
        HStack {
            Text(left)
            Spacer()
            Text(right).monospacedDigit()
        }
    }

    private func field(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(.secondary)
            Text(value)
        }
    }

    private func row(_ name: String, _ detail: String, _ amount: String) -> some View {
        HStack {
            Text(name)
            Spacer()
            Text(detail).foregroundStyle(.secondary)
            Text(amount).monospacedDigit().frame(width: 110, alignment: .trailing)
        }
        .padding(.vertical, 12)
    }
}

/// The message the picture goes into.
struct LetterWindow: View {
    let picture: NSImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            line("To:", "Nora")
            Divider()
            line("Subject:", "Invoice 1042")
            Divider()
            Text("The discount never reaches the total.").padding(.vertical, 12)
            if let picture {
                Image(nsImage: picture)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .overlay { Rectangle().strokeBorder(.black.opacity(0.12), lineWidth: 0.5) }
            } else {
                Rectangle().fill(.blue).frame(width: 1.5, height: 17)
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 16)
        .background(.white)
        .toolbar { Button("Send", systemImage: "paperplane") {} }
    }

    private func line(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name).foregroundStyle(.secondary)
            Text(value)
        }
        .padding(.vertical, 8)
    }
}

/// Keeps the window behind all others until the process is killed.
func show(_ content: some View, title: String, size: NSSize) {
    let window = StageWindow(
        contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
        backing: .buffered, defer: false
    )
    window.title = title
    window.appearance = NSAppearance(named: .aqua)
    window.contentViewController = NSHostingController(rootView: content.environment(\.controlActiveState, .key).tint(.blue))
    window.setContentSize(size)
    window.center()
    window.orderBack(nil)
    print(window.windowNumber)
    fflush(stdout)
    NSApplication.shared.run()
}

/// Looks active, but never takes the keyboard from the app in front.
private final class StageWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }

    // Private methods of NSWindow that color the title bar.
    @objc func _hasActiveAppearance() -> Bool { true }
    @objc func _hasActiveControls() -> Bool { true }
    @objc func _hasKeyAppearance() -> Bool { true }
    @objc func _hasMainAppearance() -> Bool { true }
}
