import SwiftUI
import Playgrounds

struct ContentView: View {
    @State private var store = DailyStore()
    @State private var isAddingTask = false
    @State private var editingTask: DailyTask?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                CalendarSection(store: store)
                TaskSection(
                    store: store,
                    onAdd: { isAddingTask = true },
                    onEdit: { editingTask = $0 }
                )
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("매일 기록")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Label(
                        store.iCloudAvailable ? "iCloud 저장" : "로컬 저장",
                        systemImage: store.iCloudAvailable ? "icloud.fill" : "icloud.slash"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .labelStyle(.titleAndIcon)
                }
            }
            .sheet(isPresented: $isAddingTask) {
                TaskEditorView { title, color in
                    store.addTask(title: title, colorHex: color)
                }
            }
            .sheet(item: $editingTask) { task in
                TaskEditorView(existingTask: task) { title, color in
                    var updated = task
                    updated.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
                    updated.colorHex = color
                    store.updateTask(updated)
                }
            }
            .onChange(of: scenePhase) { _, phase in
                store.updateIdleTimer(keepScreenOn: phase == .active ? nil : false)
            }
        }
    }
}

#Preview {
    ContentView()
}
