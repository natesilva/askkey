import AppKit
import AskKeyCore
import SwiftUI

struct SecretsSplitView: View {
    @Bindable var model: SecretsModel
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                SwiftUI.List(selection: selection) {
                    if model.secrets.isEmpty {
                        Text("No secrets").foregroundStyle(.secondary)
                    } else if model.visibleSecrets.isEmpty {
                        Text("No results").foregroundStyle(.secondary)
                    }
                    ForEach(model.visibleSecrets, id: \.name) { secret in
                        Text(verbatim: secret.name.description)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .tag(SecretsModel.Selection.secret(secret.name))
                    }
                }
                .listStyle(.sidebar)
                .searchable(text: $model.query, placement: .sidebar, prompt: "Search")
                .searchFocused($isSearchFocused)
                Divider()
                Button {
                    model.select(.setup)
                } label: {
                    Label("Setup", systemImage: "gearshape")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.borderless)
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 320)
            .toolbar(removing: .sidebarToggle)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        model.isAdding = true
                    } label: {
                        Label("Add Secret", systemImage: "plus")
                    }
                }
            }
        } detail: {
            detail
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        if model.selectedName != nil {
                            Button {
                                Task { await model.delete() }
                            } label: {
                                Label("Delete Secret", systemImage: "trash")
                            }
                            .disabled(model.isBusy)
                        }
                    }
                }
        }
        .frame(minWidth: 640, minHeight: 400)
        .sheet(isPresented: $model.isAdding) {
            AddSecretForm(model: model)
        }
        .onChange(of: model.findRequested) {
            guard model.findRequested else { return }
            isSearchFocused = true
            model.findRequested = false
        }
        .onDisappear { model.hide() }
    }

    private var selection: Binding<SecretsModel.Selection?> {
        Binding { model.selection } set: { model.select($0) }
    }

    @ViewBuilder private var detail: some View {
        if model.secrets.isEmpty {
            SetupPage(add: { model.isAdding = true }, message: model.message)
        } else if model.selection == .setup {
            SetupPage(add: nil, message: model.message)
        } else if let name = model.selectedName {
            SecretDetailView(model: model, name: name)
        } else {
            ContentUnavailableView(
                "Select a secret",
                systemImage: "key",
                description: Text("Choose a secret from the list, or add one."))
                .navigationTitle("Secrets")
        }
    }
}
