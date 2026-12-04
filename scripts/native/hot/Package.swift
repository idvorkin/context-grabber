// swift-tools-version:5.9
// Bead context-grabber-8eyz: the hot-reload library `just hot` loads into a simulator app. It is never linked into an
// app: nothing in native/project.yml names it. Each dependency is pinned to a commit that was read before it was run.
import PackageDescription

let package = Package(
  name: "HotShim",
  platforms: [.iOS("18.0")],
  products: [.library(name: "HotShim", type: .dynamic, targets: ["HotShim"])],
  dependencies: [
    .package(url: "https://github.com/johnno1962/InjectionLite", revision: "a74f69ece85789c565760a8fca2d6eb8bea57eda"),
    .package(url: "https://github.com/johnno1962/Popen", revision: "8767ec3adf8001959e690a5a2f1cc27fc2331ee0"),
    .package(url: "https://github.com/johnno1962/DLKit", revision: "b62413f5676b2957fd8e8bf0d295ed2053b212c7"),
    .package(url: "https://github.com/johnno1962/SwiftRegex5", revision: "c8d5d849da2f79b955e41d32da372e3e894a890c"),
    .package(url: "https://github.com/johnno1962/fishhook", revision: "adc337e921bd1ce6ed2e298156a1316cc2f0bd96"),
  ],
  targets: [
    .target(name: "HotBoot"),
    .target(name: "HotShim", dependencies: ["HotBoot", .product(name: "InjectionImpl", package: "InjectionLite"), .product(name: "InjectionLite", package: "InjectionLite")]),
  ]
)
