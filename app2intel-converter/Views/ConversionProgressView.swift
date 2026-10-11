// ConversionProgressView.swift
// app2intel-converter
//
// Shows live progress during thinning and codesigning.
// Requirements: 5.1, 5.2, 5.3

import SwiftUI

struct ConversionProgressView: View {
    @Bindable var viewModel: ConverterViewModel

    var body: some View {
        if case .converting(let progress) = viewModel.state {
            VStack(spacing: 20) {
                ProgressView(
                    value: Double(progress.completedCount),
                    total: max(Double(progress.totalCount), 1.0)
                )
                .progressViewStyle(.linear)
                .padding(.horizontal, 32)

                VStack(spacing: 6) {
                    Text("Converting bundle to Intel (x86_64)…")
                        .font(.headline)

                    if progress.totalCount > 0 {
                        Text("Thinning \(progress.completedCount) of \(progress.totalCount): \(progress.currentFile)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    } else {
                        Text("Copying bundle…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
