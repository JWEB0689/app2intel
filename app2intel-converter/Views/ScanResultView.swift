// ScanResultView.swift
// app2intel-converter
//
// Shows architecture scan details and offers the Convert action.
// Requirements: 3.6, 3.7, 3.8, 3.9, 4.1

import SwiftUI

struct ScanResultView: View {
    @Bindable var viewModel: ConverterViewModel

    var body: some View {
        if case .scanComplete(let result, let sourceApp) = viewModel.state {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title)
                        .foregroundStyle(.green)
                        .accessibilityHidden(true) // Decorative image, hide from screen readers

                    VStack(alignment: .leading, spacing: 2) {
                        Text(sourceApp.lastPathComponent)
                            .font(.title2)
                            .fontWeight(.semibold)

                        Text("Scan complete — ready to convert")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.bottom, 8)

                Divider()

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Universal Binaries (to be thinned):", systemImage: "arrow.triangle.swap")
                        Spacer()
                        Text("\(result.universalBinaries.count)")
                            .fontWeight(.medium)
                    }

                    HStack {
                        Label("Intel-only Binaries (unchanged):", systemImage: "cpu")
                        Spacer()
                        Text("\(result.intelOnlyBinaries.count)")
                            .fontWeight(.medium)
                    }

                    HStack {
                        Label("Total Mach-O Binaries:", systemImage: "shippingbox")
                        Spacer()
                        Text("\(result.totalBinaryCount)")
                            .fontWeight(.bold)
                    }
                }
                .font(.body)
                .padding(.vertical, 4)

                if !result.blockerBinaries.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("ARM64-only blockers:", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .font(.headline)

                        ScrollView {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(result.blockerBinaries, id: \.relativePath) { binary in
                                    Text("• \(binary.relativePath)")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 90)
                    }
                }

                Spacer()

                HStack {
                    Button("Cancel") {
                        viewModel.handleClear()
                    }
                    .keyboardShortcut(.cancelAction)

                    Spacer()

                    Button("Convert to Intel…") {
                        viewModel.startConversion()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!viewModel.canConvert)
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
