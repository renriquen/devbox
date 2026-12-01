import SwiftUI

// The viewer's meters and tables pages.

struct MetersPage: View {
    @State private var used = 0.7

    var body: some View {
        GalleryPageBody(page: .meters) {
            GalleryExample(title: "Meter",
                           detail: "The label and the value's words over the track. At its warning point the used part turns warning's colour and a warning icon says so. Press More to pass it; the last gives no words, so it shows the percentage.",
                           code: "Meter(value:label:valueText:warnAt:)") {
                VStack(alignment: .leading, spacing: Space.s5) {
                    HStack(spacing: Space.s4) {
                        Meter(value: used, label: "Memory", valueText: String(format: "%.1f of 8 GB", used * 8))
                        TextButton(title: "More", icon: "plus", size: .sm, kind: .outline) {
                            used = used >= 0.99 ? 0.5 : min(1, used + 0.1)
                        }
                    }
                    Meter(value: 0.95, label: "Disk", valueText: "57 of 60 GB")
                    Meter(value: 0.35, label: "Quota")
                }
                .frame(maxWidth: 420)
            }
            GalleryExample(title: "Compact meter",
                           detail: "Without its line of words, for a table cell or a row. The warning icon's slot is kept, so meters in a column line up. Below and past the warning point.",
                           code: "Meter(value:compact: true)") {
                HStack(spacing: Space.s6) {
                    Meter(value: 0.3, compact: true).frame(width: 120)
                    Meter(value: 0.93, compact: true).frame(width: 120)
                }
            }
        }
    }
}

struct TablesPage: View {
    @State private var processes = Self.sample

    struct SampleProcess: Identifiable {
        var id: Int { pid }
        var name: String
        var command: String
        var pid: Int
        var cpu: Double
        var memory: String
    }

    private static let sample: [SampleProcess] = [
        .init(name: "web", command: "sample-server --port 8000 --root /srv/sample/web/public", pid: 4120, cpu: 0.12, memory: "182 MB"),
        .init(name: "worker", command: "sample-worker --queue jobs --threads 4", pid: 4133, cpu: 0.94, memory: "1.2 GB"),
        .init(name: "watcher", command: "sample-watch src/", pid: 4187, cpu: 0.03, memory: "36 MB"),
    ]

    private static let columns: [CardColumn] = [
        CardColumn(title: "Name", width: .flexible(min: 60)),
        CardColumn(title: "Command", width: .flexible(min: 100)),
        .numbers("PID", width: 48),
        CardColumn(title: "CPU", width: .fixed(90)),
        .numbers("Memory", width: 64),
        .action,
    ]

    var body: some View {
        GalleryPageBody(page: .tables) {
            GalleryExample(title: "Table",
                           detail: "Columns fixed or flexible; numbers trailing in tabular digits; a long command cut in its middle, whole in its tooltip; a stop action at each row's end. Press one.",
                           usage: [.do("Make the action column the last, untitled: VoiceOver reads a row's cells as one, then its action.")],
                           code: "CardTable(columns: [CardColumn(title:width:), .numbers(_:width:), .action],\n          rows:empty:) { row in CardCell(_:middle:mono:); ... }") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    table(processes)
                    TextButton(title: "Restore the rows", icon: "retry", size: .sm, kind: .outline) { processes = Self.sample }
                        .disabled(processes.count == Self.sample.count)
                }
            }
            GalleryExample(title: "Empty table",
                           detail: "With no rows: the column names, and one line under them that says so.",
                           code: "CardTable(columns:rows: [], empty:)") {
                table([])
            }
        }
    }

    private func table(_ rows: [SampleProcess]) -> some View {
        CardTable(columns: Self.columns, rows: rows, empty: "No processes.") { p in
            CardCell(p.name)
            CardCell(p.command, middle: true, mono: true)
            CardCell(String(p.pid))
            Meter(value: p.cpu, valueText: "\(Int((p.cpu * 100).rounded()))%", compact: true)
            CardCell(p.memory)
            IconButton(icon: "stop", help: "Stop \(p.name)") {
                processes.removeAll { $0.pid == p.pid }
            }
        }
    }
}
