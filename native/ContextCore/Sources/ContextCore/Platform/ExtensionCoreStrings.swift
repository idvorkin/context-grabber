//  ExtensionCore's own copy of ContextCore's internal `trimmingSuffix` (Chat/ChatSend.swift), as ChatWireKit has its
//  own: internal helpers don't cross modules (plan 2026-12-14-extension-core-plan.md).

extension String {
  func trimmingSuffix(_ suffix: String) -> String { hasSuffix(suffix) ? String(dropLast(suffix.count)) : self }
}
