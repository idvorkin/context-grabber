//  Stories 836, 878, 1160 (context-grabber-77a): the board's name on its bar and the box that renames it, apart from the
//  store so the previews show them as the iPad does. The store keeps a blank name from changing anything (story 878).

import SwiftUI

/// The board's name in the middle of its bar: a plain button that opens the rename box, never a menu (d33c7d0d).
struct BoardTitleButton: View {
  let name: String
  let rename: () -> Void

  var body: some View {
    Button(action: rename) {
      Text(name).font(.headline).lineLimit(1).truncationMode(.tail)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(name)
    .accessibilityHint("Rename the board")
    .accessibilityIdentifier("whiteboard-title")
  }
}

extension View {
  /// The rename box: filled with the current name, *Rename* or *Cancel*.
  func renameBoardPrompt(
    isPresented: Binding<Bool>, name: Binding<String>, rename: @escaping (String) -> Void
  ) -> some View {
    alert("Rename board", isPresented: isPresented) {
      TextField("Name", text: name)
      Button("Rename") { rename(name.wrappedValue) }.macDefaultAction()
      Button("Cancel", role: .cancel) {}
    }
  }
}

#if DEBUG
  private struct BoardTitlePreview: View {
    let name: String
    var editable = true
    @State var renaming = false
    @State private var newName = ""
    @State private var shown: String?

    var body: some View {
      NavigationStack {
        Color(white: 0.97)
          .navigationTitle(shown ?? name)
          .navigationBarTitleDisplayMode(.inline)
          .toolbar {
            if editable {
              ToolbarItem(placement: .principal) {
                BoardTitleButton(name: shown ?? name) {
                  newName = shown ?? name
                  renaming = true
                }
              }
              .sharedBackgroundVisibility(.hidden)
            }
            ToolbarItem(placement: .primaryAction) { Button("Send to Larry") {} }
          }
          .renameBoardPrompt(isPresented: $renaming, name: $newName) { name in
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { shown = trimmed }
          }
          .onAppear { if renaming { newName = shown ?? name } }
      }
    }
  }

  #Preview("Bar name") { BoardTitlePreview(name: "Board, Dec 14") }
  #Preview("Bar name, long") {
    BoardTitlePreview(name: "Energy week and everything else this board is about, and then some more")
  }
  #Preview("Look-only board") { BoardTitlePreview(name: "Board, Dec 13", editable: false) }
  #Preview("Rename box") { BoardTitlePreview(name: "Board, Dec 14", renaming: true) }
#endif
