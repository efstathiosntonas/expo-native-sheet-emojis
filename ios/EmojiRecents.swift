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

    func items<Item>(in catalog: [String: Item], excluding excluded: Set<String>, limit: Int) -> [Item] {
        guard limit > 0 else { return [] }
        var entries: [(id: String, time: TimeInterval, item: Item)] = []
        for (id, value) in records {
            guard !excluded.contains(id), let item = catalog[id],
                  let record = value as? [String: Any] else { continue }
            // Use the old day stamp only for legacy entries with no absolute timestamp.
            let timestamp = record["timestamp"] as? TimeInterval ?? record["dayStamp"] as? TimeInterval ?? 0
            entries.append((id, timestamp, item))
        }
        entries.sort { $0.time == $1.time ? $0.id < $1.id : $0.time > $1.time }
        return entries.prefix(limit).map { $0.item }
    }
}
