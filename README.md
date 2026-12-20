# swift-multipart

RFC 7578 multipart/form-data parser + serializer — Sendable, Foundation-free.

Part of the [bare-swift](https://github.com/bare-swift) ecosystem.

## Install

Add to your `Package.swift`:

```swift
.package(url: "https://github.com/bare-swift/swift-multipart.git", from: "0.2.0")
```

Then depend on the `Multipart` product:

```swift
.product(name: "Multipart", package: "swift-multipart")
```

## Usage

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

## Scope

`swift-multipart` v0.1 implements RFC 7578 multipart/form-data:

- **Boundary scanning** — byte-level transparent; bodies may contain arbitrary binary data.
- **Per-part headers** — names lowercased for case-insensitive lookup; values preserved verbatim.
- **Content-Disposition decoding** — RFC 6266 / 7578 grammar with quoted-string and backslash-escape handling. `Multipart.Part.name` / `.filename` convenience accessors.
- **Round-trip** — parse → serialize → parse preserves form fields and binary bodies.

Public API:

- `Multipart.parse(_ body: Bytes, boundary: String) throws(MultipartError) -> [Multipart.Part]`
- `Multipart.serialize(_ parts: [Multipart.Part], boundary: String) -> Bytes`
- `Multipart.Part` value type with `headers`, `body`, and form-data accessors (`name`, `filename`, `contentType`, `header(_:)`, `disposition()`).
- `Multipart.Disposition` value type for parsed `Content-Disposition` headers.
- `MultipartError` typed-throws enum (5 cases).

## Dependencies

- `swift-bytes` 0.1.0 — input/output buffer.
- `swift-mime` 0.1.0 — for callers to parse the `Content-Type` header and extract the boundary parameter.

## Out of scope for v0.1

- **Streaming parser** — v0.1 takes a single full Bytes input. v0.2 may add an incremental / `AsyncSequence` API.
- **Other multipart subtypes** (`multipart/mixed`, `multipart/byteranges`, `multipart/alternative`). v0.1 narrows to form-data semantics; the parser machinery generalises if needed in v0.2.
- **RFC 5987 `filename*` (encoded-extension parameter values)**. v0.1 reads only the basic `filename="..."` form.
- `Codable` bridging — same Foundation-free / non-Codable differentiator as the rest of the ecosystem.

## Documentation

Full DocC documentation: <https://bare-swift.github.io/swift-multipart/>

## Source

No upstream Rust crate; this is a native bare-swift package implementing RFC 7578 directly.

## License

Apache 2.0 with LLVM exception. See [LICENSE](./LICENSE) and [NOTICE](./NOTICE).
