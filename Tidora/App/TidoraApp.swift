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
    @UIApplicationDelegateAdaptor(TidoraAppDelegate.self) private var appDelegate
    private let modelContainer: ModelContainer
    @State private var composition: AppComposition
    @Environment(\.scenePhase) private var scenePhase

    init() {
        KingfisherImageCacheBootstrap.configure()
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
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        // Backup trigger for ATT → Push (AppDelegate also starts this).
                        LaunchPermissionSequencer.shared.startOnAppBecameActive()
                        composition.handleSceneBecameActive()
                    }
                }
        }
        .modelContainer(modelContainer)
    }
}
