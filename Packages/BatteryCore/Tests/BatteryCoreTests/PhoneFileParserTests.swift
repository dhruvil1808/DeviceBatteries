import XCTest
@testable import BatteryCore

final class PhoneFileParserTests: XCTestCase {
    let mtime = Date(timeIntervalSince1970: 1_800_000_000)

    func parse(_ json: String) -> DeviceReading? {
        PhoneFileParser.parse(Data(json.utf8), fileModified: mtime)
    }
    func file(level: String = "64", charging: String = #""Yes""#, date: String = #""2026-12-16T22:10:00+05:30""#,
              model: String = "iPhone") -> String {
        #"{"name":"Alex’s iPhone","model":"\#(model)","level":\#(level),"charging":\#(charging),"date":\#(date)}"#
    }

    func testParsesCanonical() throws {
        let r = try XCTUnwrap(parse(file()))
        XCTAssertEqual(r.level, 64)
        XCTAssertEqual(r.isCharging, true)
        XCTAssertEqual(r.id, "file:alex’s iphone")
        XCTAssertEqual(r.name, "Alex’s iPhone")
        XCTAssertEqual(r.kind, .iphone)
        XCTAssertEqual(r.source, "icloud")
        XCTAssertTrue(r.isConnected)
        XCTAssertEqual(r.updatedAt, ISO8601DateFormatter().date(from: "2026-12-16T16:40:00Z"))
    }

    func testLevelVariants() {
        for (raw, want) in [("64", 64), ("64.0", 64), (#""64""#, 64), (#""64%""#, 64), ("0.64", 64),
                            ("0", 0), ("1", 1), (#""64,5""#, 65)] {
            XCTAssertEqual(parse(file(level: raw))?.level, want, raw)
        }
        XCTAssertNil(parse(file(level: "140")))
        XCTAssertNil(parse(file(level: #""abc""#)))
    }

    func testChargingVariants() {
        let cases: [(String, Bool?)] = [(#""Yes""#, true), (#""No""#, false), ("true", true), ("false", false),
                                        ("1", true), ("0", false), (#""1""#, true), (#""""#, nil)]
        for (raw, want) in cases { XCTAssertEqual(parse(file(charging: raw))?.isCharging, want, raw) }
        let noKey = #"{"name":"P","model":"iPhone","level":50}"#
        XCTAssertNil(parse(noKey)?.isCharging)
    }

    func testDateFallback() {
        XCTAssertEqual(parse(file(date: #""garbage""#))?.updatedAt, mtime)
        let noDate = #"{"name":"P","model":"iPhone","level":50}"#
        XCTAssertEqual(parse(noDate)?.updatedAt, mtime)
        XCTAssertEqual(parse(file(date: #""2026-12-16T22:10:00.123+05:30""#))?.updatedAt.timeIntervalSince1970 ?? 0,
                       ISO8601DateFormatter().date(from: "2026-12-16T16:40:00Z")!.timeIntervalSince1970, accuracy: 1)
    }

    func testKindFromModel() {
        XCTAssertEqual(parse(file(model: "iPad"))?.kind, .ipad)
        XCTAssertEqual(parse(file(model: "iPad Pro"))?.kind, .ipad)
        XCTAssertEqual(parse(file(model: "Apple Watch"))?.kind, .watch)
        XCTAssertEqual(parse(file(model: "iPhone"))?.kind, .iphone)
    }

    func testMissingNameSkips() {
        XCTAssertNil(parse(#"{"model":"iPhone","level":50}"#))
        XCTAssertNil(parse(#"{"name":"  ","model":"iPhone","level":50}"#))
    }

    func testGarbageSkips() {
        XCTAssertNil(parse("not json"))
        XCTAssertNil(parse("[1,2]"))
    }

    // Review I3: a date ahead of the file's own timestamp (clock skew / typo) must not look fresh forever.
    func testFutureDateClampedToFileTime() {
        XCTAssertEqual(parse(file(date: #""2099-01-01T00:00:00Z""#))?.updatedAt, mtime)
        // within 5 minutes ahead is tolerated
        let near = ISO8601DateFormatter().string(from: mtime.addingTimeInterval(120))
        XCTAssertEqual(parse(file(date: "\"\(near)\""))?.updatedAt, mtime.addingTimeInterval(120))
    }
}
