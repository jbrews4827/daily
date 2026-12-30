import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@Observable
final class DailyStore {
    var tasks: [DailyTask] = []
    var completions: [TaskCompletion] = []
    var activeStopwatch: ActiveStopwatch?
    var selectedDate: Date = Date()
    var visibleMonth: Date = Date()
    var iCloudAvailable = false

    private let storageKey = "daily.project.snapshot"
    private let cloudStore = NSUbiquitousKeyValueStore.default
    private var cloudObserver: NSObjectProtocol?
    private var isApplyingRemoteChange = false
    private var lastUpdatedAt: Date = .distantPast

    init() {
        load()
        startCloudSync()
        updateIdleTimer()
    }

    deinit {
        if let cloudObserver {
            NotificationCenter.default.removeObserver(cloudObserver)
        }
    }

    var selectedDayKey: String {
        DayKey.make(from: selectedDate)
    }

    var isSelectedDateToday: Bool {
        Calendar.current.isDateInToday(selectedDate)
    }

    func completions(on date: Date) -> [TaskCompletion] {
        let key = DayKey.make(from: date)
        return completions.filter { $0.dayKey == key }
    }

    func completedTaskIDs(on date: Date) -> Set<UUID> {
        Set(completions(on: date).map(\.taskID))
    }

    func isCompleted(_ task: DailyTask, on date: Date) -> Bool {
        completedTaskIDs(on: date).contains(task.id)
    }

    func completedTasks(on date: Date) -> [DailyTask] {
        let ids = completedTaskIDs(on: date)
        return tasks.filter { ids.contains($0.id) }
    }

    func completionRatio(on date: Date) -> Double {
        guard !tasks.isEmpty else { return 0 }
        return Double(completedTaskIDs(on: date).count) / Double(tasks.count)
    }

    func addTask(title: String, colorHex: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        tasks.append(
            DailyTask(
                title: trimmed,
                colorHex: colorHex
            )
        )
        save()
    }

    func completion(for task: DailyTask, on date: Date) -> TaskCompletion? {
        completions(on: date).first { $0.taskID == task.id }
    }

