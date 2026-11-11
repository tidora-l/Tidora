import SwiftUI

extension View {
    func hiddenWhenLoading<Value: Equatable>(_ phase: ScreenPhase<Value>) -> some View {
        opacity({
            switch phase {
            case .loading, .idle:
                return 0.4
            default:
                return 1
            }
        }())
    }
}
