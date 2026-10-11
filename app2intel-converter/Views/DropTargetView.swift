// DropTargetView.swift
// app2intel-converter
//
// Drop zone interface for accepting .app, .zip, or .dmg input packages.
// Requirements: 1.1, 1.2, 1.3, 1.4, 5.3

import SwiftUI
import UniformTypeIdentifiers

struct DropTargetView: View {
    @Bindable var viewModel: ConverterViewModel
    @State private var isTargeted = false

    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(
                        isTargeted ? Color.accentColor : Color.secondary.opacity(0.4),
                        style: StrokeStyle(lineWidth: 2, dash: [8, 6])
                    )
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(isTargeted ? Color.accentColor.opacity(0.08) : Color.clear)
                    )

                VStack(spacing: 14) {
                    Image(systemName: "arrow.down.app")
                        .font(.system(size: 48, weight: .light))
                        .foregroundStyle(isTargeted ? Color.accentColor : Color.secondary)

                    Text("Drop macOS App Here")
                        .font(.title2)
                        .fontWeight(.semibold)

                    Text("Accepts .app, .zip, or .dmg packages")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Button("Choose Package…") {
                        openFileDialog()
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 4)
                }
                .padding(32)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(24)
            .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
                guard viewModel.acceptsDrops else { return false }
                Task {
                    await viewModel.handleDrop(providers: providers)
                }
                return true
            }
            .disabled(!viewModel.acceptsDrops)
            .opacity(viewModel.isRunning ? 0.5 : 1.0)
        }
    }

    private func openFileDialog() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [
            UTType.application,
            UTType.zip,
            UTType.diskImage
        ]

        if panel.runModal() == .OK, let url = panel.url {
            Task {
                await viewModel.processInput(url)
            }
        }
    }
}
