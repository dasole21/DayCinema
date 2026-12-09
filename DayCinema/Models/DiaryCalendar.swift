import Foundation

/// 기록일은 시각·시간대와 별개인 Gregorian 연·월·일로 보관한다.
struct DiaryDay: Codable, Hashable, Comparable, Identifiable {
    let year: Int
    let month: Int
    let day: Int
    var id: String { String(format: "%04d-%02d-%02d", year, month, day) }
    var displayTitle: String {
        guard let value = date() else { return id }
        return value.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(AppLanguage.locale))
    }
    var monthKey: DiaryMonth { DiaryMonth(year: year, month: month) }
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = AppLanguage.locale
        calendar.timeZone = .current
        return calendar
    }
    static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }
    static var today: Self { Self(date: Date()) }
    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }
    init(date: Date, calendar: Calendar = Self.calendar) {
        year = calendar.component(.year, from: date)
        month = calendar.component(.month, from: date)
        day = calendar.component(.day, from: date)
    }
    func date(in calendar: Calendar = Self.calendar) -> Date? {
        // 정오를 사용해 자정의 일광절약시간 전환 영향을 피한다.
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }
    var isValid: Bool {
        guard (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day),
            let date = date(in: Self.utcCalendar)
        else { return false }
        return Self(date: date, calendar: Self.utcCalendar) == self
    }
    static func < (lhs: Self, rhs: Self) -> Bool { (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day) }
}

struct DiaryMonth: Hashable, Identifiable {
    let year: Int
    let month: Int
    var id: String { String(format: "%04d-%02d", year, month) }
    var displayTitle: String {
        days.first?.date()?.formatted(Date.FormatStyle().month(.wide).locale(AppLanguage.locale)) ?? id
    }
    var shortTitle: String {
        days.first?.date()?.formatted(Date.FormatStyle().month(.abbreviated).locale(AppLanguage.locale)) ?? id
    }
    var days: [DiaryDay] {
        guard let date = DiaryDay(year: year, month: month, day: 1).date(),
            let range = DiaryDay.calendar.range(of: .day, in: .month, for: date)
        else { return [] }
        return range.map { DiaryDay(year: year, month: month, day: $0) }
    }
    func shifted(by offset: Int) -> Self {
        guard let first = days.first?.date(),
            let next = DiaryDay.calendar.date(byAdding: .month, value: offset, to: first)
        else { return self }
        return DiaryDay(date: next).monthKey
    }
    func selecting(day: Int) -> DiaryDay { DiaryDay(year: year, month: month, day: min(max(1, day), days.count)) }
}

struct DiaryCalendarIndex {
    let allEntries: [DiaryFileEntry]
    private let byDay: [DiaryDay: [DiaryFileEntry]]
    private let byMonth: [DiaryMonth: [DiaryFileEntry]]
    private let byYear: [Int: [DiaryFileEntry]]
    var years: [Int] { byYear.keys.sorted(by: >) }
    var recordedDayCount: Int { byDay.count }
    var count: Int { allEntries.count }

    init(entries: [DiaryFileEntry]) {
        let sorted = entries.sorted {
            if $0.day != $1.day { return $0.day > $1.day }
            if $0.sortDate != $1.sortDate { return ($0.sortDate ?? .distantPast) > ($1.sortDate ?? .distantPast) }
            return $0.id.uuidString < $1.id.uuidString
        }
        allEntries = sorted
        byDay = Dictionary(grouping: sorted, by: \.day)
        byMonth = Dictionary(grouping: sorted, by: { $0.day.monthKey })
        byYear = Dictionary(grouping: sorted, by: { $0.day.year })
    }
    func records(on day: DiaryDay) -> [DiaryFileEntry] { byDay[day] ?? [] }
    func records(in month: DiaryMonth) -> [DiaryFileEntry] { byMonth[month] ?? [] }
    func records(in year: Int) -> [DiaryFileEntry] { byYear[year] ?? [] }
    func recordedDays(in month: DiaryMonth) -> Int { Set(records(in: month).map(\.day)).count }
    func recordedDays(in year: Int) -> Int { Set(records(in: year).map(\.day)).count }
}
