import CoreGraphics
import UIKit
import Vision

struct CatchPhotoAnalysisResult: Equatable {
    var speciesID: String?
    var speciesName: String?
    var speciesConfidence: Double
    var lengthCm: Double?
    var lengthConfidence: Double
    var summary: String

    var hasSuggestion: Bool {
        speciesID != nil || lengthCm != nil
    }
}

enum CatchPhotoVisionAnalyzer {
    private static var featurePrintCache: [String: VNFeaturePrintObservation] = [:]
    private static let cacheLock = NSLock()

    static func analyze(
        image: UIImage,
        measuredLengthCm: Double? = nil
    ) async -> CatchPhotoAnalysisResult {
        // Keep analysis on the main actor (project default isolation) so UIImage/Vision
        // asset access stays isolation-safe under SWIFT_DEFAULT_ACTOR_ISOLATION=MainActor.
        analyzeSync(image: image, measuredLengthCm: measuredLengthCm)
    }

    private static func analyzeSync(
        image: UIImage,
        measuredLengthCm: Double?
    ) -> CatchPhotoAnalysisResult {
        guard let cgImage = image.cgImage else {
            return CatchPhotoAnalysisResult(
                speciesID: nil,
                speciesName: nil,
                speciesConfidence: 0,
                lengthCm: measuredLengthCm,
                lengthConfidence: measuredLengthCm == nil ? 0 : 0.55,
                summary: "Could not analyze this photo."
            )
        }

        let orientation = cgImagePropertyOrientation(from: image.imageOrientation)
        let speciesMatch = matchSpecies(cgImage: cgImage, orientation: orientation)
        let length = measuredLengthCm

        var parts: [String] = []
        if let name = speciesMatch?.name {
            parts.append(name)
        }
        if let length {
            parts.append(String(format: "%.0f cm", length))
        }

        let summary: String
        if parts.isEmpty {
            summary = "No clear match yet. You can choose species and length manually."
        } else {
            summary = "Suggested from photo · " + parts.joined(separator: " · ")
        }

        return CatchPhotoAnalysisResult(
            speciesID: speciesMatch?.id,
            speciesName: speciesMatch?.name,
            speciesConfidence: speciesMatch?.confidence ?? 0,
            lengthCm: length,
            lengthConfidence: length == nil ? 0 : 0.7,
            summary: summary
        )
    }

    private static func matchSpecies(
        cgImage: CGImage,
        orientation: CGImagePropertyOrientation
    ) -> (id: String, name: String, confidence: Double)? {
        let classifications = classify(cgImage: cgImage, orientation: orientation)
        let queryPrint = featurePrint(cgImage: cgImage, orientation: orientation)

        var bestID: String?
        var bestName: String?
        var bestScore: Double = 0

        for species in FishSpeciesCatalog.all {
            var score: Double = 0

            if let queryPrint {
                let catalogPrint = cachedFeaturePrint(for: species)
                if let catalogPrint {
                    var distance: Float = 100
                    try? queryPrint.computeDistance(&distance, to: catalogPrint)
                    // Closer feature prints score higher.
                    score += Double(max(0, 28 - distance))
                }
            }

            score += classificationBoost(species: species, observations: classifications)

            if score > bestScore {
                bestScore = score
                bestID = species.id
                bestName = species.name
            }
        }

        // Require a modest score so weak guesses are not auto-applied.
        guard let bestID, let bestName, bestScore >= 8 else { return nil }
        let confidence = min(0.95, bestScore / 40)
        return (bestID, bestName, confidence)
    }

    private static func classificationBoost(
        species: FishSpecies,
        observations: [VNClassificationObservation]
    ) -> Double {
        let tokens = speciesTokens(species)
        var boost: Double = 0
        for observation in observations.prefix(12) {
            let identifier = observation.identifier.lowercased()
                .replacingOccurrences(of: "_", with: " ")
                .replacingOccurrences(of: "-", with: " ")
            for token in tokens where identifier.contains(token) {
                boost += Double(observation.confidence) * 22
            }
            for alias in aliases(for: species) where identifier.contains(alias) {
                boost += Double(observation.confidence) * 26
            }
        }
        return boost
    }

    private static func speciesTokens(_ species: FishSpecies) -> [String] {
        species.name.lowercased()
            .split(separator: " ")
            .map(String.init)
            .filter { $0.count > 2 && $0 != "the" && $0 != "and" }
    }

    private static func aliases(for species: FishSpecies) -> [String] {
        switch species.id {
        case "largemouth_bass", "smallmouth_bass", "striped_bass",
             "european_sea_bass", "black_sea_bass":
            return ["bass"]
        case "rainbow_trout", "brown_trout", "brook_trout", "lake_trout":
            return ["trout"]
        case "atlantic_salmon", "chinook_salmon", "coho_salmon", "sockeye_salmon":
            return ["salmon"]
        case "northern_pike", "chain_pickerel", "muskellunge":
            return ["pike", "pickerel", "muskie", "muskellunge"]
        case "channel_catfish", "blue_catfish", "flathead_catfish":
            return ["catfish"]
        case "black_crappie", "white_crappie":
            return ["crappie"]
        case "european_perch", "yellow_perch":
            return ["perch"]
        case "common_carp":
            return ["carp"]
        case "common_octopus", "european_squid", "common_cuttlefish":
            return ["octopus", "squid", "cuttlefish", "cephalopod"]
        case "blue_crab", "dungeness_crab", "brown_crab", "red_rock_crab", "european_green_crab":
            return ["crab"]
        case "common_prawn", "spot_prawn", "northern_brown_shrimp":
            return ["prawn", "shrimp"]
        case "american_lobster", "european_lobster", "red_swamp_crayfish", "signal_crayfish":
            return ["lobster", "crayfish", "crawfish"]
        case "blue_mussel", "pacific_oyster", "hard_clam", "atlantic_jackknife_clam", "great_scallop":
            return ["mussel", "oyster", "clam", "scallop", "shellfish"]
        default:
            return []
        }
    }

    private static func classify(
        cgImage: CGImage,
        orientation: CGImagePropertyOrientation
    ) -> [VNClassificationObservation] {
        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
        do {
            try handler.perform([request])
            return (request.results ?? []).sorted { $0.confidence > $1.confidence }
        } catch {
            return []
        }
    }

    private static func featurePrint(
        cgImage: CGImage,
        orientation: CGImagePropertyOrientation
    ) -> VNFeaturePrintObservation? {
        let request = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
        do {
            try handler.perform([request])
            return request.results?.first as? VNFeaturePrintObservation
        } catch {
            return nil
        }
    }

    private static func cachedFeaturePrint(for species: FishSpecies) -> VNFeaturePrintObservation? {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        if let cached = featurePrintCache[species.id] {
            return cached
        }
        guard let image = UIImage(named: species.assetName),
              let cgImage = image.cgImage,
              let print = featurePrint(cgImage: cgImage, orientation: .up) else {
            return nil
        }
        featurePrintCache[species.id] = print
        return print
    }

    private static func cgImagePropertyOrientation(
        from orientation: UIImage.Orientation
    ) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
