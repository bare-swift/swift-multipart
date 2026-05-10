// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

import Testing
@testable import Multipart
import Bytes

private func bytes(_ raw: [UInt8]) -> Bytes {
    var b = Bytes(reservingCapacity: raw.count)
    for x in raw { b.append(x) }
    return b
}

private func bytes(_ s: String) -> Bytes {
    var b = Bytes(reservingCapacity: s.utf8.count)
    for byte in s.utf8 { b.append(byte) }
    return b
}

@Suite("Disposition parsing")
struct DispositionTests {
    @Test("simple form-data with name")
    func simple() {
        let d = Multipart.Disposition.parse(#"form-data; name="field1""#)!
        #expect(d.type == "form-data")
        #expect(d.parameter("name") == "field1")
    }

    @Test("name + filename")
    func nameAndFilename() {
        let d = Multipart.Disposition.parse(
            #"form-data; name="upload"; filename="document.pdf""#
        )!
        #expect(d.parameter("name") == "upload")
        #expect(d.parameter("filename") == "document.pdf")
    }

    @Test("unquoted token value")
    func unquoted() {
        let d = Multipart.Disposition.parse("form-data; name=field1")!
        #expect(d.parameter("name") == "field1")
    }

    @Test("attachment with filename")
    func attachment() {
        let d = Multipart.Disposition.parse(#"attachment; filename="report.pdf""#)!
        #expect(d.type == "attachment")
        #expect(d.parameter("filename") == "report.pdf")
    }

    @Test("escaped backslash and quote in quoted value")
    func escapes() {
        let d = Multipart.Disposition.parse(#"form-data; name="he said \"hi\"""#)!
        #expect(d.parameter("name") == #"he said "hi""#)
    }

    @Test("malformed input returns nil")
    func malformed() {
        #expect(Multipart.Disposition.parse("") == nil)
        #expect(Multipart.Disposition.parse("form-data; name") == nil)  // missing =
        #expect(Multipart.Disposition.parse(#"form-data; name="open"#) == nil)  // unterminated quote
    }
}

@Suite("Parser — basic form-data bodies")
struct ParserTests {
    @Test("single text field")
    func singleField() throws {
        let body = bytes(
            "--xboundary\r\n" +
            "Content-Disposition: form-data; name=\"name\"\r\n" +
            "\r\n" +
            "alice\r\n" +
            "--xboundary--\r\n"
        )
        let parts = try Multipart.parse(body, boundary: "xboundary")
        #expect(parts.count == 1)
        #expect(parts[0].name == "name")
        #expect(String(decoding: parts[0].body.storage, as: UTF8.self) == "alice")
    }

    @Test("multiple fields preserve order")
    func multipleFields() throws {
        let body = bytes(
            "--xb\r\n" +
            "Content-Disposition: form-data; name=\"a\"\r\n\r\n" +
            "1\r\n" +
            "--xb\r\n" +
            "Content-Disposition: form-data; name=\"b\"\r\n\r\n" +
            "2\r\n" +
            "--xb\r\n" +
            "Content-Disposition: form-data; name=\"c\"\r\n\r\n" +
            "3\r\n" +
            "--xb--\r\n"
        )
        let parts = try Multipart.parse(body, boundary: "xb")
        #expect(parts.count == 3)
        #expect(parts.map { $0.name } == ["a", "b", "c"])
    }

    @Test("file upload with filename + Content-Type")
    func fileUpload() throws {
        let body = bytes(
            "--abc\r\n" +
            "Content-Disposition: form-data; name=\"upload\"; filename=\"hello.txt\"\r\n" +
            "Content-Type: text/plain\r\n" +
            "\r\n" +
            "Hello, world!\r\n" +
            "--abc--\r\n"
        )
        let parts = try Multipart.parse(body, boundary: "abc")
        #expect(parts.count == 1)
        #expect(parts[0].name == "upload")
        #expect(parts[0].filename == "hello.txt")
        #expect(parts[0].contentType == "text/plain")
        #expect(String(decoding: parts[0].body.storage, as: UTF8.self) == "Hello, world!")
    }

    @Test("preamble before first boundary is skipped")
    func preambleSkipped() throws {
        let body = bytes(
            "This is the preamble.\r\n" +
            "--xb\r\n" +
            "Content-Disposition: form-data; name=\"x\"\r\n\r\n" +
            "value\r\n" +
            "--xb--\r\n"
        )
        let parts = try Multipart.parse(body, boundary: "xb")
        #expect(parts.count == 1)
        #expect(String(decoding: parts[0].body.storage, as: UTF8.self) == "value")
    }

    @Test("empty multipart body")
    func empty() throws {
        let body = bytes("--xb--\r\n")
        let parts = try Multipart.parse(body, boundary: "xb")
        #expect(parts.count == 0)
    }

    @Test("binary body bytes preserved")
    func binaryBody() throws {
        // Body bytes 0x00..0xFF (256 bytes); ensures byte-level transparency.
        var bodyBytes = [UInt8](
            "--xb\r\nContent-Disposition: form-data; name=\"file\"\r\n\r\n".utf8
        )
        for i in 0..<256 { bodyBytes.append(UInt8(i)) }
        bodyBytes.append(contentsOf: "\r\n--xb--\r\n".utf8)

        let parts = try Multipart.parse(bytes(bodyBytes), boundary: "xb")
        #expect(parts.count == 1)
        #expect(parts[0].body.count == 256)
        for i in 0..<256 {
            #expect(parts[0].body.storage[i] == UInt8(i))
        }
    }

    @Test("header case-insensitive lookup")
    func headerCaseInsensitive() throws {
        let body = bytes(
            "--xb\r\n" +
            "content-disposition: form-data; name=\"x\"\r\n" +
            "CONTENT-TYPE: text/plain\r\n\r\n" +
            "value\r\n" +
            "--xb--\r\n"
        )
        let parts = try Multipart.parse(body, boundary: "xb")
        #expect(parts[0].header("Content-Disposition") != nil)
        #expect(parts[0].contentType == "text/plain")
    }

    @Test("multiple headers per part")
    func multipleHeaders() throws {
        let body = bytes(
            "--xb\r\n" +
            "Content-Disposition: form-data; name=\"x\"\r\n" +
            "Content-Type: text/plain\r\n" +
            "X-Custom-Header: foo\r\n" +
            "\r\n" +
            "value\r\n" +
            "--xb--\r\n"
        )
        let parts = try Multipart.parse(body, boundary: "xb")
        #expect(parts[0].headers.count == 3)
        #expect(parts[0].header("X-Custom-Header") == "foo")
    }
}

@Suite("Parser — error paths")
struct ErrorPathsTests {
    @Test("missing initial boundary throws")
    func missingInitialBoundary() {
        let body = bytes("totally not a multipart body")
        #expect(throws: MultipartError.missingInitialBoundary) {
            try Multipart.parse(body, boundary: "xb")
        }
    }

    @Test("empty boundary string throws .invalidBoundary")
    func emptyBoundary() {
        let body = bytes("--something\r\n--something--\r\n")
        #expect(throws: MultipartError.invalidBoundary) {
            try Multipart.parse(body, boundary: "")
        }
    }

    @Test("unterminated part throws")
    func unterminated() {
        let body = bytes(
            "--xb\r\n" +
            "Content-Disposition: form-data; name=\"x\"\r\n\r\n" +
            "value with no closing boundary"
        )
        #expect(throws: MultipartError.unterminatedPart) {
            try Multipart.parse(body, boundary: "xb")
        }
    }

