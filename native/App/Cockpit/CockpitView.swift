//  The Cockpit screen: the page full screen, no header, a slim footer with Back, Cockpit (#234) and Done (the native app's "just the footer is
//  fine"). The web view belongs to CockpitModel, so Done hides the page instead of throwing it away.

import ContextCore
import SwiftUI
import UIKit
import WebKit

let cockpitAccent = Color(red: 0.298, green: 0.788, blue: 0.941)

/// Hands SwiftUI the model's one web view each time the screen appears, rather than making a new one.
private struct WebViewHost: UIViewRepresentable {
  let webView: WKWebView
  func makeUIView(context: Context) -> WKWebView { webView }
  func updateUIView(_ view: WKWebView, context: Context) {}
}

struct CockpitView: View {
  @ObservedObject var model: CockpitModel
  let onDone: () -> Void

  var body: some View {
    VStack(spacing: 0) {
      ZStack {
        WebViewHost(webView: model.webView)
          .opacity(failure == nil ? 1 : 0)
        if let failure {
          if let problem = model.errorProblem() {
            CockpitErrorPanel(
              problem: problem, url: failure.url, hint: model.address != ChatCockpit.nowhere, retry: model.retry,
              logger: model.bugLogger)
          }
        } else if model.state.isLoading {
          VStack(spacing: 10) {
            ProgressView().controlSize(.large).tint(cockpitAccent)
            Text("Cockpit").font(.footnote).kerning(1).foregroundStyle(.gray)
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(cockpitBackground)
          .accessibilityIdentifier("cockpit-loading")
        }
      }
      footer
    }
    .background(cockpitBackground.ignoresSafeArea())
    .preferredColorScheme(.dark)
    .onAppear { model.appeared() }
  }

  private var failure: (why: String, url: String)? {
    if case .failed(let why, let url) = model.state.page { return (why, url) }
    return nil
  }

  /// #234: Back while there is a page to go back to, Cockpit for the start page; Done leaves (no arrow: it is not back).
  private var footer: some View {
    HStack(spacing: 20) {
      if model.state.canGoBack {
        Button(action: model.goBack) {
          Label("Back", systemImage: "chevron.backward").font(.system(size: 15, weight: .semibold))
        }
        .accessibilityIdentifier("cockpit-back")
      }
      if model.state.awayFromHome {
        Button(action: model.goHome) {
          Label("Cockpit", systemImage: "house").font(.system(size: 15, weight: .semibold))
        }
        .accessibilityIdentifier("cockpit-home")
      }
      Spacer()
      if failure == nil {
        // Story 326 (#871).
        Button(action: model.openInBrowser) {
          Image(systemName: "safari").font(.system(size: 17, weight: .semibold))
        }
        .accessibilityLabel("Open in browser")
        .accessibilityIdentifier("cockpit-open-in-browser")
      }
      Button(action: onDone) {
        Text("Done").font(.system(size: 15, weight: .semibold))
      }
      .accessibilityIdentifier("cockpit-done")
    }
    .foregroundStyle(cockpitAccent)
    .padding(.horizontal, 16)
    .padding(.vertical, 8)
    .background(Color.black.opacity(0.35))
  }
}
