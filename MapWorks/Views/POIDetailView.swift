//
//  POIDetailView.swift
//  MapWorks
//
//  Created by Cedric Ziel on 23.06.25.
//

import SwiftUI
import SwiftData
import MapKit
#if os(macOS)
import AppKit
import UniformTypeIdentifiers
#endif

struct POIDetailView: View {
    @Bindable var poi: POI
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showingAddAnnotation = false
    @State private var editingInfo = false
    @State private var tempTitle = ""
    @State private var tempDescription = ""
    @State private var tempCategory = ""
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Photos (if available)
                    if poi.hasPhoto {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Photos (\(poi.photos.count))")
                                .font(.headline)
                                .padding(.horizontal)
                            
                            if let firstPhoto = poi.photos.first {
                                #if os(iOS)
                                if let image = UIImage(data: firstPhoto.imageData) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(maxHeight: 300)
                                        .cornerRadius(12)
                                        .padding(.horizontal)
                                }
                                #else
                                if let image = NSImage(data: firstPhoto.imageData) {
                                    Image(nsImage: image)
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(maxHeight: 300)
                                        .cornerRadius(12)
                                        .padding(.horizontal)
                                }
                                #endif
                            }
                        }
                    }
                    
                    // Map Preview
                    MapPreview(coordinate: poi.coordinate)
                        .frame(height: 200)
                        .cornerRadius(12)
                        .padding(.horizontal)
                    
                    // POI Information
                    VStack(alignment: .leading, spacing: 12) {
                        if editingInfo {
                            EditPOIInfoView(
                                title: $tempTitle,
                                description: $tempDescription,
                                category: $tempCategory,
                                onSave: saveChanges,
                                onCancel: cancelEditing
                            )
                        } else {
                            POIInfoView(poi: poi, onEdit: startEditing)
                        }
                    }
                    .padding(.horizontal)
                    
                    // Coordinates
                    GroupBox("Coordinates") {
                        HStack {
                            Label(String(format: "%.6f", poi.latitude), systemImage: "location.north.line")
                            Spacer()
                            Label(String(format: "%.6f", poi.longitude), systemImage: "location.east.line")
                        }
                        .font(.system(.body, design: .monospaced))
                    }
                    .padding(.horizontal)
                    
                    // Annotations
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Annotations")
                                .font(.headline)
                            Spacer()
                            Button(action: { showingAddAnnotation = true }) {
                                Image(systemName: "plus.circle.fill")
                            }
                        }
                        
                        if poi.annotations.isEmpty {
                            Text("No annotations yet")
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.vertical, 20)
                        } else {
                            ForEach(poi.annotations) { annotation in
                                AnnotationView(annotation: annotation)
                            }
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .navigationTitle(poi.title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingAddAnnotation) {
                AddAnnotationView(poi: poi)
            }
            .onAppear {
                print("POIDetailView: Displaying POI \(poi.id)")
                print("POIDetailView: hasPhoto = \(poi.hasPhoto), photoCount = \(poi.photos.count)")
            }
        }
    }
    
    private func startEditing() {
        tempTitle = poi.title
        tempDescription = poi.poiDescription
        tempCategory = poi.category
        editingInfo = true
    }
    
    private func saveChanges() {
        poi.title = tempTitle
        poi.poiDescription = tempDescription
        poi.category = tempCategory
        poi.updatedAt = Date()
        editingInfo = false
    }
    
    private func cancelEditing() {
        editingInfo = false
    }
}

struct MapPreview: View {
    let coordinate: CLLocationCoordinate2D
    @State private var region: MKCoordinateRegion
    
    init(coordinate: CLLocationCoordinate2D) {
        self.coordinate = coordinate
        self._region = State(initialValue: MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
        ))
    }
    
    var body: some View {
        Map(coordinateRegion: $region, interactionModes: [], annotationItems: [coordinate]) { coord in
            MapMarker(coordinate: coord, tint: .red)
        }
    }
}

