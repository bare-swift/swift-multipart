// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes

/// RFC 7578 multipart/form-data serializer. Emits `--<boundary>` between
/// parts, headers in declaration order, blank line, body bytes, and
/// closing `--<boundary>--`.
enum Serializer {
    static func serialize(_ parts: [Multipart.Part], boundary: String) -> Bytes {
        var out = Bytes(reservingCapacity: 256)
        let boundaryBytes = Array(boundary.utf8)

        for part in parts {
            // --boundary\r\n
            out.append(0x2D); out.append(0x2D)
            out.append(contentsOf: boundaryBytes)
            out.append(0x0D); out.append(0x0A)

            // headers
            for h in part.headers {
                out.append(contentsOf: h.name.utf8)
                out.append(0x3A); out.append(0x20)  // ": "
                out.append(contentsOf: h.value.utf8)
                out.append(0x0D); out.append(0x0A)
            }
            // blank line
            out.append(0x0D); out.append(0x0A)

            // body
            out.append(contentsOf: part.body.storage)
            out.append(0x0D); out.append(0x0A)
        }

        // closing --boundary--\r\n
        out.append(0x2D); out.append(0x2D)
        out.append(contentsOf: boundaryBytes)
        out.append(0x2D); out.append(0x2D)
        out.append(0x0D); out.append(0x0A)
        return out
    }
}
