//
//  Models.swift
//  MapWorks
//
//  Created by Cedric Ziel on 23.06.25.
//

import Foundation
import SwiftData
import CoreLocation
import MapKit

@Model
final class Project {
    var id: UUID
    var name: String
    var projectDescription: String
    var createdAt: Date
    var updatedAt: Date
    var isActive: Bool
    
    // Map state persistence
    var lastMapCenterLatitude: Double?
    var lastMapCenterLongitude: Double?
    var lastMapSpanLatitudeDelta: Double?
    var lastMapSpanLongitudeDelta: Double?
    var lastMapType: Int? // Store MKMapType.rawValue
    
    @Relationship(deleteRule: .cascade, inverse: \POI.project)
    var pois: [POI]
    
    @Relationship(deleteRule: .cascade, inverse: \Photo.project)
    var photos: [Photo]
    
    @Relationship(deleteRule: .cascade, inverse: \MapLayer.project)
    var maps: [MapLayer]
    
    @Relationship(inverse: \MapSource.projects)
    var mapSources: [MapSource]
    
    @Relationship(inverse: \Group.projects)
    var groups: [Group]
    
    init(name: String, description: String = "") {
        self.id = UUID()
        self.name = name
        self.projectDescription = description
        self.createdAt = Date()
        self.updatedAt = Date()
        self.isActive = true
        self.lastMapCenterLatitude = nil
        self.lastMapCenterLongitude = nil
        self.lastMapSpanLatitudeDelta = nil
        self.lastMapSpanLongitudeDelta = nil
        self.lastMapType = nil
        self.pois = []
        self.photos = []
        self.maps = []
        self.mapSources = []
        self.groups = []
    }
    
    // Map state convenience methods
    var savedMapRegion: MKCoordinateRegion? {
        guard let lat = lastMapCenterLatitude,
              let lon = lastMapCenterLongitude,
              let latDelta = lastMapSpanLatitudeDelta,
              let lonDelta = lastMapSpanLongitudeDelta else {
            return nil
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: lat, longitude: lon),
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }
    
    var savedMapType: MKMapType {
        guard let typeRawValue = lastMapType,
              let mapType = MKMapType(rawValue: UInt(typeRawValue)) else {
            return .standard
        }
        return mapType
    }
    
    func saveMapState(region: MKCoordinateRegion, mapType: MKMapType) {
        lastMapCenterLatitude = region.center.latitude
        lastMapCenterLongitude = region.center.longitude
        lastMapSpanLatitudeDelta = region.span.latitudeDelta
        lastMapSpanLongitudeDelta = region.span.longitudeDelta
        lastMapType = Int(mapType.rawValue)
        updatedAt = Date()
    }
    
    var defaultMap: MapLayer? {
        return maps.first { $0.isDefault } ?? maps.first
    }
}

@Model
final class POI {
    var id: UUID
    var title: String
    var poiDescription: String
    var latitude: Double
    var longitude: Double
    var category: String
    var createdAt: Date
    var updatedAt: Date
    var createdBy: String
    
    // Photo relationships
    @Relationship(deleteRule: .nullify, inverse: \Photo.pois)
    var photos: [Photo] = []
    
    var hasPhoto: Bool {
        !photos.isEmpty
    }
    
    var project: Project?
    var map: MapLayer?
    
    @Relationship(deleteRule: .cascade, inverse: \Annotation.poi)
    var annotations: [Annotation]
    
    init(title: String, description: String = "", latitude: Double, longitude: Double, category: String = "General") {
        self.id = UUID()
        self.title = title
        self.poiDescription = description
        self.latitude = latitude
        self.longitude = longitude
        self.category = category
        self.createdAt = Date()
        self.updatedAt = Date()
        self.createdBy = "Current User"
        self.photos = []
        self.annotations = []
    }
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

@Model
final class Photo {
    var id: UUID
    var title: String
    var photoDescription: String
    var createdAt: Date
    var updatedAt: Date
    var createdBy: String
    var location: String?
    var tags: [String] = []
    
    // Image data (CloudKit compatible)
    @Attribute(.externalStorage) var imageData: Data
    var thumbnailData: Data
    
    // Relationships
    var project: Project?
    var pois: [POI] = []
    
    init(title: String = "", description: String = "", imageData: Data, thumbnailData: Data) {
        self.id = UUID()
        self.title = title
        self.photoDescription = description
        self.createdAt = Date()
        self.updatedAt = Date()
        self.createdBy = "Current User"
        self.imageData = imageData
        self.thumbnailData = thumbnailData
        self.tags = []
        self.pois = []
    }
}

@Model
final class Annotation {
    var id: UUID
    var text: String
    var type: AnnotationType
    var createdAt: Date
    var createdBy: String
    
