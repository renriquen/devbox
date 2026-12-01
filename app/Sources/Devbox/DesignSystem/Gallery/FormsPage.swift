import SwiftUI

/// The viewer's forms page: the form atoms in their states, live.
struct FormsPage: View {
    @Environment(\.theme) private var t
    @State private var name = ""
    @State private var port = "80a"
    @State private var path = ""
    @State private var plain = ""
    @State private var mono = ""
    @State private var secret = ""
    @State private var on = true
    @State private var off = false
    @State private var count = 10
    @State private var size = "Medium"
    @State private var mode = "Auto"
    @State private var notify = true
    @State private var retries = 3
    @State private var shell = "zsh"
    @State private var folder = ""
    @State private var query = "a query"
    @State private var searchAtRest = ""
    @State private var checkOn = true
    @State private var checkOff = false
    @State private var plan = "small"
    @State private var tags = ["alpha", "beta", "gamma"]
    @State private var tagError: String?

    static let plans: [(value: String, title: String, note: String?)] = [
        ("small", "Small", "For one project."),
        ("medium", "Medium", nil),
        ("large", "Large", "For several projects at once."),
    ]
    static let sizes: [(value: String, title: String)] = [("Small", "Small"), ("Medium", "Medium"), ("Large", "Large")]
    static let modes: [(value: String, title: String)] = [("Auto", "Auto"), ("Light", "Light"), ("Dark", "Dark")]
    static let shells: [(value: String, title: String)] = [
        ("zsh", "zsh"), ("bash", "bash"), ("fish", "fish"), ("sh", "sh"), ("nu", "nu"), ("tcsh", "tcsh"),
    ]

