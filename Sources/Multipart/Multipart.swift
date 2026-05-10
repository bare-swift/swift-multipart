// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes

/// Sendable, Foundation-free [RFC 7578](https://www.rfc-editor.org/rfc/rfc7578.html)
/// multipart/form-data parser + serializer.
///
/// `Multipart.parse(_:boundary:)` walks a single `Bytes` body using the
/// boundary string from the surrounding `Content-Type: multipart/form-data;
/// boundary=...` header (parse that header with **swift-mime** to extract
/// the parameter). `Multipart.serialize(_:boundary:)` does the reverse.
///
/// ```swift
/// import Multipart
/// import MIME
/// import Bytes
///
/// // Extract boundary from the Content-Type header:
/// let ct = try MIMEType.parse("multipart/form-data; boundary=----abc123")
/// let boundary = ct.parameter(named: "boundary")!
///
/// // Parse the body:
/// let parts = try Multipart.parse(body, boundary: boundary)
/// for part in parts {
///     print("\(part.name ?? "?"): \(part.body.count) bytes")
/// }
/// ```
///
/// **v0.1 scope:** form-data semantics specifically. Each part is expected
/// to carry a `Content-Disposition: form-data; name="..."` header per
/// RFC 7578 § 4.2. Bodies arriving as `multipart/mixed` or other multipart
/// subtypes parse structurally but the form-data convenience accessors
/// (``Part/name``, ``Part/filename``) return `nil` if the disposition
/// doesn't match. v0.2 may generalize.
public enum Multipart: Sendable {
    /// Parse a multipart body using the given boundary string. The boundary
    /// is the inner value (no leading `--`); typical lengths are 16–70 chars.
    public static func parse(_ body: Bytes, boundary: String) throws(MultipartError) -> [Part] {
        try Parser.parse(body, boundary: boundary)
    }

    /// Serialize an array of parts into a multipart body using the given
    /// boundary. The caller is responsible for making the boundary unique
    /// enough not to appear inside any part's body or headers per RFC 7578.
    public static func serialize(_ parts: [Part], boundary: String) -> Bytes {
        Serializer.serialize(parts, boundary: boundary)
    }
}
