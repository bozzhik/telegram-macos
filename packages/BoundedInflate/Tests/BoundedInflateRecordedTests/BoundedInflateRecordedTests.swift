import BoundedInflate
import Foundation
import XCTest

final class BoundedInflateRecordedTests: XCTestCase {
    private static let fixedGzip = recorded("H4sIAAAAAAAACgtJzUlNL0rMVShIrMzJT0xRSEksSQQA76Ut5xUAAAA=")
    private static let fixedZlib = recorded("eJwLSc1JTS9KzFUoSKzMyU9MUUhJLEkEAFg7B/Y=")
    private static let dynamicGzip = recorded("H4sIAAAAAAAACoVW7Y6DMAx7FV4NcdWGjg9pq26vfxI0NHYc9gdE2jqJk7hMz3HbyjL87fNUhlqW8niNa/s8n8u+r8P0HOv5OI1TO3edkEcv42fefvbPdcrea3m/x0dHC255AwNe37ah2cm9g6nk7NrzrvP0W16ciJkNgr+PMPvjPNTTrRBio9Aw7M10HEgNw2w6l5A/QJzBmMmT28A5EL/FbD6YEIQrFdGJaZM/qBKzQHu9fzqPr96n3gAw5MKywGw0wSHTWE7X3RX9GSSNgaq3rjMvhq5VwabDg7xTUOyKG55RExhKmTkKaaadDCTppo8+3CZXMmpRUANRREkHqkcPivIVrSQnD2GofSChrjG305O9Fc8sTmpGmB8hMGnpIFDdZqxAMK56PpML6C4wFIr7xk8FF/16jaF8E3WBakKxmdteDKBOX0jQfWm1sdDhrsNlJT2chRJG5psZyO9aKXKss3r4VSBhDeiWzOmQCBwKEQYyT09daRASTfiXewo7UsteVBEC41aB4HxaaopRvr783QVe5O+RutIADpjBfnOdggs8STB7AHis/wNRSiN/DgsAAA==")
    private static let dynamicSmallWindow = recorded("GNN9j2tug0AMhK+SqyGKElQIUrJqrt/K3vF6xtA/C359MzM/pudz2W4/xzovt7Zsy/017b30dzuO/TY/puaPN+d+Fxenp9H8rM+v4xNX+O7L+z3dB63I6oICo8ZC74t8wjQRi513W+fv5aVB0AZCa7M5Hj8acRtZbP6AgS8cEbMz0DvPkuEV4WbQ8ooMqpG8gl42U0z4ahKLDY4ter1kIUSQ3awv9/yxxaxmDcKIBFJwGlSGihglqY3t0QDWJD0gu662c8QQJBs6jJ+kXcwmgsnJGKdiSqWwBppSLzASOflkL9iLhgLw3Y5jl5hiOWmkJbvzxP7m81ZioBZ20XTWMCV5fYymbXhLvDIGys07FMg69pDElW/9wkoO0qQiG10FJXTAsV23kCGkRUaF10tg9Wt4cPB1kL/ghPh/xrqYaJ47AqeAWbdvk0+WUfeQ/SO0wFiBCTatmXJ0oBeny6kwbAkRPyR4MSa0pCmn7srcRk9uipsCyUpCttF48olFPTNSZmjUeJe5WM3h3WFSskeNF1ZfQJ88jmgDiFm/g0f9ug9Q2fAgYi4waKAmczkWhZYk1EyJiByexAkbLluKM09UxInbGJFjMFpp5RRo81/soyhV")
    private static let huffmanRaw = recorded("BcGLCUQxCATAVrY18ZZEnh+IkrR/M7olk45bpsTQuY4EbpkSt0wJrwroloFuGdwyJXRLJh1D5zoSGDrXkcAtU+KWKTF0riOBZ/mrB92SSYduyaQj2C2L0C2ZdNwyJW6ZEl4VCHbLInRLJh1D5zoSeJa/ehg615GAbsmk41n+6uGWKTF0riOBYLcsQrcMdEsmHbdMiaFzHQn0mH48GDrXkcAtU6LH9ONBsFsW0WP68SDYLYvwqoBXBbwqcMuUeJa/etAtg6FzHQnoloFuGfSYfjzoMf14oFsy6Qh2yyK8KvAsf/UQ7JbFPw==")
    private static let storedRaw = recorded("AXgAh///nqEGRlBcHIZvKcEmnnEzL6eyn3YucOpvcWMhH/OmgQqMh5ZJLbGm3brNanh4OP77/PF8lFU9r1KQw8KJcqw5n0JoBhJG7isFvS7+5fA7sSIOcL4Z+YQbZcP+NV8j3bAjDQMDoxCk46D10E+zMnJ+CrzpbmhufLw=")
    private static let overlapZlib = recorded("eJztwYEAAAAAgCC2/aUWqQoAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABqHocD0A==")
    private static let farZlib = recorded("eNrt3dtK0wEAwGHHmtDQihFEaAz/QiwlDUegznnhRDuQq0AqTErENk+bSooO3UzGxrSLThar2BLFCsx0QoEndOpFF6XdiCwP4AFdsVLLi5FOb3wAH+D3vci362oLz7p6O9pmPDN62lWpTHzrcdckVPw0VhbGyP92PpA+tD+/eLa3c67/a0ltbXLo//ZG/bNc9cfrj8a8jqquFHeGPlyW9TteMpQQWllX9QpHKoZPBq1RRWOh83di53piI8Xi9mMdS2+2prR9SVVm6aDfoDfUD0rsEWv2TdVkXKPy/aXlvBhRoMNv9uqc86c02viCCZPHElm46ivNtziaD7tNMsVsnUX8weq8a7Z9fy2vlh/NK7DfO5fZ9NQglE1rAoaZhfsjQ4cU6+3dkuwT2ZO+YJc/bcYi1gakimHRn8WB7ss6ZXX5jl4wpc/fcMhufhNFaa6odL+8zjiXseXCE9WP1ObAvxfjK9LjYZ9abK1CWtPnl8VfrOprwTJh9pWn4XHOu1thAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALBvlyv+wFf8Hny4IVo=")
    private static let headerGzip = recorded("H4sIHgAAAAAAAwMAAQIDbmFtZS50Z3MAZGVzY3JpcHRpb24A8OwLSc1JTS9KzFUoSKzMyU9MUUhJLEkEAO+lLecVAAAA")

