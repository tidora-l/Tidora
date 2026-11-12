import Foundation

enum FishHabitatGroup: String, CaseIterable, Identifiable {
    case freshwater
    case pacificSalmon
    case saltwater
    case otherCatches

    var id: String { rawValue }

    var title: String {
        switch self {
        case .freshwater: return "Freshwater"
        case .pacificSalmon: return "Pacific Salmon"
        case .saltwater: return "Salt & Estuary"
        case .otherCatches: return "Other Catches"
        }
    }
}

enum CatchIconKind: String, Equatable {
    case fish
    case octopus
    case crab
    case shrimp
    case lobster
    case shell
}

struct FishSpecies: Identifiable, Equatable, Hashable {
    let id: String
    let catalogNumber: Int
    let name: String
    let group: FishHabitatGroup
    let iconKind: CatchIconKind
    /// Asset catalog imageset name (must match Assets.xcassets exactly).
    let assetName: String

    var isOtherCatch: Bool { group == .otherCatches }
    var prefersCountOverLength: Bool { isOtherCatch }

    init(
        id: String,
        catalogNumber: Int,
        name: String,
        group: FishHabitatGroup,
        iconKind: CatchIconKind = .fish,
        assetName: String
    ) {
        self.id = id
        self.catalogNumber = catalogNumber
        self.name = name
        self.group = group
        self.iconKind = iconKind
        self.assetName = assetName
    }
}

enum FishSpeciesCatalog {
    static let otherSpeciesID = "other"
    static let unknownIllustrationAsset = "0_Unknown_Fish_512"

    static let all: [FishSpecies] = [
        // 1–14 Freshwater
        .item(1, "largemouth_bass", "Largemouth Bass", .freshwater, asset: "01_Largemouth_Bass"),
        .item(2, "smallmouth_bass", "Smallmouth Bass", .freshwater, asset: "02_Smallmouth_Bass"),
        .item(3, "rainbow_trout", "Rainbow Trout", .freshwater, asset: "03_Rainbow_Trout"),
        .item(4, "brown_trout", "Brown Trout", .freshwater, asset: "04_Brown_Trout"),
        .item(5, "northern_pike", "Northern Pike", .freshwater, asset: "05_Northern_Pike"),
        .item(6, "common_carp", "Common Carp", .freshwater, asset: "06_Common_Carp"),
        .item(7, "european_perch", "European Perch", .freshwater, asset: "07_European_Perch"),
        .item(8, "yellow_perch", "Yellow Perch", .freshwater, asset: "08_Yellow_Perch"),
        .item(9, "walleye", "Walleye", .freshwater, asset: "09_Walleye"),
        .item(10, "bluegill", "Bluegill", .freshwater, asset: "10_Bluegill"),
        .item(11, "black_crappie", "Black Crappie", .freshwater, asset: "11_Black Crappie"),
        .item(12, "channel_catfish", "Channel Catfish", .freshwater, asset: "12_Channel Catfish"),
        .item(13, "roach", "Roach", .freshwater, asset: "13_Roach"),
        .item(14, "common_bream", "Common Bream", .freshwater, asset: "14_Common Bream"),

        // 15–20 Salt & estuary
        .item(15, "atlantic_salmon", "Atlantic Salmon", .saltwater, asset: "15_Atlantic Salmon"),
        .item(16, "european_sea_bass", "European Sea Bass", .saltwater, asset: "16_European_Sea_Bass"),
        .item(17, "striped_bass", "Striped Bass", .saltwater, asset: "17_Striped_Bass"),
        .item(18, "atlantic_mackerel", "Atlantic Mackerel", .saltwater, asset: "18_Atlantic_Mackerel"),
        .item(19, "atlantic_cod", "Atlantic Cod", .saltwater, asset: "19_Atlantic_Cod"),
        .item(20, "pollack", "Pollack", .saltwater, asset: "20_Pollack"),

        // 21–30 Freshwater
        .item(21, "brook_trout", "Brook Trout", .freshwater, asset: "21_Brook_Trout"),
        .item(22, "lake_trout", "Lake Trout", .freshwater, asset: "22_Lake_Trout"),
        .item(23, "white_crappie", "White Crappie", .freshwater, asset: "23_White_Crappie"),
        .item(24, "blue_catfish", "Blue Catfish", .freshwater, asset: "24_Blue_Catfish"),
        .item(25, "flathead_catfish", "Flathead Catfish", .freshwater, asset: "25_Flathead_Catfish"),
        .item(26, "muskellunge", "Muskellunge", .freshwater, asset: "26_Muskellunge"),
        .item(27, "chain_pickerel", "Chain Pickerel", .freshwater, asset: "27_Chain_Pickerel"),
        .item(28, "zander", "Zander", .freshwater, asset: "28_Zander"),
        .item(29, "tench", "Tench", .freshwater, asset: "29_Tench"),
        .item(30, "european_grayling", "European Grayling", .freshwater, asset: "30_European_Grayling"),

        // 31–33 Pacific salmon
        .item(31, "chinook_salmon", "Chinook Salmon", .pacificSalmon, asset: "31_Chinook_Salmon"),
        .item(32, "coho_salmon", "Coho Salmon", .pacificSalmon, asset: "32_Coho_Salmon"),
        .item(33, "sockeye_salmon", "Sockeye Salmon", .pacificSalmon, asset: "33_Sockeye_Salmon"),

        // 34–40 Salt & estuary
        .item(34, "red_drum", "Red Drum", .saltwater, asset: "34_Red_Drum"),
        .item(35, "spotted_seatrout", "Spotted Seatrout", .saltwater, asset: "35_Spotted_Seatrout"),
        .item(36, "summer_flounder", "Summer Flounder", .saltwater, asset: "36_Summer_Flounder"),
        .item(37, "european_flounder", "European Flounder", .saltwater, asset: "37_European_Flounder"),
        .item(38, "gilthead_seabream", "Gilthead Seabream", .saltwater, asset: "38_Gilthead_Seabream"),
        .item(39, "black_sea_bass", "Black Sea Bass", .saltwater, asset: "39_Black_Sea_Bass"),
        .item(40, "haddock", "Haddock", .saltwater, asset: "40_Haddock"),

        // 41–43 Cephalopods
        .item(41, "common_octopus", "Common Octopus", .otherCatches, icon: .octopus, asset: "41_Common_Octopus"),
        .item(42, "european_squid", "European Squid", .otherCatches, icon: .octopus, asset: "42_European_Squid"),
        .item(43, "common_cuttlefish", "Common Cuttlefish", .otherCatches, icon: .octopus, asset: "43_Common_Cuttlefish"),

        // 44–48 Crabs
        .item(44, "blue_crab", "Blue Crab", .otherCatches, icon: .crab, asset: "44_Blue_Crab"),
        .item(45, "dungeness_crab", "Dungeness Crab", .otherCatches, icon: .crab, asset: "45_Dungeness_Crab"),
        .item(46, "brown_crab", "Brown Crab", .otherCatches, icon: .crab, asset: "46_Brown_Crab"),
        .item(47, "red_rock_crab", "Red Rock Crab", .otherCatches, icon: .crab, asset: "47_Red_Rock_Crab"),
        .item(48, "european_green_crab", "European Green Crab", .otherCatches, icon: .crab, asset: "48_European_Green_Crab"),

        // 49–55 Shrimp / lobster / crayfish
        .item(49, "common_prawn", "Common Prawn", .otherCatches, icon: .shrimp, asset: "49_Common_Prawn"),
        .item(50, "spot_prawn", "Spot Prawn", .otherCatches, icon: .shrimp, asset: "50_Spot_Prawn"),
        .item(51, "northern_brown_shrimp", "Northern Brown Shrimp", .otherCatches, icon: .shrimp, asset: "51_Northern_Brown_Shrimp"),
        .item(52, "american_lobster", "American Lobster", .otherCatches, icon: .lobster, asset: "52_American_Lobster"),
        .item(53, "european_lobster", "European Lobster", .otherCatches, icon: .lobster, asset: "53_European_Lobster"),
        .item(54, "red_swamp_crayfish", "Red Swamp Crayfish", .otherCatches, icon: .lobster, asset: "54_Red_Swamp_Crayfish"),
        .item(55, "signal_crayfish", "Signal Crayfish", .otherCatches, icon: .lobster, asset: "55_Signal_Crayfish"),

        // 56–60 Shellfish
        .item(56, "blue_mussel", "Blue Mussel", .otherCatches, icon: .shell, asset: "56_Blue_Mussel"),
        .item(57, "pacific_oyster", "Pacific Oyster", .otherCatches, icon: .shell, asset: "57_Pacific_Oyster"),
        .item(58, "hard_clam", "Hard Clam", .otherCatches, icon: .shell, asset: "58_Hard_Clam"),
        .item(59, "atlantic_jackknife_clam", "Atlantic Jackknife Clam", .otherCatches, icon: .shell, asset: "59_Atlantic_Jackknife_Clam"),
        .item(60, "great_scallop", "Great Scallop", .otherCatches, icon: .shell, asset: "60_Great_Scallop")
    ]

