//
//  ProjectDetailView.swift
//  MapWorks
//
//  Created by Cedric Ziel on 23.06.25.
//

import SwiftUI
import SwiftData
import MapKit
import Combine
#if os(macOS)
import AppKit
import UniformTypeIdentifiers
#endif

struct ProjectDetailView: View {
    @Bindable var project: Project
    @Environment(\.modelContext) private var modelContext
    @State private var showingAddPOI = false
    @State private var selectedPOI: POI?
    @State private var mapRegion = MKMapRect.world
    @State private var selectedTab = 0
    @State private var selectedMap: MapLayer?
    
    var body: some View {
        TabView(selection: $selectedTab) {
            ProjectDashboardView(project: project)
                .tabItem {
                    Label("Dashboard", systemImage: "square.grid.2x2")
                }
                .tag(0)
            
            MapView(project: project, selectedPOI: $selectedPOI, selectedTab: $selectedTab, selectedMap: $selectedMap)
                .tabItem {
                    Label("Map", systemImage: "map")
                }
                .tag(1)
            
            POIListView(project: project, selectedPOI: $selectedPOI)
                .tabItem {
                    Label("POIs", systemImage: "mappin.circle")
                }
                .tag(2)
            
            ProjectSettingsView(project: project)
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
                .tag(3)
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
    @Binding var selectedMap: MapLayer?
    @Environment(\.modelContext) private var modelContext
    @State private var locationManager = LocationManager()
    @State private var showingLocationAlert = false
    @State private var hasRequestedLocation = false
    @State private var mapType: MKMapType = .standard
    @State private var showingMapTypeMenu = false
    @State private var hasInitializedMapCenter = false
    @State private var hasLoadedSavedState = false
    @State private var showingQuickPOIOptions = false
    @State private var quickPOICoordinate: CLLocationCoordinate2D?
    @State private var showingQuickPOISheet = false
    @State private var shouldCapturePhoto = false
    @State private var selectedMapPOI: POI?
    @State private var showingPOIPopup = false
    @State private var saveTask: Task<Void, Never>?
    
    private var currentMap: MapLayer? {
        selectedMap ?? project.defaultMap
    }
    
    private var currentPOIs: [POI] {
        if let map = currentMap {
            return map.pois
        }
        return project.pois // Fallback to all POIs if no map selected
    }
    
    var body: some View {
        ZStack {
            mapView
            controlsOverlay
            poiPopupOverlay
        }
        .alert("Location Access Required", isPresented: $showingLocationAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Open Settings") {
                openLocationSettings()
            }
        } message: {
            Text("Please enable location services in Settings to see your current location on the map.")
        }
        .confirmationDialog("Add POI", isPresented: $showingQuickPOIOptions, titleVisibility: .visible) {
            Button("Take Photo") {
                shouldCapturePhoto = true
                showingQuickPOISheet = true
            }
            Button("Add POI") {
                shouldCapturePhoto = false
                showingQuickPOISheet = true
            }
            Button("Cancel", role: .cancel) {
                quickPOICoordinate = nil
            }
        } message: {
            Text("Would you like to capture a photo or add a regular POI at this location?")
        }
        .sheet(isPresented: $showingQuickPOISheet) {
            if let coordinate = quickPOICoordinate {
                QuickAddPOIView(
                    project: project,
                    map: currentMap,
                    coordinate: coordinate,
                    shouldCapturePhoto: shouldCapturePhoto
                ) {
                    quickPOICoordinate = nil
                    shouldCapturePhoto = false
                }
            }
        }
    }
    
    private var mapView: some View {
        Map(coordinateRegion: $locationManager.region, 
            interactionModes: .all,
            showsUserLocation: true,
            userTrackingMode: .none,
            annotationItems: currentPOIs) { poi in
            MapAnnotation(coordinate: poi.coordinate) {
                POIMapAnnotation(poi: poi, isSelected: selectedPOI?.id == poi.id)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedMapPOI = poi
                        showingPOIPopup = true
                    }
            }
        }
        .mapStyle(mapStyleForMapType(mapType))
        #if os(macOS)
        .contextMenu(ContextMenu(menuItems: {
            Button("Add POI Here") {
                showMapContextMenu()
            }
        }))
        #endif
        .onAppear {
            setupMapView()
        }
        .onChange(of: selectedTab) { _, newTab in
            if newTab == 0 {
                centerMapOnUserLocationIfAvailable()
            }
        }
        .onChange(of: locationManager.userLocation) { _, newLocation in
            handleUserLocationUpdate(newLocation)
        }
        .onChange(of: locationManager.region.center.latitude) { _, _ in
            saveMapStateDebounced(region: locationManager.region, mapType: mapType)
        }
        .onChange(of: locationManager.region.center.longitude) { _, _ in
            saveMapStateDebounced(region: locationManager.region, mapType: mapType)
        }
        .onChange(of: locationManager.region.span.latitudeDelta) { _, _ in
            saveMapStateDebounced(region: locationManager.region, mapType: mapType)
        }
        .onChange(of: locationManager.region.span.longitudeDelta) { _, _ in
            saveMapStateDebounced(region: locationManager.region, mapType: mapType)
        }
        .onChange(of: mapType) { _, newMapType in
            saveMapStateDebounced(region: locationManager.region, mapType: newMapType)
        }
        .onChange(of: project.id) { _, _ in
            // Reset state and reload when project changes
            hasLoadedSavedState = false
            hasInitializedMapCenter = false
            loadSavedMapState()
        }
        .onDisappear {
            locationManager.stopUpdatingLocation()
        }
    }
    
