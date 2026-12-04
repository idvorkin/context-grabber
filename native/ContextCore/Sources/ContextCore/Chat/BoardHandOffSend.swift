//  Story 1773 (context-grabber-dpzj): a whiteboard picture handed to Larry, its upload then the message that names it,
//  with the app's transports handed in so a host test can drive it against a redirecting Cockpit. The board's model
//  wraps each call in its lost-connection retry and keeps the timings; what an answer means is decided here.

import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public enum BoardHandOffSend {
  /// What became of one hand-off: the outcome, and the status of the request that settled it (nil with no answer).
  public struct Result: Equatable, Sendable {
    public var outcome: ChatSend.Outcome
    public var status: Int?
    /// Settled by the upload's answer, so no message went.
    public var atUpload: Bool
  }

  /// Uploads `jpeg` through `upload` (the app's never follows a redirect); only with a ref back does `message` run, with
  /// that ref. A redirect, a refusal or no ref ends it there, so the picture and its message go nowhere else.
  public static func deliver(
    _ jpeg: Data, cockpit: String,
    upload: (URLRequest, InboxSender.UploadBody) async throws -> (Data, URLResponse),
    message: (_ ref: String) async throws -> (Data, URLResponse)
  ) async throws -> Result {
    let (body, response) = try await upload(try ChatSend.uploadRequest(image: jpeg, cockpit: cockpit), .bytes(jpeg))
    let status = (response as? HTTPURLResponse)?.statusCode
    switch ChatSend.upload(status: status, body: body) {
    case .refused(let status, let reason):
      return Result(outcome: .refused(status: status, reason: reason), status: status, atUpload: true)
    case .retry(let reason):
      return Result(outcome: .retry(reason: "image upload: \(reason)"), status: status, atUpload: true)
    case .ref(let ref):
      let (body, response) = try await message(ref)
      let status = (response as? HTTPURLResponse)?.statusCode
      return Result(outcome: ChatSend.outcome(status: status, body: body), status: status, atUpload: false)
    }
  }
}
