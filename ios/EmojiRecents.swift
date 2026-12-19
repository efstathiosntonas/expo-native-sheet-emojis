import Foundation

struct EmojiRecents {
    static let key = "EmojiSheet_FrequentlyUsed"
    private(set) var records: [String: Any]

    init(records: [String: Any]?) {
        self.records = records ?? [:]
    }

    mutating func record(_ id: String, at timestamp: TimeInterval = Date().timeIntervalSince1970) {
        records[id] = ["timestamp": timestamp]
    }

    static let minimumRetainedCount = 200

    static func retainedCount(for pickers: [(limit: Int, excluded: Int)]) -> Int {
        pickers.reduce(minimumRetainedCount) { kept, picker in
            let (total, overflow) = max(0, picker.limit).addingReportingOverflow(max(0, picker.excluded))
            return max(kept, overflow ? Int.max : total)
        }
    }

    mutating func prune(keeping count: Int) {
        for id in orderedIDs().dropFirst(max(0, count)) {
            records[id] = nil
        }
    }

    // Order once for all mounted pickers. Each picker has its own catalog, exclusions and limit.
    func orderedIDs() -> [String] {
        var entries: [(id: String, time: TimeInterval)] = []
        for (id, value) in records {
            guard let record = value as? [String: Any] else { continue }
            // Use the old day stamp only for legacy entries with no absolute timestamp.
            let timestamp = record["timestamp"] as? TimeInterval ?? record["dayStamp"] as? TimeInterval ?? 0
            entries.append((id, timestamp))
        }
        entries.sort { $0.time == $1.time ? $0.id < $1.id : $0.time > $1.time }
        return entries.map { $0.id }
    }

    static func items<Item>(
        from ids: [String], in catalog: [String: Item], excluding excluded: Set<String>, limit: Int
    ) -> [Item] {
        guard limit > 0 else { return [] }
        var items: [Item] = []
        for id in ids where !excluded.contains(id) {
            guard let item = catalog[id] else { continue }
            items.append(item)
            if items.count == limit { break }
        }
        return items
    }

    static func adjustedOffset(
        _ offset: CGFloat, heightChange: CGFloat, viewingRecents: Bool, minimum: CGFloat, maximum: CGFloat
    ) -> CGFloat {
        // A shrinking prefix can expose the first catalog rows even while its last row is visible.
        let shift = offset > minimum && (!viewingRecents || heightChange < 0) ? heightChange : 0
        return max(minimum, min(offset + shift, maximum))
    }
}
