//
//  ContentView.swift
//  MapWorks
//
//  Created by Cedric Ziel on 23.06.25.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    
    var body: some View {
        ProjectListView()
            .onAppear {
                performDataMigration()
            }
    }
    
    private func performDataMigration() {
        // Migrate projects that don't have any maps to have a default map
        do {
            let projects = try modelContext.fetch(FetchDescriptor<Project>())
            
            for project in projects {
                if project.maps.isEmpty {
                    let defaultMap = MapLayer(name: "Main Map", description: "Default map for \(project.name)", isDefault: true)
                    defaultMap.project = project
                    modelContext.insert(defaultMap)
                    
                    // Migrate existing POIs to the default map
                    for poi in project.pois where poi.map == nil {
                        poi.map = defaultMap
                    }
                    
                    print("Created default map for project: \(project.name)")
                }
            }
            
            try modelContext.save()
        } catch {
            print("Migration failed: \(error)")
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Project.self, POI.self, Photo.self, Annotation.self, MapLayer.self], inMemory: true)
}
