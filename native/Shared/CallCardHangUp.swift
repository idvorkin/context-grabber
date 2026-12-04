//  Story 1802 (bead context-grabber-pdf5): Hang up on the call's Live Activity. A LiveActivityIntent runs in the app,
//  even with the phone locked; it asks the app's call to hang up the call the card was made for, and nothing else:
//  a stale card, or a later call, is left alone (`LiveActivityCall.hangUp`). It never starts or ends the Gym Timer or
//  breathing. ActivityKit doesn't compile for a Mac, and a Mac has no Live Activity (story 585).

#if !targetEnvironment(macCatalyst)
  import AppIntents

  struct HangUpCallIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Hang up"
    static let description = IntentDescription("Ends the call with Larry from its card on the lock screen.")

    @Parameter(title: "Call")
    var call: String

    init() {}

    init(call: String) {
      self.call = call
    }

    func perform() async throws -> some IntentResult {
      await CallCardHangUp.perform(call: call)
      return .result()
    }
  }

  /// The app's answer to the card's Hang up, set at launch. Unset in the widget extension, which never runs it.
  @MainActor
  enum CallCardHangUp {
    static var handler: ((String) -> Void)?

    static func perform(call: String) { handler?(call) }
  }
#endif
