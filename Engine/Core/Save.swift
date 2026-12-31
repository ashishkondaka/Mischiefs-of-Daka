import Foundation

extension Progress {
    /// Reads a journey from any version. A missing or broken value falls back on its own, and the rest stays.
    static func read(_ data: Data) -> Progress? {
        func decode(_ object: [String: Any]) -> Progress? {
            (try? JSONSerialization.data(withJSONObject: object)).flatMap { try? JSONDecoder().decode(Progress.self, from: $0) }
        }
        if let p = try? JSONDecoder().decode(Progress.self, from: data) { return p.settled }
        guard let saved = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], !saved.isEmpty,
              let fresh = try? JSONEncoder().encode(Progress()),
              var whole = (try? JSONSerialization.jsonObject(with: fresh)) as? [String: Any] else { return nil }
        for (key, value) in saved {
            func fits(_ v: Any) -> Bool { decode(whole.merging([key: v]) { $1 }) != nil }
            if fits(value) { whole[key] = value }
            else if let list = value as? [Any] { whole[key] = list.filter { fits([$0]) } }
        }
        return decode(whole)?.settled
    }

    /// Same limits the store applies after a decode, so both readers agree. Wild counts are already back in range.
    fileprivate var settled: Progress {
        var p = self
        p.checkpoint = max(p.checkpoint, 0)
        p.maxHealth = min(max(p.maxHealth, Progress().maxHealth), 30)
        p.glimmers = max(p.glimmers, 0)
        p.playTime = p.playTime.isFinite ? max(p.playTime, 0) : 0
        if p.activeTool.map({ !p.tools.contains($0) }) ?? true { p.activeTool = p.tools.min { $0.rawValue < $1.rawValue } }
        return p
    }

    private enum CodingKeys: String, CodingKey {
        case checkpoint, maxHealth, glimmers, tools, activeTool, litLanterns, collected, finished, playTime
        case scenes, questsBegun, questsDone, questMarks, pages, choices, keyItems, beatenGuardians
        case upgrades, spentGlimmers, endingPending, rides, trials, rideLesson
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // These keys came later. An older file fails here on purpose, and `read` merges it one field at a time.
        for key in [CodingKeys.scenes, .questsBegun, .questsDone, .questMarks, .pages, .choices, .keyItems, .beatenGuardians, .upgrades, .spentGlimmers, .endingPending, .rides, .trials, .rideLesson] where !c.contains(key) {
            throw DecodingError.keyNotFound(key, .init(codingPath: decoder.codingPath, debugDescription: "older save"))
        }
        let base = Progress()
        func whole(_ key: CodingKeys, _ fallback: Int, _ fix: (Int) -> Int) -> Int {
            guard c.contains(key) else { return fix(fallback) }
            if let n = try? c.decode(Int.self, forKey: key) { return fix(n) }
            if let d = try? c.decode(Double.self, forKey: key), d.isFinite, d > -9e18, d < 9e18 { return fix(Int(d)) }
            return fix(fallback)
        }
        func real(_ key: CodingKeys) -> Float {
            guard c.contains(key), let d = try? c.decode(Double.self, forKey: key), d.isFinite else { return 0 }
            let f = Float(d)
            return f.isFinite ? max(f, 0) : 0
        }
        func flag(_ key: CodingKeys, _ fallback: Bool) -> Bool {
            guard c.contains(key) else { return fallback }
            return (try? c.decode(Bool.self, forKey: key)) ?? fallback
        }
        func list<T: Decodable>(_ key: CodingKeys, _: T.Type) -> [T] {
            guard c.contains(key), (try? c.decodeNil(forKey: key)) != true else { return [] }
            return (try? c.decode(LooseList<T>.self, forKey: key))?.values ?? []
        }
        func map<T: Decodable>(_ key: CodingKeys, _: T.Type) -> [String: T] {
            guard c.contains(key), (try? c.decodeNil(forKey: key)) != true else { return [:] }
            return (try? c.decode(LooseMap<T>.self, forKey: key))?.values ?? [:]
        }
        checkpoint = whole(.checkpoint, base.checkpoint) { max($0, 0) }
        maxHealth = whole(.maxHealth, base.maxHealth) { min(max($0, base.maxHealth), 30) }
        glimmers = whole(.glimmers, base.glimmers) { max($0, 0) }
        tools = Set(list(.tools, ToolKind.self))
        litLanterns = Set(list(.litLanterns, Int.self))
        collected = Set(list(.collected, Int.self))
        finished = flag(.finished, base.finished)
        playTime = real(.playTime)
        scenes = Set(list(.scenes, Int.self))
        questsBegun = Set(list(.questsBegun, Int.self))
        questsDone = Set(list(.questsDone, Int.self))
        questMarks = Set(list(.questMarks, Int.self))
        pages = Set(list(.pages, Int.self))
        choices = Set(list(.choices, Int.self))
        keyItems = Set(list(.keyItems, KeyItem.self))
        beatenGuardians = Set(list(.beatenGuardians, Guardian.self))
        var bought: [String: Int] = [:]
        for (k, v) in map(.upgrades, Int.self) { bought[k] = Upgrade(rawValue: k) == nil ? max(v, 0) : min(max(v, 0), Upgrade.maxLevel) }
        upgrades = bought
        spentGlimmers = whole(.spentGlimmers, 0) { max($0, 0) }
        endingPending = flag(.endingPending, false)
        rides = Set(list(.rides, RideKind.self))
        var times: [Int: Float] = [:]
        for (k, v) in map(.trials, Float.self) where v.isFinite { if let i = Int(k) { times[i] = max(v, 0) } }
        trials = times
        rideLesson = whole(.rideLesson, 0) { min(max($0, 0), 3) }
        activeTool = try? c.decode(ToolKind.self, forKey: .activeTool)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(checkpoint, forKey: .checkpoint)
        try c.encode(maxHealth, forKey: .maxHealth)
        try c.encode(glimmers, forKey: .glimmers)
        try c.encode(tools, forKey: .tools)
        try c.encodeIfPresent(activeTool, forKey: .activeTool)
        try c.encode(litLanterns, forKey: .litLanterns)
        try c.encode(collected, forKey: .collected)
        try c.encode(finished, forKey: .finished)
        try c.encode(playTime, forKey: .playTime)
        try c.encode(scenes, forKey: .scenes)
        try c.encode(questsBegun, forKey: .questsBegun)
        try c.encode(questsDone, forKey: .questsDone)
        try c.encode(questMarks, forKey: .questMarks)
        try c.encode(pages, forKey: .pages)
        try c.encode(choices, forKey: .choices)
        try c.encode(keyItems, forKey: .keyItems)
        try c.encode(beatenGuardians, forKey: .beatenGuardians)
        try c.encode(upgrades, forKey: .upgrades)
        try c.encode(spentGlimmers, forKey: .spentGlimmers)
        try c.encode(endingPending, forKey: .endingPending)
        try c.encode(rides, forKey: .rides)
        try c.encode(trials, forKey: .trials)
        try c.encode(rideLesson, forKey: .rideLesson)
    }
}

/// An array where one bad element is skipped, and the others stay.
private struct LooseList<Element: Decodable>: Decodable {
    var values: [Element] = []
    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        while !c.isAtEnd {
            if let v = try? c.decode(Element.self) { values.append(v) }
            else if (try? c.superDecoder()) == nil { break }
        }
    }
}

/// An object where one bad value is skipped, and the others stay.
private struct LooseMap<Value: Decodable>: Decodable {
    var values: [String: Value] = [:]
    struct Key: CodingKey {
        var stringValue: String
        var intValue: Int?
        init?(stringValue: String) { self.stringValue = stringValue; intValue = Int(stringValue) }
        init?(intValue: Int) { stringValue = "\(intValue)"; self.intValue = intValue }
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        for key in c.allKeys { if let v = try? c.decode(Value.self, forKey: key) { values[key.stringValue] = v } }
    }
}
