import AppKit
import Combine
import Foundation

/// User-visible state of the update surface in the community fork.
///
/// The upstream project ships Sparkle with a feed and EdDSA key owned by the
/// original author. This fork intentionally disables Sparkle so a community
/// build can never install an upstream binary over its localized/redesigned
/// UI. Updates are distributed through the fork's GitHub Releases page.
enum UpdateStatus: Equatable {
    case idle
    case checking
    case upToDate
    case communityBuild
    case updateAvailable(version: String)
    case failed(String)
}

@MainActor
final class UpdateManager: NSObject, ObservableObject {
    @Published private(set) var status: UpdateStatus = .communityBuild
    @Published private(set) var lastCheckedAt: Date?
    @Published private(set) var hasUnattendedUpdate = false

    var hasPendingUpdate: Bool {
        if case .updateAvailable = status { return true }
        return false
    }

    func startUpdaterIfNeeded() {
        // No background updater runs in this fork.
    }

    func checkForUpdates() {
        status = .checking
        DispatchQueue.main.async { [weak self] in
            self?.status = .communityBuild
            self?.lastCheckedAt = Date()
        }
    }

    func openReleasesPage() {
        if let url = URL(
            string: "https://github.com/lokiand0628/AudioOrbit/releases"
        ) {
            NSWorkspace.shared.open(url)
        }
    }
}
