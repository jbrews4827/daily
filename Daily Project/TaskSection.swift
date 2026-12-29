import SwiftUI

struct TaskSection: View {
    @Bindable var store: DailyStore
    var onAdd: () -> Void
    var onEdit: (DailyTask) -> Void

    @State private var taskToDelete: DailyTask?
    @State private var taskToUncomplete: DailyTask?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if let stopwatch = store.activeStopwatch, let task = store.tasks.first(where: { $0.id == stopwatch.taskID }) {
                ActiveStopwatchCard(store: store, task: task, stopwatch: stopwatch)
            }

            if store.tasks.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(store.tasks) { task in
                        TaskRow(
                            task: task,
                            recordedSeconds: store.completion(for: task, on: store.selectedDate)?.durationSeconds,
                            isCompleted: store.isCompleted(task, on: store.selectedDate),
                            isRunning: store.activeStopwatch?.taskID == task.id,
                            canStart: store.isSelectedDateToday && store.activeStopwatch == nil,
                            isToday: store.isSelectedDateToday,
                            canMoveUp: store.tasks.first?.id != task.id,
                            canMoveDown: store.tasks.last?.id != task.id,
                            onStart: { store.startStopwatch(for: task) },
                            onUncomplete: { taskToUncomplete = task },
                            onMoveUp: { store.moveTask(task, by: -1) },
                            onMoveDown: { store.moveTask(task, by: 1) },
                            onEdit: { onEdit(task) },
                            onDelete: { taskToDelete = task }
                        )
                        .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .alert("할 일을 삭제할까요?", isPresented: deleteAlertPresented, presenting: taskToDelete) { task in
            Button("삭제", role: .destructive) {
                store.deleteTask(task)
            }
            Button("닫기", role: .cancel) {}
        } message: { task in
            Text("'\(task.title)'와 모든 완료 기록이 삭제됩니다.")
        }
        .alert("완료를 취소할까요?", isPresented: uncompleteAlertPresented, presenting: taskToUncomplete) { task in
            Button("완료 취소", role: .destructive) {
                store.uncompleteTask(task)
            }
            Button("닫기", role: .cancel) {}
        } message: { task in
            Text("오늘 '\(task.title)' 완료 기록이 취소됩니다.")
        }
    }

    private var deleteAlertPresented: Binding<Bool> {
        Binding(
            get: { taskToDelete != nil },
            set: { if !$0 { taskToDelete = nil } }
        )
    }

    private var uncompleteAlertPresented: Binding<Bool> {
        Binding(
            get: { taskToUncomplete != nil },
            set: { if !$0 { taskToUncomplete = nil } }
        )
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(dayTitle)
                    .font(.title3.weight(.semibold))
                Text(progressText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: onAdd) {
                Label("할 일 추가", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.accentColor, in: Capsule())
                    .foregroundStyle(.white)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "checklist")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("매일 할 일을 추가해 보세요")
                .font(.headline)
            Text("시작하면 스탑워치가 돌아가고, 완료를 누르면 기록됩니다.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 32)
    }

    private var dayTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "M월 d일 EEEE"
        return formatter.string(from: store.selectedDate)
    }

    private var progressText: String {
        let done = store.completedTaskIDs(on: store.selectedDate).count
        return "\(done)/\(store.tasks.count) 완료"
    }
}

private struct TaskRow: View {
    let task: DailyTask
    let recordedSeconds: Int?
    let isCompleted: Bool
    let isRunning: Bool
    let canStart: Bool
    let isToday: Bool
    let canMoveUp: Bool
    let canMoveDown: Bool
    var onStart: () -> Void
    var onUncomplete: () -> Void
    var onMoveUp: () -> Void
    var onMoveDown: () -> Void
    var onEdit: () -> Void
    var onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(task.color)
                .frame(width: 12, height: 12)

            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .font(.body.weight(.semibold))
                    .strikethrough(isCompleted)
                if let recordedSeconds {
                    Text(recordedSeconds.stopwatchText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if isCompleted {
                HStack(spacing: 8) {
                    Label("완료", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(task.color)
                    if isToday {
                        Button("취소", action: onUncomplete)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.secondary.opacity(0.15), in: Capsule())
                            .foregroundStyle(.primary)
                    }
                }
            } else if isRunning {
                Text("진행 중")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(task.color)
            } else if isToday {
                Button("시작", action: onStart)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(canStart ? task.color : Color.secondary.opacity(0.25), in: Capsule())
                    .foregroundStyle(.white)
                    .disabled(!canStart)
            } else {
                Text("미완료")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(.background, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contextMenu {
            if canMoveUp {
                Button("위로 이동", action: onMoveUp)
            }
            if canMoveDown {
                Button("아래로 이동", action: onMoveDown)
            }
            if isCompleted && isToday {
                Button("완료 취소", action: onUncomplete)
            }
            Button("수정", action: onEdit)
            Button("삭제", role: .destructive, action: onDelete)
        }
    }
}

private struct ActiveStopwatchCard: View {
    @Bindable var store: DailyStore
    let task: DailyTask
    let stopwatch: ActiveStopwatch

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let elapsed = stopwatch.elapsedSeconds(at: context.date)
            VStack(spacing: 12) {
                HStack {
                    Circle()
                        .fill(task.color)
                        .frame(width: 10, height: 10)
                    Text(task.title)
                        .font(.headline)
                    Spacer()
                    Text(stopwatch.isPaused ? "일시정지" : "진행 중")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(task.color)
                }

                Text(elapsed.stopwatchText)
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .monospacedDigit()

                HStack(spacing: 10) {
                    Button(stopwatch.isPaused ? "계속" : "일시정지") {
                        if stopwatch.isPaused {
                            store.resumeStopwatch()
                        } else {
                            store.pauseStopwatch()
                        }
                    }
                    .buttonStyle(.bordered)

                    Button("완료") {
                        store.finishStopwatch()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(task.color)

                    Button("취소", role: .destructive) {
                        store.cancelStopwatch()
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(16)
            .background(task.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }
}
