import Foundation

struct CharacterProfile: Codable, Equatable {
    var name = "강준"
    var gender = "남자"
    var age = "30대"
    var height = "180cm"
    var build = "다부진 체형"
    var skin = "밝은 갈색 피부"
    var face = "큰 눈, 높은코, 뚜렷한 이목구비"
    var hair = "검은색 단정한 머리"
    var accessories = ""
    var outfit = "검은 티, 청바지"

    var description: String {
        """
        이름: \(name). 성별 표현: \(gender). 연령대: \(age).
        키: \(height). 체형: \(build). 피부: \(skin).
        얼굴: \(face). 머리: \(hair). 특징: \(accessories). 의상: \(outfit).
        """
    }
}

extension CharacterProfile {
    static var empty: CharacterProfile {
        var profile = CharacterProfile()
        profile.name = ""
        profile.gender = "지정 안 함"
        profile.age = ""
        profile.height = ""
        profile.build = ""
        profile.skin = ""
        profile.face = ""
        profile.hair = ""
        profile.accessories = ""
        profile.outfit = ""
        return profile
    }
}
