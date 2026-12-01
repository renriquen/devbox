import SwiftUI

// The viewer's feedback and status pages.

struct FeedbackPage: View {
    @Environment(\.theme) private var t
    @State private var progress = 0.4
    @State private var dismissed = false
    @State private var retries = 0
    @State private var log = (1...6).map { "step \($0): done" }
    @State private var name = "sample-01"
    @State private var tags = ["alpha", "beta"]
    @State private var tagError: String?
    @State private var startOnLogin = true
    @State private var size = "Medium"

    private static let steps = ["Account", "Machine", "Finish"]
    private static let sizes: [(value: String, title: String, note: String?)] = [
        ("Small", "Small", "2 CPUs, 4 GB"), ("Medium", "Medium", "4 CPUs, 8 GB"), ("Large", "Large", "8 CPUs, 16 GB"),
    ]
    private static let tasks: [TaskList.Item] = [
        .init(title: "Make a key", status: .done),
        .init(title: "Start the machine", status: .running),
        .init(title: "Sign in", status: .waiting, detail: "Run this on the machine, then come back.",
              command: "sample-tool sign-in --code 1234"),
        .init(title: "Test the key", status: .failed, detail: "The test did not finish. Check the address and try again."),
        .init(title: "Install", status: .pending),
    ]

    var body: some View {
        GalleryPageBody(page: .feedback) {
            GalleryExample(title: "Step indicator",
                           detail: "Where a person is in a flow of a few steps: done, current and coming, each told by its mark and its words. Here on the second of three.",
                           code: "StepIndicator(steps:current:)") {
                StepIndicator(steps: Self.steps, current: 1)
                    .frame(maxWidth: 520)
            }
            GalleryExample(title: "Progress bar and spinner",
                           detail: "macOS's own bar for work under way, its percentage over it, or moving when the length is unknown; for a wait in a small place, our spinner: an open arc in an icon's square, turning, standing still under Reduce Motion.",
                           usage: [.dont("Show how much of something is used with the bar: a quantity that sits still is a Meter."),
                                   .do("Hide a spinner from VoiceOver where the words beside it say what waits."),
                                   .do("On a ground its accent ink is not held on, give it a tint the contract holds there.")],
                           code: "ProgressBar(value:label:)\nSpinner(size: .sm, .md)") {
                VStack(alignment: .leading, spacing: Space.s5) {
                    HStack(spacing: Space.s3) {
                        ProgressBar(value: progress, label: "Copying files")
                        TextButton(title: "More", icon: "plus", size: .sm, kind: .outline) {
                            progress = progress >= 1 ? 0 : min(1, progress + 0.15)
                        }
                    }
                    ProgressBar(value: nil, label: "Waiting for the machine")
                    HStack(spacing: Space.s5) {
                        Spinner(size: .sm)
                        Spinner(size: .md)
                    }
                }
                .frame(maxWidth: 420)
            }
            GalleryExample(title: "Notice",
                           detail: "An inline banner in each tone, its own icon saying the tone. The last has an action and a dismiss button.",
                           usage: [.do("For something that needs an answer or can be undone, float a FloatingNotice over the content instead.")],
                           code: "Notice(tone:title:message:onDismiss:) { actions }") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    Notice(tone: .info, title: "A new version is ready.")
                    Notice(tone: .success, title: "Saved.", message: "The settings take effect at the next start.")
                    Notice(tone: .warning, title: "The disk is almost full.",
                           message: "Less than a tenth of it is free. Remove what you no longer need, or the next install may stop part way.")
                    if dismissed {
                        TextButton(title: "Show the notice again", size: .sm, kind: .outline) { dismissed = false }
                    } else {
                        Notice(tone: .danger, title: retries == 0 ? "The test failed." : "The test failed again (\(retries)).",
                               message: "The machine did not answer.", onDismiss: { dismissed = true }) {
                            TextButton(title: "Retry", icon: "retry", size: .sm) { retries += 1 }
                        }
                    }
                }
                .frame(maxWidth: 560)
            }
            GalleryExample(title: "Copyable value",
                           detail: "A value a person copies out: on one line, cut in its middle, or wrapped and whole. Copy says Copied, then returns.",
                           usage: [.dont("Copy on the person's behalf: only their press on Copy puts the value on the pasteboard.")],
                           code: "CopyableValue(_:label:multiline:)") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    CopyableValue("machine.example:8000/a/long/path/that/is/cut/in/its/middle", label: "Address")
                    CopyableValue("sample-key aaaa bbbb cccc dddd eeee ffff gggg hhhh iiii jjjj kkkk llll mmmm nnnn oooo pppp qqqq rrrr not-a-real-key",
                                  label: "Public key", multiline: true)
                }
                .frame(maxWidth: 420)
            }
            GalleryExample(title: "Task list",
                           detail: "Steps a person watches, each with its state's mark; under a step, a detail, a command to copy or output.",
                           usage: [.do("Put the list on bg, surface or raised: its marks' colours are set on those grounds.")],
                           code: "TaskList(tasks: [TaskList.Item(title:status:detail:command:output:)])") {
                TaskList(tasks: Self.tasks)
                    .frame(maxWidth: 420)
            }
            GalleryExample(title: "Log box",
                           detail: "Streamed output in the monospace face. It keeps to its end as lines arrive, unless the reader scrolled up. Add some lines.",
                           code: "LogBox(lines:height:)") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    LogBox(lines: log, height: 120)
                    TextButton(title: "Add lines", icon: "plus", size: .sm, kind: .outline) {
                        let n = log.count
                        log += (n + 1...n + 3).map { "step \($0): done" }
                    }
                }
                .frame(maxWidth: 420)
            }
            GalleryExample(title: "Composed: a wizard step",
                           detail: "The pieces together as a wizard's step: its steps, fields, a radio group and a checkbox (the form is sent with Continue), a notice, then Back and Continue.",
                           code: "StepIndicator, Field, TextInput, TagInput, RadioGroup, Checkbox, Notice, TextButton",
                           ground: .bg) {
                wizardStep
            }
        }
    }

    private var wizardStep: some View {
        VStack(alignment: .leading, spacing: Space.s6) {
            StepIndicator(steps: Self.steps, current: 1)
            VStack(alignment: .leading, spacing: Space.s1) {
                Text("Set up the machine")
                    .font(.ui(TypeSize.xl, .medium)).foregroundStyle(t.text)
                    .accessibilityAddTraits(.isHeader)
                Text("Name it and choose how it starts. You can change these later.")
                    .font(.ui(TypeSize.sm)).foregroundStyle(t.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .top, spacing: Space.s5) {
                Field(label: "Name", hint: "Letters, digits and dashes.") {
                    TextInput(placeholder: "A name", text: $name, mono: true)
                }
                Field(label: "Tags", hint: "Return or a comma adds one.", error: tagError) {
                    TagInput(tags: $tags, placeholder: "Add a tag", validate: FormsPage.tagRule, error: $tagError)
                }
            }
            // No Field here: its reserved hint line would leave a gap over
            // the checkbox, and a radio group has no error to show there.
            VStack(alignment: .leading, spacing: Space.s2) {
                MicroLabel(text: "Size").accessibilityHidden(true)
                RadioGroup(options: Self.sizes, selection: $size, label: "Size")
            }
            Checkbox(isOn: $startOnLogin, label: "Start on login")
            Notice(tone: .info, title: "The machine starts once you continue.")
            HStack(spacing: Space.s3) {
                TextButton(title: "Back", icon: "back", kind: .outline) {}
                Spacer(minLength: 0)
                TextButton(title: "Continue", kind: .primary) {}
            }
        }
        .padding(Space.s7)
        .frame(maxWidth: SectionMetric.column, alignment: .leading)
        .background(t.surface, in: RoundedRectangle(cornerRadius: Metric.radiusLG))
        .overlay(RoundedRectangle(cornerRadius: Metric.radiusLG).strokeBorder(t.border, lineWidth: Line.hairline))
    }
}

