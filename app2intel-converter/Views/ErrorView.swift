// ErrorView.swift
// app2intel-converter
//
// Surfaces errors and guidance to the user.
// Requirements: 2.3, 2.4, 3.6, 3.7, 6.1, 6.2, 6.3, 6.4

import SwiftUI

struct ErrorView: View {
    @Bindable var viewModel: ConverterViewModel

    var body: some View {
        if case .failure(let error) = viewModel.state {
            VStack(spacing: 20) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.orange)

                VStack(spacing: 8) {
                    Text("Conversion Could Not Complete")
                        .font(.title2)
                        .fontWeight(.semibold)

                    ScrollView {
                        Text(error.localizedDescription)
                            .font(.body)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 16)
                    }
                    .frame(maxHeight: 140)
                }

                Button("Try Again") {
                    viewModel.handleClear()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .padding(.top, 8)
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
