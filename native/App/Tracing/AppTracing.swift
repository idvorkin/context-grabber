//  Stories 1920–1923: Grabber's steps in the trace viewer, through BugKitTracing. On by default to the Cockpit's host on
//  port 8318; off with no Cockpit or a cleared address. Names and routes are written here, never taken from a request.

import BugKitTracing
import ContextCore
import SwiftUI

enum AppTracing {
  static let savedKey = "trace_collector"
  /// The Cockpit the app talks to, whose host the default collector is on.
  static var cockpit: String { ChatCockpit.address(override: LaunchHooks.current.chatURL) }
  static var address: String { address(saved: UserDefaults.standard.string(forKey: savedKey)) }
  static func address(saved: String?) -> String { TraceCollector.address(saved: saved, cockpit: cockpit) }
  @MainActor private static var launch: TraceSpan?

  /// First thing at launch. A test launch sends nothing unless it names an address.
  @MainActor static func start() {
    let hooks = LaunchHooks.current
    let address = TraceSetting.collector(
      hook: hooks.traceCollector, testBuild: ChatCockpit.isSimulator || ChatCockpit.isMac, setting: address)
    let info = Bundle.main.infoDictionary ?? [:]
    let version = info["CFBundleShortVersionString"] as? String ?? ""
    let build = info["CFBundleVersion"] as? String ?? ""
    guard
      Tracing.shared.start(
        TracingConfig(
          endpoint: URL(string: address), cockpit: URL(string: cockpit),
          service: "grabber", version: "\(version) (\(build))"))
    else { return }
    launch = Tracing.shared.span("app.launch")
    Task { @MainActor in
      if UIApplication.shared.applicationState == .background { launch = nil }
    }
  }

  /// The first screen is up.
  @MainActor static func launched() {
    launch?.end()
    launch = nil
  }

  /// The request, timed as `step`. With tracing off, or no step, it goes exactly as it did. Either way no redirect is
  /// followed (bead context-grabber-6o0h), so the trace header never leaves the Cockpit either.
  static func data(for request: URLRequest, step: TraceStep?) async throws -> (Data, URLResponse) {
    guard let step, Tracing.shared.isOn else { return try await CockpitHTTP.data(for: request) }
    return try await traced(request, step: step, bytes: request.httpBody?.count) { try await CockpitHTTP.data(for: $0) }
  }

  /// An upload with its body, timed as `step`, through the upload that follows no redirect (story 1773).
  static func upload(_ request: URLRequest, _ body: InboxSender.UploadBody, step: TraceStep?) async throws -> (
    Data, URLResponse
  ) {
    guard let step, Tracing.shared.isOn else { return try await InboxSender.urlSessionUpload(request, body) }
    let bytes: Int? =
      switch body {
      case .bytes(let data): data.count
      case .file(let url): (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int
      }
    return try await traced(request, step: step, bytes: bytes) { try await InboxSender.urlSessionUpload($0, body) }
  }

  private static func traced(
    _ request: URLRequest, step: TraceStep, bytes: Int?,
    send: (URLRequest) async throws -> (Data, URLResponse)
  ) async throws -> (Data, URLResponse) {
    let (name, method, route): (StaticString, StaticString, StaticString)
    switch step {
    case .chatList: (name, method, route) = ("chat.list", "GET", "/chat")
    case .chatThread: (name, method, route) = ("chat.thread", "GET", "/chat/:key")
    case .chatSend: (name, method, route) = ("chat.send", "POST", "/chat")
    case .upload: (name, method, route) = ("chat.upload", "POST", "/attachments")
    }
    return try await Tracing.shared.trace(name, kind: .client) { span in
      var request = request
      Tracing.shared.propagate(span, in: &request)
      span.set(.httpMethod, .word(method))
      span.set(.httpRoute, .word(route))
      if let bytes { span.set(.byteCount, .int(bytes)) }
      let (data, response) = try await send(request)
      if let status = (response as? HTTPURLResponse)?.statusCode { span.set(.httpStatus, .int(status)) }
      return (data, response)
    }
  }

  static func flush() { Tracing.shared.flush() }
}

/// Settings ▸ Tracing.
struct TracingSettingsView: View {
  @State private var address = AppTracing.address
  var body: some View {
    Form {
      Section {
        TextField("Collector address", text: $address)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .keyboardType(.URL)
          .accessibilityIdentifier("tracing-address")
          .onChange(of: address) { _, new in UserDefaults.standard.set(new, forKey: AppTracing.savedKey) }
      } footer: {
        Text(note).accessibilityIdentifier("tracing-note")
      }
    }
    .navigationTitle("Tracing")
  }

  private var note: String {
    let test = ChatCockpit.isSimulator || ChatCockpit.isMac
    return stateNote + (test ? " A simulator or Mac build traces only when a test names a collector." : "")
  }

  private var stateNote: String {
    switch TraceSetting.state(address) {
    case .off: return "Off. Nothing is sent. A change takes effect the next time Grabber opens."
    case .on:
      return "On. Times of opening the app and of chat requests go to this address; never what you wrote. A change "
        + "takes effect the next time Grabber opens."
    case .wrong: return "Off: this isn't an https address."
    }
  }
}
