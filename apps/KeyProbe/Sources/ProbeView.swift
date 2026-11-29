// SPDX-License-Identifier: Apache-2.0
// THROWAWAY SPIKE (portview-w3-probe): never merged.
import SwiftUI

/// The whole probe on one screen. Nothing here scrolls or takes keyboard focus, so the probe's
/// own interface does not compete with the capture view for keys.
struct ProbeView: View {
    private let log = ProbeLog.shared
    @State private var confirmStartOver = false

    var body: some View {
        let step = log.step
        VStack(alignment: .leading, spacing: 10) {
            if log.writeFailed {
                Text("THE LOG IS NOT BEING SAVED. Stop here and tell the lead agent.")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red, in: RoundedRectangle(cornerRadius: 10))
            }
            header(step)
            ask(step)
            captureBox(step)
            answers
            held
            tail
            footer
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.systemBackground))
        .task {
            // Verification aid: `-selfTest` walks every item by itself, to prove each
            // arrangement loads and takes focus. Never set in a sitting.
            guard ProcessInfo.processInfo.arguments.contains("-selfTest") else { return }
            while !log.finished {
                try? await Task.sleep(for: .milliseconds(250))
                log.answer("selftest")
            }
        }
    }

    private func header(_ step: ProbeStep) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(step.id)  ·  step \(log.stepIndex + 1) of \(ProbeScript.steps.count)  ·  \(step.arrangement.label)")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            Text("script \(ProbeScript.fingerprint)")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            Text(step.title).font(.title3.bold())
            Text(step.hint).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func ask(_ step: ProbeStep) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(log.finished ? "Finished" : "\(log.marker)  ·  \(log.itemIndex + 1) of \(step.items.count)")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
            Text(log.finished ? "All done. Tap “Share log” below and AirDrop the file to your Mac." : step.items[log.itemIndex])
                .font(.title2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private func captureBox(_ step: ProbeStep) -> some View {
        ZStack(alignment: .topTrailing) {
            CaptureHost(arrangement: step.arrangement, log: log)
                .id(step.arrangement)
            Text(log.listening ? "listening" : "NOT LISTENING: tap this box")
                .font(.caption.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .foregroundStyle(.white)
                .background(log.listening ? Color.green : Color.red, in: Capsule())
                .padding(6)
                .allowsHitTesting(false)
        }
        .frame(height: step.arrangement == .textView ? 110 : 56)
        .background(Color(.systemGray5), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(log.listening ? Color.green : Color.red, lineWidth: 2))
    }

    private var answers: some View {
        HStack(spacing: 10) {
            answer("Done", "nothing else happened", "none", .green)
            answer("Done", "the iPad reacted", "reacted", .orange)
            answer("Skip", "no such key, or could not do it", "skipped", .gray)
        }
        .disabled(log.finished)
    }

    private func answer(_ title: String, _ detail: String, _ result: String, _ color: Color) -> some View {
        Button {
            log.answer(result)
        } label: {
            VStack(spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.caption)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
        }
        .buttonStyle(.borderedProminent)
        .tint(color)
        .focusable(false)
    }

    private var held: some View {
        Text("held (responder): \(log.heldResponderText)    held (GameController): \(log.heldGCText)")
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }

    private var tail: some View {
        // An overlay, so the log takes whatever room is left and can never push the
        // instructions off the screen.
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(log.tail.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(size: 11, design: .monospaced))
                            .lineLimit(1)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .clipped()
            .allowsHitTesting(false)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Button("Back") { log.back() }.focusable(false)
            Button("Restart this step") { log.restartStep() }.focusable(false)
            ShareLink(item: log.fileURL) { Label("Share log", systemImage: "square.and.arrow.up") }
                .focusable(false)
            Spacer()
            Text("\(log.fileURL.lastPathComponent) · \(log.lineCount) lines")
                .font(.caption2.monospaced())
                .foregroundStyle(.secondary)
                .lineLimit(1)
            if confirmStartOver {
                Button("Really start over", role: .destructive) {
                    confirmStartOver = false
                    log.startOver()
                }
                .focusable(false)
                Button("Cancel") { confirmStartOver = false }.focusable(false)
            } else {
                Button("Start over") { confirmStartOver = true }.focusable(false)
            }
        }
        .buttonStyle(.bordered)
    }
}
