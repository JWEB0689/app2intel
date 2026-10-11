// ScanningView.swift
// app2intel-converter
//
// Displays inspection and extraction activity.
// Requirements: 5.1

import SwiftUI

struct ScanningView: View {
    @Bindable var viewModel: ConverterViewModel

    var message: String {
        switch viewModel.state {
        case .resolving:
            return "Extracting package contents…"
        case .scanning(let url):
            return "Scanning Mach-O binaries in \(url.lastPathComponent)…"
        default:
            return "Inspecting application…"
        }
    }

    var body: some View {
        VStack(spacing: 20) {
            ProgressView()
                .scaleEffect(1.4)

            Text(message)
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }
}
