import SwiftUI

struct WaterTextureOverlay: View {
    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                let origin = CGPoint(x: size.width * 0.55, y: size.height * 0.52)
                for index in 0..<6 {
                    var path = Path()
                    let radius = CGFloat(28 + index * 18)
                    path.addEllipse(
                        in: CGRect(
                            x: origin.x - radius,
                            y: origin.y - radius * 0.45,
                            width: radius * 2,
                            height: radius * 0.9
                        )
                    )
                    context.stroke(
                        path,
                        with: .color(.white.opacity(0.045 + Double(index) * 0.008)),
                        lineWidth: 1
                    )
                }

                for index in 0..<4 {
                    var wave = Path()
                    let y = size.height * 0.62 + CGFloat(index) * 10
                    wave.move(to: CGPoint(x: size.width * 0.48, y: y))
                    wave.addCurve(
                        to: CGPoint(x: size.width + 8, y: y - 4),
                        control1: CGPoint(x: size.width * 0.68, y: y + 8),
                        control2: CGPoint(x: size.width * 0.86, y: y - 10)
                    )
                    context.stroke(wave, with: .color(.white.opacity(0.05)), lineWidth: 1)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .allowsHitTesting(false)
        }
    }
}
