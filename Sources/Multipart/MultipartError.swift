// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Errors thrown by ``Multipart/parse(_:boundary:)``.
///
/// This enum is not frozen: a later minor release may add cases. Include a
/// `default:` case when you `switch` over it.
public enum MultipartError: Error, Equatable, Sendable {
    /// Boundary string was empty or contained characters not allowed in
    /// RFC 2046 boundary values.
    case invalidBoundary

    /// Body did not contain `--<boundary>` anywhere — not a multipart body
    /// for this boundary.
    case missingInitialBoundary

    /// A part started but never reached its closing boundary delimiter.
    case unterminatedPart

    /// Header section did not end with a blank `\r\n` line.
    case missingBlankLineAfterHeaders

    /// A header line did not contain a `:` separator, or the name had
    /// non-token characters.
    case invalidHeader(String)
}
