import Foundation
import Testing
@testable import StowbarCore

struct StashLocationsTests {
    @Test
    func resolvesCurrentApplicationSupportDirectory() {
        let baseDirectory = URL(fileURLWithPath: "/tmp/Application Support", isDirectory: true)

        let directory = StashLocations.appSupportDirectory(in: baseDirectory)

        #expect(directory == baseDirectory.appendingPathComponent("Stowbar", isDirectory: true))
    }
}
