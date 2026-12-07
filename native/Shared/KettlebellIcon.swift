//  The daily strip's Gym drawing, on the phone's strip and the watch's habit line (stories 1799, 2039; bead
//  context-grabber-m6fn). One file both targets compile, so the two never drift.

import SwiftUI

/// No kettlebell in SF Symbols: a bell under a handle, drawn in the current colour.
struct KettlebellIcon: View {
  let size: CGFloat

  var body: some View {
    ZStack(alignment: .top) {
      RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
        .stroke(lineWidth: size * 0.14)
        .frame(width: size * 0.56, height: size * 0.46)
        .offset(y: size * 0.05)
      Circle()
        .frame(width: size * 0.78, height: size * 0.78)
        .offset(y: size * 0.22)
    }
    .frame(width: size, height: size, alignment: .top)
    .accessibilityHidden(true)
  }
}
