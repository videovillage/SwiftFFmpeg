import CFFmpeg
import XCTest

@testable import SwiftFFmpeg

final class StreamPropertyTests: XCTestCase {
  func testParserReportsEveryPortableAnymapCodec() throws {
    let parser = try XCTUnwrap(SwiftFFmpeg.AVCodecParser.supportedParsers.first {
      $0.codecIds.contains(AV_CODEC_ID_PGM)
    })
    XCTAssertEqual(parser.codecIds, [
      AV_CODEC_ID_PGM, AV_CODEC_ID_PGMYUV, AV_CODEC_ID_PPM, AV_CODEC_ID_PBM,
      AV_CODEC_ID_PAM, AV_CODEC_ID_PFM, AV_CODEC_ID_PHM,
    ])
    let codec = try XCTUnwrap(AVCodec.findDecoderById(AV_CODEC_ID_PHM))
    XCTAssertNotNil(SwiftFFmpeg.AVCodecParserContext(codecContext: AVCodecContext(codec: codec)))
  }

  func testMatricesHaveTheirOwnCoefficients() {
    let mapped: [SwiftFFmpeg.AVColorSpace] = [.BT709, .FCC, .BT470BG, .SMPTE170M, .SMPTE240M, .BT2020_NCL, .BT2020_CL]
    for value in UInt32(0)... {
      guard let space = SwiftFFmpeg.AVColorSpace(rawValue: value) else { break }
      XCTAssertEqual(SWSColorspace(space) != nil, mapped.contains(space), "\(space)")
      // libswscale looks its tables up by the same numbers.
      if let coefficients = SWSColorspace(space)?.coefficients, let expected = sws_getCoefficients(Int32(value)) {
        XCTAssertEqual((0..<4).map { coefficients[$0] }, (0..<4).map { expected[$0] }, "\(space)")
      }
    }
    XCTAssertNotEqual(SWSColorspace(.BT470BG)?.coefficients?[0], SWSColorspace(.BT709)?.coefficients?[0])
  }

  func testRanges() {
    XCTAssertEqual(SWSColorRange(.mpeg)?.rawValue, 0)
    XCTAssertEqual(SWSColorRange(.jpeg)?.rawValue, 1)
    XCTAssertNil(SWSColorRange(.unspecified))
  }

  func testUnknownTimesAreNil() throws {
    let context = try AVFormatContext(format: nil, formatName: "matroska", filename: nil)
    let stream = try XCTUnwrap(context.addStream())
    XCTAssertEqual(stream.duration, AVTimestamp.noPTS)
    XCTAssertNil(stream.knownDuration)
    XCTAssertNil(stream.knownStartTime)
    context.native.pointee.duration = AVTimestamp.noPTS
    context.native.pointee.start_time = AVTimestamp.noPTS
    XCTAssertNil(context.knownDuration)
    XCTAssertNil(context.knownStartTime)

    stream.native.pointee.duration = 48
    stream.native.pointee.start_time = 0
    context.native.pointee.duration = 2_000_000
    context.native.pointee.start_time = -1
    XCTAssertEqual(stream.knownDuration, 48)
    XCTAssertEqual(stream.knownStartTime, 0)
    XCTAssertEqual(context.knownDuration, 2_000_000)
    XCTAssertEqual(context.knownStartTime, -1)
  }

  func testDispositionSurvivesAFile() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("Disposition-\(UUID().uuidString).mkv")
    defer { try? FileManager.default.removeItem(at: url) }
    let written: [AVDisposition] = [[.default, .original], [.forced, .hearingImpaired], []]
    do {
      let output = try AVFormatContext(format: nil, formatName: "matroska", filename: url.path)
      for disposition in written {
        let stream = try XCTUnwrap(output.addStream())
        let parameters = try XCTUnwrap(stream.native.pointee.codecpar)
        parameters.pointee.codec_type = AVMEDIA_TYPE_SUBTITLE
        parameters.pointee.codec_id = AV_CODEC_ID_SUBRIP
        stream.disposition = disposition
        XCTAssertEqual(stream.native.pointee.disposition, disposition.rawValue)
      }
      try output.openOutput(url: url.path, flags: .write)
      try output.writeHeader()
      for index in written.indices {
        let packet = SwiftFFmpeg.AVPacket()
        XCTAssertEqual(av_new_packet(packet.native, 2), 0)
        packet.data?.initialize(repeating: 65, count: 2)
        packet.streamIndex = index
        packet.pts = 0
        packet.dts = 0
        packet.duration = 1000
        try output.interleavedWriteFrame(packet)
      }
      try output.writeTrailer()
      output.pb?.flush()
    }
    let input = try AVFormatContext(url: url.path)
    XCTAssertEqual(input.streams.map(\.disposition), written)
  }

  func testPacketTimebaseReachesTheDecoder() throws {
    let codec = try XCTUnwrap(AVCodec.findDecoderById(.PCM_S16LE))
    let context = AVCodecContext(codec: codec)
    context.packetTimebase = AVRational(num: 1, den: 1000)
    XCTAssertEqual(context.native.pointee.pkt_timebase.den, 1000)
    XCTAssertEqual(context.packetTimebase.num, 1)
  }
}