    func updateTask(_ task: DailyTask) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index] = task
        save()
    }

    func moveTask(_ task: DailyTask, by offset: Int) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        let newIndex = index + offset
        guard tasks.indices.contains(newIndex) else { return }
        tasks.swapAt(index, newIndex)
        save()
    }

    func moveTasks(from source: IndexSet, to destination: Int) {
        tasks.move(fromOffsets: source, toOffset: destination)
        save()
    }

    func deleteTask(_ task: DailyTask) {
        tasks.removeAll { $0.id == task.id }
        completions.removeAll { $0.taskID == task.id }
        if activeStopwatch?.taskID == task.id {
            activeStopwatch = nil
        }
        save()
    }

    func startStopwatch(for task: DailyTask) {
        guard isSelectedDateToday else { return }
        guard !isCompleted(task, on: selectedDate) else { return }
        activeStopwatch = ActiveStopwatch(taskID: task.id)
        save()
    }

    func pauseStopwatch() {
        guard var stopwatch = activeStopwatch, !stopwatch.isPaused else { return }
        stopwatch.accumulatedSeconds = stopwatch.elapsedSeconds()
        stopwatch.isPaused = true
        activeStopwatch = stopwatch
        save()
    }

    func resumeStopwatch() {
        guard var stopwatch = activeStopwatch, stopwatch.isPaused else { return }
        stopwatch.startedAt = Date()
        stopwatch.isPaused = false
        activeStopwatch = stopwatch
        save()
    }

    func finishStopwatch() {
        guard let stopwatch = activeStopwatch else { return }
        let todayKey = DayKey.make(from: Date())
        if !completions.contains(where: { $0.taskID == stopwatch.taskID && $0.dayKey == todayKey }) {
            completions.append(
                TaskCompletion(
                    taskID: stopwatch.taskID,
                    dayKey: todayKey,
                    durationSeconds: stopwatch.elapsedSeconds()
                )
            )
        }
        activeStopwatch = nil
        save()
    }

    func cancelStopwatch() {
        activeStopwatch = nil
        save()
    }

    func uncompleteTask(_ task: DailyTask) {
        guard isSelectedDateToday else { return }
        let todayKey = DayKey.make(from: Date())
        completions.removeAll { $0.taskID == task.id && $0.dayKey == todayKey }
        save()
    }

    func selectDate(_ date: Date) {
        selectedDate = date
        visibleMonth = date
    }

    func shiftMonth(by value: Int) {
        if let next = Calendar.current.date(byAdding: .month, value: value, to: visibleMonth) {
            visibleMonth = next
        }
    }

    private func snapshot() -> AppSnapshot {
        AppSnapshot(
            tasks: tasks,
            completions: completions,
            activeStopwatch: activeStopwatch,
            updatedAt: lastUpdatedAt == .distantPast ? Date() : lastUpdatedAt
        )
    }

    private func apply(_ snapshot: AppSnapshot) {
        tasks = snapshot.tasks
        completions = snapshot.completions
        activeStopwatch = snapshot.activeStopwatch
        lastUpdatedAt = snapshot.updatedAt
        updateIdleTimer()
    }

    private func load() {
        let local = UserDefaults.standard.data(forKey: storageKey).flatMap(decode)
        let cloud = cloudStore.data(forKey: storageKey).flatMap(decode)
        if let chosen = preferredSnapshot(local: local, cloud: cloud) {
            apply(chosen)
            if let data = encode(chosen) {
                persistLocally(data)
            }
        }
        refreshCloudStatus()
    }

    private func preferredSnapshot(local: AppSnapshot?, cloud: AppSnapshot?) -> AppSnapshot? {
        switch (local, cloud) {
        case let (local?, cloud?):
            if local.updatedAt == cloud.updatedAt {
                return local.hasContent && !cloud.hasContent ? local : cloud
            }
            return local.updatedAt > cloud.updatedAt ? local : cloud
        case let (local?, nil):
            return local
        case let (nil, cloud?):
            return cloud
        default:
            return nil
        }
    }

    private func save() {
        guard !isApplyingRemoteChange else { return }
        lastUpdatedAt = Date()
        guard let data = encode(snapshot()) else { return }
        persistLocally(data)
        cloudStore.set(data, forKey: storageKey)
        cloudStore.synchronize()
        refreshCloudStatus()
        updateIdleTimer()
    }

    func updateIdleTimer(keepScreenOn: Bool? = nil) {
        #if os(iOS)
        let isRunning = activeStopwatch.map { !$0.isPaused } ?? false
        UIApplication.shared.isIdleTimerDisabled = keepScreenOn ?? isRunning
        #endif
    }

    private func refreshCloudStatus() {
        // iCloud Key-Value Storage needs a paid developer account. This personal team can only store on the device.
        iCloudAvailable = false
    }

    private func persistLocally(_ data: Data) {
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func startCloudSync() {
        cloudStore.synchronize()
        cloudObserver = NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: cloudStore,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleCloudChange()
            }
        }
    }

    private func handleCloudChange() {
        guard let data = cloudStore.data(forKey: storageKey),
              let snapshot = decode(data) else { return }
        if snapshot.updatedAt < lastUpdatedAt {
            return
        }
        isApplyingRemoteChange = true
        apply(snapshot)
        persistLocally(data)
        refreshCloudStatus()
        isApplyingRemoteChange = false
    }

    private func encode(_ snapshot: AppSnapshot) -> Data? {
        try? JSONEncoder().encode(snapshot)
    }

    private func decode(_ data: Data) -> AppSnapshot? {
        try? JSONDecoder().decode(AppSnapshot.self, from: data)
    }
}
