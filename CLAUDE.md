# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

MapWorks is a SwiftUI-based iOS/macOS application using modern Apple frameworks:
- **UI Framework**: SwiftUI (declarative UI)
- **Data Persistence**: SwiftData (@Model macro-based persistence)
- **Platform Support**: iOS, iPadOS, macOS, visionOS (multi-platform)
- **Language**: Swift 5.9+ with upcoming features enabled
- **Build System**: Xcode project (no external package managers)

## Common Development Commands

### Building the Application

```bash
# Build for macOS
xcodebuild -project MapWorks.xcodeproj -scheme MapWorks -configuration Debug build

# Build for iOS Simulator
xcodebuild -project MapWorks.xcodeproj -scheme MapWorks -sdk iphonesimulator -configuration Debug build

# Clean build
xcodebuild -project MapWorks.xcodeproj -scheme MapWorks clean build
```

### Running Tests

```bash
# Run all tests
xcodebuild test -project MapWorks.xcodeproj -scheme MapWorks -destination 'platform=macOS'

# Run unit tests only
xcodebuild test -project MapWorks.xcodeproj -scheme MapWorks -destination 'platform=macOS' -only-testing:MapWorksTests

# Run UI tests only
xcodebuild test -project MapWorks.xcodeproj -scheme MapWorks -destination 'platform=macOS' -only-testing:MapWorksUITests

# Run tests on iOS Simulator
xcodebuild test -project MapWorks.xcodeproj -scheme MapWorks -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 15'

# Run a specific test
xcodebuild test -project MapWorks.xcodeproj -scheme MapWorks -only-testing:MapWorksTests/MapWorksTests/testExample
```

### Running the Application

For development, it's recommended to use Xcode:
```bash
open MapWorks.xcodeproj
```

For command-line execution:
```bash
# Run on macOS
xcodebuild -project MapWorks.xcodeproj -scheme MapWorks -configuration Debug -derivedDataPath build
open build/Build/Products/Debug/MapWorks.app

# Run on iOS Simulator
xcrun simctl boot "iPhone 15"
xcodebuild -project MapWorks.xcodeproj -scheme MapWorks -sdk iphonesimulator -configuration Debug -derivedDataPath build
xcrun simctl install booted build/Build/Products/Debug-iphonesimulator/MapWorks.app
xcrun simctl launch booted com.cedricziel.MapWorks
```

## Code Architecture

### Project Structure
```
MapWorks/
├── MapWorks/               # Main application
│   ├── MapWorksApp.swift   # App entry point with @main
│   ├── ContentView.swift   # Main UI view
│   ├── Item.swift          # SwiftData model
│   └── Assets.xcassets/    # Resources
├── MapWorksTests/          # Unit tests (Swift Testing framework)
└── MapWorksUITests/        # UI tests (XCTest framework)
```

### Key Architectural Patterns

1. **SwiftUI + SwiftData**: The app uses SwiftUI's declarative syntax with SwiftData for persistence
   - Models use `@Model` macro for automatic persistence
   - Views use `@Query` for reactive data fetching
   - ModelContainer is injected via environment

2. **Multi-platform Design**: Code uses `#if os()` conditionals for platform-specific UI
   - Shared codebase between iOS and macOS
   - Platform-specific navigation patterns (NavigationSplitView)

3. **Test Frameworks**:
   - Unit tests use Swift Testing (`@Test` macro) - the new testing framework
   - UI tests use XCTest (traditional framework) for UI automation

### App Capabilities

The app is configured with:
- **CloudKit**: iCloud container for data sync (com.cedricziel.MapWorks)
- **Push Notifications**: APS environment configured
- **Remote Notifications**: UIBackgroundModes configured

### Important Implementation Notes

1. **SwiftData Models**: When modifying data models in `Models.swift`, ensure they use the `@Model` macro and are properly registered in the ModelContainer

2. **Platform Compatibility**: Always test UI changes on both iOS and macOS targets as they use different navigation paradigms

3. **Location Services**: The app uses a custom `LocationManager` class for cross-platform location services:
   - macOS only supports `.authorizedAlways` permission
   - iOS supports both `.authorizedAlways` and `.authorizedWhenInUse`
   - Location permissions are properly configured in Info.plist and app entitlements
   - Maps automatically request location permission and center on user location

4. **Sandbox Configuration**: The app uses macOS App Sandbox with specific resource access:
   - Location services: Enabled (required for GPS functionality)
   - Camera: Enabled (for future POI photo features)
   - Contacts: Disabled (not needed for mapping functionality)
   - Network: Outgoing connections only (for map tiles and CloudKit)

5. **UI Architecture Notes**:
   - Avoid using `.searchable()` modifier in nested navigation contexts (causes toolbar conflicts)
   - Use custom search fields when inside TabView + NavigationSplitView combinations
   - Platform-specific UI elements are wrapped in `#if os()` conditionals

6. **CloudKit Integration**: The app has CloudKit entitlements but implementation is not yet added. When implementing, ensure proper error handling for network conditions

7. **Test Conventions**: 
   - Unit tests should use the new `@Test` attribute from Swift Testing
   - UI tests should follow XCTest conventions with proper accessibility identifiers

### Build Configurations

- **Debug**: Development builds with debugging symbols
- **Release**: Optimized production builds
- **Minimum Deployments**: iOS 17.6, macOS 14.6, visionOS 1.3

### Common Issues & Solutions

1. **Duplicate Toolbar Identifier Error**: 
   - Issue: `NSToolbar already contains an item with the identifier com.apple.SwiftUI.search`
   - Solution: Replace `.searchable()` with custom search UI when using TabView inside NavigationSplitView

2. **Sandbox Access Errors**:
   - Issue: `Process lacks sandbox access to poster API`
   - Solution: Disable unnecessary resource access (like Contacts) in Xcode project settings under "Signing & Capabilities" → "App Sandbox"

3. **Location Permission Issues**:
   - Ensure Info.plist contains proper usage descriptions
   - Check that sandbox location access is enabled
   - Use platform-specific permission handling (macOS vs iOS)

4. **SwiftUI Preview Issues**:
   - Models require proper ModelContainer setup in previews
   - Use `inMemory: true` for preview containers