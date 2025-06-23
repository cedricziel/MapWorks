//
//  PointForgeApp.swift
//  PointForge
//
//  Created by Cedric Ziel on 23.06.25.
//

import SwiftUI
import SwiftData

@main
struct PointForgeApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Project.self,
            POI.self,
            Photo.self,
            Annotation.self,
            MapLayer.self,
            MapSource.self,
            Group.self,
            User.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
