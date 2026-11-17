import Foundation

/// Short encyclopedia blurbs for atlas species cards.
enum FishSpeciesBlurbs {
    static func text(forSpeciesID id: String?) -> String {
        guard let id, let text = catalog[id] else {
            return fallback
        }
        return text
    }

    static func text(for stat: InsightsSpeciesStat) -> String {
        if let id = stat.speciesID, catalog[id] != nil {
            return text(forSpeciesID: id)
        }
        return fallback
    }

    private static let fallback =
        "A catch logged outside the main catalog. Keep notes and photos to build your personal record."

    private static let catalog: [String: String] = [
        "largemouth_bass": "A thick-bodied freshwater predator famous for explosive strikes near cover and weed lines.",
        "smallmouth_bass": "A hard-fighting bronze bass that thrives in clear rivers and rocky lakes.",
        "rainbow_trout": "A colorful cold-water favorite with a pink lateral band, common in streams and stocked lakes.",
        "brown_trout": "Prefers clear, oxygen-rich cold water streams. Active at dawn and dusk, often ambushing prey near rock crevices, fallen logs, and slow-current edges.",
        "northern_pike": "A long ambush hunter with sharp teeth, often waiting in weeds for an easy meal.",
        "common_carp": "A powerful bottom feeder known for long runs and careful bait presentations.",
        "european_perch": "A striped freshwater panfish with a spiny dorsal fin and bold vertical bars.",
        "yellow_perch": "A schooling panfish with golden flanks, popular for ice fishing and light tackle.",
        "walleye": "A glassy-eyed night feeder that prefers deeper structure and low-light periods.",
        "bluegill": "A small, sun-loving panfish with a dark ear flap and eager appetite for tiny baits.",
        "black_crappie": "A speckled panfish that schools around brush, docks, and mid-depth structure.",
        "channel_catfish": "A whiskered scavenger with a deeply forked tail, active on scent trails and cut bait.",
        "roach": "A silver freshwater cyprinid often found in shoals along quiet river margins.",
        "common_bream": "A deep-bodied bottom feeder that gathers over soft lake and river bottoms.",
        "atlantic_salmon": "An iconic migratory salmon that returns from the sea to spawn in natal rivers.",
        "european_sea_bass": "A sleek coastal predator hunting along beaches, estuaries, and rocky shores.",
        "striped_bass": "A strong migratory bass known for surface blitzes and powerful open-water fights.",
        "atlantic_mackerel": "A fast schooling fish with wavy blue bars, often taken nearshore in summer.",
        "atlantic_cod": "A classic cold-sea bottom fish with a chin barbel and firm white flesh.",
        "pollack": "A lively gadoid that holds around wrecks and reefs, eager on soft plastics and jigs.",
        "brook_trout": "A native char with worm-like markings and red spots, thriving in cold clean water.",
        "lake_trout": "A deep-water char of northern lakes, often found over rocky structure and drop-offs.",
        "white_crappie": "A light-barred panfish that schools tightly and responds well to small jigs.",
        "blue_catfish": "A large-river catfish with a bluish back and forked tail, capable of trophy size.",
        "flathead_catfish": "A broad-headed night hunter that prefers live bait near heavy cover.",
        "muskellunge": "A rare apex freshwater predator, long and elusive, celebrated as a trophy catch.",
        "chain_pickerel": "A chain-marked pike relative that ambushes prey in weedy shallows.",
        "zander": "A sleek European predator with walleye-like eyes, active at dusk over soft bottoms.",
        "tench": "A bronze, olive cyprinid of still waters, noted for its rounded fins and mucus coat.",
        "european_grayling": "A graceful salmonid with a tall dorsal sail, found in clear cool streams.",
        "chinook_salmon": "The largest Pacific salmon, prized for power and rich runs into big rivers.",
        "coho_salmon": "A bright, acrobatic Pacific salmon that fights hard in coastal rivers.",
        "sockeye_salmon": "A brilliantly colored Pacific salmon known for long migrations and lake rearing.",
        "red_drum": "A coppery coastal drum with a dark tail spot, popular along southern shorelines.",
        "spotted_seatrout": "A speckled estuary hunter that feeds over grass flats and tidal creeks.",
        "summer_flounder": "A left-eyed flatfish that lies camouflaged on sandy bottoms waiting to strike.",
        "european_flounder": "A wide flatfish of estuaries and shallow coasts, often taken on light bait.",
        "gilthead_seabream": "A golden-browed Mediterranean bream that feeds over sand and rocky bottoms.",
        "black_sea_bass": "A reef-loving bass with a stout body, common around structure and wrecks.",
        "haddock": "A North Atlantic bottom fish marked by a dark lateral blotch above the pectoral fin.",
        "common_octopus": "A clever eight-armed hunter that hides in dens among rocks and rubble.",
        "european_squid": "A fast open-water cephalopod drawn to lights and jigging lures at night.",
        "common_cuttlefish": "A color-changing cephalopod with a broad body, often found over soft seabeds.",
        "blue_crab": "A swimming crab with bright blue claws, abundant in warm coastal estuaries.",
        "dungeness_crab": "A meaty Pacific crab of sandy bottoms, valued for its sweet white flesh.",
        "brown_crab": "A heavy-clawed European crab that shelters among rocky coastal habitat.",
        "red_rock_crab": "A sturdy rock crab with reddish shell tones, common on Pacific shores.",
        "european_green_crab": "A hardy invasive shore crab that thrives in tidal flats and harbors.",
        "common_prawn": "A translucent coastal prawn often netted or trapped in shallow inshore waters.",
        "spot_prawn": "A large sweet prawn of cold Pacific depths, marked with white spots.",
        "northern_brown_shrimp": "A small brown shrimp of northern coasts, active over sandy shallows.",
        "american_lobster": "A large clawed lobster of cold Atlantic bottoms, famous for its crushing claw.",
        "european_lobster": "A blue-tinged clawed lobster that hides in rocky crevices by day.",
        "red_swamp_crayfish": "A bright red freshwater crayfish that burrows in warm ponds and ditches.",
        "signal_crayfish": "A robust crayfish with white claw patches, widespread in European waters.",
        "blue_mussel": "A dark-shelled filter feeder that clusters on rocks, piers, and tidal shores.",
        "pacific_oyster": "A cupped oyster farmed and foraged along temperate Pacific coasts.",
        "hard_clam": "A thick-shelled clam of sandy bays, also known as the quahog.",
        "atlantic_jackknife_clam": "A long razor-shaped clam that digs quickly into wet sand.",
        "great_scallop": "A fan-shaped bivalve that can swim short bursts by clapping its shells."
    ]
}
