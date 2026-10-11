// ContentView.swift
// app2intel-converter
//
// Root view routing across application lifecycle states.
// Requirements: 5.1, 5.3

import SwiftUI

public struct ContentView: View {
    @State private var viewModel = ConverterViewModel()

    public init() {}

    public var body: some View {
        Group {
            switch viewModel.state {
            case .idle, .inputAccepted:
                DropTargetView(viewModel: viewModel)
            case .resolving, .scanning:
                ScanningView(viewModel: viewModel)
            case .scanComplete:
                ScanResultView(viewModel: viewModel)
            case .converting:
                ConversionProgressView(viewModel: viewModel)
            case .success:
                SuccessView(viewModel: viewModel)
            case .failure:
                ErrorView(viewModel: viewModel)
            }
        }
        .frame(minWidth: 500, minHeight: 340)
    }
}
