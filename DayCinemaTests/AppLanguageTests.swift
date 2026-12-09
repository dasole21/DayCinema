import Foundation
import Testing
@testable import DayCinema

@Suite("시스템 언어 선택과 번역 리소스")
@MainActor
struct AppLanguageTests {
    @Test("지역 변형을 지원 언어로 연결하고 지원 외 언어는 영어로 표시")
    func resolvesPreferredLanguages() {
        #expect(AppLanguage.resolve(preferredLanguages: ["en-GB"]) == .english)
        #expect(AppLanguage.resolve(preferredLanguages: ["es-MX"]) == .spanish)
        #expect(AppLanguage.resolve(preferredLanguages: ["zh-CN"]) == .simplifiedChinese)
        #expect(AppLanguage.resolve(preferredLanguages: ["zh-TW"]) == .traditionalChinese)
        #expect(AppLanguage.resolve(preferredLanguages: ["zh-HK"]) == .traditionalChinese)
        #expect(AppLanguage.resolve(preferredLanguages: ["ja-JP"]) == .japanese)
        #expect(AppLanguage.resolve(preferredLanguages: ["ko-KR"]) == .korean)
        #expect(AppLanguage.resolve(preferredLanguages: ["fr-FR"]) == .english)
        #expect(AppLanguage.resolve(preferredLanguages: ["ar-SA"]) == .english)
        #expect(AppLanguage.resolve(preferredLanguages: ["fr-CA", "es-MX"]) == .spanish)
    }

    @Test("모든 언어의 시작 버튼·월별 탭·권한 안내가 번들에 포함됨")
    func localizedBundles() throws {
        let expected: [AppLanguage: (String, String)] = [
            .english: ("Start my first day", "Monthly"),
            .spanish: ("Empezar mi primer día", "Mensual"),
            .simplifiedChinese: ("开始我的第一天", "月度"),
            .traditionalChinese: ("開始我的第一天", "月度"),
            .japanese: ("最初の一日を始める", "月別"),
            .korean: ("나의 첫 하루 시작하기", "월별")
        ]
        for language in AppLanguage.allCases {
            let path = try #require(Bundle.main.path(forResource: language.rawValue, ofType: "lproj"))
            let bundle = try #require(Bundle(path: path))
            let labels = try #require(expected[language])
            #expect(bundle.localizedString(forKey: "나의 첫 하루 시작하기", value: nil, table: nil) == labels.0)
            #expect(bundle.localizedString(forKey: "월별", value: nil, table: nil) == labels.1)
            let privacy = bundle.localizedString(forKey: "NSMicrophoneUsageDescription", value: nil, table: "InfoPlist")
            #expect(privacy != "NSMicrophoneUsageDescription")
            #expect(!privacy.isEmpty)
        }
    }

    @Test("권리 안내의 모든 문구가 지원 언어 번들에 포함됨")
    func rightsNoticeResources() throws {
        let keys = [
            "권리 및 이용 안내", "권리 및 이용 안내 보기", "확인하고 계속",
            "AI 이미지 생성", "사진·이미지 사용", "생성 결과·녹음 이용", "법령에 따른 권리와 책임",
            "직접 촬영했거나 사용 권한이 있는 이미지를 선택해 주세요. 다른 사람이 등장한다면 이용 목적에 필요한 동의를 확인해 주세요.",
            "다른 사람의 음성·음악·방송이 담긴 녹음은 이용에 필요한 권리와 동의를 확인해 주세요.",
            "DayCinema은 Apple의 이미지 생성 기능을 이용합니다. 생성 결과는 기존 저작물과 유사할 수 있으며, 독창성·제3자 권리의 비침해 또는 독점적 권리의 취득을 보장하지 않습니다. 공개·배포하거나 상업적으로 이용하기 전에 필요한 권리와 이용 조건을 확인해 주세요.",
            "직접 촬영했거나 해당 용도로 사용할 권한이 있는 이미지를 선택해 주세요. 다른 사람이 등장하는 경우, AI 이미지 생성·변형 및 공개 등 이용 목적에 필요한 동의를 확인해 주세요. 사진을 보유하고 있다는 사실만으로 모든 이용 권한이 인정되는 것은 아닙니다.",
            "타인의 저작권·상표권·초상권 등 권리를 침해하는 이미지나 녹음을 사용하거나, 그러한 결과물의 생성을 요청해서는 안 됩니다. 공개·배포·상업적 이용 시 필요한 허락을 확인해 주세요. 이용자는 자신의 위법행위에 대하여 관련 법령에 따른 책임을 부담합니다.",
            "AI 생성 이미지에 독점적 저작권이 자동으로 생기는 것은 아닙니다. 인간의 창작적 기여 여부와 관련 법령에 따라 보호 범위가 달라질 수 있습니다.",
            "위 안내는 관련 법령에 따라 인정되는 이용자의 권리나, 서비스 제공자가 부담하는 법적 책임을 배제하거나 제한하지 않습니다.",
            "안내를 확인하더라도 권리자의 허락이나 동의를 대신하지 않습니다."
        ]
        for language in AppLanguage.allCases {
            let path = try #require(Bundle.main.path(forResource: language.rawValue, ofType: "lproj"))
            let bundle = try #require(Bundle(path: path))
            for key in keys {
                let value = bundle.localizedString(forKey: key, value: "MISSING", table: nil)
                #expect(value != "MISSING")
                #expect(!value.isEmpty)
                if language != .korean { #expect(value != key) }
            }
        }
    }

    @Test("환영 문구는 캐릭터와 닮았다는 전제를 포함하지 않으며 사용자 입력은 그대로 유지")
    func neutralWelcomeAndUserText() throws {
        let key = "작은 순간들을 장면으로 남겨 보세요.\n하루의 기억이 이어져,\n나만의 영화가 됩니다."
        for language in AppLanguage.allCases {
            let path = try #require(Bundle.main.path(forResource: language.rawValue, ofType: "lproj"))
            let bundle = try #require(Bundle(path: path))
            let value = bundle.localizedString(forKey: key, value: nil, table: nil)
            #expect(!value.isEmpty)
            #expect(!value.contains("닮"))
            if language != .korean { #expect(value != key) }
        }
        var diary = DiaryRecord(character: nil)
        diary.title = "사용자가 입력한 제목 / Mi día"
        #expect(diary.displayTitle == "사용자가 입력한 제목 / Mi día")
        var scene = DiaryScene()
        scene.content.title = "ユーザーの場面"
        #expect(scene.displayTitle == "ユーザーの場面")
        #expect(DiaryMood.title("나만의 감정") == "나만의 감정")
    }
}
