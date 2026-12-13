import SwiftUI

struct SidebarView: View {
    @Environment(AppState.self) private var app
    @Environment(SearchModel.self) private var search
    @AppStorage("sidebar.correspondents") private var showCorrespondents = true
    @AppStorage("sidebar.types") private var showTypes = true
    @AppStorage("sidebar.tags") private var showTags = true

    var body: some View {
        @Bindable var search = search
        List(selection: $search.filter) {
            Section("Bibliothek") {
                Label("Alle Dokumente", systemImage: "doc.on.doc")
                    .tag(SidebarItem.all)
                Label("Posteingang", systemImage: "tray")
                    .tag(SidebarItem.inbox)
            }

            if !app.correspondents.isEmpty {
                Section("Korrespondenten", isExpanded: $showCorrespondents) {
                    ForEach(app.correspondents) { c in
                        row(c.name, systemImage: "person", count: c.documentCount)
                            .tag(SidebarItem.correspondent(c.id))
                    }
                }
            }

            if !app.documentTypes.isEmpty {
                Section("Dokumenttypen", isExpanded: $showTypes) {
                    ForEach(app.documentTypes) { t in
                        row(t.name, systemImage: "doc.text", count: t.documentCount)
                            .tag(SidebarItem.documentType(t.id))
                    }
                }
            }

            if !app.tags.isEmpty {
                Section("Tags", isExpanded: $showTags) {
                    ForEach(app.tags) { tag in
                        Label {
                            Text(tag.name)
                        } icon: {
                            Circle()
                                .fill(tag.swiftColor)
                                .frame(width: 10, height: 10)
                        }
                        .badge(tag.documentCount ?? 0)
                        .tag(SidebarItem.tag(tag.id))
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func row(_ name: String, systemImage: String, count: Int?) -> some View {
        Label(name, systemImage: systemImage)
            .badge(count ?? 0)
    }
}