struct StatusPage: View {
    @Environment(\.theme) private var t

    private static let states: [(kind: StatusMark.Kind, name: String, title: String)] = [
        (.ok, "ok", "Running"), (.idle, "idle", "Stopped"), (.working, "working", "Starting"),
        (.done, "done", "Finished"), (.attention, "attention", "Waiting for you"),
        (.failed, "failed", "Failed to start"), (.unknown, "unknown", "No answer"),
    ]

    var body: some View {
        GalleryPageBody(page: .status) {
            GalleryExample(title: "Status marks",
                           detail: "A state's mark: each has its own shape as well as its colour, so the state never rests on colour.",
                           usage: [.do("On a row under the pointer, pressed or picked, pass ink: a mark's own colour is set only on bg, surface and raised.")],
                           code: "StatusMark(kind: .ok, .idle, .working, .done, .attention, .failed, .unknown, size:ink:)") {
                HStack(spacing: Space.s5) {
                    ForEach(Self.states, id: \.name) { s in
                        VStack(spacing: Space.s1) {
                            StatusMark(kind: s.kind, size: Metric.iconMD)
                            GalleryVariant(".\(s.name)")
                        }
                    }
                }
            }
            GalleryExample(title: "Status label",
                           detail: "The mark with the caller's word for the state, in a row's size and a header's, on each ground it may sit on.",
                           usage: [.do("Say the state in the title: VoiceOver hears the title alone."),
                                   .do("Take small in a row, medium in a header."),
                                   .dont("Show the mark without its word.")],
                           code: "StatusLabel(kind:title:size: .sm, .md)") {
                HStack(alignment: .top, spacing: Space.s3) {
                    ForEach(GalleryTables.statusGrounds, id: \.name) { g in
                        VStack(alignment: .leading, spacing: Space.s2) {
                            ForEach(Self.states, id: \.name) { s in
                                StatusLabel(kind: s.kind, title: s.title)
                            }
                            StatusLabel(kind: .ok, title: "Running", size: .md)
                            StatusLabel(kind: .failed, title: "Failed", size: .md)
                            GalleryVariant(g.name)
                        }
                        .padding(Space.s5)
                        .frame(maxWidth: 180, alignment: .leading)
                        .background(t[keyPath: g.path], in: RoundedRectangle(cornerRadius: Metric.radiusMD))
                        .overlay(RoundedRectangle(cornerRadius: Metric.radiusMD).strokeBorder(t.border, lineWidth: Line.hairline))
                    }
                }
            }
        }
    }
}
