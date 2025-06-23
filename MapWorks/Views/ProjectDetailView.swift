//
//  ProjectDetailView.swift
//  MapWorks
//
//  Created by Cedric Ziel on 23.06.25.
//

import SwiftUI
import SwiftData
import MapKit

struct ProjectDetailView: View {
    @Bindable var project: Project
    @Environment(\.modelContext) private var modelContext
    @State private var showingAddPOI = false
    @State private var selectedPOI: POI?
    @State private var mapRegion = MKMapRect.world
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            MapView(project: project, selectedPOI: $selectedPOI, selectedTab: $selectedTab)
                .tabItem {
                    Label("Map", systemImage: "map")
                }
                .tag(0)
            
            POIListView(project: project, selectedPOI: $selectedPOI)
                .tabItem {
                    Label("POIs", systemImage: "mappin.circle")
                }
                .tag(1)
            
            ProjectSettingsView(project: project)
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(2)
        }
        .navigationTitle(project.name)
        .toolbar {
            ToolbarItem {
                Button(action: { showingAddPOI = true }) {
                    Label("Add POI", systemImage: "mappin.and.ellipse")
                }
            }
        }
        .sheet(isPresented: $showingAddPOI) {
            AddPOIView(project: project)
        }
        .sheet(item: $selectedPOI) { poi in
            POIDetailView(poi: poi)
        }
    }
}

struct MapView: View {
    let project: Project
    @Binding var selectedPOI: POI?
    @Binding var selectedTab: Int
    @State private var locationManager = LocationManager()
    @State private var showingLocationAlert = false
    @State private var hasRequestedLocation = false
    @State private var mapType: MKMapType = .standard
    @State private var showingMapTypeMenu = false
    @State private var hasInitializedMapCenter = false
    
    var body: some View {
        ZStack {
            Map(coordinateRegion: $locationManager.region, 
                interactionModes: .all,
                showsUserLocation: true,
                userTrackingMode: .none,
                annotationItems: project.pois) { poi in
                MapAnnotation(coordinate: poi.coordinate) {
                    POIMapAnnotation(poi: poi, isSelected: selectedPOI?.id == poi.id)
                        .onTapGesture {
                            selectedPOI = poi
                        }
                }
            }
            .mapStyle(mapStyleForMapType(mapType))
            .onAppear {
                // Request location permission only once
                if !hasRequestedLocation {
                    locationManager.requestLocationPermission()
                    hasRequestedLocation = true
                }
                
                // Start location updates if authorized
                #if os(macOS)
                if locationManager.authorizationStatus == .authorizedAlways {
                    locationManager.startUpdatingLocation()
                }
                #else
                if locationManager.authorizationStatus == .authorizedAlways || 
                   locationManager.authorizationStatus == .authorizedWhenInUse {
                    locationManager.startUpdatingLocation()
                }
                #endif
                
                // Initialize map center
                initializeMapCenter()
            }
            .onChange(of: selectedTab) { _, newTab in
                // When switching to map tab (0), center on user location if available
                if newTab == 0 {
                    centerMapOnUserLocationIfAvailable()
                }
            }
            .onChange(of: locationManager.userLocation) { _, newLocation in
                // When we get the user location for the first time, center the map
                if let location = newLocation, !hasInitializedMapCenter {
                    locationManager.region.center = location
                    hasInitializedMapCenter = true
                }
            }
            .onDisappear {
                locationManager.stopUpdatingLocation()
            }
            
            // Control buttons overlay
            VStack {
                HStack {
                    Spacer()
                    VStack(spacing: 8) {
                        // Map type selection button
                        Button(action: {
                            showingMapTypeMenu.toggle()
                        }) {
                            Image(systemName: "map")
                                .font(.system(size: 20))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(Color.gray)
                                .clipShape(Circle())
                                .shadow(radius: 4)
                        }
                        .buttonStyle(.plain)
                        .confirmationDialog("Map Type", isPresented: $showingMapTypeMenu, titleVisibility: .visible) {
                            Button("Standard") { mapType = .standard }
                            Button("Satellite") { mapType = .satellite }
                            Button("Hybrid") { mapType = .hybrid }
                            Button("Cancel", role: .cancel) { }
                        }
                        
                        // Location button
                        Button(action: {
                            if locationManager.authorizationStatus == .denied || 
                               locationManager.authorizationStatus == .restricted {
                                showingLocationAlert = true
                            } else if locationManager.authorizationStatus == .notDetermined {
                                locationManager.requestLocationPermission()
                            } else {
                                locationManager.centerMapOnUserLocation()
                            }
                        }) {
                            Image(systemName: "location.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(Color.blue)
                                .clipShape(Circle())
                                .shadow(radius: 4)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding()
                }
                Spacer()
            }
        }
        .alert("Location Access Required", isPresented: $showingLocationAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Open Settings") {
                #if os(macOS)
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") {
                    NSWorkspace.shared.open(url)
                }
                #else
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
                #endif
            }
        } message: {
            Text("Please enable location services in Settings to see your current location on the map.")
        }
    }
    
    private func mapStyleForMapType(_ type: MKMapType) -> MapStyle {
        switch type {
        case .standard:
            return .standard
        case .satellite:
            return .imagery
        case .hybrid:
            return .hybrid
        default:
            return .standard
        }
    }
    
    private func initializeMapCenter() {
        // Priority: User location > First POI > Default location
        if let userLocation = locationManager.userLocation {
            locationManager.region.center = userLocation
            hasInitializedMapCenter = true
        } else if !project.pois.isEmpty, let firstPOI = project.pois.first {
            locationManager.region.center = firstPOI.coordinate
            hasInitializedMapCenter = true
        }
        // If no user location or POIs, keep default location
    }
    
    private func centerMapOnUserLocationIfAvailable() {
        if locationManager.userLocation != nil {
            locationManager.centerMapOnUserLocation()
        }
    }
}

struct POIMapAnnotation: View {
    let poi: POI
    let isSelected: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "mappin.circle.fill")
                .font(.title)
                .foregroundStyle(isSelected ? .blue : .red)
            
