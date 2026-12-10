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
                    } else if model.groups.allSatisfy({ $0.secrets.isEmpty }) {
                        Text("No results").foregroundStyle(.secondary)
                    }
                    ForEach(model.groups) { group in
                        if let title = group.title {
                            Section(title.text) { rows(group) }
                        } else {
                            Section { rows(group) }
                        }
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
                .padding(.vertical, 8)
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 320)
            .frame(minWidth: 200, idealWidth: 240, maxWidth: 320)
            .toolbar(removing: .sidebarToggle)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Menu {
                        Picker("Sort by", selection: sortField) {
                            ForEach(model.availableFields, id: \.self) { Text($0.text).tag($0) }
                        }
                        .pickerStyle(.inline)
                        Divider()
                        Picker("Order", selection: sortAscending) {
                            Text("Ascending").tag(true)
                            Text("Descending").tag(false)
                        }
                        .pickerStyle(.inline)
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }
                    .help("Sort")
                    .accessibilityLabel("Sort")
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

    private var sortField: Binding<SecretsModel.SortField> {
        Binding { model.sort.field } set: { model.setSort(.init(field: $0, ascending: model.sort.ascending)) }
    }

    private var sortAscending: Binding<Bool> {
        Binding { model.sort.ascending } set: { model.setSort(.init(field: model.sort.field, ascending: $0)) }
    }

    @ViewBuilder private func rows(_ group: SecretsModel.Group) -> some View {
        ForEach(group.secrets, id: \.name) { secret in
            Text(verbatim: secret.name.description)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .tag(SecretsModel.Selection.secret(secret.name))
        }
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

extension SecretsModel.SortField {
    var text: LocalizedStringKey {
        switch self {
        case .name: "Name"
        case .created: "Created"
        case .modified: "Modified"
        }
    }
}

extension SecretsModel.GroupTitle {
    var text: LocalizedStringKey {
        switch self {
        case .today: "Today"
        case .yesterday: "Yesterday"
        case .thisWeek: "This Week"
        case .earlier: "Earlier"
        }
    }
}
