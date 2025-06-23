//
//  ImageManager.swift
//  MapWorks
//
//  Created by Cedric Ziel on 23.06.25.
//

import Foundation
#if os(iOS)
import UIKit
#else
import AppKit
#endif

class ImageManager {
    static let shared = ImageManager()
    
    private init() {}
    
    private var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
    }
    
    private var imagesDirectory: URL {
        let url = documentsDirectory.appendingPathComponent("Images")
        
        // Create directory if it doesn't exist
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        
        return url
    }
    
    private var thumbnailsDirectory: URL {
        let url = documentsDirectory.appendingPathComponent("Thumbnails")
        
        // Create directory if it doesn't exist
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        
        return url
    }
    
    // MARK: - Save Images
    
    #if os(iOS)
    func saveImage(_ image: UIImage, for poiId: UUID) -> (imagePath: String?, thumbnailPath: String?) {
        let imageFileName = "\(poiId.uuidString).jpg"
        let thumbnailFileName = "\(poiId.uuidString)_thumb.jpg"
        
        let imageURL = imagesDirectory.appendingPathComponent(imageFileName)
        let thumbnailURL = thumbnailsDirectory.appendingPathComponent(thumbnailFileName)
        
        // Save full image
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            return (nil, nil)
        }
        
        // Save thumbnail
        let thumbnail = createThumbnail(from: image, size: CGSize(width: 150, height: 150))
        guard let thumbnailData = thumbnail.jpegData(compressionQuality: 0.7) else {
            return (nil, nil)
        }
        
        do {
            try imageData.write(to: imageURL)
            try thumbnailData.write(to: thumbnailURL)
            return (imageFileName, thumbnailFileName)
        } catch {
            print("Failed to save image: \(error)")
            return (nil, nil)
        }
    }
    
    private func createThumbnail(from image: UIImage, size: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
    #else
    func saveImage(_ image: NSImage, for poiId: UUID) -> (imagePath: String?, thumbnailPath: String?) {
        let imageFileName = "\(poiId.uuidString).jpg"
        let thumbnailFileName = "\(poiId.uuidString)_thumb.jpg"
        
        let imageURL = imagesDirectory.appendingPathComponent(imageFileName)
        let thumbnailURL = thumbnailsDirectory.appendingPathComponent(thumbnailFileName)
        
        // Convert NSImage to JPEG data
        guard let tiffData = image.tiffRepresentation,
              let bitmapRep = NSBitmapImageRep(data: tiffData),
              let imageData = bitmapRep.representation(using: .jpeg, properties: [.compressionFactor: 0.8]) else {
            return (nil, nil)
        }
        
        // Create and save thumbnail
        let thumbnail = createThumbnail(from: image, size: CGSize(width: 150, height: 150))
        guard let thumbnailTiff = thumbnail.tiffRepresentation,
              let thumbnailBitmapRep = NSBitmapImageRep(data: thumbnailTiff),
              let thumbnailData = thumbnailBitmapRep.representation(using: .jpeg, properties: [.compressionFactor: 0.7]) else {
            return (nil, nil)
        }
        
        do {
            try imageData.write(to: imageURL)
            try thumbnailData.write(to: thumbnailURL)
            return (imageFileName, thumbnailFileName)
        } catch {
            print("Failed to save image: \(error)")
            return (nil, nil)
        }
    }
    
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
    
    // MARK: - Load Images
    
    #if os(iOS)
    func loadImage(from fileName: String?) -> UIImage? {
        guard let fileName = fileName else { return nil }
        let imageURL = imagesDirectory.appendingPathComponent(fileName)
        return UIImage(contentsOfFile: imageURL.path)
    }
    
    func loadThumbnail(from fileName: String?) -> UIImage? {
        guard let fileName = fileName else { return nil }
        let thumbnailURL = thumbnailsDirectory.appendingPathComponent(fileName)
        return UIImage(contentsOfFile: thumbnailURL.path)
    }
    #else
    func loadImage(from fileName: String?) -> NSImage? {
        guard let fileName = fileName else { return nil }
        let imageURL = imagesDirectory.appendingPathComponent(fileName)
        return NSImage(contentsOfFile: imageURL.path)
    }
    
    func loadThumbnail(from fileName: String?) -> NSImage? {
        guard let fileName = fileName else { return nil }
        let thumbnailURL = thumbnailsDirectory.appendingPathComponent(fileName)
        return NSImage(contentsOfFile: thumbnailURL.path)
    }
    #endif
    
    // MARK: - Delete Images
    
    func deleteImages(for poiId: UUID) {
        let imageFileName = "\(poiId.uuidString).jpg"
        let thumbnailFileName = "\(poiId.uuidString)_thumb.jpg"
        
        let imageURL = imagesDirectory.appendingPathComponent(imageFileName)
        let thumbnailURL = thumbnailsDirectory.appendingPathComponent(thumbnailFileName)
        
        try? FileManager.default.removeItem(at: imageURL)
        try? FileManager.default.removeItem(at: thumbnailURL)
    }
    
    // MARK: - Utility
    
    func imageExists(for fileName: String?) -> Bool {
        guard let fileName = fileName else { return false }
        let imageURL = imagesDirectory.appendingPathComponent(fileName)
        return FileManager.default.fileExists(atPath: imageURL.path)
    }
}