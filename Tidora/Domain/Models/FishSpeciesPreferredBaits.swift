import Foundation

/// Field-guide preferred baits for atlas cards.
/// Categories are limited to `BaitCategory` values available in the app,
/// chosen from common angling practice for each species (up to 3).
enum FishSpeciesPreferredBaits {
    static func categories(forSpeciesID id: String?) -> [BaitCategory] {
        guard let id, let list = catalog[id] else { return [] }
        return Array(list.prefix(3))
    }

    static func preferredBaits(forSpeciesID id: String?) -> [InsightsPreferredBait] {
        categories(forSpeciesID: id).map { category in
            InsightsPreferredBait(
                id: category.rawValue,
                title: category.title,
                category: category
            )
        }
    }

    private static let catalog: [String: [BaitCategory]] = [
        // Freshwater predators / gamefish
        "largemouth_bass": [.artificialLures, .worms, .fishBait],
        "smallmouth_bass": [.artificialLures, .worms, .fishBait],
        "rainbow_trout": [.flies, .worms, .artificialLures],
        "brown_trout": [.flies, .worms, .artificialLures],
        "northern_pike": [.artificialLures, .fishBait, .worms],
        "european_perch": [.worms, .maggotsLarvae, .artificialLures],
        "yellow_perch": [.worms, .maggotsLarvae, .artificialLures],
        "walleye": [.artificialLures, .worms, .fishBait],
        "bluegill": [.worms, .maggotsLarvae, .artificialLures],
        "black_crappie": [.maggotsLarvae, .worms, .artificialLures],
        "white_crappie": [.maggotsLarvae, .worms, .artificialLures],
        "brook_trout": [.flies, .worms, .artificialLures],
        "lake_trout": [.artificialLures, .fishBait, .flies],
        "muskellunge": [.artificialLures, .fishBait],
        "chain_pickerel": [.artificialLures, .fishBait, .worms],
        "zander": [.artificialLures, .fishBait, .worms],
        "european_grayling": [.flies, .maggotsLarvae, .worms],

        // Freshwater cyprinids / bottom feeders
        "common_carp": [.pelletsBoilies, .sweetcorn, .breadDough],
        "roach": [.maggotsLarvae, .sweetcorn, .breadDough],
        "common_bream": [.maggotsLarvae, .worms, .sweetcorn],
        "tench": [.worms, .maggotsLarvae, .sweetcorn],
        "channel_catfish": [.worms, .fishBait, .shrimpSquid],
        "blue_catfish": [.fishBait, .worms, .shrimpSquid],
        "flathead_catfish": [.fishBait, .worms, .artificialLures],

        // Salmonids (anadromous / Pacific)
        "atlantic_salmon": [.flies, .artificialLures, .fishBait],
        "chinook_salmon": [.artificialLures, .fishBait, .flies],
        "coho_salmon": [.artificialLures, .flies, .fishBait],
        "sockeye_salmon": [.flies, .artificialLures, .fishBait],

        // Salt & estuary
        "european_sea_bass": [.artificialLures, .fishBait, .shrimpSquid],
        "striped_bass": [.artificialLures, .fishBait, .shrimpSquid],
        "atlantic_mackerel": [.artificialLures, .fishBait, .flies],
        "atlantic_cod": [.fishBait, .worms, .artificialLures],
        "pollack": [.artificialLures, .fishBait, .worms],
        "red_drum": [.shrimpSquid, .artificialLures, .fishBait],
        "spotted_seatrout": [.artificialLures, .shrimpSquid, .fishBait],
        "summer_flounder": [.shrimpSquid, .fishBait, .artificialLures],
        "european_flounder": [.worms, .shrimpSquid, .fishBait],
        "gilthead_seabream": [.shrimpSquid, .worms, .breadDough],
        "black_sea_bass": [.shrimpSquid, .fishBait, .artificialLures],
        "haddock": [.fishBait, .worms, .shrimpSquid],

        // Cephalopods
        "common_octopus": [.fishBait, .shrimpSquid, .artificialLures],
        "european_squid": [.artificialLures, .fishBait, .shrimpSquid],
        "common_cuttlefish": [.artificialLures, .fishBait, .shrimpSquid],

        // Crabs / shrimp / lobster / crayfish (trap & baited gear)
        "blue_crab": [.fishBait, .shrimpSquid, .other],
        "dungeness_crab": [.fishBait, .shrimpSquid, .other],
        "brown_crab": [.fishBait, .shrimpSquid, .other],
        "red_rock_crab": [.fishBait, .shrimpSquid, .other],
        "european_green_crab": [.fishBait, .shrimpSquid, .other],
        "common_prawn": [.fishBait, .shrimpSquid, .other],
        "spot_prawn": [.fishBait, .shrimpSquid, .other],
        "northern_brown_shrimp": [.fishBait, .shrimpSquid, .other],
        "american_lobster": [.fishBait, .shrimpSquid, .other],
        "european_lobster": [.fishBait, .shrimpSquid, .other],
        "red_swamp_crayfish": [.fishBait, .worms, .other],
        "signal_crayfish": [.fishBait, .worms, .other],

        // Shellfish — typically harvested; keep generic app baits for trap/collect context
        "blue_mussel": [.other],
        "pacific_oyster": [.other],
        "hard_clam": [.other],
        "atlantic_jackknife_clam": [.other],
        "great_scallop": [.other],
    ]
}
