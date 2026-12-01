import Testing
@testable import Devbox

// The design system viewer's semantic roles page lists every colour role
// Theme.Roles stores, read through Mirror, so a role added there and not
// to the viewer's tables (GalleryTables.roles) fails here; and the tables
// name no role that does not exist.

@Test func viewerListsEveryRoleAndNoOther() {
    let stored = Set(Mirror(reflecting: Theme().roles).children.compactMap { child -> String? in
        child.value is RGB ? child.label : nil
    })
    let listed = GalleryTables.roles.flatMap { $0.roles.map(\.name) }
    #expect(!stored.isEmpty, "Mirror found no stored roles")
    let missing = stored.subtracting(listed).sorted()
    let unknown = Set(listed).subtracting(stored).sorted()
    let twice = Dictionary(grouping: listed, by: { $0 }).filter { $0.value.count > 1 }.keys.sorted()
    #expect(missing.isEmpty, "roles the viewer does not list: \(missing)")
    #expect(unknown.isEmpty, "the viewer lists roles Theme.Roles does not have: \(unknown)")
    #expect(twice.isEmpty, "the viewer lists these roles twice: \(twice)")
}
