// SuccessView.swift
// app2intel-converter
//
// Confirms successful conversion and provides finder revelation.
// Requirements: 4.6, 4.7, 5.4

import SwiftUI

struct SuccessView: View {
    @Bindable var viewModel: ConverterViewModel

    var body: some View {
        if case .success(let outputURL, let warnings) = viewModel.state {
            VStack(spacing: 20) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.green)

                VStack(spacing: 6) {
                    Text("Conversion Complete!")
                        .font(.title2)
                        .fontWeight(.semibold)

                    Text(outputURL.lastPathComponent)
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    Text("App bundle has been converted to Intel (x86_64).")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if !warnings.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Signing Warning:", systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(.orange)

                        ForEach(warnings, id: \.self) { warning in
                            switch warning {
                            case .codesignFailed(let stderr):
                                Text("Ad-hoc codesign exited with a warning. The app was created, but you may need to re-sign it manually or right-click > Open on first launch.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if !stderr.isEmpty {
                                    Text(stderr)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(3)
                                }
                            }
                        }
                    }
                    .padding(12)
                    .background(Color.orange.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .padding(.horizontal, 20)
                }

                HStack(spacing: 16) {
                    Button("Convert Another") {
                        viewModel.handleClear()
                    }

                    Button("Reveal in Finder") {
                        viewModel.revealInFinder(url: outputURL)
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                }
                .padding(.top, 8)
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
