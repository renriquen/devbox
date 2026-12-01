import AppKit
import SwiftUI

/// A checklist of work that happens in steps a person watches (make a key,
/// test it, start a machine): one line per step, its mark then its title,
/// and under the title, when given, a detail that wraps (why it failed,
/// what to do) in the faint text, then a command to copy (CopyableValue)
/// or output (LogBox).
///
/// The mark (StatusMark) says the state, never colour alone: pending, a
/// hollow circle in the faint text; running, a Spinner (a turning arc,
/// still under Reduce Motion) in the accent's icon colour; done, a check in
/// the success colour; failed, an x in danger's;
/// waiting on the person, the warning mark in warning's. These are mark
/// roles the contract sets on the bg, surface and raised grounds: put the
/// list on one of them.
/// Titles are in the soft text, the running one in the body text and a
/// failed one in danger's words. VoiceOver hears each step's title and
/// state in a word as one element, then its detail and what is under it.
struct TaskList: View {
    /// Where a step is.
    enum Status {
        case pending, running, done, failed, waiting

        /// The state in a word, as VoiceOver says it.
        var word: String {
            switch self {
            case .pending: "pending"
            case .running: "running"
            case .done: "done"
            case .failed: "failed"
            case .waiting: "waiting"
            }
        }

        /// The mark that says it.
        var mark: StatusMark.Kind {
            switch self {
            case .pending: .idle
            case .running: .working
            case .done: .done
            case .failed: .failed
            case .waiting: .attention
            }
        }
    }

    /// One step of the list.
    struct Item: Identifiable {
        var id: String
        var title: String
        var status: Status
        var detail: String?
        /// A command to run by hand, shown to copy.
        var command: String?
        /// Output to show under it, in a LogBox.
        var output: [String]?

        init(id: String? = nil, title: String, status: Status, detail: String? = nil,
             command: String? = nil, output: [String]? = nil) {
            self.id = id ?? title
            self.title = title
            self.status = status
            self.detail = detail
            self.command = command
            self.output = output
        }
    }

    @Environment(\.theme) private var t
    var tasks: [Item]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s3) {
            ForEach(tasks) { task in
                row(task)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func row(_ task: Item) -> some View {
        let halfCap = NSFont.systemFont(ofSize: TypeSize.md).capHeight / 2
        return VStack(alignment: .leading, spacing: Space.s1) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
                StatusMark(kind: task.status.mark, size: Metric.iconSM)
                    // The mark's middle on the middle of the title's capitals.
                    .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + halfCap }
                Text(task.title)
                    .font(.ui(TypeSize.md))
                    .foregroundStyle(titleInk(task.status))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(task.title), \(task.status.word)")
            if task.detail != nil || task.command != nil || task.output != nil {
                VStack(alignment: .leading, spacing: Space.s2) {
                    if let detail = task.detail, !detail.isEmpty {
                        Text(detail)
                            .font(.ui(TypeSize.sm))
                            .foregroundStyle(t.textFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let command = task.command {
                        CopyableValue(command, label: "Command")
                    }
                    if let output = task.output {
                        LogBox(lines: output)
                    }
                }
                // Under the title, clear of the mark's column.
                .padding(.leading, Metric.iconSM + Space.s3)
            }
        }
    }

    private func titleInk(_ status: Status) -> Color {
        switch status {
        case .running: t.text
        case .failed: t.dangerText
        case .pending, .done, .waiting: t.textSoft
        }
    }
}
