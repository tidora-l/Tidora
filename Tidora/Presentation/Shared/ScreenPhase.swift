import Foundation

enum ScreenPhase<Value: Equatable>: Equatable {
    case idle
    case loading
    case ready(Value)
    case empty
    case failed(String)
    case refreshing(Value)
}
