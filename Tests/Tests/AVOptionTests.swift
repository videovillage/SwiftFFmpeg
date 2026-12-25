import CFFmpeg
import XCTest

@testable import SwiftFFmpeg

final class AVOptionTests: XCTestCase {
  func testOptionTypesMatchFFmpeg() throws {
    let types: [(CFFmpeg.AVOptionType, SwiftFFmpeg.AVOption.Kind)] = [
      (AV_OPT_TYPE_FLAGS, .flags), (AV_OPT_TYPE_INT, .int), (AV_OPT_TYPE_INT64, .int64), (AV_OPT_TYPE_DOUBLE, .double),
      (AV_OPT_TYPE_FLOAT, .float), (AV_OPT_TYPE_STRING, .string), (AV_OPT_TYPE_RATIONAL, .rational),
      (AV_OPT_TYPE_BINARY, .binary), (AV_OPT_TYPE_DICT, .dict), (AV_OPT_TYPE_UINT64, .uint64), (AV_OPT_TYPE_CONST, .const),
      (AV_OPT_TYPE_IMAGE_SIZE, .imageSize), (AV_OPT_TYPE_PIXEL_FMT, .pixelFormat), (AV_OPT_TYPE_SAMPLE_FMT, .sampleFormat),
      (AV_OPT_TYPE_VIDEO_RATE, .videoRate), (AV_OPT_TYPE_DURATION, .duration), (AV_OPT_TYPE_COLOR, .color),
      (AV_OPT_TYPE_BOOL, .bool), (AV_OPT_TYPE_CHLAYOUT, .channelLayout), (AV_OPT_TYPE_UINT, .uint),
    ]
    for (native, kind) in types { XCTAssertEqual(kind.rawValue, native.rawValue, "\(kind)") }
  }

  func testEveryOptionCanBeListed() throws {
    let codec = try XCTUnwrap(SwiftFFmpeg.AVCodec.findDecoderByName("hevc"))
    let context = AVCodecContext(codec: codec)
    let options = context.supportedOptions
    XCTAssertEqual(options.first { $0.name == "b" }?.type, .int64)
    XCTAssertEqual(options.first { $0.name == "ch_layout" }?.type, .channelLayout)
    XCTAssertFalse(options.contains { $0.type == .unknown })
  }

  func testListsOfIntegersCanBeRead() throws {
    let codec = try XCTUnwrap(SwiftFFmpeg.AVCodec.findDecoderByName("hevc"))
    let context = AVCodecContext(codec: codec)
    let object = try XCTUnwrap(context.native.pointee.priv_data)
    var next: UnsafePointer<CFFmpeg.AVOption>?
    var option: SwiftFFmpeg.AVOption?
    while let found = av_opt_next(object, next) {
      if String(cString: found.pointee.name) == "view_ids" { option = .init(cOption: found.pointee) }
      next = found
    }
    XCTAssertEqual(option?.isArray, true)
    XCTAssertEqual(option?.type, .int)
    try context.set("0,1", forKey: "view_ids")
    XCTAssertEqual(try context.integers(forKey: "view_ids"), [0, 1])
    XCTAssertEqual(try context.integers(forKey: "view_ids_available"), [])
    XCTAssertThrowsError(try context.integers(forKey: "no such option"))
  }
}
