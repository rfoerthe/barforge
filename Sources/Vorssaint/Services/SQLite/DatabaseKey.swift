// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

import Foundation
import Security

/// The key of an encrypted database: 32 random bytes, overwritten when the
/// last copy goes and never printed (Tagwerk's `crypt.rs` `Key`).
struct DatabaseKey: Equatable, CustomStringConvertible, CustomDebugStringConvertible {
    static let length = 32

    /// The bytes once in memory, however often the key is passed around.
    private final class Storage {
        let bytes = UnsafeMutableRawBufferPointer.allocate(byteCount: DatabaseKey.length, alignment: 1)

        deinit {
            memset_s(bytes.baseAddress, bytes.count, 0, bytes.count)
            bytes.deallocate()
        }
    }

    private let storage: Storage

    /// A new random key (`nil`: the system gave no random bytes).
    static func generate() -> DatabaseKey? {
        let storage = Storage()
        guard let base = storage.bytes.baseAddress,
              SecRandomCopyBytes(kSecRandomDefault, length, base) == errSecSuccess else { return nil }
        return DatabaseKey(storage: storage)
    }

    private init(storage: Storage) { self.storage = storage }

    init?(data: Data) {
        guard data.count == Self.length else { return nil }
        storage = Storage()
        data.copyBytes(to: storage.bytes)
    }

    /// Reads a recovery key. Upper and lower case, spaces, hyphens and line
    /// breaks do not matter (`parse_recovery`).
    init?(recoveryText: String) {
        let digits = recoveryText.utf8.filter { !($0 == 0x20 || (0x09...0x0D).contains($0) || $0 == 0x2D) }
        guard digits.count == Self.length * 2 else { return nil }
        let storage = Storage()
        for i in 0..<Self.length {
            guard let high = Self.hexValue(digits[2 * i]), let low = Self.hexValue(digits[2 * i + 1]) else { return nil }
            storage.bytes[i] = high << 4 | low
        }
        self.storage = storage
    }

    private static func hexValue(_ digit: UInt8) -> UInt8? {
        switch digit {
        case 0x30...0x39: return digit - 0x30
        case 0x41...0x46: return digit - 0x41 + 10
        case 0x61...0x66: return digit - 0x61 + 10
        default: return nil
        }
    }

    var data: Data { Data(storage.bytes) }

    private var hex: String { storage.bytes.map { String(format: "%02X", $0) }.joined() }

    /// The recovery key: eight groups of eight hex digits, `1A2B3C4D-…`.
    var recoveryText: String {
        let digits = Array(hex)
        return stride(from: 0, to: digits.count, by: 8).map { String(digits[$0..<$0 + 8]) }.joined(separator: "-")
    }

    /// For SQLCipher: `x'…'` means "use the key as it is", without deriving it
    /// from a password.
    var cipherText: String { "x'\(hex)'" }

    static func == (a: DatabaseKey, b: DatabaseKey) -> Bool {
        a.storage === b.storage || a.storage.bytes.elementsEqual(b.storage.bytes)
    }

    var description: String { "DatabaseKey(…)" }
    var debugDescription: String { description }
}