    private static func recorded(_ text: String) -> Data {
        Data(base64Encoded: text)!
    }

    private static func random(_ count: Int) -> [UInt64] {
        var state: UInt64 = 0x103982ac67
        return (0 ..< count).map { _ in
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return state
        }
    }

    private static func noise(_ count: Int) -> Data {
        Data(random(count).map { UInt8(truncatingIfNeeded: $0) })
    }

    private static func words(_ count: Int) -> Data {
        let words = ["loom", "telegram", "message", "window", "chat", "sticker", "voice", "channel"]
        return Data(random(count).map { words[Int($0 % 8)] }.joined(separator: " ").utf8)
    }

    private static let short = Data("Telegram payload data".utf8)

    private static let streams: [(name: String, encoded: Data, format: BoundedInflate.Format, payload: Data)] = [
        ("fixed gzip", fixedGzip, .gzip, short),
        ("fixed zlib", fixedZlib, .zlib, short),
        ("dynamic gzip", dynamicGzip, .gzip, words(400)),
        ("dynamic zlib, 512-byte window", dynamicSmallWindow, .zlib, words(400)),
        ("literals only", huffmanRaw, .raw, words(60)),
        ("stored", storedRaw, .raw, noise(120)),
        ("overlapping copies", overlapZlib, .zlib, Data(repeating: 65, count: 65536)),
        ("copies from 32,300 bytes back", farZlib, .zlib, noise(300) + Data(count: 32000) + noise(300)),
        ("gzip header fields", headerGzip, .gzip, short),
    ]

    func testRecordedStreamsDecode() {
        for (name, encoded, format, payload) in Self.streams {
            XCTAssertEqual(BoundedInflate.decompress(encoded, format: format, maximumOutputSize: payload.count), payload, name)
            if format != .raw {
                XCTAssertEqual(BoundedInflate.decompress(encoded, maximumOutputSize: payload.count), payload, name)
            }
        }
    }

    func testOutputLimitIsExact() {
        for (name, encoded, format, payload) in Self.streams {
            XCTAssertNil(BoundedInflate.decompress(encoded, format: format, maximumOutputSize: payload.count - 1), name)
        }
    }

    func testTruncatedAndExtendedStreamsAreRejected() {
        for (name, encoded, format, payload) in Self.streams {
            for end in 0 ..< encoded.count {
                XCTAssertNil(BoundedInflate.decompress(encoded.prefix(end), format: format, maximumOutputSize: payload.count), "\(name), \(end) bytes")
            }
            XCTAssertNil(BoundedInflate.decompress(encoded + Data([0]), format: format, maximumOutputSize: payload.count), name)
        }
    }

    func testDamagedChecksumsAreRejected() {
        for (name, encoded, format, payload) in Self.streams where format != .raw {
            var damaged = encoded
            damaged[damaged.count - (format == .gzip ? 5 : 1)] ^= 0x80
            XCTAssertNil(BoundedInflate.decompress(damaged, format: format, maximumOutputSize: payload.count), name)
        }
        var header = Self.headerGzip
        header[header.count - Self.fixedGzip.count + 9] ^= 1
        XCTAssertNil(BoundedInflate.decompress(header, format: .gzip, maximumOutputSize: Self.short.count))
    }

    func testCopiesOutsideTheWindowAreRejected() {
        var small = Self.farZlib
        small.replaceSubrange(0 ..< 2, with: [0x18, 0x19])
        XCTAssertNil(BoundedInflate.decompress(small, format: .zlib, maximumOutputSize: 32600))
        XCTAssertNil(BoundedInflate.decompress(Data([3, 2, 0]), format: .raw, maximumOutputSize: 3))
    }
}
