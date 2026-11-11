//
//  TidoraApp.swift
//  Tidora
//
//  Created by Yueyang on 2026/11/9.
//

import SwiftUI

@main
struct TidoraApp: App {
    @State private var composition = AppComposition()

    var body: some Scene {
        WindowGroup {
            RootShellView(composition: composition)
        }
    }
}