struct POIInfoView: View {
    let poi: POI
    let onEdit: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Information")
                    .font(.headline)
                Spacer()
                Button("Edit", action: onEdit)
                    .buttonStyle(.borderless)
            }
            
            Label(poi.category, systemImage: "tag")
                .foregroundStyle(.secondary)
            
            if !poi.poiDescription.isEmpty {
                Text(poi.poiDescription)
                    .foregroundStyle(.secondary)
            } else {
                Text("No description")
                    .foregroundStyle(.tertiary)
                    .italic()
            }
            
            HStack {
                Label("Created by \(poi.createdBy)", systemImage: "person.circle")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Text(poi.createdAt, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

struct EditPOIInfoView: View {
    @Binding var title: String
    @Binding var description: String
    @Binding var category: String
    let onSave: () -> Void
    let onCancel: () -> Void
    
    let categories = ["General", "Infrastructure", "Hazard", "Point of Interest", "Work Site", "Equipment", "Other"]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Edit Information")
                .font(.headline)
            
            TextField("Title", text: $title)
                .textFieldStyle(.roundedBorder)
            
            TextField("Description", text: $description, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...4)
            
            Picker("Category", selection: $category) {
                ForEach(categories, id: \.self) { cat in
                    Text(cat).tag(cat)
                }
            }
            .pickerStyle(.menu)
            
            HStack {
                Button("Cancel", action: onCancel)
                    .buttonStyle(.bordered)
                
                Spacer()
                
                Button("Save", action: onSave)
                    .buttonStyle(.borderedProminent)
                    .disabled(title.isEmpty)
            }
        }
    }
}

struct AnnotationView: View {
    let annotation: Annotation
    
    var annotationIcon: String {
        switch annotation.type {
        case .note: return "note.text"
        case .warning: return "exclamationmark.triangle.fill"
        case .task: return "checkmark.circle"
        case .photo: return "photo"
        }
    }
    
    var annotationColor: Color {
        switch annotation.type {
        case .note: return .blue
        case .warning: return .orange
        case .task: return .green
        case .photo: return .purple
        }
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: annotationIcon)
                .foregroundStyle(annotationColor)
                .font(.title3)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(annotation.text)
                    .font(.body)
                
                HStack {
                    Text(annotation.createdBy)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    Text("•")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    
                    Text(annotation.createdAt, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            Spacer()
        }
        .padding()
        #if os(iOS)
        .background(Color(UIColor.secondarySystemBackground))
        #else
        .background(Color(NSColor.controlBackgroundColor))
        #endif
        .cornerRadius(8)
    }
}

struct AddAnnotationView: View {
    let poi: POI
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var text = ""
    @State private var type: AnnotationType = .note
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Annotation") {
                    Picker("Type", selection: $type) {
                        ForEach(AnnotationType.allCases, id: \.self) { annotationType in
                            Label(annotationType.rawValue, systemImage: iconForType(annotationType))
                                .tag(annotationType)
                        }
                    }
                    
                    TextField("Text", text: $text, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("New Annotation")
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
                        addAnnotation()
                    }
                    .disabled(text.isEmpty)
                }
            }
        }
    }
    
    private func iconForType(_ type: AnnotationType) -> String {
        switch type {
        case .note: return "note.text"
        case .warning: return "exclamationmark.triangle.fill"
        case .task: return "checkmark.circle"
        case .photo: return "photo"
        }
    }
    
    private func addAnnotation() {
        let annotation = Annotation(text: text, type: type)
        annotation.poi = poi
        modelContext.insert(annotation)
        
        poi.updatedAt = Date()
        
        do {
            try modelContext.save()
            dismiss()
        } catch {
            print("Failed to save annotation: \(error)")
        }
    }
}

#Preview {
    POIDetailView(poi: POI(
        title: "Sample POI",
        description: "This is a sample point of interest",
        latitude: 37.7749,
        longitude: -122.4194,
        category: "Infrastructure"
    ))
    .modelContainer(for: [Project.self, POI.self, Photo.self, Annotation.self], inMemory: true)
}

