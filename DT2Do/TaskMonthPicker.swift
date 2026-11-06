import SwiftUI

struct TaskMonthPicker: View {
    @Binding var date: Date
    @State private var month: Date
    private let calendar = Calendar.current
    private let locale = Locale(identifier: "zh_CN")

    init(date: Binding<Date>) {
        _date = date
        _month = State(initialValue: date.wrappedValue)
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 4) {
                Text(month, format: .dateTime.year().month(.wide).locale(locale))
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
                Button("今天") { select(Date()) }
                    .buttonStyle(TodoQuietButtonStyle())
                monthButton(offset: -1, symbol: "chevron.left", label: "上个月")
                monthButton(offset: 1, symbol: "chevron.right", label: "下个月")
            }
            HStack(spacing: 4) {
                ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) { day in
                    Text(day)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(TodoStyle.secondary.opacity(0.75))
                        .frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(TaskCalendar.days(in: month), id: \.self) { day in
                    let selected = calendar.isDate(day, inSameDayAs: date)
                    let currentMonth = calendar.isDate(day, equalTo: month, toGranularity: .month)
                    Button { select(day) } label: {
                        Text("\(calendar.component(.day, from: day))")
                            .font(.system(size: 13, weight: selected ? .semibold : .regular))
                            .foregroundStyle(selected ? Color.white : TodoStyle.ink.opacity(currentMonth ? 1 : 0.35))
                            .frame(maxWidth: .infinity)
                            .frame(height: 34)
                            .background(selected ? TodoStyle.buttonFill : Color.white.opacity(calendar.isDateInToday(day) ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(day.formatted(.dateTime.year().month().day().locale(locale)))
                    .accessibilityValue(selected ? "已选中" : "未选中")
                }
            }
        }
        .onChange(of: date) { _, newValue in
            if !calendar.isDate(newValue, equalTo: month, toGranularity: .month) { month = newValue }
        }
    }

    private func select(_ day: Date) {
        date = TaskCalendar.defaultTaskDate(on: day, now: date)
        month = day
    }

    private func monthButton(offset: Int, symbol: String, label: String) -> some View {
        Button {
            guard let start = calendar.dateInterval(of: .month, for: month)?.start,
                  let next = calendar.date(byAdding: .month, value: offset, to: start) else { return }
            month = next
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