    @Test("missing colon in header throws")
    func headerNoColon() {
        let body = bytes(
            "--xb\r\n" +
            "InvalidHeaderLine\r\n\r\n" +
            "value\r\n" +
            "--xb--\r\n"
        )
        #expect(throws: (any Error).self) {
            try Multipart.parse(body, boundary: "xb")
        }
    }
}

@Suite("Serializer + round-trip")
struct SerializerTests {
    @Test("serialize single part")
    func single() {
        let part = Multipart.Part(
            headers: [
                Multipart.Header(name: "content-disposition", value: "form-data; name=\"x\""),
            ],
            body: bytes("hello")
        )
        let body = Multipart.serialize([part], boundary: "xb")
        let text = String(decoding: body.storage, as: UTF8.self)
        #expect(text.contains("--xb\r\n"))
        #expect(text.contains("hello"))
        #expect(text.hasSuffix("--xb--\r\n"))
    }

    @Test("round-trip preserves form fields")
    func roundTrip() throws {
        let parts = [
            Multipart.Part(
                headers: [Multipart.Header(name: "content-disposition", value: "form-data; name=\"name\"")],
                body: bytes("alice")
            ),
            Multipart.Part(
                headers: [Multipart.Header(name: "content-disposition", value: "form-data; name=\"age\"")],
                body: bytes("30")
            ),
        ]
        let body = Multipart.serialize(parts, boundary: "xb")
        let reparsed = try Multipart.parse(body, boundary: "xb")
        #expect(reparsed.count == 2)
        #expect(reparsed[0].name == "name")
        #expect(reparsed[1].name == "age")
        #expect(String(decoding: reparsed[0].body.storage, as: UTF8.self) == "alice")
        #expect(String(decoding: reparsed[1].body.storage, as: UTF8.self) == "30")
    }

    @Test("round-trip with binary body")
    func binaryRoundTrip() throws {
        var binary = Bytes(reservingCapacity: 256)
        for i in 0..<256 { binary.append(UInt8(i)) }
        let part = Multipart.Part(
            headers: [
                Multipart.Header(name: "content-disposition", value: "form-data; name=\"file\"; filename=\"raw.bin\""),
                Multipart.Header(name: "content-type", value: "application/octet-stream"),
            ],
            body: binary
        )
        let body = Multipart.serialize([part], boundary: "boundary")
        let reparsed = try Multipart.parse(body, boundary: "boundary")
        #expect(reparsed[0].body == binary)
        #expect(reparsed[0].filename == "raw.bin")
        #expect(reparsed[0].contentType == "application/octet-stream")
    }
}
