import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct CheckView: View {
    private enum Purpose {
        case pick, look
    }

    let probe: Probe
    @State private var purpose = Purpose.pick
    @State private var isPicking = false
    @State private var hasCopied = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Pick a folder") { start(.pick) }
                        .accessibilityIdentifier("pick")
                    if let message = probe.message {
                        Text(message).accessibilityIdentifier("message")
                    }
                } footer: {
                    Text("Install \(probe.install). In the folder: \(count(ours: true)) from this install, \(count(ours: false)) from earlier ones.")
                        .accessibilityIdentifier("count")
                }
                Section("Checks, in order") {
                    ForEach(Check.allCases) { check in
                        row(check, probe.outcome(of: check))
                    }
                }
                Section {
                    Button("Name a folder") { start(.look) }
                        .accessibilityIdentifier("look")
                    ForEach(Array(probe.looks.enumerated()), id: \.offset) { _, place in
                        Text(place.kind.rawValue)
                    }
                } footer: {
                    Text("Do this last. Pick a folder in iCloud Drive and see if it's called that. Nothing is written.")
                }
                Section {
                    Button(hasCopied ? "Copied" : "Copy results") {
                        UIPasteboard.general.string = probe.report
                        hasCopied = true
                    }
                    .accessibilityIdentifier("copy")
                }
            }
            .navigationTitle("Folder Check")
            .fileImporter(isPresented: $isPicking, allowedContentTypes: [.folder]) { result in
                switch (result, purpose) {
                case (.success(let url), .pick): probe.pick(url)
                case (.success(let url), .look): probe.look(at: url)
                case (.failure(let error), _): probe.pickFailed(error)
                }
                hasCopied = false
            }
        }
    }

    private func start(_ purpose: Purpose) {
        self.purpose = purpose
        isPicking = true
    }

    private func count(ours: Bool) -> Int {
        probe.inFolder.count { ($0.install == probe.install) == ours }
    }

    private func row(_ check: Check, _ outcome: Check.Outcome) -> some View {
        let (icon, color, state, detail): (String, Color, String, String) = switch outcome {
        case .waiting: ("circle", .secondary, "waiting", check.step)
        case .passed(let when): ("checkmark.circle.fill", .green, "passed", when)
        case .failed(let why): ("xmark.circle.fill", .red, "failed", why)
        }
        return Label {
            VStack(alignment: .leading) {
                Text(check.rawValue)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: icon).foregroundStyle(color)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(check.rawValue): \(state). \(detail)")
        .accessibilityIdentifier("check-\(check)")
    }
}
