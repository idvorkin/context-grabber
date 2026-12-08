//  #1699, stories 1808 and 1822 (spec 2026-08-28-native-call-screen-design.md, *Larry's audio control panel*): the
//  call bridge never sees a device's hardware identifier (story 1073's rule; a Bluetooth port's uid carries the
//  headset's address). Each port uid goes out as an alias, the first 12 hex characters of its SHA-256, the same for
//  the same device on every call; the bridge sends the alias back and the phone finds the port it names.

import Foundation

#if canImport(CryptoKit)
  import CryptoKit
#endif

public enum CallDeviceAlias {
  /// The bridge's id for a port uid. The devices menu's own output words (Automatic, Speaker) aren't hardware and go
  /// as they are.
  public static func alias(_ uid: String) -> String {
    if uid == AudioRouting.auto || uid == AudioRouting.speaker { return uid }
    return sha256Hex(Data(uid.utf8)).prefix(12).lowercased()
  }

  /// The same devices with every id the bridge's alias.
  static func aliased(_ device: AudioDevice) -> AudioDevice {
    AudioDevice(id: alias(device.id), name: device.name, type: device.type)
  }

  /// `text` with each of `uids` replaced by its alias, so an error iOS wrote about a port can go to the bridge.
  static func scrub(_ text: String, uids: [String]) -> String {
    uids.filter { !$0.isEmpty }.sorted { $0.count > $1.count }.reduce(text) {
      $0.replacingOccurrences(of: $1, with: alias($1))
    }
  }

  static func sha256Hex(_ data: Data) -> String {
    #if canImport(CryptoKit)
      return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    #else
      return PortableSHA256.digest([UInt8](data)).map { String(format: "%02x", $0) }.joined()
    #endif
  }
}

#if !canImport(CryptoKit)
  /// FIPS 180-4 SHA-256, for Linux, where CryptoKit isn't.
  enum PortableSHA256 {
    private static let k: [UInt32] = [
      0x428a_2f98, 0x7137_4491, 0xb5c0_fbcf, 0xe9b5_dba5, 0x3956_c25b, 0x59f1_11f1, 0x923f_82a4, 0xab1c_5ed5,
      0xd807_aa98, 0x1283_5b01, 0x2431_85be, 0x550c_7dc3, 0x72be_5d74, 0x80de_b1fe, 0x9bdc_06a7, 0xc19b_f174,
      0xe49b_69c1, 0xefbe_4786, 0x0fc1_9dc6, 0x240c_a1cc, 0x2de9_2c6f, 0x4a74_84aa, 0x5cb0_a9dc, 0x76f9_88da,
      0x983e_5152, 0xa831_c66d, 0xb003_27c8, 0xbf59_7fc7, 0xc6e0_0bf3, 0xd5a7_9147, 0x06ca_6351, 0x1429_2967,
      0x27b7_0a85, 0x2e1b_2138, 0x4d2c_6dfc, 0x5338_0d13, 0x650a_7354, 0x766a_0abb, 0x81c2_c92e, 0x9272_2c85,
      0xa2bf_e8a1, 0xa81a_664b, 0xc24b_8b70, 0xc76c_51a3, 0xd192_e819, 0xd699_0624, 0xf40e_3585, 0x106a_a070,
      0x19a4_c116, 0x1e37_6c08, 0x2748_774c, 0x34b0_bcb5, 0x391c_0cb3, 0x4ed8_aa4a, 0x5b9c_ca4f, 0x682e_6ff3,
      0x748f_82ee, 0x78a5_636f, 0x84c8_7814, 0x8cc7_0208, 0x90be_fffa, 0xa450_6ceb, 0xbef9_a3f7, 0xc671_78f2,
    ]

    static func digest(_ message: [UInt8]) -> [UInt8] {
      var h: [UInt32] = [
        0x6a09_e667, 0xbb67_ae85, 0x3c6e_f372, 0xa54f_f53a, 0x510e_527f, 0x9b05_688c, 0x1f83_d9ab, 0x5be0_cd19,
      ]
      var bytes = message + [0x80]
      while bytes.count % 64 != 56 { bytes.append(0) }
      let bits = UInt64(message.count) * 8
      for shift in stride(from: 56, through: 0, by: -8) {
        bytes.append(UInt8(truncatingIfNeeded: bits >> UInt64(shift)))
      }
      func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { (x >> n) | (x << (32 - n)) }
      for chunk in stride(from: 0, to: bytes.count, by: 64) {
        var w = [UInt32](repeating: 0, count: 64)
        for i in 0..<16 {
          let b = chunk + i * 4
          w[i] = UInt32(bytes[b]) << 24 | UInt32(bytes[b + 1]) << 16 | UInt32(bytes[b + 2]) << 8 | UInt32(bytes[b + 3])
        }
        for i in 16..<64 {
          let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
          let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
          w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
        }
        var (a, b, c, d, e, f, g, hh) = (h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7])
        for i in 0..<64 {
          let t1 = hh &+ (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) &+ ((e & f) ^ (~e & g)) &+ k[i] &+ w[i]
          let t2 = (rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) &+ ((a & b) ^ (a & c) ^ (b & c))
          (hh, g, f, e, d, c, b, a) = (g, f, e, d &+ t1, c, b, a, t1 &+ t2)
        }
        for (i, v) in [a, b, c, d, e, f, g, hh].enumerated() { h[i] = h[i] &+ v }
      }
      return h.flatMap { v in [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: v >> UInt32($0)) } }
    }
  }
#endif
