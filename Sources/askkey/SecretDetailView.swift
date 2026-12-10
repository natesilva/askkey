import AskKeyCore
import SwiftUI

struct SecretDetailView: View {
    let model: SecretsModel
    let name: SecretName
    @State private var isReplacing = false

    var body: some View {
        Form {
            Section("Value") {
                HStack(spacing: 8) {
                    Text(verbatim: shownText)
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        if model.shownValue == nil {
                            Task { await model.show() }
                        } else {
                            model.hide()
                        }
                    } label: {
                        Image(systemName: model.shownValue == nil ? "eye" : "eye.slash")
                    }
                    .buttonStyle(.borderless)
                    .help(model.shownValue == nil ? "Show the value" : "Hide the value")
                    .accessibilityLabel(model.shownValue == nil ? "Show the value" : "Hide the value")
                    .disabled(model.isBusy)
                }
                HStack(spacing: 8) {
                    Button("Copy") {
                        Task { await model.copy() }
                    }
                    Button("Replace Value…") { isReplacing = true }
                }
                .disabled(model.isBusy)
            }
            if let secret = model.selectedSecret, secret.created != nil || secret.modified != nil {
                Section("Dates") {
                    if let created = secret.created {
                        LabeledContent("Created") {
                            Text(created, format: Date.FormatStyle(date: .abbreviated, time: .shortened))
                        }
                    }
                    if let modified = secret.modified {
                        LabeledContent("Modified") {
                            Text(modified, format: Date.FormatStyle(date: .abbreviated, time: .shortened))
                        }
                    }
                }
            }
            if let message = model.message {
                Section {
                    FailureLabel(message: message)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(name.description)
        .sheet(isPresented: $isReplacing) {
            ReplaceValueForm(model: model)
        }
    }

    private var shownText: String {
        guard let shownValue = model.shownValue else {
            return String(repeating: "•", count: 16)
        }
        return String(decoding: shownValue, as: UTF8.self)
    }
}
