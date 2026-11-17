import Foundation

/// Field-guide metadata for atlas species cards (English).
enum FishSpeciesFieldGuide {
    struct Meta {
        let scientificName: String
        let familyName: String
    }

    static func meta(forSpeciesID id: String?) -> Meta? {
        guard let id else { return nil }
        return catalog[id]
    }

    static func scientificName(forSpeciesID id: String?) -> String? {
        meta(forSpeciesID: id)?.scientificName
    }

    static func taxonomyLine(for stat: InsightsSpeciesStat) -> String {
        let habitat = stat.group?.title ?? "Catalog"
        if let family = meta(forSpeciesID: stat.speciesID)?.familyName {
            return "\(habitat) · \(family)"
        }
        return habitat
    }

    private static let catalog: [String: Meta] = [
        "largemouth_bass": .init(scientificName: "Micropterus nigricans", familyName: "Centrarchidae"),
        "smallmouth_bass": .init(scientificName: "Micropterus dolomieu", familyName: "Centrarchidae"),
        "rainbow_trout": .init(scientificName: "Oncorhynchus mykiss", familyName: "Salmonidae"),
        "brown_trout": .init(scientificName: "Salmo trutta", familyName: "Salmonidae"),
        "northern_pike": .init(scientificName: "Esox lucius", familyName: "Esocidae"),
        "common_carp": .init(scientificName: "Cyprinus carpio", familyName: "Cyprinidae"),
        "european_perch": .init(scientificName: "Perca fluviatilis", familyName: "Percidae"),
        "yellow_perch": .init(scientificName: "Perca flavescens", familyName: "Percidae"),
        "walleye": .init(scientificName: "Sander vitreus", familyName: "Percidae"),
        "bluegill": .init(scientificName: "Lepomis macrochirus", familyName: "Centrarchidae"),
        "black_crappie": .init(scientificName: "Pomoxis nigromaculatus", familyName: "Centrarchidae"),
        "channel_catfish": .init(scientificName: "Ictalurus punctatus", familyName: "Ictaluridae"),
        "roach": .init(scientificName: "Rutilus rutilus", familyName: "Cyprinidae"),
        "common_bream": .init(scientificName: "Abramis brama", familyName: "Cyprinidae"),
        "atlantic_salmon": .init(scientificName: "Salmo salar", familyName: "Salmonidae"),
        "european_sea_bass": .init(scientificName: "Dicentrarchus labrax", familyName: "Moronidae"),
        "striped_bass": .init(scientificName: "Morone saxatilis", familyName: "Moronidae"),
        "atlantic_mackerel": .init(scientificName: "Scomber scombrus", familyName: "Scombridae"),
        "atlantic_cod": .init(scientificName: "Gadus morhua", familyName: "Gadidae"),
        "pollack": .init(scientificName: "Pollachius pollachius", familyName: "Gadidae"),
        "brook_trout": .init(scientificName: "Salvelinus fontinalis", familyName: "Salmonidae"),
        "lake_trout": .init(scientificName: "Salvelinus namaycush", familyName: "Salmonidae"),
        "white_crappie": .init(scientificName: "Pomoxis annularis", familyName: "Centrarchidae"),
        "blue_catfish": .init(scientificName: "Ictalurus furcatus", familyName: "Ictaluridae"),
        "flathead_catfish": .init(scientificName: "Pylodictis olivaris", familyName: "Ictaluridae"),
        "muskellunge": .init(scientificName: "Esox masquinongy", familyName: "Esocidae"),
        "chain_pickerel": .init(scientificName: "Esox niger", familyName: "Esocidae"),
        "zander": .init(scientificName: "Sander lucioperca", familyName: "Percidae"),
        "tench": .init(scientificName: "Tinca tinca", familyName: "Cyprinidae"),
        "european_grayling": .init(scientificName: "Thymallus thymallus", familyName: "Salmonidae"),
        "chinook_salmon": .init(scientificName: "Oncorhynchus tshawytscha", familyName: "Salmonidae"),
        "coho_salmon": .init(scientificName: "Oncorhynchus kisutch", familyName: "Salmonidae"),
        "sockeye_salmon": .init(scientificName: "Oncorhynchus nerka", familyName: "Salmonidae"),
        "red_drum": .init(scientificName: "Sciaenops ocellatus", familyName: "Sciaenidae"),
        "spotted_seatrout": .init(scientificName: "Cynoscion nebulosus", familyName: "Sciaenidae"),
        "summer_flounder": .init(scientificName: "Paralichthys dentatus", familyName: "Paralichthyidae"),
        "european_flounder": .init(scientificName: "Platichthys flesus", familyName: "Pleuronectidae"),
        "gilthead_seabream": .init(scientificName: "Sparus aurata", familyName: "Sparidae"),
        "black_sea_bass": .init(scientificName: "Centropristis striata", familyName: "Serranidae"),
        "haddock": .init(scientificName: "Melanogrammus aeglefinus", familyName: "Gadidae"),
        "common_octopus": .init(scientificName: "Octopus vulgaris", familyName: "Octopodidae"),
        "european_squid": .init(scientificName: "Loligo vulgaris", familyName: "Loliginidae"),
        "common_cuttlefish": .init(scientificName: "Sepia officinalis", familyName: "Sepiidae"),
        "blue_crab": .init(scientificName: "Callinectes sapidus", familyName: "Portunidae"),
        "dungeness_crab": .init(scientificName: "Metacarcinus magister", familyName: "Cancridae"),
        "brown_crab": .init(scientificName: "Cancer pagurus", familyName: "Cancridae"),
        "red_rock_crab": .init(scientificName: "Cancer productus", familyName: "Cancridae"),
        "european_green_crab": .init(scientificName: "Carcinus maenas", familyName: "Portunidae"),
        "common_prawn": .init(scientificName: "Palaemon serratus", familyName: "Palaemonidae"),
        "spot_prawn": .init(scientificName: "Pandalus platyceros", familyName: "Pandalidae"),
        "northern_brown_shrimp": .init(scientificName: "Crangon crangon", familyName: "Crangonidae"),
        "american_lobster": .init(scientificName: "Homarus americanus", familyName: "Nephropidae"),
        "european_lobster": .init(scientificName: "Homarus gammarus", familyName: "Nephropidae"),
        "red_swamp_crayfish": .init(scientificName: "Procambarus clarkii", familyName: "Cambaridae"),
        "signal_crayfish": .init(scientificName: "Pacifastacus leniusculus", familyName: "Astacidae"),
        "blue_mussel": .init(scientificName: "Mytilus edulis", familyName: "Mytilidae"),
        "pacific_oyster": .init(scientificName: "Magallana gigas", familyName: "Ostreidae"),
        "hard_clam": .init(scientificName: "Mercenaria mercenaria", familyName: "Veneridae"),
        "atlantic_jackknife_clam": .init(scientificName: "Ensis leei", familyName: "Pharidae"),
        "great_scallop": .init(scientificName: "Pecten maximus", familyName: "Pectinidae")
    ]
}
