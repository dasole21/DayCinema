import SwiftUI

enum ArchiveDisplayMode: Hashable { case month, year }

struct ArchivePrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(.white)
            .background {
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [ReelStyle.action, Color(red: 0.53, green: 0.02, blue: 0.07)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(ReelStyle.accent.opacity(0.45), lineWidth: 1)
                    }
                    .shadow(color: ReelStyle.action.opacity(reduceTransparency ? 0 : 0.25), radius: 12, y: 4)
            }
            .contentShape(Rectangle())
            .saturation(isEnabled ? 1 : 0)
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.45)
    }
}

struct ArchiveNavigation: View {
    let year: Int
    @Binding var mode: ArchiveDisplayMode
    let selectYear: () -> Void
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                HStack(spacing: 6) {
                    ArchivePopcornAnimation()
                    Text("MY LITTLE THEATER")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(ReelStyle.ink)
                }
                Spacer()
                Button(action: selectYear) {
                    HStack(spacing: 6) {
                        Text("\(year.formatted(.number.grouping(.never).locale(AppLanguage.locale)))년")
                        Image(systemName: "chevron.down")
                            .font(.caption)
                    }
                    .padding(12)
                    .modifier(ReelGlassSurface(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("archive-select-year")
            }
            Picker("보관함 보기", selection: $mode) {
                Text("월별")
                    .tag(ArchiveDisplayMode.month)
                Text("연간")
                    .tag(ArchiveDisplayMode.year)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(3)
            .modifier(ReelGlassSurface(cornerRadius: 12))
            .accessibilityIdentifier("archive-mode")
        }
    }
}

private struct ArchivePopcornAnimation: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var popping = false

    var body: some View {
        ZStack {
            Image("PopcornWatercolor")
                .resizable()
                .scaledToFit()
                .frame(width: 27, height: 27)
            ForEach(0..<3) { index in
                Image(systemName: "circle.hexagongrid.fill")
                    .font(.system(size: 3))
                    .foregroundStyle(ReelStyle.gold)
                    .offset(x: CGFloat(index - 1) * 5, y: popping ? -17 - CGFloat(index % 2) * 3 : -10)
                    .opacity(reduceMotion || popping ? 0 : 0.9)
            }
        }
        .frame(width: 27, height: 27)
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.1).repeatForever(autoreverses: false)) {
                popping = true
            }
        }
        .onChange(of: reduceMotion) { _, reduced in
            popping = false
            if !reduced {
                withAnimation(.easeOut(duration: 1.1).repeatForever(autoreverses: false)) {
                    popping = true
                }
            }
        }
    }
}

struct ArchiveMonthCalendar: View {
    let month: DiaryMonth
    let selectedDay: DiaryDay
    let index: DiaryCalendarIndex
    let selectDay: (DiaryDay) -> Void
    let changeMonth: (Int) -> Void
    let today: () -> Void

    private var leadingSpaces: Int {
        guard let date = month.days.first?.date() else { return 0 }
        let calendar = DiaryDay.calendar
        return (calendar.component(.weekday, from: date) - calendar.firstWeekday + 7) % 7
    }
    var body: some View {
        VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text(month.displayTitle)
                        .font(
                            .title3
                                .bold())
                    Text("\(index.recordedDays(in: month))일의 기록 · \(index.records(in: month).count)편")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("archive-month-summary")
                }
                Spacer(minLength: 4)
                Button("오늘", action: today)
                    .font(.subheadline)
                    .accessibilityIdentifier("archive-today")
                Button("이전 달", systemImage: "chevron.left") { changeMonth(-1) }
                    .labelStyle(.iconOnly)
                    .frame(width: 36, height: 44)
                    .accessibilityIdentifier("archive-previous-month")
                Button("다음 달", systemImage: "chevron.right") { changeMonth(1) }
                    .labelStyle(.iconOnly)
                    .frame(width: 36, height: 44)
                    .accessibilityIdentifier("archive-next-month")
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 4) {
                ForEach(0..<7) { offset in
                    let weekday = (DiaryDay.calendar.firstWeekday - 1 + offset) % 7
                    Text(DiaryDay.calendar.veryShortStandaloneWeekdaySymbols[weekday])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
                ForEach(0..<leadingSpaces, id: \.self) { _ in
                    Color.clear
                        .frame(height: 46)
                        .accessibilityHidden(true)
                }
                ForEach(month.days) { day in
                    ArchiveDayCell(
                        day: day, count: index.records(on: day).count, selected: day == selectedDay,
                        select: { selectDay(day) })
                }
            }
            .id(month.id)
        }
    }
}

