import Foundation
import SwiftUI

struct DailyTask: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var durationMinutes: Int
    var colorHex: String

    init(
        id: UUID = UUID(),
        title: String,
        durationMinutes: Int = 0,
        colorHex: String
    ) {
        self.id = id
        self.title = title
        self.durationMinutes = durationMinutes
        self.colorHex = colorHex
    }

    var color: Color {
        Color(hex: colorHex)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        durationMinutes = try container.decodeIfPresent(Int.self, forKey: .durationMinutes) ?? 0
        colorHex = try container.decode(String.self, forKey: .colorHex)
    }
}

struct TaskCompletion: Identifiable, Codable, Hashable {
    var id: UUID
    var taskID: UUID
    var dayKey: String
    var completedAt: Date
    var durationSeconds: Int

    init(
        id: UUID = UUID(),
        taskID: UUID,
        dayKey: String,
        completedAt: Date = Date(),
        durationSeconds: Int
    ) {
        self.id = id
        self.taskID = taskID
        self.dayKey = dayKey
        self.completedAt = completedAt
        self.durationSeconds = durationSeconds
    }
}

struct ActiveStopwatch: Codable, Hashable {
    var taskID: UUID
    var startedAt: Date
    var accumulatedSeconds: Int
    var isPaused: Bool

    init(
        taskID: UUID,
        startedAt: Date = Date(),
        accumulatedSeconds: Int = 0,
        isPaused: Bool = false
    ) {
        self.taskID = taskID
        self.startedAt = startedAt
        self.accumulatedSeconds = accumulatedSeconds
        self.isPaused = isPaused
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        taskID = try container.decode(UUID.self, forKey: .taskID)
        startedAt = try container.decode(Date.self, forKey: .startedAt)

        if let accumulatedSeconds = try container.decodeIfPresent(Int.self, forKey: .accumulatedSeconds) {
            self.accumulatedSeconds = accumulatedSeconds
            isPaused = try container.decodeIfPresent(Bool.self, forKey: .isPaused) ?? false
            return
        }

        let durationSeconds = try container.decodeIfPresent(Int.self, forKey: .durationSeconds) ?? 0
        if let pausedRemainingSeconds = try container.decodeIfPresent(Int.self, forKey: .pausedRemainingSeconds) {
            accumulatedSeconds = max(0, durationSeconds - pausedRemainingSeconds)
            isPaused = true
        } else {
            accumulatedSeconds = max(0, Int(Date().timeIntervalSince(startedAt)))
            startedAt = Date()
            isPaused = false
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(taskID, forKey: .taskID)
        try container.encode(startedAt, forKey: .startedAt)
        try container.encode(accumulatedSeconds, forKey: .accumulatedSeconds)
        try container.encode(isPaused, forKey: .isPaused)
    }

    func elapsedSeconds(at date: Date = Date()) -> Int {
        if isPaused {
            return max(0, accumulatedSeconds)
        }
        return max(0, accumulatedSeconds + Int(date.timeIntervalSince(startedAt)))
    }

    private enum CodingKeys: String, CodingKey {
        case taskID
        case startedAt
        case accumulatedSeconds
        case isPaused
        case durationSeconds
        case pausedRemainingSeconds
    }
}

struct AppSnapshot: Codable {
    var tasks: [DailyTask]
    var completions: [TaskCompletion]
    var activeStopwatch: ActiveStopwatch?
    var updatedAt: Date

    init(
        tasks: [DailyTask],
        completions: [TaskCompletion],
        activeStopwatch: ActiveStopwatch?,
        updatedAt: Date = Date()
    ) {
        self.tasks = tasks
        self.completions = completions
        self.activeStopwatch = activeStopwatch
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tasks = try container.decode([DailyTask].self, forKey: .tasks)
        completions = try container.decode([TaskCompletion].self, forKey: .completions)
        activeStopwatch = try container.decodeIfPresent(ActiveStopwatch.self, forKey: .activeStopwatch)
            ?? container.decodeIfPresent(ActiveStopwatch.self, forKey: .activeTimer)
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .distantPast
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(tasks, forKey: .tasks)
        try container.encode(completions, forKey: .completions)
        try container.encodeIfPresent(activeStopwatch, forKey: .activeStopwatch)
        try container.encode(updatedAt, forKey: .updatedAt)
    }

    var hasContent: Bool {
        !tasks.isEmpty || !completions.isEmpty || activeStopwatch != nil
    }

    private enum CodingKeys: String, CodingKey {
        case tasks
        case completions
        case activeStopwatch
        case activeTimer
        case updatedAt
    }
}

enum DayKey {
    static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func make(from date: Date) -> String {
        formatter.string(from: date)
    }
}

enum TaskPalette {
    static let colors: [String] = [
        "E85D4C",
        "F0A202",
        "2A9D8F",
        "3D7EA6",
        "7B61FF",
        "D46A9A",
        "5C8A3A",
        "C46B2C"
    ]
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        self.init(red: red, green: green, blue: blue)
    }
}

extension Int {
    var stopwatchText: String {
        let hours = self / 3600
        let minutes = (self % 3600) / 60
        let seconds = self % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
