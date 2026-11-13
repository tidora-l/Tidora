import SwiftUI

struct FishingStartCountdownOverlay: View {
    var onFinished: () -> Void

    @State private var stepIndex = 0
    @State private var labelScale: CGFloat = 0.55
    @State private var labelOpacity: Double = 0
    @State private var runToken = UUID()

    private let steps = ["3", "2", "1", "GO"]

    var body: some View {
        ZStack {
            Color(red: 0.11, green: 0.12, blue: 0.16)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                HStack(spacing: 8) {
                    WorkbenchIcon(icon: .fishingPole, size: 18, color: .white.opacity(0.85))
                    Text("Tidora")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 22)
                .padding(.top, 10)

                Spacer(minLength: 0)

                Text(steps[min(stepIndex, steps.count - 1)])
                    .font(.system(size: stepIndex == steps.count - 1 ? 92 : 128, weight: .bold, design: .rounded))
                    .italic()
                    .foregroundStyle(WorkbenchTheme.mint)
                    .scaleEffect(labelScale)
                    .opacity(labelOpacity)
                    .shadow(color: WorkbenchTheme.mint.opacity(0.35), radius: 18, y: 4)

                Spacer(minLength: 0)
            }
        }
        .onAppear {
            StartCountdownSoundPlayer.prepareIfNeeded()
            startSequence()
        }
        .onDisappear {
            runToken = UUID()
        }
    }

    private func startSequence() {
        let token = UUID()
        runToken = token
        stepIndex = 0
        Task { @MainActor in
            for index in 0..<steps.count {
                guard runToken == token else { return }
                stepIndex = index
                labelScale = 0.55
                labelOpacity = 0
                playCue(for: index)
                withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) {
                    labelScale = 1.08
                    labelOpacity = 1
                }
                try? await Task.sleep(for: .milliseconds(420))
                guard runToken == token else { return }
                withAnimation(.easeIn(duration: 0.18)) {
                    labelScale = 1.28
                    labelOpacity = 0
                }
                try? await Task.sleep(for: .milliseconds(160))
            }
            guard runToken == token else { return }
            onFinished()
        }
    }

    private func playCue(for index: Int) {
        if index == steps.count - 1 {
            StartCountdownSoundPlayer.playGo()
        } else {
            StartCountdownSoundPlayer.playTick()
        }
    }
}
