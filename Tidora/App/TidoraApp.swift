//
//  TidoraApp.swift
//  Tidora
//
//  Created by Yueyang on 2026/11/9.
//

import SwiftData
import SwiftUI

@main
struct TidoraApp: App {
    private let modelContainer: ModelContainer
    @State private var composition: AppComposition

    init() {
        let container: ModelContainer
        do {
            container = try ModelContainer(for: WeatherSnapshotRecord.self)
        } catch {
            fatalError("Failed to create SwiftData container: \(error)")
        }
        modelContainer = container
        _composition = State(initialValue: AppComposition(modelContext: container.mainContext))
    }

    var body: some Scene {
        WindowGroup {
            RootShellView(composition: composition)
        }
        .modelContainer(modelContainer)
    }
}
