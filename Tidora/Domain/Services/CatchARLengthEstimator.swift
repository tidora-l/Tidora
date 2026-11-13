import ARKit
import CoreVideo
import UIKit
import Vision

enum CatchARLengthEstimator {
    static var supportsSceneDepth: Bool {
        ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
    }

    /// Estimates fish length in centimeters from an AR frame using scene depth + Vision saliency.
    static func estimateLengthCm(from frame: ARFrame) -> Double? {
        guard let depthMap = frame.sceneDepth?.depthMap else { return nil }
        let subject = subjectBoundingBox(pixelBuffer: frame.capturedImage)

        let depthWidth = CVPixelBufferGetWidth(depthMap)
        let depthHeight = CVPixelBufferGetHeight(depthMap)
        guard depthWidth > 0, depthHeight > 0 else { return nil }

        let midY = subject.midY
        let left = CGPoint(x: subject.minX + subject.width * 0.08, y: midY)
        let right = CGPoint(x: subject.maxX - subject.width * 0.08, y: midY)

        guard let leftDepth = sampleDepthMeters(depthMap, normalizedPoint: left),
              let rightDepth = sampleDepthMeters(depthMap, normalizedPoint: right),
              leftDepth > 0.08, rightDepth > 0.08,
              abs(leftDepth - rightDepth) < 0.45 else {
            return nil
        }

        let intrinsics = frame.camera.intrinsics
        let imageWidth = CVPixelBufferGetWidth(frame.capturedImage)
        let imageHeight = CVPixelBufferGetHeight(frame.capturedImage)
        guard imageWidth > 0, imageHeight > 0 else { return nil }

        let left3D = unproject(
            normalized: left,
            depth: leftDepth,
            intrinsics: intrinsics,
            imageWidth: imageWidth,
            imageHeight: imageHeight
        )
        let right3D = unproject(
            normalized: right,
            depth: rightDepth,
            intrinsics: intrinsics,
            imageWidth: imageWidth,
            imageHeight: imageHeight
        )

        let delta = left3D - right3D
        let meters = sqrt(delta.x * delta.x + delta.y * delta.y + delta.z * delta.z)
        let cm = Double(meters * 100)

        guard cm >= 5, cm <= 220 else { return nil }
        return cm
    }

    private static func subjectBoundingBox(pixelBuffer: CVPixelBuffer) -> CGRect {
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right, options: [:])
        let saliency = VNGenerateAttentionBasedSaliencyImageRequest()
        do {
            try handler.perform([saliency])
            if let observation = saliency.results?.first as? VNSaliencyImageObservation,
               let objects = observation.salientObjects,
               let best = objects.max(by: { $0.confidence < $1.confidence }) {
                return best.boundingBox
            }
        } catch {
            // Fall through to default band.
        }
        return CGRect(x: 0.12, y: 0.32, width: 0.76, height: 0.36)
    }

    private static func sampleDepthMeters(
        _ depthMap: CVPixelBuffer,
        normalizedPoint: CGPoint
    ) -> Float? {
        let width = CVPixelBufferGetWidth(depthMap)
        let height = CVPixelBufferGetHeight(depthMap)
        let x = min(max(Int(normalizedPoint.x * CGFloat(width)), 0), width - 1)
        let y = min(max(Int((1 - normalizedPoint.y) * CGFloat(height)), 0), height - 1)

        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }

        guard let base = CVPixelBufferGetBaseAddress(depthMap) else { return nil }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(depthMap)
        let rowPtr = base.advanced(by: y * bytesPerRow)
        let value = rowPtr.assumingMemoryBound(to: Float32.self)[x]
        guard value.isFinite, value > 0 else { return nil }
        return value
    }

    private static func unproject(
        normalized: CGPoint,
        depth: Float,
        intrinsics: simd_float3x3,
        imageWidth: Int,
        imageHeight: Int
    ) -> SIMD3<Float> {
        let fx = intrinsics[0, 0]
        let fy = intrinsics[1, 1]
        let cx = intrinsics[2, 0]
        let cy = intrinsics[2, 1]
        let px = Float(normalized.x) * Float(imageWidth)
        let py = Float(1 - normalized.y) * Float(imageHeight)
        let x = (px - cx) * depth / fx
        let y = (py - cy) * depth / fy
        return SIMD3<Float>(x, y, depth)
    }
}
