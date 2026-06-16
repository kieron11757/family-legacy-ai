//
//  Family_Legacy_AIApp.swift
//  Family Legacy AI
//
//  Created by Kieron Johnson on 6/4/26.
//

import SwiftUI
#if canImport(AppIntents)
import AppIntents
#endif
#if canImport(FirebaseCore)
import FirebaseCore
#endif

@main
struct Family_Legacy_AIApp: App {
    init() {
        #if canImport(FirebaseCore)
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
