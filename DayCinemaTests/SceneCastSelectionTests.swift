import Testing
@testable import DayCinema
import Foundation

@Suite("기본 주인공과 추가 등장인물 선택")
struct SceneCastSelectionTests {
    @Test("등장인물 추가·해제는 기본 주인공 체크를 바꾸지 않음")
    func additionalSelectionPreservesDefault() {
        let main = character("기본")
        let friend = character("친구")
        var selection = SceneCastSelection(selected: nil, inherited: main)
        selection.toggle(friend)
        #expect(selection.includesDefault)
        #expect(selection.characterIDs == [main.id, friend.id])
        #expect(selection.count == 2)
        selection.toggle(friend)
        #expect(selection.includesDefault)
        #expect(selection.characterIDs == nil)
        #expect(selection.canApply)
    }

    @Test("기본 주인공은 추가 등장인물 목록에서 제외하고 중복 선택 방지")
    func excludesDefaultFromAdditionalList() {
        let main = character("기본")
        let friend = character("친구")
        var selection = SceneCastSelection(selected: [main, friend], inherited: main)
        #expect(selection.availableCharacters(in: [main, friend]) == [friend])
        #expect(selection.includesDefault)
        #expect(selection.isSelected(friend))
        selection.toggle(main)
        #expect(selection.characterIDs == [main.id, friend.id])
        #expect(selection.additionalCharacters == [friend])
    }

    @Test("기본 주인공만 해제하면 추가 인물 유지, 빈 선택은 적용 불가")
    func defaultToggleIsIndependent() {
        let main = character("기본")
        let friend = character("친구")
        var selection = SceneCastSelection(selected: [main, friend], inherited: main)
        selection.toggleDefault()
        #expect(!selection.includesDefault)
        #expect(selection.characterIDs == [friend.id])
        selection.toggle(friend)
        #expect(!selection.canApply)
        selection.toggleDefault()
        #expect(selection.canApply)
        #expect(selection.characterIDs == nil)
    }

    @Test("일기 기본 주인공이 없을 때도 추가 인물을 선택 가능")
    func missingDefault() {
        let friend = character("친구")
        var selection = SceneCastSelection(selected: nil, inherited: nil)
        selection.toggleDefault()
        #expect(!selection.includesDefault)
        #expect(!selection.canApply)
        selection.toggle(friend)
        #expect(selection.characterIDs == [friend.id])
        #expect(selection.canApply)
    }

    @Test("기본 주인공 변경 시 중복을 제거하고 다른 등장인물은 유지")
    func changingDefaultPreservesOtherSelections() {
        let main = character("기본")
        let friend = character("친구")
        let guest = character("손님")
        var selection = SceneCastSelection(selected: [main, friend, guest], inherited: main)
        selection.updateDefault(friend)
        #expect(selection.inherited == friend)
        #expect(selection.includesDefault)
        #expect(selection.additionalCharacters == [guest])
        #expect(selection.characterIDs == [friend.id, guest.id])
    }

    @Test("기본 주인공이 없을 때 새로 선택하면 기본값 사용")
    func choosingFirstDefault() {
        let main = character("기본")
        var selection = SceneCastSelection(selected: nil, inherited: nil)
        selection.updateDefault(main)
        #expect(selection.includesDefault)
        #expect(selection.canApply)
        #expect(selection.characterIDs == nil)
    }

    private func character(_ name: String) -> CharacterSnapshot {
        var profile = CharacterProfile.empty
        profile.name = name
        return CharacterSnapshot(id: UUID(), profile: profile, imageFile: "\(name).image")
    }
}
