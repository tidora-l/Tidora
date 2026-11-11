import Foundation

enum BaitCategory: String, CaseIterable, Identifiable, Codable, Hashable {
    case worms
    case maggotsLarvae = "maggots_larvae"
    case fishBait = "fish_bait"
    case shrimpSquid = "shrimp_squid"
    case sweetcorn
    case breadDough = "bread_dough"
    case pelletsBoilies = "pellets_boilies"
    case artificialLures = "artificial_lures"
    case flies
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .worms: return "Worms"
        case .maggotsLarvae: return "Maggots & Larvae"
        case .fishBait: return "Fish Bait"
        case .shrimpSquid: return "Shrimp & Squid"
        case .sweetcorn: return "Sweetcorn"
        case .breadDough: return "Bread & Dough"
        case .pelletsBoilies: return "Pellets & Boilies"
        case .artificialLures: return "Artificial Lures"
        case .flies: return "Flies"
        case .other: return "Other"
        }
    }

    var hint: String {
        switch self {
        case .worms: return "Earthworms, nightcrawlers, sea worms"
        case .maggotsLarvae: return "Maggots, waxworms, grubs"
        case .fishBait: return "Minnows, cut bait, fish strips"
        case .shrimpSquid: return "Live shrimp, frozen shrimp, squid"
        case .sweetcorn: return "Sweetcorn and bait corn"
        case .breadDough: return "Bread, dough, paste baits"
        case .pelletsBoilies: return "Pellets and carp boilies"
        case .artificialLures: return "Soft plastics, spoons, jigs, minnows"
        case .flies: return "Dry flies, nymphs, streamers"
        case .other: return "Custom bait or lure"
        }
    }

    var iconAssetName: String {
        switch self {
        case .worms: return "bait_worms"
        case .maggotsLarvae: return "bait_maggots"
        case .fishBait: return "bait_fish"
        case .shrimpSquid: return "bait_shrimp"
        case .sweetcorn: return "bait_corn"
        case .breadDough: return "bait_bread"
        case .pelletsBoilies: return "bait_pellets"
        case .artificialLures: return "bait_lures"
        case .flies: return "bait_flies"
        case .other: return "bait_other"
        }
    }

    var notePlaceholder: String {
        switch self {
        case .worms: return "e.g. Nightcrawler under the reeds"
        case .maggotsLarvae: return "e.g. Red maggots on a float"
        case .fishBait: return "e.g. Fresh cut mullet strips"
        case .shrimpSquid: return "e.g. Live shrimp on the bottom"
        case .sweetcorn: return "e.g. Hair-rigged sweetcorn"
        case .breadDough: return "e.g. Soft dough for panfish"
        case .pelletsBoilies: return "e.g. Strawberry boilie over pellets"
        case .artificialLures: return "e.g. Silver spoon along the drop-off"
        case .flies: return "e.g. Adams dry fly at dusk"
        case .other: return "e.g. How you are using this bait"
        }
    }

    func makeRef() -> LureRef {
        LureRef(
            id: "bait.\(rawValue)",
            name: title,
            isUnrecorded: false,
            categoryID: rawValue
        )
    }
}
