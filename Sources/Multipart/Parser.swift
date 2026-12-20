// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes

/// RFC 7578 multipart/form-data parser. Walks a single `Bytes` body
/// using a known boundary string. The parser locates each
/// `\r\n--<boundary>` delimiter, splits each part into headers + body,
/// and stops at the closing `\r\n--<boundary>--` delimiter.
///
/// **Boundary detection is byte-level**, not text-level — bodies may
/// contain arbitrary binary data (file uploads). RFC 7578 § 4.1 says
/// the boundary string must be unique enough not to appear inside any
/// part's body or headers; the parser trusts that constraint.
enum Parser {
    static func parse(_ body: Bytes, boundary: String) throws(MultipartError) -> [Multipart.Part] {
        let raw = body.storage
        let boundaryBytes = makeBoundaryBytes(boundary)
        if boundaryBytes.isEmpty {
            throw .invalidBoundary
        }

        // Locate the first occurrence of `--<boundary>` anywhere. RFC 7578
        // allows preamble before the first delimiter (and epilogue after
        // the last); we skip both.
        var firstDelim: [UInt8] = [0x2D, 0x2D]  // "--"
        firstDelim.append(contentsOf: boundaryBytes)
        guard let firstStart = findSubsequence(raw, firstDelim, from: 0) else {
            throw .missingInitialBoundary
        }
        var cursor = firstStart + firstDelim.count
        // Closing form `--<boundary>--` ends parsing.
        if cursor + 1 < raw.count, raw[cursor] == 0x2D, raw[cursor + 1] == 0x2D {
            return []  // empty multipart body
        }
        // Otherwise there must be a CRLF before the first part's headers.
        cursor = try expectCRLF(raw, at: cursor)

        var parts: [Multipart.Part] = []

        // Each iteration: read headers, then body up to the next delimiter.
        // The "next delimiter" lives at `\r\n--<boundary>` to avoid false
        // matches inside the body (the leading CRLF is part of the
        // delimiter per RFC 7578).
        var nextDelim: [UInt8] = [0x0D, 0x0A, 0x2D, 0x2D]
        nextDelim.append(contentsOf: boundaryBytes)

        while true {
            // 1. Headers: read CRLF-terminated lines until a blank line.
            var headers: [Multipart.Header] = []
            while true {
                guard let lineEnd = findSubsequence(raw, [0x0D, 0x0A], from: cursor) else {
                    throw .missingBlankLineAfterHeaders
                }
                if lineEnd == cursor {
                    // Blank line → end of headers.
                    cursor = lineEnd + 2
                    break
                }
                let lineBytes = Array(raw[cursor..<lineEnd])
                let header = try parseHeaderLine(lineBytes)
                headers.append(header)
                cursor = lineEnd + 2
            }

            // 2. Body: scan until the next delimiter.
            guard let bodyEnd = findSubsequence(raw, nextDelim, from: cursor) else {
                throw .unterminatedPart
            }
            var bodyBytes = Bytes(reservingCapacity: bodyEnd - cursor)
            for i in cursor..<bodyEnd {
                bodyBytes.append(raw[i])
            }
            parts.append(Multipart.Part(headers: headers, body: bodyBytes))
            cursor = bodyEnd + nextDelim.count

            // 3. After the delimiter, either `--` (closing) or CRLF (next part).
            if cursor + 1 < raw.count, raw[cursor] == 0x2D, raw[cursor + 1] == 0x2D {
                return parts
            }
            cursor = try expectCRLF(raw, at: cursor)
        }
    }

    // MARK: - Helpers

    /// Validate the boundary per RFC 2046's `bcharsnospace` (the form-
    /// data spec inherits this restriction). Conservative: accept the
    /// common subset of ASCII alphanumerics + a few punctuation marks.
    /// Empty boundary → invalid.
    private static func makeBoundaryBytes(_ s: String) -> [UInt8] {
        if s.isEmpty { return [] }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(s.utf8.count)
        for byte in s.utf8 {
            // Liberal accept: anything printable ASCII except whitespace.
            // RFC 2046 specifies `bcharsnospace = DIGIT / ALPHA / "'" /
            //   "(" / ")" / "+" / "_" / "," / "-" / "." / "/" / ":" /
            //   "=" / "?"`. This check is more permissive.
            if byte < 0x21 || byte > 0x7E { return [] }
            bytes.append(byte)
        }
        return bytes
    }

    /// Find `needle` in `haystack[from...]` and return its starting
    /// offset, or nil if not found. Boyer-Moore would be faster but
    /// boundary needles are short (~20–70 bytes) and the corpus is one
    /// HTTP body — a naive scan is fine.
    static func findSubsequence(
        _ haystack: ContiguousArray<UInt8>,
        _ needle: [UInt8],
        from start: Int
    ) -> Int? {
        guard !needle.isEmpty, haystack.count >= needle.count + start else { return nil }
        let last = haystack.count - needle.count
        if start > last { return nil }
        outer: for i in start...last {
            for j in 0..<needle.count {
                if haystack[i + j] != needle[j] { continue outer }
            }
            return i
        }
        return nil
    }

    private static func expectCRLF(
        _ raw: ContiguousArray<UInt8>, at cursor: Int
    ) throws(MultipartError) -> Int {
        guard cursor + 1 < raw.count, raw[cursor] == 0x0D, raw[cursor + 1] == 0x0A else {
            throw .unterminatedPart
        }
        return cursor + 2
    }

    /// Parse `Name: Value` from a header line (no CRLF). The colon is
    /// required; whitespace after the colon is stripped per RFC 7230.
    private static func parseHeaderLine(_ line: [UInt8]) throws(MultipartError) -> Multipart.Header {
        guard let colon = line.firstIndex(of: 0x3A) else {  // ":"
            throw .invalidHeader(String(decoding: line, as: UTF8.self))
        }
        let nameRaw = String(decoding: line[..<colon], as: UTF8.self)
        if nameRaw.isEmpty {
            throw .invalidHeader(nameRaw)
        }
        // value: skip leading OWS after colon
        var v = colon + 1
        while v < line.count, line[v] == 0x20 || line[v] == 0x09 { v += 1 }
        // strip trailing OWS
        var end = line.count
        while end > v, line[end - 1] == 0x20 || line[end - 1] == 0x09 { end -= 1 }
        let value = String(decoding: line[v..<end], as: UTF8.self)
        return Multipart.Header(name: lowercase(nameRaw), value: value)
    }
}
