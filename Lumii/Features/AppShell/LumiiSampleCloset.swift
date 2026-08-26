import Foundation

/// The fictional closet a new user can try before adding anything of their own.
///
/// `first-screen-flow.md` requires a "Try the sample closet" route so an empty
/// closet never makes the first screen feel broken. It is deliberately small
/// and ordinary: enough pieces that the engine has a real choice to make in
/// every slot, few enough that nothing here reads as a catalogue.
///
/// Nothing in it is personal. No measurements, no body data, no photographs —
/// names, categories, warmth and availability only.
public enum LumiiSampleCloset {

    /// Stable IDs so a sample closet saved yesterday is the same closet today,
    /// and so tests can name a piece without depending on ordering.
    private static func id(_ seed: String) -> UUID {
        // A deterministic UUID from the seed, so the sample closet survives a
        // relaunch without needing to be persisted first.
        var bytes = [UInt8](repeating: 0, count: 16)
        for (offset, unit) in Array(seed.utf8).enumerated() {
            bytes[offset % 16] = bytes[offset % 16] &+ unit &+ UInt8(offset & 0x7F)
        }
        bytes[6] = (bytes[6] & 0x0F) | 0x40
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    public static let items: [ClosetItem] = [
        ClosetItem(id: id("top.white-scoop"), name: "White scoop", category: .top, roles: [.tee], warmth: 1),
        ClosetItem(id: id("top.soft-pink-fitted-tee"), name: "Soft pink fitted tee", category: .top, roles: [.tee], warmth: 1),
        ClosetItem(id: id("top.white-lace-cami"), name: "White lace-trim cami", category: .top, roles: [.cami], warmth: 1),
        ClosetItem(id: id("top.baby-blue-ribbed-tee"), name: "Baby blue ribbed tee", category: .top, roles: [.tee], warmth: 1),
        ClosetItem(id: id("top.black-silk-cami"), name: "Black silk cami", category: .top, roles: [.cami], warmth: 1),
        ClosetItem(id: id("bottom.dark-jeans"), name: "Dark jeans", category: .bottom, roles: [.jeans], warmth: 2),
        ClosetItem(id: id("bottom.low-rise-bootcut"), name: "Low-rise dark bootcut jeans", category: .bottom, roles: [.jeans], warmth: 2),
        ClosetItem(id: id("bottom.denim-mini-skort"), name: "Denim mini skort", category: .bottom, roles: [.skirt], warmth: 1),
        ClosetItem(id: id("bottom.black-trousers"), name: "Black trousers", category: .bottom, roles: [.trousers], warmth: 2),
        ClosetItem(id: id("bottom.charcoal-trousers"), name: "Charcoal tailored trousers", category: .bottom, roles: [.trousers], warmth: 2),
        ClosetItem(id: id("bottom.midi-skirt"), name: "Olive midi skirt", category: .bottom, roles: [.skirt], warmth: 2),
        ClosetItem(id: id("layer.cream-cardigan"), name: "Cream cardigan", category: .layer, roles: [.midLayer], warmth: 3),
        ClosetItem(id: id("layer.cream-fitted-cardigan"), name: "Cream fitted cardigan", category: .layer, roles: [.midLayer], warmth: 2),
        ClosetItem(id: id("layer.charcoal-fitted-cardigan"), name: "Charcoal fitted cardigan", category: .layer, roles: [.midLayer], warmth: 2),
        ClosetItem(id: id("layer.denim-jacket"), name: "Denim jacket", category: .layer, roles: [.midLayer], warmth: 2),
        ClosetItem(id: id("outer.trench"), name: "Classic trench", category: .outerwear, roles: [.outerLayer], warmth: 3),
        ClosetItem(id: id("outer.wool-coat"), name: "Camel wool coat", category: .outerwear, roles: [.outerLayer], warmth: 5),
        ClosetItem(id: id("shoes.black-boots"), name: "Black boots", category: .shoes, roles: [.shoes], warmth: 2),
        ClosetItem(id: id("shoes.white-trainers"), name: "White trainers", category: .shoes, roles: [.shoes], warmth: 1),
        ClosetItem(id: id("shoes.tan-loafers"), name: "Tan loafers", category: .shoes, roles: [.shoes], warmth: 1),
        ClosetItem(id: id("shoes.black-ballet-flats"), name: "Black ballet flats", category: .shoes, roles: [.shoes], warmth: 1),
        ClosetItem(id: id("foundation.everyday-bra"), name: "Everyday bra", category: .foundation, roles: [.bra], warmth: 0),
        ClosetItem(id: id("practical.black-socks"), name: "Black socks", category: .practical, roles: [.socks], warmth: 1),
        ClosetItem(id: id("accessory.gold-hoops"), name: "Gold hoop earrings", category: .accessory, roles: [.jewelry], warmth: 0),
        ClosetItem(id: id("accessory.black-shoulder-bag"), name: "Black shoulder bag", category: .accessory, roles: [.bag], warmth: 0),
        ClosetItem(id: id("accessory-scarf"), name: "Silk neck scarf", category: .accessory, roles: [.scarf], warmth: 1)
    ].map { item in
        var marked = item
        // Lumii speaking about its own sample data, so it follows the lowercase
        // interface language. The sample garment *names* keep their capitals on
        // purpose: they stand in for words a person typed, and the rule is that
        // Lumii never restyles those.
        marked.note = UserWording("fictional sample for trying lumii. not a claim about your wardrobe.", writtenAt: item.addedAt)
        return marked
    }

    /// True when a closet is still exactly the sample, so the interface can say
    /// so plainly instead of implying the user owns these.
    public static func isSample(_ closet: [ClosetItem]) -> Bool {
        let sampleIDs = Set(items.map(\.id))
        return !closet.isEmpty && closet.allSatisfy { sampleIDs.contains($0.id) }
    }

    /// The pieces in a closet that the user actually added.
    public static func personalPieces(in closet: [ClosetItem]) -> [ClosetItem] {
        let sampleIDs = Set(items.map(\.id))
        return closet.filter { !sampleIDs.contains($0.id) }
    }
}