    private var controlsOverlay: some View {
        VStack {
            // Map selector at top
            if !project.maps.isEmpty {
                HStack {
                    Menu {
                        ForEach(project.maps) { map in
                            Button(action: {
                                selectedMap = map
                            }) {
                                HStack {
                                    Text(map.name)
                                    if map.isDefault {
                                        Image(systemName: "star.fill")
                                    }
                                    if map.id == currentMap?.id {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Image(systemName: "map")
                            Text(currentMap?.name ?? "Select Map")
                            Image(systemName: "chevron.down")
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.regularMaterial)
                        .clipShape(Capsule())
                        .shadow(radius: 2)
                    }
                    
                    Spacer()
                    
                    Text("\(currentPOIs.count) POIs")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.regularMaterial)
                        .clipShape(Capsule())
                        .shadow(radius: 2)
                }
                .padding(.horizontal)
                .padding(.top)
            }
            
            HStack {
                // Quick POI button (left side)
                VStack {
                    Button(action: {
                        handleQuickPOITap()
                    }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.green)
                            .clipShape(Circle())
                            .shadow(radius: 4)
                    }
                    .buttonStyle(.plain)
                    .help("Add POI at current location")
                    
                    Spacer()
                }
                .padding(.leading)
                
                Spacer()
                
                // Map controls (right side)
                VStack(spacing: 8) {
                    zoomControls
                    mapTypeButton
                    locationButton
                }
                .padding(.trailing)
            }
            Spacer()
        }
    }
    
    @ViewBuilder
    private var poiPopupOverlay: some View {
        if showingPOIPopup, let poi = selectedMapPOI {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture {
                    showingPOIPopup = false
                    selectedMapPOI = nil
                }
            
            POIPopupView(poi: poi) {
                showingPOIPopup = false
                selectedMapPOI = nil
            } onViewDetails: {
                showingPOIPopup = false
                selectedPOI = poi
                selectedMapPOI = nil
            }
        }
    }
    
    private var zoomControls: some View {
        VStack(spacing: 4) {
            Button(action: {
                zoomIn()
            }) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 32)
                    .background(Color.black.opacity(0.7))
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8))
                    .shadow(radius: 4)
            }
            .buttonStyle(.plain)
            .help("Zoom in")
            
            Button(action: {
                zoomOut()
            }) {
                Image(systemName: "minus")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 32)
                    .background(Color.black.opacity(0.7))
                    .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8))
                    .shadow(radius: 4)
            }
            .buttonStyle(.plain)
            .help("Zoom out")
        }
    }
    
    private var mapTypeButton: some View {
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
    }
    
    private var locationButton: some View {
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
    
    private func handleQuickPOITap() {
        // Use current user location if available, otherwise use map center
        if let userLocation = locationManager.userLocation {
            quickPOICoordinate = userLocation
        } else {
            quickPOICoordinate = locationManager.region.center
        }
        showingQuickPOIOptions = true
    }
    
    private func showMapContextMenu() {
        // For macOS right-click, use map center as the POI location
        quickPOICoordinate = locationManager.region.center
        showingQuickPOIOptions = true
    }
    
    private func zoomIn() {
        let currentSpan = locationManager.region.span
        let newSpan = MKCoordinateSpan(
            latitudeDelta: max(currentSpan.latitudeDelta * 0.5, 0.0001),
            longitudeDelta: max(currentSpan.longitudeDelta * 0.5, 0.0001)
        )
        locationManager.region = MKCoordinateRegion(
            center: locationManager.region.center,
            span: newSpan
        )
    }
    
    private func zoomOut() {
        let currentSpan = locationManager.region.span
        let newSpan = MKCoordinateSpan(
            latitudeDelta: min(currentSpan.latitudeDelta * 2.0, 180.0),
            longitudeDelta: min(currentSpan.longitudeDelta * 2.0, 180.0)
        )
        locationManager.region = MKCoordinateRegion(
            center: locationManager.region.center,
            span: newSpan
        )
    }
    
    private func setupMapView() {
        // Load saved map state first
        if !hasLoadedSavedState {
            loadSavedMapState()
            hasLoadedSavedState = true
        }
        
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
        
        // Initialize map center only if no saved state
        if project.savedMapRegion == nil {
            initializeMapCenter()
        }
    }
    
    private func handleUserLocationUpdate(_ newLocation: CLLocationCoordinate2D?) {
        // When we get the user location for the first time, center the map
        if let location = newLocation, !hasInitializedMapCenter && project.savedMapRegion == nil {
            locationManager.region.center = location
            hasInitializedMapCenter = true
        }
    }
    
    private func openLocationSettings() {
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
    
    private func loadSavedMapState() {
        // Load saved map type
        mapType = project.savedMapType
        
        // Load saved map region
        if let savedRegion = project.savedMapRegion {
            locationManager.region = savedRegion
            hasInitializedMapCenter = true
        }
    }
    
    private func saveMapStateDebounced(region: MKCoordinateRegion, mapType: MKMapType) {
        // Cancel any existing save task
        saveTask?.cancel()
        
        // Create a new debounced save task
        saveTask = Task {
            // Wait for 1 second to debounce rapid changes
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            
            // Check if task was cancelled
            guard !Task.isCancelled else { return }
            
            // Save the map state
            await MainActor.run {
                project.saveMapState(region: region, mapType: mapType)
                do {
                    try modelContext.save()
                } catch {
                    print("Failed to save map state: \(error)")
                }
            }
        }
    }
    
}

// MARK: - Utility Functions

#if os(iOS)
private func createThumbnail(from image: UIImage, size: CGSize) -> UIImage {
    let renderer = UIGraphicsImageRenderer(size: size)
    return renderer.image { _ in
        image.draw(in: CGRect(origin: .zero, size: size))
    }
}
#else
private func createThumbnail(from image: NSImage, size: CGSize) -> NSImage {
    let thumbnail = NSImage(size: size)
    thumbnail.lockFocus()
    image.draw(in: NSRect(origin: .zero, size: size),
              from: NSRect(origin: .zero, size: image.size),
              operation: .sourceOver,
              fraction: 1.0)
    thumbnail.unlockFocus()
    return thumbnail
}
#endif

struct POIPopupView: View {
    let poi: POI
    let onDismiss: () -> Void
    let onViewDetails: () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            
            VStack(alignment: .leading, spacing: 12) {
                // Header with title and dismiss button
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(poi.title)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        
                        Text(poi.category)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.2))
                            .clipShape(Capsule())
                    }
                    
                    Spacer()
                    
                    Button(action: onDismiss) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                
                // Photo thumbnail
                if poi.hasPhoto {
                    HStack {
                        if let firstPhoto = poi.photos.first {
                            #if os(iOS)
                            if let thumbnail = UIImage(data: firstPhoto.thumbnailData) {
                                Image(uiImage: thumbnail)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 60, height: 60)
                                    .clipped()
                                    .cornerRadius(8)
                            }
                            #else
                            if let thumbnail = NSImage(data: firstPhoto.thumbnailData) {
                                Image(nsImage: thumbnail)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 60, height: 60)
                                    .clipped()
                                    .cornerRadius(8)
                            }
                            #endif
                        }
                        
                        if poi.photos.count > 1 {
                            Text("+\(poi.photos.count - 1)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                
                // Description
                if !poi.poiDescription.isEmpty {
                    Text(poi.poiDescription)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
                
                // Location info
                VStack(alignment: .leading, spacing: 4) {
                    Text("Location")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                    
                    HStack {
                        Text("Lat: \(poi.latitude, format: .number.precision(.fractionLength(4)))")
                        Text("Long: \(poi.longitude, format: .number.precision(.fractionLength(4)))")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                
                // Annotations count
                if !poi.annotations.isEmpty {
                    HStack {
                        Image(systemName: "note.text")
                            .foregroundStyle(.secondary)
                        Text("\(poi.annotations.count) annotation\(poi.annotations.count == 1 ? "" : "s")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                // Action buttons
                HStack(spacing: 12) {
                    Button("View Details") {
                        onViewDetails()
                    }
                    .buttonStyle(.borderedProminent)
                    
                    Spacer()
                    
                    Button("Dismiss") {
                        onDismiss()
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(16)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .shadow(radius: 8)
            .padding(.horizontal, 20)
            .padding(.bottom, 100) // Space from bottom
        }
        .animation(.easeInOut(duration: 0.3), value: poi.id)
    }
}

struct POIMapAnnotation: View {
    let poi: POI
    let isSelected: Bool
    
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(Color.white)
                    .frame(width: 26, height: 26)
                    .shadow(radius: 2)
                
                Image(systemName: "mappin.circle.fill")
                    .font(.title2)
                    .foregroundStyle(isSelected ? .blue : .red)
            }
            
            Image(systemName: "arrowtriangle.down.fill")
                .font(.caption)
                .foregroundStyle(isSelected ? .blue : .red)
                .offset(x: 0, y: -5)
        }
        .scaleEffect(isSelected ? 1.3 : 1.0)
        .zIndex(isSelected ? 2000 : 1000)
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
                
                if poi.hasPhoto {
                    Label("Photo", systemImage: "photo")
                        .font(.caption)
                        .foregroundStyle(.blue)
                }
                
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

struct QuickAddPOIView: View {
    let project: Project
    let map: MapLayer?
    let coordinate: CLLocationCoordinate2D
    let shouldCapturePhoto: Bool
    let onDismiss: () -> Void
    
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var title = ""
    @State private var description = ""
    @State private var category = "General"
    #if os(iOS)
    @State private var capturedImage: UIImage?
    #else
    @State private var capturedImage: NSImage?
    #endif
    @State private var showingCamera = false
    @State private var showingImagePicker = false
    #if os(iOS)
    @State private var imageSource: UIImagePickerController.SourceType = .camera
    #endif
    
    let categories = ["General", "Infrastructure", "Hazard", "Point of Interest", "Work Site", "Equipment", "Other"]
    
    var body: some View {
        NavigationStack {
            Form {
                Section("POI Details") {
                    TextField("Title", text: $title)
                    TextField("Description", text: $description, axis: .vertical)
                        .lineLimit(2...4)
                    
                    Picker("Category", selection: $category) {
                        ForEach(categories, id: \.self) { cat in
                            Text(cat).tag(cat)
                        }
                    }
                }
                
                Section("Location") {
                    LabeledContent("Latitude", value: String(format: "%.6f", coordinate.latitude))
                    LabeledContent("Longitude", value: String(format: "%.6f", coordinate.longitude))
                }
                
                #if os(iOS)
                if shouldCapturePhoto {
                    Section("Photo") {
                        if let image = capturedImage {
                            Image(uiImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxHeight: 200)
                                .cornerRadius(8)
                        }
                        
                        HStack {
                            Button("Take Photo") {
                                imageSource = .camera
                                showingImagePicker = true
                            }
                            .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
                            
                            Button("Choose from Library") {
                                imageSource = .photoLibrary
                                showingImagePicker = true
                            }
                        }
                    }
                }
                #else
                if shouldCapturePhoto {
                    Section("Photo") {
                        if let image = capturedImage {
                            Image(nsImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxHeight: 200)
                                .cornerRadius(8)
                        }
                        
                        Button("Choose Photo") {
                            showMacOSPhotoPicker()
                        }
                    }
                }
                #endif
            }
            .navigationTitle("Quick Add POI")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        onDismiss()
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        addQuickPOI()
                    }
                    .disabled(title.isEmpty)
                }
            }
            #if os(iOS)
            .sheet(isPresented: $showingImagePicker) {
                ImagePicker(sourceType: imageSource) { image in
                    capturedImage = image
                }
            }
            .onAppear {
                if shouldCapturePhoto && UIImagePickerController.isSourceTypeAvailable(.camera) {
                    // Auto-launch camera if photo capture was requested
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        imageSource = .camera
                        showingImagePicker = true
                    }
                }
            }
            #endif
        }
    }
    
    #if os(macOS)
    private func showMacOSPhotoPicker() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.title = "Choose Photo"
        panel.prompt = "Choose"
        
        panel.begin { response in
            if response == .OK {
                guard let url = panel.url else { return }
                
                DispatchQueue.main.async {
                    if let nsImage = NSImage(contentsOf: url) {
                        self.capturedImage = nsImage
                    }
                }
            }
        }
    }
    #endif
    
    private func addQuickPOI() {
        let poi = POI(
            title: title,
            description: description,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            category: category
        )
        
        poi.project = project
        poi.map = map
        
        // Save image if captured
        if let image = capturedImage {
            print("QuickAddPOIView: Image captured, creating Photo for POI \(poi.id)")
            #if os(iOS)
            if let imageData = image.jpegData(compressionQuality: 0.8) {
                // Create thumbnail
                let thumbnail = createThumbnail(from: image, size: CGSize(width: 150, height: 150))
                if let thumbnailData = thumbnail.jpegData(compressionQuality: 0.7) {
                    let photo = Photo(
                        title: "Photo for \(poi.title)",
                        description: "Quick capture at \(poi.title)",
                        imageData: imageData,
                        thumbnailData: thumbnailData
                    )
                    photo.project = project
                    photo.pois.append(poi)
                    poi.photos.append(photo)
                    modelContext.insert(photo)
                    print("QuickAddPOIView: Successfully created Photo - Total photos: \(poi.photos.count)")
                }
            }
            #else
            if let tiffData = image.tiffRepresentation,
               let bitmapRep = NSBitmapImageRep(data: tiffData),
               let imageData = bitmapRep.representation(using: NSBitmapImageRep.FileType.jpeg, properties: [NSBitmapImageRep.PropertyKey.compressionFactor: 0.8]) {
                // Create thumbnail
                let thumbnail = createThumbnail(from: image, size: CGSize(width: 150, height: 150))
                if let thumbnailTiff = thumbnail.tiffRepresentation,
                   let thumbnailBitmapRep = NSBitmapImageRep(data: thumbnailTiff),
                   let thumbnailData = thumbnailBitmapRep.representation(using: NSBitmapImageRep.FileType.jpeg, properties: [NSBitmapImageRep.PropertyKey.compressionFactor: 0.7]) {
                    let photo = Photo(
                        title: "Photo for \(poi.title)",
                        description: "Quick capture at \(poi.title)",
                        imageData: imageData,
                        thumbnailData: thumbnailData
                    )
                    photo.project = project
                    photo.pois.append(poi)
                    poi.photos.append(photo)
                    modelContext.insert(photo)
                    print("QuickAddPOIView: Successfully created Photo - Total photos: \(poi.photos.count)")
                }
            }
            #endif
        } else {
            print("QuickAddPOIView: No image captured")
        }
        
        modelContext.insert(poi)
        project.updatedAt = Date()
        
        do {
            try modelContext.save()
            onDismiss()
            dismiss()
        } catch {
            print("Failed to save quick POI: \(error)")
        }
    }
}

#if os(iOS)
struct ImagePicker: UIViewControllerRepresentable {
    let sourceType: UIImagePickerController.SourceType
    let onImagePicked: (UIImage) -> Void
    
    @Environment(\.dismiss) private var dismiss
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        
        init(_ parent: ImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImagePicked(image)
            }
            parent.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
#endif

#Preview {
    NavigationStack {
        ProjectDetailView(project: Project(name: "Sample Project"))
            .modelContainer(for: Project.self, inMemory: true)
    }
}