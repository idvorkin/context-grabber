import UIKit

/// "Finish the report first", over the report sheet for a moment: a window of its own that takes no touch and is never
/// made key, so the report keeps its words, its focus and the keyboard.
@MainActor
enum ReportFirstHint {
  static let text = "Finish the report first"
  private static var window: UIWindow?

  static func show() {
    #if !targetEnvironment(macCatalyst)
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      guard
        let scene = scenes.first(where: { $0.activationState == .foregroundActive })
          ?? scenes.first(where: { $0.activationState == .foregroundInactive })
      else { return }
      let label = UILabel()
      label.text = text
      label.font = .preferredFont(forTextStyle: .headline)
      label.textColor = .white
      label.textAlignment = .center
      label.numberOfLines = 0
      label.backgroundColor = UIColor.black.withAlphaComponent(0.85)
      label.layer.cornerRadius = 12
      label.clipsToBounds = true
      label.translatesAutoresizingMaskIntoConstraints = false
      let host = UIViewController()
      host.view.addSubview(label)
      let safe = host.view.safeAreaLayoutGuide
      NSLayoutConstraint.activate([
        label.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
        label.topAnchor.constraint(equalTo: safe.topAnchor, constant: 8),
        label.widthAnchor.constraint(equalToConstant: 280),
        label.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
      ])
      let shown = UIWindow(windowScene: scene)
      shown.windowLevel = .alert + 1
      shown.isUserInteractionEnabled = false
      shown.rootViewController = host
      shown.isHidden = false
      window = shown
      UIAccessibility.post(notification: .announcement, argument: text)
      Task {
        try? await Task.sleep(for: .seconds(2.5))
        if window === shown { window = nil }
      }
    #endif
  }
}
