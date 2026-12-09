import Foundation

enum AppLanguage: String, CaseIterable {
    case english = "en", spanish = "es", simplifiedChinese = "zh-Hans", traditionalChinese = "zh-Hant", japanese = "ja",
        korean = "ko"

    static func resolve(preferredLanguages: [String]) -> Self {
        let match = Bundle.preferredLocalizations(from: allCases.map(\.rawValue), forPreferences: preferredLanguages)
            .first
        return match.flatMap(Self.init(rawValue:)) ?? .english
    }
    static var current: Self {
        // Bundle의 시스템/앱별 선호 언어 선택과 SwiftUI 날짜·숫자 표시를 맞춘다.
        Bundle.main.preferredLocalizations.compactMap(Self.init(rawValue:)).first ?? .english
    }
    static var locale: Locale {
        let region = Locale.current.region?.identifier ?? "US"
        return Locale(identifier: "\(current.rawValue)_\(region)")
    }
}

enum DiaryMood {
    static func title(_ value: String) -> String {
        switch value {
        case "평온": String(localized: "평온")
        case "설렘": String(localized: "설렘")
        case "행복": String(localized: "행복")
        case "뿌듯함": String(localized: "뿌듯함")
        case "지침": String(localized: "지침")
        case "아쉬움": String(localized: "아쉬움")
        default: value
        }
    }
}
