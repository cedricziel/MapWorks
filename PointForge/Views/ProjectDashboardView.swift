//
//  ProjectDashboardView.swift
//  MapWorks
//
//  Created by Cedric Ziel on 23.06.25.
//

import SwiftUI
import SwiftData

struct ProjectDashboardView: View {
    @Bindable var project: Project
    @Environment(\.modelContext) private var modelContext
    @State private var showingCreateMap = false
    @State private var selectedMap: MapLayer?
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Project Overview
                    ProjectOverviewSection(project: project)
                    
                    // Quick Stats
                    QuickStatsSection(project: project)
                    
                    // Maps Section
                    MapsSection(
                        project: project,
                        selectedMap: $selectedMap,
                        showingCreateMap: $showingCreateMap
                    )
                    
                    // Recent Activity
                    RecentActivitySection(project: project)
                    
                    // Quick Actions
                    QuickActionsSection(project: project)
                }
                .padding()
            }
            .navigationTitle(project.name)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("New Map", systemImage: "map") {
                            showingCreateMap = true
                        }
                        
                        Button("New POI", systemImage: "mappin.and.ellipse") {
                            // TODO: Navigate to add POI
                        }
                        
                        Button("Project Settings", systemImage: "gear") {
                            // TODO: Navigate to project settings
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingCreateMap) {
                CreateMapView(project: project)
            }
            .sheet(item: $selectedMap) { map in
                NavigationStack {
                    MapDetailView(map: map)
                }
            }
        }
    }
}

struct ProjectOverviewSection: View {
    let project: Project
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Overview")
                .font(.title2)
                .fontWeight(.semibold)
            
            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    if !project.projectDescription.isEmpty {
                        Text(project.projectDescription)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("No description")
                            .foregroundStyle(.tertiary)
                            .italic()
                    }
                    
                    HStack {
                        Label("Created", systemImage: "calendar")
                        Spacer()
                        Text(project.createdAt, style: .date)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    
                    HStack {
                        Label("Last Updated", systemImage: "clock")
                        Spacer()
                        Text(project.updatedAt, style: .relative)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct QuickStatsSection: View {
    let project: Project
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Statistics")
                .font(.title2)
                .fontWeight(.semibold)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 16) {
                StatCard(
                    title: "Maps",
                    value: "\(project.maps.count)",
                    icon: "map",
                    color: .blue
                )
                
                StatCard(
                    title: "POIs",
                    value: "\(project.pois.count)",
                    icon: "mappin.circle",
                    color: .red
                )
                
                StatCard(
                    title: "Photos",
                    value: "\(project.photos.count)",
                    icon: "photo",
                    color: .purple
                )
            }
        }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        GroupBox {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(color)
                
                Text(value)
                    .font(.title)
                    .fontWeight(.bold)
                
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct MapsSection: View {
    let project: Project
    @Binding var selectedMap: MapLayer?
    @Binding var showingCreateMap: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Maps")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Button("New Map") {
                    showingCreateMap = true
                }
                .buttonStyle(.bordered)
            }
            
            if project.maps.isEmpty {
                GroupBox {
                    VStack(spacing: 16) {
                        Image(systemName: "map")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        
                        Text("No maps yet")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        
                        Text("Create your first map to start adding POIs and organizing your data")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.center)
                        
                        Button("Create Map") {
                            showingCreateMap = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                }
            } else {
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    ForEach(project.maps) { map in
                        MapCard(map: map) {
                            selectedMap = map
                        }
                    }
                }
            }
        }
    }
}

