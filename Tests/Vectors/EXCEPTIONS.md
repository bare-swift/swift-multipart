# Test-parity exceptions

Per [RFC-0002](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0002-test-parity-policy.md), this file records how the tests differ from upstream.

## Source: none

swift-multipart is a native bare-swift package. It implements RFC 7578 multipart/form-data (with the RFC 2046 boundary grammar) directly, not by translating a Rust crate, so there are no upstream test vectors to port.

For stability criterion S1 (`docs/stability.md`), the test suite under `Tests/` stands in for upstream vectors. It covers parsing and serializing, round trips, the RFC's example and the error cases. Features listed under "Out of scope" in the README have no tests because they aren't implemented.