            Image(systemName: "arrowtriangle.down.fill")
                .font(.caption)
                .foregroundStyle(isSelected ? .blue : .red)
                .offset(x: 0, y: -5)
        }
        .scaleEffect(isSelected ? 1.2 : 1.0)
        .animation(.easeInOut(duration: 0.2), value: isSelected)
    }
}

struct POIListView: View {
    let project: Project
    @Binding var selectedPOI: POI?
    @State private var searchText = ""
    
    var filteredPOIs: [POI] {
        if searchText.isEmpty {
            return project.pois
        } else {
            return project.pois.filter { poi in
                poi.title.localizedCaseInsensitiveContains(searchText) ||
                poi.poiDescription.localizedCaseInsensitiveContains(searchText) ||
                poi.category.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    var body: some View {
        VStack {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search POIs", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                if !searchText.isEmpty {
                    Button("Clear") {
                        searchText = ""
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.horizontal)
            .padding(.top)
            
            List {
                ForEach(filteredPOIs) { poi in
                    POIRowView(poi: poi)
                        .onTapGesture {
                            selectedPOI = poi
                        }
                }
            }
        }
    }
}

struct POIRowView: View {
    let poi: POI
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(poi.title)
                .font(.headline)
            
            if !poi.poiDescription.isEmpty {
                Text(poi.poiDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            
            HStack {
                Label(poi.category, systemImage: "tag")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                Spacer()
                
                Label("\(poi.annotations.count)", systemImage: "note.text")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct ProjectSettingsView: View {
    @Bindable var project: Project
    @State private var editingName = false
    @State private var editingDescription = false
    @State private var tempName = ""
    @State private var tempDescription = ""
    
    var body: some View {
        Form {
            Section("Project Information") {
                HStack {
                    Text("Name")
                    Spacer()
                    if editingName {
                        TextField("Project Name", text: $tempName)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit {
                            project.name = tempName
                            project.updatedAt = Date()
                            editingName = false
                        }
                    } else {
                        Text(project.name)
                            .foregroundStyle(.secondary)
                        Button("Edit") {
                            tempName = project.name
                            editingName = true
                        }
                        .buttonStyle(.borderless)
                    }
                }
                
                VStack(alignment: .leading) {
                    HStack {
                        Text("Description")
                        Spacer()
                        if !editingDescription {
                            Button("Edit") {
                                tempDescription = project.projectDescription
                                editingDescription = true
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    
                    if editingDescription {
                        TextEditor(text: $tempDescription)
                            .frame(minHeight: 100)
                        Button("Save") {
                            project.projectDescription = tempDescription
                            project.updatedAt = Date()
                            editingDescription = false
                        }
                    } else {
                        Text(project.projectDescription.isEmpty ? "No description" : project.projectDescription)
                            .foregroundStyle(project.projectDescription.isEmpty ? .tertiary : .secondary)
                    }
                }
            }
            
            Section("Statistics") {
                LabeledContent("POIs", value: "\(project.pois.count)")
                LabeledContent("Map Sources", value: "\(project.mapSources.count)")
                LabeledContent("Groups", value: "\(project.groups.count)")
                LabeledContent("Created", value: project.createdAt, format: .dateTime)
                LabeledContent("Updated", value: project.updatedAt, format: .dateTime)
            }
            
            Section("Status") {
                Toggle("Active", isOn: $project.isActive)
            }
        }
    }
}

#Preview {
    NavigationStack {
        ProjectDetailView(project: Project(name: "Sample Project"))
            .modelContainer(for: Project.self, inMemory: true)
    }
}