struct MapCard: View {
    let map: MapLayer
    let onTap: () -> Void
    
    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(map.name)
                        .font(.headline)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    if map.isDefault {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                            .font(.caption)
                    }
                }
                
                if !map.mapDescription.isEmpty {
                    Text(map.mapDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                
                HStack {
                    Label("\(map.pois.count)", systemImage: "mappin.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    Spacer()
                    
                    Text(map.updatedAt, style: .relative)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }
}

struct RecentActivitySection: View {
    let project: Project
    
    private var recentPOIs: [POI] {
        Array(project.pois.sorted { $0.updatedAt > $1.updatedAt }.prefix(5))
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Activity")
                .font(.title2)
                .fontWeight(.semibold)
            
            GroupBox {
                if recentPOIs.isEmpty {
                    Text("No recent activity")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding()
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(recentPOIs) { poi in
                            HStack {
                                Image(systemName: "mappin.circle.fill")
                                    .foregroundStyle(.red)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(poi.title)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    
                                    Text("Updated \(poi.updatedAt, style: .relative)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                
                                Spacer()
                                
                                if poi.hasPhoto {
                                    Image(systemName: "photo")
                                        .foregroundStyle(.blue)
                                        .font(.caption)
                                }
                            }
                            
                            if poi.id != recentPOIs.last?.id {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }
}

struct QuickActionsSection: View {
    let project: Project
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Actions")
                .font(.title2)
                .fontWeight(.semibold)
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ActionButton(
                    title: "Add POI",
                    icon: "mappin.and.ellipse",
                    color: .green
                ) {
                    // TODO: Navigate to add POI
                }
                
                ActionButton(
                    title: "Take Photo",
                    icon: "camera",
                    color: .blue
                ) {
                    // TODO: Navigate to camera
                }
                
                ActionButton(
                    title: "View All Maps",
                    icon: "map",
                    color: .orange
                ) {
                    // TODO: Navigate to maps list
                }
                
                ActionButton(
                    title: "Export Data",
                    icon: "square.and.arrow.up",
                    color: .purple
                ) {
                    // TODO: Export functionality
                }
            }
        }
    }
}

struct ActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            GroupBox {
                VStack(spacing: 8) {
                    Image(systemName: icon)
                        .font(.title2)
                        .foregroundStyle(color)
                    
                    Text(title)
                        .font(.caption)
                        .fontWeight(.medium)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        }
        .buttonStyle(.plain)
    }
}

struct CreateMapView: View {
    let project: Project
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var name = ""
    @State private var description = ""
    @State private var isDefault = false
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Map Information") {
                    TextField("Name", text: $name)
                    TextField("Description", text: $description, axis: .vertical)
                        .lineLimit(2...4)
                }
                
                Section("Settings") {
                    Toggle("Set as default map", isOn: $isDefault)
                    
                    if isDefault {
                        Text("This will be the primary map for the project")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("New Map")
            #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        createMap()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
    
    private func createMap() {
        let map = MapLayer(name: name, description: description, isDefault: isDefault)
        map.project = project
        
        // If this is set as default, unset other default maps
        if isDefault {
            for existingMap in project.maps {
                existingMap.isDefault = false
            }
        }
        
        modelContext.insert(map)
        project.updatedAt = Date()
        
        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Failed to create map: \(error)")
        }
    }
}

struct MapDetailView: View {
    @Bindable var map: MapLayer
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        Form {
            Section("Map Information") {
                TextField("Name", text: $map.name)
                TextField("Description", text: $map.mapDescription, axis: .vertical)
                    .lineLimit(2...4)
            }
            
            Section("Settings") {
                Toggle("Default map", isOn: $map.isDefault)
                Toggle("Show user location", isOn: $map.showUserLocation)
                Toggle("Show traffic", isOn: $map.showTraffic)
                Toggle("Show points of interest", isOn: $map.showPointsOfInterest)
                
                Picker("Map style", selection: $map.mapStyle) {
                    Text("Standard").tag("standard")
                    Text("Satellite").tag("satellite")
                    Text("Hybrid").tag("hybrid")
                }
            }
            
            Section("Statistics") {
                LabeledContent("POIs", value: "\(map.pois.count)")
                LabeledContent("Created", value: map.createdAt, format: .dateTime)
                LabeledContent("Updated", value: map.updatedAt, format: .dateTime)
            }
        }
        .navigationTitle(map.name)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    map.updatedAt = Date()
                    try? modelContext.save()
                    dismiss()
                }
            }
        }
    }
}

#Preview {
    ProjectDashboardView(project: Project(name: "Sample Project"))
        .modelContainer(for: [Project.self, MapLayer.self, POI.self, Photo.self, Annotation.self], inMemory: true)
}