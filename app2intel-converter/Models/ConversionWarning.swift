/// A non-fatal warning surfaced alongside a successful conversion result.
///
/// `ConversionWarning` is produced when `codesign --force --deep --sign -`
/// exits with a non-zero status. The output bundle is kept intact; the user
/// is advised to re-sign manually.
enum ConversionWarning: Equatable, Hashable, Sendable {
    /// Ad-hoc code signing failed.
    ///
    /// - Parameter stderr: The standard error output captured from the
    ///   `codesign` invocation, suitable for display in the UI.
    case codesignFailed(stderr: String)
}
