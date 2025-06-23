//
//  AddPOIView.swift
//  MapWorks
//
//  Created by Cedric Ziel on 23.06.25.
//

import SwiftUI
import SwiftData
import MapKit
import CoreLocation
#if os(macOS)
import AppKit
import UniformTypeIdentifiers
#endif

struct AddPOIView: View {
    let project: Project
    let map: MapLayer? = nil // Default to no specific map for now
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var title = ""
    @State private var description = ""
    @State private var category = "General"
    @State private var latitude = ""
    @State private var longitude = ""
    @State private var useCurrentLocation = false
    @State private var locationManager = LocationManager()
    @State private var selectedCoordinate: CLLocationCoordinate2D?
    @State private var showingLocationDeniedAlert = false
    #if os(iOS)
    @State private var capturedImage: UIImage?
    @State private var imageSource: UIImagePickerController.SourceType = .camera
    #else
    @State private var capturedImage: NSImage?
    #endif
    @State private var showingImagePicker = false
    
    let categories = ["General", "Infrastructure", "Hazard", "Point of Interest", "Work Site", "Equipment", "Other"]
    
    var body: some View {
        NavigationStack {
            Form {
                POIInformationSection(
                    title: $title,
                    description: $description,
                    category: $category,
                    categories: categories
                )
                
                LocationSection(
                    useCurrentLocation: $useCurrentLocation,
                    latitude: $latitude,
                    longitude: $longitude,
                    locationManager: locationManager,
                    selectedCoordinate: $selectedCoordinate,
                    showingLocationDeniedAlert: $showingLocationDeniedAlert,
                    onLocationToggle: handleLocationToggle,
                    onCoordinateChange: updateMapFromTextFields
                )
                
                #if os(iOS)
                PhotoSection(
                    capturedImage: $capturedImage,
                    showingImagePicker: $showingImagePicker,
                    imageSource: $imageSource
                )
                #else
                PhotoSection(
                    capturedImage: $capturedImage,
                    showingImagePicker: $showingImagePicker
                )
                #endif
            }
            .navigationTitle("New POI")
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
                    Button("Add") {
                        addPOI()
                    }
                    .disabled(title.isEmpty || latitude.isEmpty || longitude.isEmpty)
                }
            }
            .alert("Location Access Required", isPresented: $showingLocationDeniedAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Open Settings") {
                    openLocationSettings()
                }
            } message: {
                Text("Please enable location services in Settings to use your current location.")
            }
            .onAppear {
                setupInitialRegion()
            }
            .onChange(of: locationManager.userLocation) { _, newLocation in
                if useCurrentLocation, let location = newLocation {
                    latitude = String(format: "%.6f", location.latitude)
                    longitude = String(format: "%.6f", location.longitude)
                    selectedCoordinate = location
                }
            }
            #if os(iOS)
            .sheet(isPresented: $showingImagePicker) {
                ImagePicker(sourceType: imageSource) { image in
                    capturedImage = image
                }
            }
            #endif
        }
    }
    
    private func handleLocationToggle(_ newValue: Bool) {
        if newValue {
            if locationManager.authorizationStatus == .denied || 
               locationManager.authorizationStatus == .restricted {
                useCurrentLocation = false
                showingLocationDeniedAlert = true
            } else if locationManager.authorizationStatus == .notDetermined {
                locationManager.requestLocationPermission()
                locationManager.startUpdatingLocation()
            } else {
                locationManager.startUpdatingLocation()
                if let location = locationManager.userLocation {
                    latitude = String(format: "%.6f", location.latitude)
                    longitude = String(format: "%.6f", location.longitude)
                    selectedCoordinate = location
                    locationManager.centerMapOnUserLocation()
                }
            }
        } else {
            locationManager.stopUpdatingLocation()
        }
    }
    
    private func updateMapFromTextFields() {
        guard let lat = Double(latitude),
              let lon = Double(longitude),
              lat >= -90 && lat <= 90,
              lon >= -180 && lon <= 180 else {
            return
        }
        
        let coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        selectedCoordinate = coordinate
        locationManager.region.center = coordinate
    }
    
    private func setupInitialRegion() {
        if let firstPOI = project.pois.first {
            locationManager.region.center = firstPOI.coordinate
        } else {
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
    
    private func addPOI() {
        guard let lat = Double(latitude),
              let lon = Double(longitude) else { return }
        
        let poi = POI(
            title: title,
            description: description,
            latitude: lat,
            longitude: lon,
            category: category
        )
        
        poi.project = project
        poi.map = map ?? project.defaultMap
        
        // Save image if captured
        if let image = capturedImage {
            print("AddPOIView: Image captured, creating Photo for POI \(poi.id)")
            #if os(iOS)
            if let imageData = image.jpegData(compressionQuality: 0.8) {
                // Create thumbnail
                let thumbnail = createThumbnail(from: image, size: CGSize(width: 150, height: 150))
                if let thumbnailData = thumbnail.jpegData(compressionQuality: 0.7) {
                    let photo = Photo(
                        title: "Photo for \(poi.title)",
                        description: "Captured during POI creation",
                        imageData: imageData,
                        thumbnailData: thumbnailData
                    )
                    photo.project = project
                    photo.pois.append(poi)
                    poi.photos.append(photo)
                    modelContext.insert(photo)
                    print("AddPOIView: Successfully created Photo - Total photos: \(poi.photos.count)")
                }
            }
            #else
            if let tiffData = image.tiffRepresentation,
               let bitmapRep = NSBitmapImageRep(data: tiffData),
               let imageData = bitmapRep.representation(using: .jpeg, properties: [.compressionFactor: 0.8]) {
                // Create thumbnail
                let thumbnail = createThumbnail(from: image, size: CGSize(width: 150, height: 150))
                if let thumbnailTiff = thumbnail.tiffRepresentation,
                   let thumbnailBitmapRep = NSBitmapImageRep(data: thumbnailTiff),
                   let thumbnailData = thumbnailBitmapRep.representation(using: .jpeg, properties: [.compressionFactor: 0.7]) {
                    let photo = Photo(
                        title: "Photo for \(poi.title)",
                        description: "Captured during POI creation",
                        imageData: imageData,
                        thumbnailData: thumbnailData
                    )
                    photo.project = project
                    photo.pois.append(poi)
                    poi.photos.append(photo)
                    modelContext.insert(photo)
                    print("AddPOIView: Successfully created Photo - Total photos: \(poi.photos.count)")
                }
            }
            #endif
        } else {
            print("AddPOIView: No image captured")
        }
        
        modelContext.insert(poi)
        
        project.updatedAt = Date()
        
        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Failed to save POI: \(error)")
        }
    }
    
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
}

