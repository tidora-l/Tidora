//
//  PersonPresenceScanner.swift
//  Tidora
//
//  Swift port of KFLatticeFrameScan: scores a still image with body rectangles, a face box,
//  qualified pose joints backed by a person mask, then mask coverage.
//

import CoreVideo
import UIKit
import Vision

enum PersonPresenceScanner {
    static let defaultConfidence: Float = 0.40
    static let defaultCoverage: Float = 0.13

    private static let confidenceRange: ClosedRange<Float> = 0.05...0.95
    private static let coverageRange: ClosedRange<Float> = 0.01...0.50
    private static let jointSupport = 3
    private static let maskSupport: Float = 0.01
    private static let maskInk: UInt8 = 128

    private static let joints: [VNHumanBodyPoseObservation.JointName] = [
        .leftShoulder, .rightShoulder, .neck, .leftElbow, .rightElbow,
        .nose, .leftEar, .rightEar, .leftHip, .rightHip
    ]

    static func evaluate(path: String, confidence: Float, coverageCut: Float) -> [String: Any] {
        let local = path.hasPrefix("file://") ? String(path.dropFirst("file://".count)) : path
        guard !local.isEmpty, let image = UIImage(contentsOfFile: local), let bitmap = image.cgImage else {
            return packet(present: false, score: 0, tag: "none", note: "image unreadable")
        }

        let gate = min(max(confidence, confidenceRange.lowerBound), confidenceRange.upperBound)
        let cover = min(max(coverageCut, coverageRange.lowerBound), coverageRange.upperBound)
        let primary = orientation(for: image.imageOrientation)
        let passes: [CGImagePropertyOrientation] = primary == .up ? [.up] : [primary, .up]

        var latest: [String: Any] = [:]
        for facing in passes {
            latest = scan(bitmap, facing: facing, confidence: gate, coverageCut: cover)
            if latest["result"] as? Bool == true {
                return latest
            }
        }
        return latest
    }

    private static func scan(_ bitmap: CGImage, facing: CGImagePropertyOrientation, confidence: Float, coverageCut: Float) -> [String: Any] {
        let pose = VNDetectHumanBodyPoseRequest()
        let torso = VNDetectHumanRectanglesRequest()
        torso.upperBodyOnly = true
        let figure = VNDetectHumanRectanglesRequest()
        figure.upperBodyOnly = false
        let face = VNDetectFaceRectanglesRequest()

        let handler = VNImageRequestHandler(cgImage: bitmap, orientation: facing, options: [:])
        do {
            try handler.perform([pose, torso, figure, face])
        } catch {
            return packet(present: false, score: 0, tag: "none", note: "request failed")
        }

        let poseResults = pose.results ?? []
        let torsoResults = torso.results ?? []
        let figureResults = figure.results ?? []
        let faceResults = face.results ?? []

        let boxScore = peak(torsoResults + figureResults)
        let faceScore = peak(faceResults)
        let (jointScore, jointHits) = jointPeak(poseResults, floor: confidence)
        let fill = maskFill(bitmap, facing: facing)
        let fillValue = fill ?? 0

        let note = String(
            format: "pose %lu joints %d upper %lu full %lu face %lu coverage %@",
            poseResults.count, jointHits, torsoResults.count, figureResults.count, faceResults.count,
            fill.map { String(format: "%.3f", $0) } ?? "-"
        )

        if boxScore >= confidence {
            return packet(present: true, score: boxScore, tag: "body", note: note)
        }
        if faceScore >= confidence {
            return packet(present: true, score: faceScore, tag: "face", note: note)
        }
        if jointScore >= confidence && jointHits >= jointSupport && fillValue >= maskSupport {
            return packet(present: true, score: jointScore, tag: "shoulder", note: note)
        }
        if let fill, fill >= coverageCut {
            return packet(present: true, score: fill, tag: "segment", note: note)
        }
        return packet(present: false, score: jointScore, tag: "none", note: note)
    }

    static func packet(present: Bool, score: Float, tag: String, note: String) -> [String: Any] {
        ["result": present, "confidence": score, "reason": tag, "detail": note]
    }

    private static func peak(_ observations: [VNObservation]) -> Float {
        observations.reduce(0) { max($0, $1.confidence) }
    }

    private static func jointPeak(_ observations: [VNHumanBodyPoseObservation], floor: Float) -> (Float, Int) {
        var peak: Float = 0
        var hits = 0
        for observation in observations {
            guard let points = try? observation.recognizedPoints(.all), !points.isEmpty else { continue }
            var localHits = 0
            for name in joints {
                guard let point = points[name] else { continue }
                peak = max(peak, point.confidence)
                if point.confidence >= floor { localHits += 1 }
            }
            hits = max(hits, localHits)
        }
        return (peak, hits)
    }

    private static func maskFill(_ bitmap: CGImage, facing: CGImagePropertyOrientation) -> Float? {
        let request = VNGeneratePersonSegmentationRequest()
        request.qualityLevel = .accurate
        request.outputPixelFormat = kCVPixelFormatType_OneComponent8
        let handler = VNImageRequestHandler(cgImage: bitmap, orientation: facing, options: [:])
        guard (try? handler.perform([request])) != nil,
              let mask = request.results?.first?.pixelBuffer else {
            return nil
        }

        CVPixelBufferLockBaseAddress(mask, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(mask)?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let width = CVPixelBufferGetWidth(mask)
        let height = CVPixelBufferGetHeight(mask)
        let stride = CVPixelBufferGetBytesPerRow(mask)
        guard width > 0, height > 0 else { return nil }

        let step = max(1, min(width, height) / 96)
        var ink = 0
        var seen = 0
        for row in Swift.stride(from: 0, to: height, by: step) {
            let line = base + row * stride
            for column in Swift.stride(from: 0, to: width, by: step) {
                seen += 1
                if line[column] > maskInk { ink += 1 }
            }
        }
        return seen > 0 ? Float(ink) / Float(seen) : nil
    }

    private static func orientation(for orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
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
