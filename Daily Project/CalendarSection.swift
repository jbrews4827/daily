import SwiftUI

struct CalendarSection: View {
    @Bindable var store: DailyStore

    private let calendar = Calendar.current
    private let weekdaySymbols = ["일", "월", "화", "수", "목", "금", "토"]

    var body: some View {
        VStack(spacing: 14) {
            header
            weekdayRow
            monthGrid
            legend
        }
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 16, y: 6)
    }

    private var header: some View {
        HStack {
            Button {
                store.shiftMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .frame(width: 36, height: 36)
                    .background(.quaternary.opacity(0.5), in: Circle())
            }

            Spacer()

            Text(monthTitle)
                .font(.title3.weight(.semibold))

            Spacer()

            Button {
                store.shiftMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.headline)
                    .frame(width: 36, height: 36)
                    .background(.quaternary.opacity(0.5), in: Circle())
            }
        }
        .foregroundStyle(.primary)
    }

    private var weekdayRow: some View {
        HStack(spacing: 0) {
            ForEach(weekdaySymbols, id: \.self) { symbol in
                Text(symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(symbol == "일" ? Color.red.opacity(0.8) : .secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var monthGrid: some View {
        let days = daysInMonth()
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 8) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                if let day {
                    dayCell(day)
                } else {
                    Color.clear.frame(height: 46)
                }
            }
        }
    }

    private func dayCell(_ date: Date) -> some View {
        let isSelected = calendar.isDate(date, inSameDayAs: store.selectedDate)
        let isToday = calendar.isDateInToday(date)
        let completed = store.completedTasks(on: date)
        let ratio = store.completionRatio(on: date)

        return Button {
            store.selectDate(date)
        } label: {
            VStack(spacing: 4) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.subheadline.weight(isToday ? .bold : .medium))
                    .foregroundStyle(isSelected ? .white : (isToday ? Color.accentColor : .primary))

                HStack(spacing: 2) {
                    ForEach(completed.prefix(4)) { task in
                        Circle()
                            .fill(isSelected ? Color.white : task.color)
                            .frame(width: 5, height: 5)
                    }
                }
                .frame(height: 6)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(dayFill(isSelected: isSelected, ratio: ratio, completed: completed))
            }
            .overlay {
                if isToday && !isSelected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.accentColor.opacity(0.7), lineWidth: 1.5)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var legend: some View {
        HStack(spacing: 8) {
            Text("완료한 일")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(store.tasks.prefix(6)) { task in
                HStack(spacing: 4) {
                    Circle()
                        .fill(task.color)
                        .frame(width: 8, height: 8)
                    Text(task.title)
                        .font(.caption2)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy년 M월"
        return formatter.string(from: store.visibleMonth)
    }

    private func dayFill(isSelected: Bool, ratio: Double, completed: [DailyTask]) -> Color {
        if isSelected {
            return Color.accentColor
        }
        if completed.isEmpty {
            return Color.secondary.opacity(0.08)
        }
        if let first = completed.first, completed.count == 1 {
            return first.color.opacity(0.22 + (0.28 * ratio))
        }
        return Color.accentColor.opacity(0.12 + (0.28 * ratio))
    }

    private func daysInMonth() -> [Date?] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: store.visibleMonth),
              let firstWeekday = calendar.dateComponents([.weekday], from: monthInterval.start).weekday
        else { return [] }

        let leadingEmpty = firstWeekday - 1
        let dayCount = calendar.range(of: .day, in: .month, for: store.visibleMonth)?.count ?? 0
        var days: [Date?] = Array(repeating: nil, count: leadingEmpty)

        for day in 0..<dayCount {
            if let date = calendar.date(byAdding: .day, value: day, to: monthInterval.start) {
                days.append(date)
            }
        }

        while days.count % 7 != 0 {
            days.append(nil)
        }
        return days
    }
}
