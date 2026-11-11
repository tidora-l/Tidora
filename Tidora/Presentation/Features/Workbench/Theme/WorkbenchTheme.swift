import SwiftUI

enum WorkbenchTheme {
    static let pageBackground = Color(red: 0xF3 / 255, green: 0xF4 / 255, blue: 0xEF / 255)
    static let ink = Color(red: 0x14 / 255, green: 0x2A / 255, blue: 0x33 / 255)
    static let deepSea = Color(red: 0x10 / 255, green: 0x2C / 255, blue: 0x38 / 255)
    static let mint = Color(red: 0x45 / 255, green: 0xD6 / 255, blue: 0xBC / 255)
    static let secondary = Color(red: 0x71 / 255, green: 0x80 / 255, blue: 0x87 / 255)
    static let amber = Color(red: 0xE9 / 255, green: 0xB7 / 255, blue: 0x6B / 255)
    static let surface = Color.white
    static let hairline = Color(red: 0x14 / 255, green: 0x2A / 255, blue: 0x33 / 255).opacity(0.08)

    static let heroCorner: CGFloat = 28
    static let cardCorner: CGFloat = 18
}

struct WorkbenchMonoText: View {
    let text: String
    var size: CGFloat = 52
    var weight: Font.Weight = .semibold
    var color: Color = .white

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: weight, design: .monospaced))
            .foregroundStyle(color)
            .minimumScaleFactor(0.6)
            .lineLimit(1)
    }
}

struct ActiveTimeDisplay: View {
    let seconds: TimeInterval
    var color: Color = .white

    var body: some View {
        let parts = Self.parts(from: seconds)
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(parts.hours)
                .font(.system(size: 48, weight: .semibold, design: .monospaced))
                .foregroundStyle(color.opacity(0.78))
            Text(":")
                .font(.system(size: 42, weight: .medium, design: .monospaced))
                .foregroundStyle(color.opacity(0.45))
            Text(parts.minutes)
                .font(.system(size: 52, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
            Text(":")
                .font(.system(size: 42, weight: .medium, design: .monospaced))
                .foregroundStyle(color.opacity(0.45))
            Text(parts.secs)
                .font(.system(size: 44, weight: .medium, design: .monospaced))
                .foregroundStyle(color.opacity(0.72))
        }
        .minimumScaleFactor(0.55)
        .lineLimit(1)
    }

    private static func parts(from seconds: TimeInterval) -> (hours: String, minutes: String, secs: String) {
        let total = max(0, Int(seconds.rounded()))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return (
            String(format: "%02d", h),
            String(format: "%02d", m),
            String(format: "%02d", s)
        )
    }
}

struct HeroTickMarks: View {
    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                let count = 18
                for index in 0..<count {
                    let x = size.width * 0.08 + CGFloat(index) * (size.width * 0.84 / CGFloat(count - 1))
                    let tall = index % 3 == 0
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: size.height - (tall ? 10 : 6)))
                    path.addLine(to: CGPoint(x: x, y: size.height - 2))
                    context.stroke(path, with: .color(.white.opacity(tall ? 0.18 : 0.08)), lineWidth: 1)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .allowsHitTesting(false)
        }
    }
}
