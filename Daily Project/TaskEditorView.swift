import SwiftUI

struct TaskEditorView: View {
    @Environment(\.dismiss) private var dismiss

    var existingTask: DailyTask?
    var onSave: (String, String) -> Void

    @State private var title: String
    @State private var colorHex: String

    init(existingTask: DailyTask? = nil, onSave: @escaping (String, String) -> Void) {
        self.existingTask = existingTask
        self.onSave = onSave
        _title = State(initialValue: existingTask?.title ?? "")
        _colorHex = State(initialValue: existingTask?.colorHex ?? TaskPalette.colors[0])
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("할 일") {
                    TextField("예: 운동, 독서, 영어 공부", text: $title)
                }

                Section("달력 색상") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                        ForEach(TaskPalette.colors, id: \.self) { hex in
                            Button {
                                colorHex = hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 36, height: 36)
                                    .overlay {
                                        if colorHex == hex {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .navigationTitle(existingTask == nil ? "할 일 추가" : "할 일 수정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        onSave(title, colorHex)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