struct POIInformationSection: View {
    @Binding var title: String
    @Binding var description: String
    @Binding var category: String
    let categories: [String]
    
    var body: some View {
        Section("POI Information") {
            TextField("Title", text: $title)
            
            TextField("Description", text: $description, axis: .vertical)
                .lineLimit(2...4)
            
            Picker("Category", selection: $category) {
                ForEach(categories, id: \.self) { cat in
                    Text(cat).tag(cat)
                }
            }
        }
    }
}

struct LocationSection: View {
    @Binding var useCurrentLocation: Bool
    @Binding var latitude: String
    @Binding var longitude: String
    let locationManager: LocationManager
    @Binding var selectedCoordinate: CLLocationCoordinate2D?
    @Binding var showingLocationDeniedAlert: Bool
    let onLocationToggle: (Bool) -> Void
    let onCoordinateChange: () -> Void
    @State private var mapType: MKMapType = .standard
    
    private var region: Binding<MKCoordinateRegion> {
        Binding(
            get: { locationManager.region },
            set: { locationManager.region = $0 }
        )
    }
    
    var body: some View {
        Section("Location") {
            Toggle("Use Current Location", isOn: $useCurrentLocation)
                .onChange(of: useCurrentLocation) { _, newValue in
                    onLocationToggle(newValue)
                }
            
            HStack {
                TextField("Latitude", text: $latitude)
                    .textFieldStyle(.roundedBorder)
                    .disabled(useCurrentLocation)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                    .onChange(of: latitude) { _, _ in
                        onCoordinateChange()
                    }
                
                TextField("Longitude", text: $longitude)
                    .textFieldStyle(.roundedBorder)
                    .disabled(useCurrentLocation)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                    .onChange(of: longitude) { _, _ in
                        onCoordinateChange()
                    }
            }
            
            VStack(spacing: 8) {
                HStack {
                    Text("Map Preview")
                        .font(.headline)
                    Spacer()
                    Picker("Map Type", selection: $mapType) {
                        Text("Standard").tag(MKMapType.standard)
                        Text("Satellite").tag(MKMapType.satellite)
                        Text("Hybrid").tag(MKMapType.hybrid)
                    }
                    .pickerStyle(.menu)
                }
                
                Map(coordinateRegion: region, 
                    showsUserLocation: true,
                    annotationItems: selectedCoordinate.map { [$0] } ?? []) { coord in
                    MapPin(coordinate: coord, tint: .red)
                }
                .mapStyle(mapStyleForMapType(mapType))
                .frame(height: 200)
                .cornerRadius(8)
            }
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
}

extension CLLocationCoordinate2D: @retroactive Identifiable {
    public var id: String {
        "\(latitude),\(longitude)"
    }
}

extension CLLocationCoordinate2D: @retroactive Equatable {
    public static func == (lhs: CLLocationCoordinate2D, rhs: CLLocationCoordinate2D) -> Bool {
        return lhs.latitude == rhs.latitude && lhs.longitude == rhs.longitude
    }
}

struct PhotoSection: View {
    #if os(iOS)
    @Binding var capturedImage: UIImage?
    @Binding var imageSource: UIImagePickerController.SourceType
    #else
    @Binding var capturedImage: NSImage?
    #endif
    @Binding var showingImagePicker: Bool
    
    #if os(iOS)
    init(capturedImage: Binding<UIImage?>, showingImagePicker: Binding<Bool>, imageSource: Binding<UIImagePickerController.SourceType>) {
        self._capturedImage = capturedImage
        self._showingImagePicker = showingImagePicker
        self._imageSource = imageSource
    }
    #else
    init(capturedImage: Binding<NSImage?>, showingImagePicker: Binding<Bool>) {
        self._capturedImage = capturedImage
        self._showingImagePicker = showingImagePicker
    }
    #endif
    
    var body: some View {
        Section("Photo") {
            if let image = capturedImage {
                #if os(iOS)
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxHeight: 200)
                    .cornerRadius(8)
                #else
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxHeight: 200)
                    .cornerRadius(8)
                #endif
            }
            
            #if os(iOS)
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
            #else
            Button("Choose Photo") {
                showMacOSPhotoPicker()
            }
            #endif
            
            if capturedImage != nil {
                Button("Remove Photo") {
                    capturedImage = nil
                }
                .foregroundStyle(.red)
            }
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
    AddPOIView(project: Project(name: "Sample Project"))
        .modelContainer(for: [Project.self, POI.self], inMemory: true)
}