private struct ArchiveDayCell: View {
    let day: DiaryDay
    let count: Int
    let selected: Bool
    let select: () -> Void
    var body: some View {
        Button(action: select) {
            VStack(spacing: 3) {
                Text(day.day, format: .number.grouping(.never))
                    .font(.subheadline.weight(selected ? .semibold : .regular))
                Image(systemName: "ticket.fill")
                    .font(.caption2)
                    .opacity(count > 0 ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .contentShape(Rectangle())
            .foregroundStyle(selected ? Color.white : ReelStyle.ink)
            .background(
                selected ? ReelStyle.action : day == .today ? ReelStyle.soft : .clear,
                in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(selected ? ReelStyle.accent.opacity(0.65) : .clear, lineWidth: 1)
            }
            .shadow(color: selected ? ReelStyle.action.opacity(0.3) : .clear, radius: 8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(day.displayTitle), \(count)편")
        .accessibilityValue(day == .today ? "오늘" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("archive-day-\(day.id)")
    }
}

struct ArchiveYearGrid: View {
    let year: Int
    let index: DiaryCalendarIndex
    let directory: URL
    let play: (DiaryMonth) -> Void
    private var months: [DiaryMonth] { (1...12).map { DiaryMonth(year: year, month: $0) } }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text("\(year.formatted(.number.grouping(.never).locale(AppLanguage.locale)))년")
                    .font(
                        .title3
                            .bold())
                Text("\(index.recordedDays(in: year))일의 기록 · \(index.records(in: year).count)편")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("archive-year-summary")
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(months) { month in
                    ArchiveMonthTile(
                        month: month, records: index.records(in: month), dayCount: index.recordedDays(in: month),
                        directory: directory,
                        play: { play(month) }
                    )
                }
            }
        }
    }
}

private struct ArchiveMonthTile: View {
    let month: DiaryMonth
    let records: [DiaryFileEntry]
    let dayCount: Int
    let directory: URL
    let play: () -> Void
    private var cover: String? { records.lazy.filter(\.isPublished).compactMap(\.coverFile).first }
    private var canPlay: Bool { records.contains { $0.isPublished && $0.readySceneCount > 0 } }
    var body: some View {
        VStack(spacing: 0) {
            Button(action: play) {
                VStack(alignment: .leading, spacing: 9) {
                    Text(month.shortTitle)
                        .font(.headline)
                    Group {
                        if let cover {
                            ReelImage(url: directory.appending(path: cover), fill: true)
                        } else {
                            ZStack {
                                records.isEmpty ? Color.gray.opacity(0.08) : ReelStyle.paper
                                Circle()
                                    .fill(records.isEmpty ? Color.gray.opacity(0.08) : ReelStyle.accent.opacity(0.08))
                                    .frame(width: 42, height: 42)
                                Image(systemName: "ticket")
                                    .font(.system(size: 19, weight: .medium))
                                    .foregroundStyle(records.isEmpty ? Color.gray.opacity(0.5) : ReelStyle.accent.opacity(0.7))
                            }
                            .accessibilityHidden(true)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: records.isEmpty ? 90 : 64)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    if !records.isEmpty {
                        Text("\(dayCount)일 · \(records.count)편")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(records.isEmpty ? ReelStyle.ink.opacity(0.55) : ReelStyle.ink)
                .background(records.isEmpty ? ReelStyle.surface.opacity(0.55) : ReelStyle.surface, in: RoundedRectangle(cornerRadius: 18))
            }
            .buttonStyle(.plain)
            .disabled(!canPlay)
            .accessibilityValue(records.isEmpty ? Text("기록 없음") : Text("\(dayCount)일 · \(records.count)편"))
            .accessibilityHint(canPlay ? Text("이 달의 장면을 이어서 상영합니다.") : Text(""))
            .accessibilityIdentifier("archive-month-\(month.id)")
        }
    }
}

struct ArchiveDateSelectionView: View {
    let years: [Int]
    let index: DiaryCalendarIndex
    let selectYear: (Int) -> Void
    let selectDate: (DiaryDay) -> Void
    @State private var day: DiaryDay
    @State private var choosingYear = false
    @State private var draftYear: Int
    @Environment(\.dismiss) private var dismiss

    init(
        selected: DiaryDay, years: [Int], index: DiaryCalendarIndex, selectYear: @escaping (Int) -> Void,
        selectDate: @escaping (DiaryDay) -> Void
    ) {
        self.years = years
        self.index = index
        self.selectYear = selectYear
        self.selectDate = selectDate
        _day = State(initialValue: selected)
        _draftYear = State(initialValue: selected.year)
    }
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    Text("기록한 연도")
                        .font(.headline)
                    ForEach(years, id: \.self) { year in
                        Button {
                            selectYear(year)
                            dismiss()
                        } label: {
                            HStack {
                                Text("\(year.formatted(.number.grouping(.never).locale(AppLanguage.locale)))년")
                                Spacer()
                                Text("\(index.records(in: year).count)편")
                                    .foregroundStyle(.secondary)
                            }
                            .padding(16)
                            .modifier(ReelGlassSurface(cornerRadius: 14, flat: true))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("archive-year-\(year)")
                    }
                    VStack(alignment: .leading, spacing: 16) {
                        Button {
                            draftYear = day.year
                            choosingYear = true
                        } label: {
                            HStack(spacing: 8) {
                                Text("\(day.year.formatted(.number.grouping(.never).locale(AppLanguage.locale)))년")
                                    .font(.headline)
                                Image(systemName: "chevron.down")
                                    .font(.caption.weight(.semibold))
                            }
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .modifier(ReelGlassSurface(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("연도 선택")
                        .accessibilityValue(day.year.formatted(.number.grouping(.never).locale(AppLanguage.locale)))
                        .accessibilityIdentifier("archive-picker-year-button")
                        ArchiveMonthCalendar(
                            month: day.monthKey,
                            selectedDay: day,
                            index: index,
                            selectDay: { day = $0 },
                            changeMonth: { day = day.monthKey.shifted(by: $0).selecting(day: 1) },
                            today: { day = .today }
                        )
                    }
                    .padding(16)
                    .modifier(ReelGlassSurface(cornerRadius: 18, flat: true))
                    .accessibilityIdentifier("archive-date-picker")
                    Button("이 날짜로 이동") {
                        selectDate(day)
                        dismiss()
                    }
                    .buttonStyle(ReelButtonStyle())
                    .accessibilityIdentifier("archive-go-to-date")
                }
                .padding(24)
                .frame(maxWidth: 600)
            }
            .frame(maxWidth: .infinity)
            .background(ReelStyle.paper)
            .navigationTitle("연도와 날짜 선택")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("닫기") { dismiss() } } }
            .sheet(isPresented: $choosingYear) {
                NavigationStack {
                    Picker("연도 선택", selection: $draftYear) {
                        ForEach(1...9999, id: \.self) { year in
                            Text("\(year.formatted(.number.grouping(.never).locale(AppLanguage.locale)))년")
                                .tag(year)
                        }
                    }
#if os(macOS)
                    .pickerStyle(.menu)
#else
                    .pickerStyle(.wheel)
#endif
                    .accessibilityIdentifier("archive-year-picker")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(ReelStyle.paper)
                    .navigationTitle("연도 선택")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("취소") { choosingYear = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("적용") {
                                day = DiaryMonth(year: draftYear, month: day.month).selecting(day: day.day)
                                choosingYear = false
                            }
                        }
                    }
                }
                .appToast()
                .presentationDetents([.medium])
            }
        }
    }
}
