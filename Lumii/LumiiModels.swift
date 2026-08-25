import Foundation

struct ClosetItem: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let category: ClosetCategory
    let availability: Availability
    let warmth: Int
    let originalNote: String

    init(
        id: UUID,
        name: String,
        category: ClosetCategory,
        availability: Availability,
        warmth: Int,
        originalNote: String = ""
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.availability = availability
        self.warmth = warmth
        self.originalNote = originalNote
    }
}

enum ClosetCategory: String, CaseIterable, Codable {
    case top
    case bottom
    case layer
    case shoes
    case accessory
}

enum Availability: String, CaseIterable, Codable, Equatable {
    case clean
    case laundry
    case unavailable
}

enum ClosetItemDraftError: Error, Equatable {
    case missingName
}

struct ClosetItemDraft: Equatable {
    let name: String
    let category: ClosetCategory
    let availability: Availability
    let warmth: Int
    let originalNote: String

    func validatedItem(id: UUID = UUID()) throws -> ClosetItem {
        let normalizedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedName.isEmpty else {
            throw ClosetItemDraftError.missingName
        }

        return ClosetItem(
            id: id,
            name: normalizedName,
            category: category,
            availability: availability,
            warmth: warmth,
            originalNote: originalNote
        )
    }
}

struct LocalClosetRepository {
    let fileURL: URL

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    static func applicationDefault(fileManager: FileManager = .default) -> LocalClosetRepository {
        let directory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lumii", isDirectory: true)
        return LocalClosetRepository(fileURL: directory.appendingPathComponent("closet.json"))
    }

    func load() throws -> [ClosetItem] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }

        return try JSONDecoder().decode([ClosetItem].self, from: Data(contentsOf: fileURL))
    }

    func save(_ items: [ClosetItem]) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(items)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

struct SavedOutfit: Codable, Equatable {
    let id: UUID
    let originalRequest: String
    let itemIDs: [UUID]
    let savedAt: Date
}

struct LocalOutfitRepository {
    let fileURL: URL

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    static func applicationDefault(fileManager: FileManager = .default) -> LocalOutfitRepository {
        let directory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lumii", isDirectory: true)
        return LocalOutfitRepository(fileURL: directory.appendingPathComponent("outfits.json"))
    }

    func save(_ outfit: SavedOutfit) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let existing = FileManager.default.fileExists(atPath: fileURL.path)
            ? try JSONDecoder().decode([SavedOutfit].self, from: Data(contentsOf: fileURL))
            : []
        let data = try JSONEncoder().encode(existing + [outfit])
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }
}

struct StyleRequest: Equatable {
    let needsWarmLayer: Bool
    let requiresShoes: Bool
}

struct OutfitRecommendation: Equatable {
    let items: [ClosetItem]
}

struct OutfitRecommendationEngine {
    func recommend(from items: [ClosetItem], for request: StyleRequest) -> OutfitRecommendation? {
        let cleanItems = items.filter { $0.availability == .clean }

        guard
            let top = firstCleanItem(in: cleanItems, for: .top),
            let bottom = firstCleanItem(in: cleanItems, for: .bottom)
        else {
            return nil
        }

        var outfit = [top, bottom]

        if request.needsWarmLayer {
            guard let layer = firstCleanItem(in: cleanItems, for: .layer) else {
                return nil
            }
            outfit.append(layer)
        }

        if request.requiresShoes {
            guard let shoes = firstCleanItem(in: cleanItems, for: .shoes) else {
                return nil
            }
            outfit.append(shoes)
        }

        return OutfitRecommendation(items: outfit)
    }

    private func firstCleanItem(in items: [ClosetItem], for category: ClosetCategory) -> ClosetItem? {
        items.first { $0.category == category }
    }
}

enum DailyOutfitSessionOutcome: Equatable {
    case invalidRequest
    case needsCapture(role: ClosetCategory)
    case outfit(originalRequest: String, recommendation: OutfitRecommendation)
}

struct DailyOutfitSession {
    let closet: [ClosetItem]
    let engine: OutfitRecommendationEngine

    init(closet: [ClosetItem], engine: OutfitRecommendationEngine = OutfitRecommendationEngine()) {
        self.closet = closet
        self.engine = engine
    }

    func submit(request: String, styleRequest: StyleRequest) -> DailyOutfitSessionOutcome {
        guard !request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .invalidRequest
        }

        for category in requiredCategories(for: styleRequest) {
            guard closet.contains(where: { $0.category == category && $0.availability == .clean }) else {
                return .needsCapture(role: category)
            }
        }

        guard let recommendation = engine.recommend(from: closet, for: styleRequest) else {
            return .needsCapture(role: .top)
        }

        return .outfit(originalRequest: request, recommendation: recommendation)
    }

    private func requiredCategories(for request: StyleRequest) -> [ClosetCategory] {
        var categories: [ClosetCategory] = [.top, .bottom]
        if request.needsWarmLayer {
            categories.append(.layer)
        }
        if request.requiresShoes {
            categories.append(.shoes)
        }
        return categories
    }
}