    var poi: POI?
    
    init(text: String, type: AnnotationType = .note) {
        self.id = UUID()
        self.text = text
        self.type = type
        self.createdAt = Date()
        self.createdBy = "Current User"
    }
}

enum AnnotationType: String, Codable, CaseIterable {
    case note = "Note"
    case warning = "Warning"
    case task = "Task"
    case photo = "Photo"
}

@Model
final class MapSource {
    var id: UUID
    var name: String
    var type: MapSourceType
    var url: String?
    var attribution: String
    var isActive: Bool
    var createdAt: Date
    
    var projects: [Project]
    
    init(name: String, type: MapSourceType, url: String? = nil, attribution: String = "") {
        self.id = UUID()
        self.name = name
        self.type = type
        self.url = url
        self.attribution = attribution
        self.isActive = true
        self.createdAt = Date()
        self.projects = []
    }
}

enum MapSourceType: String, Codable, CaseIterable {
    case standard = "Standard"
    case satellite = "Satellite"
    case hybrid = "Hybrid"
    case wms = "WMS"
    case wmts = "WMTS"
    case tileServer = "Tile Server"
}

@Model
final class Group {
    var id: UUID
    var name: String
    var groupDescription: String
    var createdAt: Date
    var isActive: Bool
    
    var projects: [Project]
    
    @Relationship(inverse: \User.groups)
    var members: [User]
    
    init(name: String, description: String = "") {
        self.id = UUID()
        self.name = name
        self.groupDescription = description
        self.createdAt = Date()
        self.isActive = true
        self.projects = []
        self.members = []
    }
}

@Model
final class User {
    var id: UUID
    var name: String
    var email: String
    var role: UserRole
    var createdAt: Date
    var lastActiveAt: Date
    
    var groups: [Group]
    
    init(name: String, email: String, role: UserRole = .member) {
        self.id = UUID()
        self.name = name
        self.email = email
        self.role = role
        self.createdAt = Date()
        self.lastActiveAt = Date()
        self.groups = []
    }
}

enum UserRole: String, Codable, CaseIterable {
    case admin = "Admin"
    case manager = "Manager"
    case member = "Member"
    case viewer = "Viewer"
}

@Model
final class MapLayer {
    var id: UUID
    var name: String
    var mapDescription: String
    var createdAt: Date
    var updatedAt: Date
    var isActive: Bool
    var isDefault: Bool
    
    // Map state persistence (per map)
    var lastMapCenterLatitude: Double?
    var lastMapCenterLongitude: Double?
    var lastMapSpanLatitudeDelta: Double?
    var lastMapSpanLongitudeDelta: Double?
    var lastMapType: Int? // Store MKMapType.rawValue
    
    // Map settings
    var showUserLocation: Bool
    var showTraffic: Bool
    var showPointsOfInterest: Bool
    var mapStyle: String // "standard", "satellite", "hybrid"
    
    // Relationships
    var project: Project?
    
    @Relationship(deleteRule: .nullify, inverse: \POI.map)
    var pois: [POI] = []
    
    init(name: String, description: String = "", isDefault: Bool = false) {
        self.id = UUID()
        self.name = name
        self.mapDescription = description
        self.createdAt = Date()
        self.updatedAt = Date()
        self.isActive = true
        self.isDefault = isDefault
        self.lastMapCenterLatitude = nil
        self.lastMapCenterLongitude = nil
        self.lastMapSpanLatitudeDelta = nil
        self.lastMapSpanLongitudeDelta = nil
        self.lastMapType = nil
        self.showUserLocation = true
        self.showTraffic = false
        self.showPointsOfInterest = true
        self.mapStyle = "standard"
        self.pois = []
    }
    
    // Map state convenience methods
    var savedMapRegion: MKCoordinateRegion? {
        guard let lat = lastMapCenterLatitude,
              let lon = lastMapCenterLongitude,
              let latDelta = lastMapSpanLatitudeDelta,
              let lonDelta = lastMapSpanLongitudeDelta else {
            return nil
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: lat, longitude: lon),
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }
    
    var savedMapType: MKMapType {
        guard let typeRawValue = lastMapType,
              let mapType = MKMapType(rawValue: UInt(typeRawValue)) else {
            return .standard
        }
        return mapType
    }
    
    func saveMapState(region: MKCoordinateRegion, mapType: MKMapType) {
        lastMapCenterLatitude = region.center.latitude
        lastMapCenterLongitude = region.center.longitude
        lastMapSpanLatitudeDelta = region.span.latitudeDelta
        lastMapSpanLongitudeDelta = region.span.longitudeDelta
        lastMapType = Int(mapType.rawValue)
        updatedAt = Date()
    }
}