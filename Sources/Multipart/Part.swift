// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes

extension Multipart {
    /// One part of a multipart body. Carries the part's headers (in
    /// declaration order, names lowercased) and raw body bytes.
    public struct Part: Sendable, Equatable {
        public var headers: [Header]
        public var body: Bytes

        public init(headers: [Header] = [], body: Bytes = Bytes()) {
            self.headers = headers
            self.body = body
        }

        /// Look up a header value by name (case-insensitive).
        public func header(_ name: String) -> String? {
            let lower = lowercase(name)
            return headers.first { $0.name == lower }?.value
        }

        /// `name` parameter from `Content-Disposition: form-data; name="..."`.
        /// Returns `nil` if the disposition is missing or doesn't follow
        /// RFC 7578's form-data shape.
        public var name: String? {
            disposition()?.parameter("name")
        }

        /// `filename` parameter from `Content-Disposition: ...; filename="..."`.
        public var filename: String? {
            disposition()?.parameter("filename")
        }

        /// `Content-Type` header value, or `nil` if not present.
        public var contentType: String? {
            header("Content-Type")
        }

        /// Parse the Content-Disposition header into a small disposition
        /// value type. Returns `nil` if the header is missing.
        public func disposition() -> Disposition? {
            guard let raw = header("Content-Disposition") else { return nil }
            return Disposition.parse(raw)
        }
    }

    /// One header on a part. `name` is canonicalised to lowercase for
    /// case-insensitive lookups; `value` preserves original casing.
    public struct Header: Sendable, Equatable {
        public var name: String
        public var value: String

        public init(name: String, value: String) {
            self.name = name
            self.value = value
        }
    }

    /// Decoded `Content-Disposition` header value. RFC 6266 + RFC 7578.
    public struct Disposition: Sendable, Equatable {
        public struct Parameter: Sendable, Equatable {
            public var name: String
            public var value: String

            public init(name: String, value: String) {
                self.name = name
                self.value = value
            }
        }

        /// Canonical type — `"form-data"` for RFC 7578, `"attachment"` /
        /// `"inline"` for general HTTP responses.
        public var type: String
        /// Parameters parsed from the header (e.g. `name`, `filename`).
        public var parameters: [Parameter]

        public init(type: String, parameters: [Parameter] = []) {
            self.type = type
            self.parameters = parameters
        }

        public func parameter(_ name: String) -> String? {
            let lower = lowercase(name)
            return parameters.first { lowercase($0.name) == lower }?.value
        }

        /// RFC 6266 / 7578 disposition parser. Accepts
        /// `type[; param=value | param="quoted value"]`.
        public static func parse(_ raw: String) -> Disposition? {
            let scalars = Array(raw.unicodeScalars)
            var i = 0
            // type
            i = skipWS(scalars, i)
            let typeStart = i
            while i < scalars.count, isToken(scalars[i]) { i += 1 }
            if i == typeStart { return nil }
            let type = lowercase(String(String.UnicodeScalarView(scalars[typeStart..<i])))

            var params: [Parameter] = []
            while i < scalars.count {
                i = skipWS(scalars, i)
                if i >= scalars.count { break }
                if scalars[i] != ";" { return nil }
                i += 1
                i = skipWS(scalars, i)
                let nameStart = i
                while i < scalars.count, isToken(scalars[i]) { i += 1 }
                if i == nameStart { return nil }
                let name = String(String.UnicodeScalarView(scalars[nameStart..<i]))
                i = skipWS(scalars, i)
                if i >= scalars.count || scalars[i] != "=" { return nil }
                i += 1
                i = skipWS(scalars, i)
                if i >= scalars.count { return nil }
                if scalars[i] == "\"" {
                    i += 1
                    var v = ""
                    while i < scalars.count, scalars[i] != "\"" {
                        if scalars[i] == "\\" {
                            i += 1
                            if i < scalars.count {
                                v.unicodeScalars.append(scalars[i])
                                i += 1
                            }
                            continue
                        }
                        v.unicodeScalars.append(scalars[i])
                        i += 1
                    }
                    if i >= scalars.count { return nil }  // unterminated quote
                    i += 1
                    params.append(Parameter(name: name, value: v))
                } else {
                    let valStart = i
                    while i < scalars.count, isToken(scalars[i]) { i += 1 }
                    if i == valStart { return nil }
                    let value = String(String.UnicodeScalarView(scalars[valStart..<i]))
                    params.append(Parameter(name: name, value: value))
                }
            }
            return Disposition(type: type, parameters: params)
        }
    }
}

// MARK: - Tiny ASCII helpers (avoid String-extension churn)

@inline(__always)
func lowercase(_ s: String) -> String {
    var out = ""
    out.reserveCapacity(s.count)
    for scalar in s.unicodeScalars {
        if scalar.value >= 0x41 && scalar.value <= 0x5A {
            out.unicodeScalars.append(Unicode.Scalar(scalar.value + 0x20)!)
        } else {
            out.unicodeScalars.append(scalar)
        }
    }
    return out
}

@inline(__always)
func skipWS(_ scalars: [Unicode.Scalar], _ start: Int) -> Int {
    var i = start
    while i < scalars.count, scalars[i] == " " || scalars[i] == "\t" {
        i += 1
    }
    return i
}

@inline(__always)
func isToken(_ c: Unicode.Scalar) -> Bool {
    let v = c.value
    if v >= 0x30 && v <= 0x39 { return true }
    if v >= 0x41 && v <= 0x5A { return true }
    if v >= 0x61 && v <= 0x7A { return true }
    switch v {
    case 0x21, 0x23, 0x24, 0x25, 0x26, 0x27, 0x2A, 0x2B,
         0x2D, 0x2E, 0x5E, 0x5F, 0x60, 0x7C, 0x7E:
        return true
    default:
        return false
    }
}
