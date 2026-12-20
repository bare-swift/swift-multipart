# ``Multipart``

RFC 7578 multipart/form-data parser + serializer — Sendable, Foundation-free.

## Overview

`Multipart.parse(_:boundary:)` walks a single `Bytes` body using a
known boundary string. `Multipart.serialize(_:boundary:)` does the
reverse. Each ``Multipart/Part`` carries its `headers` (lowercased
names, original-case values) and raw `body` bytes plus convenience
accessors for form-data semantics — ``Multipart/Part/name`` and
``Multipart/Part/filename`` from the Content-Disposition header.

```swift
import Multipart
import MIME
import Bytes

// 1. Extract boundary from Content-Type via swift-mime:
let ct = try MIMEType.parse("multipart/form-data; boundary=----abc123")
let boundary = ct.parameter(named: "boundary")!

// 2. Parse the body:
let parts = try Multipart.parse(body, boundary: boundary)

for part in parts {
    if let filename = part.filename {
        print("file: \(filename) (\(part.body.count) bytes)")
    } else {
        print("\(part.name ?? "?"): \(String(decoding: part.body.storage, as: UTF8.self))")
    }
}
```

The parser is **byte-level transparent** — bodies may contain arbitrary
binary data (file uploads). RFC 7578 § 4.1 says the boundary must be
unique enough not to appear inside any part's body or headers; the parser
trusts that constraint.

## Topics

### Essentials

- ``MultipartError``