    static func species(id: String?) -> FishSpecies? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }

    static func assetName(forSpeciesID id: String?) -> String? {
        species(id: id)?.assetName
    }

    /// Illustration for a logged catch: catalog art, or 0_Unknown_Fish_512 for unknown/other.
    static func illustrationAssetName(for entry: CatchEntry) -> String {
        if entry.isUnknownSpecies { return unknownIllustrationAsset }
        if entry.speciesID == otherSpeciesID { return unknownIllustrationAsset }
        if let asset = species(id: entry.speciesID)?.assetName {
            return asset
        }
        return unknownIllustrationAsset
    }

    static func illustrationAssetName(
        speciesID: String?,
        isUnknown: Bool,
        isOther: Bool
    ) -> String? {
        if isUnknown || isOther || speciesID == otherSpeciesID {
            return unknownIllustrationAsset
        }
        return species(id: speciesID)?.assetName
    }

    static func grouped() -> [(group: FishHabitatGroup, species: [FishSpecies])] {
        FishHabitatGroup.allCases.compactMap { group in
            let species = all.filter { $0.group == group }
            guard !species.isEmpty else { return nil }
            return (group, species)
        }
    }
}

private extension FishSpecies {
    static func item(
        _ number: Int,
        _ id: String,
        _ name: String,
        _ group: FishHabitatGroup,
        icon: CatchIconKind = .fish,
        asset: String
    ) -> FishSpecies {
        FishSpecies(
            id: id,
            catalogNumber: number,
            name: name,
            group: group,
            iconKind: icon,
            assetName: asset
        )
    }
}
