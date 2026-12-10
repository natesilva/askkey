import SwiftUI

private let labelWidth: CGFloat = 56
private let fieldWidth: CGFloat = 296
private let eyeWidth: CGFloat = 24

struct FailureLabel: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle")
            .foregroundStyle(.red)
    }
}

// shortcut: the field keeps one line and does not keep line breaks, until the window has a multi-line value field
struct SecretValueField: View {
    @Binding var text: String
    @Binding var isShown: Bool
    @FocusState.Binding var isFocused: Bool
    let isDefaultFocus: Bool

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if isShown {
                    TextField("", text: $text)
                } else {
                    SecureField("", text: $text)
                }
            }
            .multilineTextAlignment(.leading)
            .focused($isFocused)
            .defaultFocus($isFocused, isDefaultFocus)
            .frame(width: fieldWidth, alignment: .leading)
            .accessibilityLabel("Value")
            Button {
                isShown.toggle()
            } label: {
                Image(systemName: isShown ? "eye.slash" : "eye")
            }
            .buttonStyle(.borderless)
            .frame(width: eyeWidth)
            .help(isShown ? "Hide the value" : "Show the value")
            .accessibilityLabel(isShown ? "Hide the value" : "Show the value")
        }
        .onChange(of: isShown) { isFocused = true }
    }
}

struct SecretSheet<Content: View>: View {
    let model: SecretsModel
    let title: LocalizedStringKey
    let confirm: LocalizedStringKey
    let action: () -> Void
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.headline)
                .padding(.top, 16)
            Form {
                content
            }
            .formStyle(.grouped)
            if let message = model.message {
                FailureLabel(message: message)
                    .font(.callout)
                    .padding(.horizontal, 20)
            }
            HStack {
                Spacer()
                Button("Cancel") {
                    model.clearMessage()
                    dismiss()
                }
                Button(confirm, action: action)
                    .keyboardShortcut(.defaultAction)
            }
            .disabled(model.isBusy)
            .padding(20)
        }
        .frame(width: 480)
        .onAppear { model.clearMessage() }
    }
}

struct AddSecretForm: View {
    let model: SecretsModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var value = ""
    @State private var isValueShown = false
    @FocusState private var isNameFocused: Bool
    @FocusState private var isValueFocused: Bool

    var body: some View {
        SecretSheet(model: model, title: "Add Secret", confirm: "Add") {
            Task {
                if await model.add(name: name, value: value) {
                    dismiss()
                }
            }
        } content: {
            Section {
                HStack(spacing: 12) {
                    Text("Name").frame(width: labelWidth, alignment: .leading)
                    TextField("", text: $name)
                        .multilineTextAlignment(.leading)
                        .defaultFocus($isNameFocused, true)
                        .frame(width: fieldWidth, alignment: .leading)
                        .accessibilityLabel("Name")
                    Color.clear.frame(width: eyeWidth, height: 1)
                }
                HStack(spacing: 12) {
                    Text("Value").frame(width: labelWidth, alignment: .leading)
                    SecretValueField(
                        text: $value, isShown: $isValueShown, isFocused: $isValueFocused, isDefaultFocus: false)
                }
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Any process can see secret names. Do not put secret data in a name.")
                    Text("The value is kept on one line. Line breaks are not kept.")
                }
            }
        }
    }
}

struct ReplaceValueForm: View {
    let model: SecretsModel
    @Environment(\.dismiss) private var dismiss
    @State private var value = ""
    @State private var isValueShown = false
    @FocusState private var isValueFocused: Bool

    var body: some View {
        SecretSheet(model: model, title: "Replace Value", confirm: "Replace") {
            isValueFocused = false
            Task {
                if await model.replace(value: value) {
                    dismiss()
                }
            }
        } content: {
            Section {
                HStack(spacing: 12) {
                    Text("Value").frame(width: labelWidth, alignment: .leading)
                    SecretValueField(
                        text: $value, isShown: $isValueShown, isFocused: $isValueFocused, isDefaultFocus: true)
                }
            } footer: {
                Text("The value is kept on one line. Line breaks are not kept.")
            }
        }
    }
}
