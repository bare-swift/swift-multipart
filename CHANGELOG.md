# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.0.0] - 2026-12-20

First stable release under the bare-swift stability policy (docs/stability.md). The public API is unchanged from the last 0.x release.

### Changed
- `MultipartError` is documented as non-frozen: later minor releases may add cases, so `switch` statements over it should include a `default:` case.
- CI now checks API stability against the latest tag on every pull request.

## [0.2.0] - 2026-12-20

### Changed
- Depends on swift-bytes, swift-mime 1.0 (was 0.x), so the package can share a build with the rest of the ecosystem (RFC-0054). In SwiftPM, `from: "0.1.0"` stops below 1.0.0. The 1.0 APIs match the last 0.x, so nothing else changes.
- Minimum toolchain raised to Swift 6.4 (`swift-tools-version: 6.4`), per [RFC-0044](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0044-swift-6.4-toolchain-floor.md). CI now builds and tests on Swift 6.4 on macOS and Linux. No source or API changes.

## [0.1.0] - 2026-05-10

### Added
- `Multipart.parse(_ body: Bytes, boundary: String) throws(MultipartError) -> [Part]` — single-shot RFC 7578 parser. Byte-level transparent boundary scanning, per-part header parsing, automatic content-disposition decoding via the `Part.name` / `Part.filename` accessors.
- `Multipart.serialize(_ parts: [Part], boundary: String) -> Bytes` — round-trip serializer.
- `Multipart.Part` value type with `headers`, `body`, and form-data convenience accessors (`name`, `filename`, `contentType`, `header(_:)`, `disposition()`).
- `Multipart.Header` ordered name/value pair (names lowercased for case-insensitive lookup).
- `Multipart.Disposition` typed view over the `Content-Disposition` header (`type` + ordered `Parameter`s) with RFC 6266 / 7578 grammar parsing including quoted-string with backslash-escape handling.
- `MultipartError` typed-throws enum (5 cases: `invalidBoundary`, `missingInitialBoundary`, `unterminatedPart`, `missingBlankLineAfterHeaders`, `invalidHeader`).
- 21 tests across 4 suites covering: disposition parsing (simple, multi-parameter, unquoted, escapes, malformed), single-/multi-field parsing, file uploads with Content-Type, preamble skip, empty body, **256-byte binary body transparency**, header case-insensitivity, error paths, and serialize → parse round-trip including binary data.

### Dependencies
- `swift-bytes` 0.1.0 — input/output buffer.
- `swift-mime` 0.1.0 — declared as dep so consumers can extract the boundary from `Content-Type` headers; not used internally.

### Limitations (out of scope for v0.1)
- **Streaming parser.** v0.1 takes a single full `Bytes` input.
- **Other multipart subtypes** (`multipart/mixed`, `multipart/byteranges`, `multipart/alternative`).
- **RFC 5987 `filename*`** encoded-extension parameter values.
- `Codable` bridging — same Foundation-free / non-Codable differentiator as the rest of the ecosystem.