    var body: some View {
        GalleryPageBody(page: .forms) {
            GalleryExample(title: "Labelled field",
                           detail: "A label over the control and a line under it for a hint or an error; the line's room is kept, so the form never moves. With a hint, with an error (the control turns invalid), and disabled.",
                           usage: [.do("Put a control in a Field or a FormRow: VoiceOver names it by that label, not by its placeholder."),
                                   .dont("Show an error by the danger outline alone: say it in words on the field's line.")],
                           code: "Field(label:hint:error:) { control }") {
                HStack(alignment: .top, spacing: Space.s6) {
                    Field(label: "Name", hint: "Letters and digits.") {
                        TextInput(placeholder: "A name", text: $name)
                    }
                    Field(label: "Port", error: port.allSatisfy(\.isNumber) && !port.isEmpty ? nil : "Digits only.") {
                        TextInput(text: $port, mono: true)
                    }
                    Field(label: "Folder", hint: "Set by the server.") {
                        TextInput(placeholder: "None", text: $path)
                    }
                    .disabled(true)
                }
            }
            GalleryExample(title: "Text and secret fields",
                           detail: "One-line fields on the shared field look, in the UI face or the monospace one; the secret field masks what is typed. Each is a rung of the control ladder tall: the default, then small beside a small button.",
                           usage: [.do("Leave a field at medium, the default."),
                                   .dont("Go small outside a dense place: a list or table row, a toolbar, a header strip.")],
                           code: "TextInput(placeholder:text:mono:size:)\nSecretField(placeholder:text:size:)") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    HStack(spacing: Space.s4) {
                        TextInput(placeholder: "Plain", text: $plain).frame(maxWidth: 180)
                        TextInput(placeholder: "Mono", text: $mono, mono: true).frame(maxWidth: 180)
                        SecretField(placeholder: "Secret", text: $secret).frame(maxWidth: 180)
                    }
                    HStack(spacing: Space.s4) {
                        TextInput(placeholder: "Small", text: $plain, size: .sm).frame(maxWidth: 180)
                        SecretField(placeholder: "Small secret", text: $secret, size: .sm).frame(maxWidth: 180)
                        TextButton(title: "Small", size: .sm, kind: .outline) {}
                    }
                }
            }
            GalleryExample(title: "Switch",
                           detail: "macOS's own switch at its mini size, the accent when on. On, off and disabled.",
                           usage: [.do("Use a switch for a setting that takes effect the moment it is flipped."),
                                   .dont("Use it for a choice sent with a form's button: that is a checkbox.")],
                           code: "ToggleSwitch(isOn:label:)") {
                HStack(spacing: Space.s6) {
                    ToggleSwitch(isOn: $on, label: "On")
                    ToggleSwitch(isOn: $off, label: "Off")
                    ToggleSwitch(isOn: .constant(true), label: "Disabled").disabled(true)
                }
            }
            GalleryExample(title: "Checkbox",
                           detail: "macOS's own checkbox; a press on the box or its label flips it. On, off and disabled.",
                           usage: [.do("Use a checkbox for a choice sent with a form's button, or to tick several items in a list."),
                                   .dont("Use it for a setting that takes effect at once: that is a switch.")],
                           code: "Checkbox(isOn:label:)") {
                HStack(spacing: Space.s6) {
                    Checkbox(isOn: $checkOn, label: "On")
                    Checkbox(isOn: $checkOff, label: "Off")
                    Checkbox(isOn: .constant(true), label: "Disabled").disabled(true)
                }
            }
            GalleryExample(title: "Radio group",
                           detail: "One of a few options, a line each, through macOS's own group. An option may have a note under it.",
                           usage: [.do("Use a radio group for 2 to 5 options in a form."),
                                   .dont("List 6 or more this way: use a select menu.")],
                           code: "RadioGroup(options:selection:label:)") {
                RadioGroup(options: Self.plans, selection: $plan, label: "Plan")
            }
            GalleryExample(title: "Tag input",
                           detail: "Return or a comma adds a tag, and Backspace in the empty field removes the last. A refusal shows on the field's error line.",
                           code: "TagInput(tags:placeholder:validate:error:)") {
                Field(label: "Tags", hint: "Return or a comma adds one.", error: tagError) {
                    TagInput(tags: $tags, placeholder: "Add a tag", validate: Self.tagRule, error: $tagError)
                }
                .frame(maxWidth: 420)
            }
            GalleryExample(title: "Number stepper",
                           detail: "Less and More around the number, which keeps one width. Here 0 to 10 by 2, at its upper bound, so More is disabled.",
                           code: "NumberStepper(value:range:step:format:)") {
                NumberStepper(value: $count, range: 0...10, step: 2)
            }
            GalleryExample(title: "Select menu",
                           detail: "macOS's own pop-up menu, shown at rest as a field of a fixed width, so a longer choice is cut rather than widening it.",
                           usage: [.do("Use a select menu for 6 or more options, or where there is little room.")],
                           code: "SelectMenu(choices:selection:width:)") {
                SelectMenu(choices: Self.shells, selection: $shell)
            }
            GalleryExample(title: "Segmented choice",
                           detail: "A few options side by side; the picked one sits raised in the medium weight. One Tab stop, Left and Right move the choice. With fill, the options split the width evenly.",
                           usage: [.do("Use it for 2 to 4 short options that switch a view or a mode at once."),
                                   .dont("Use it for a choice in a form: that is a radio group.")],
                           code: "Segmented(options:selection:fill:)") {
                HStack(spacing: Space.s6) {
                    Segmented(options: Self.sizes, selection: $size)
                    Segmented(options: Self.modes, selection: $mode, fill: true).frame(width: 200)
                }
            }
            GalleryExample(title: "Form rows",
                           detail: "A settings or wizard page's rows in a list card: the label and an optional note at the left, the control at the right.",
                           code: "ListCard { FormRow(label:note:) { control } }") {
                ListCard {
                    FormRow(label: "Notifications", note: "When a task ends.") { ToggleSwitch(isOn: $notify) }
                    FormRow(label: "Retries") { NumberStepper(value: $retries, range: 0...5) }
                    FormRow(label: "Shell", note: "For new terminals.") { SelectMenu(choices: Self.shells, selection: $shell) }
                    FormRow(label: "Start folder") { TextInput(placeholder: "Home", text: $folder, mono: true).frame(maxWidth: 200) }
                }
            }
            GalleryExample(title: "Search field",
                           detail: "A search box on the field look: at rest with words at its end, and clearable, with a clear button while it holds text. It takes the keys on appearing only when asked.",
                           usage: [.do("Ask for focusOnAppear only on a picker opened to be typed in; elsewhere the window decides what has the keys.")],
                           code: "SearchField(placeholder:text:trailing:clearable:focusOnAppear:)") {
                VStack(alignment: .leading, spacing: Space.s3) {
                    SearchField(placeholder: "Search", text: $searchAtRest, trailing: "~/projects")
                    SearchField(placeholder: "Search", text: $query, clearable: true)
                }
                .frame(maxWidth: 360)
            }
        }
    }

    /// The sample TagInput's rule: letters, digits and dashes.
    static func tagRule(_ tag: String) -> String? {
        tag.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" } ? nil : "Letters, digits and dashes only."
    }
}
