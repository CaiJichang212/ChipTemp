import Foundation

public enum MonotonicUUID {
    private static let lock = NSLock()
    private static var lastTimestampMs: UInt64 = 0
    private static var lastSequence: UInt16 = 0
    private static var fallbackSequence: UInt16 = 0

    /// Generates an RFC 9562 UUIDv7 whose canonical uppercase string representation
    /// sorts monotonically in chronological order of `timestamp`, keeping SQLite
    /// `id TEXT PRIMARY KEY` B-Tree inserts appended to the rightmost leaf page.
    public static func make(timestamp: Date = Date()) -> UUID {
        let rawMs = UInt64(max(0, (timestamp.timeIntervalSince1970 * 1_000).rounded()))
        let (encodedMs, sequence): (UInt64, UInt16) = lock.withLock {
            if rawMs > lastTimestampMs {
                lastTimestampMs = rawMs
                lastSequence = 0
                return (rawMs, 0)
            } else if rawMs == lastTimestampMs {
                if lastSequence < 0x0FFF {
                    lastSequence += 1
                    return (lastTimestampMs, lastSequence)
                } else {
                    lastTimestampMs += 1
                    lastSequence = 0
                    return (lastTimestampMs, 0)
                }
            } else {
                fallbackSequence = (fallbackSequence + 1) & 0x0FFF
                return (rawMs, fallbackSequence)
            }
        }

        let randomA = UInt64.random(in: 0 ... UInt64.max)
        let bytes: uuid_t = (
            UInt8((encodedMs >> 40) & 0xFF),
            UInt8((encodedMs >> 32) & 0xFF),
            UInt8((encodedMs >> 24) & 0xFF),
            UInt8((encodedMs >> 16) & 0xFF),
            UInt8((encodedMs >> 8) & 0xFF),
            UInt8(encodedMs & 0xFF),
            0x70 | UInt8((sequence >> 8) & 0x0F),
            UInt8(sequence & 0xFF),
            0x80 | UInt8((randomA >> 56) & 0x3F),
            UInt8((randomA >> 48) & 0xFF),
            UInt8((randomA >> 40) & 0xFF),
            UInt8((randomA >> 32) & 0xFF),
            UInt8((randomA >> 24) & 0xFF),
            UInt8((randomA >> 16) & 0xFF),
            UInt8((randomA >> 8) & 0xFF),
            UInt8(randomA & 0xFF)
        )
        return UUID(uuid: bytes)
    }
}
