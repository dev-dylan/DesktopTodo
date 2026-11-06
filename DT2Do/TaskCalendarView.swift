import SwiftUI

struct TaskCalendarView: View {
    @ObservedObject var store: TodoStore
    let isEditing: Bool
    let showsCreationButtons: Bool
    let showCompleted: Bool
    let onAdd: (Date) -> Void
    @State private var month = Date()
    @State private var selectedDay = Date()
    private let calendar = Calendar.current

    private var visibleItems: [TodoItem] {
        store.items.filter { showCompleted || !$0.isCompleted }
            .sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        let items = visibleItems
        let dated = Dictionary(grouping: items.filter { $0.scheduledDate != nil }) {
            calendar.startOfDay(for: $0.scheduledDate!)
        }
        let undated = items.filter { $0.scheduledDate == nil }
        let selected = dated[calendar.startOfDay(for: selectedDay)] ?? []

        HStack(alignment: .top, spacing: 24) {
            VStack(spacing: 16) {
                monthHeader
                HStack(spacing: 0) {
                    ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) { day in
                        Text(day)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(TodoStyle.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                GeometryReader { geometry in
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
                        ForEach(TaskCalendar.days(in: month), id: \.self) { day in
                            dayCell(day, items: dated[calendar.startOfDay(for: day)] ?? [])
                                .frame(height: geometry.size.height / 6, alignment: .top)
                        }
                    }
                }
            }
            Rectangle().fill(Color.white.opacity(0.18)).frame(width: 0.5)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(selectedDay.formatted(.dateTime.month().day().weekday(.wide)))
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Text("\(selected.count) 项")
                        .font(.system(size: 11))
                        .foregroundStyle(TodoStyle.secondary)
                }
                taskList(selected, emptyText: "这天还没有任务")
                if isEditing {
                    Button { onAdd(selectedDay) } label: {
                        Label("在这一天添加任务", systemImage: "plus")
                            .font(.system(size: 12))
                    }
                    .buttonStyle(TodoQuietButtonStyle())
                    .modifier(CreationButtonVisibility(isVisible: showsCreationButtons))
                }

                Rectangle().fill(Color.white.opacity(0.18)).frame(height: 0.5)
                    .padding(.vertical, 8)
                HStack {
                    Text("未安排日期")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("\(undated.count) 项")
                        .font(.system(size: 11))
                        .foregroundStyle(TodoStyle.secondary)
                }
                taskList(undated, emptyText: "所有任务都已安排日期")
            }
            .frame(width: 300)
        }
        .padding(.horizontal, 28)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .shadow(color: .black.opacity(0.55), radius: 1.5, x: 0, y: 1)
    }

    private var monthHeader: some View {
        HStack(spacing: 12) {
            Text(month.formatted(.dateTime.year().month(.wide)))
                .font(.system(size: 21, weight: .semibold))
            Spacer()
            Button { moveMonth(-1) } label: {
                Image(systemName: "chevron.left").frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("上个月")
            Button("今天") {
                month = Date()
                selectedDay = Date()
            }
            .buttonStyle(TodoQuietButtonStyle())
            .accessibilityLabel("回到今天")
            Button { moveMonth(1) } label: {
                Image(systemName: "chevron.right").frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("下个月")
        }
    }

    private func dayCell(_ day: Date, items: [TodoItem]) -> some View {
        let selected = calendar.isDate(day, inSameDayAs: selectedDay)
        let today = calendar.isDateInToday(day)
        let currentMonth = calendar.isDate(day, equalTo: month, toGranularity: .month)
        return Button {
            selectedDay = day
            if !currentMonth { month = day }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text("\(calendar.component(.day, from: day))")
                    .font(.system(size: 12, weight: today || selected ? .semibold : .regular))
                    .foregroundStyle(today ? Color.white : TodoStyle.ink)
                    .frame(width: 25, height: 25)
                    .background(today ? TodoStyle.buttonFill : .clear, in: Circle())
                    .opacity(currentMonth ? 1 : 0.4)
                ForEach(items.prefix(2)) { item in
                    HStack(spacing: 4) {
                        Circle().fill(item.quadrant.accentColor).frame(width: 4, height: 4)
                        Text(item.title)
                            .font(.system(size: 11))
                            .strikethrough(item.isCompleted)
                            .lineLimit(1)
                    }
                    .opacity(item.isCompleted ? 0.6 : 1)
                }
                if items.count > 2 {
                    Text("还有 \(items.count - 2) 项")
                        .font(.system(size: 10))
                        .foregroundStyle(TodoStyle.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.white.opacity(selected ? 0.10 : 0), in: RoundedRectangle(cornerRadius: 8))
            .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.16)).frame(height: 0.5) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(day.formatted(.dateTime.year().month().day()))，\(items.count) 项任务")
        .accessibilityValue(selected ? "已选中" : "未选中")
    }

    private func taskList(_ items: [TodoItem], emptyText: String) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6) {
                if items.isEmpty {
                    Text(emptyText)
                        .font(.system(size: 12))
                        .foregroundStyle(TodoStyle.secondary)
                        .padding(.vertical, 14)
                }
                ForEach(items) { item in
                    TodoRowView(item: item, store: store, isEditing: isEditing)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func moveMonth(_ offset: Int) {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start,
              let next = calendar.date(byAdding: .month, value: offset, to: start) else { return }
        month = next
        selectedDay = next
    }
}
