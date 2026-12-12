import Foundation

// 선택 화면의 임시 상태. 적용 전까지 저장된 장면의 주인공은 바꾸지 않는다.
struct SceneCastSelection {
    private(set) var inherited: CharacterSnapshot?
    var includesDefault: Bool
    private(set) var additionalCharacters: [CharacterSnapshot]

    init(selected: [CharacterSnapshot]?, inherited: CharacterSnapshot?, binding: SceneCastBinding? = nil) {
        self.inherited = inherited
        includesDefault =
            binding?.usesDiaryDefault
            ?? (inherited != nil && (selected == nil || selected?.contains(where: { $0.id == inherited?.id }) == true))
        additionalCharacters = (binding?.additionalCharacters ?? selected ?? []).filter { $0.id != inherited?.id }
    }

    var count: Int { additionalCharacters.count + (includesDefault && inherited != nil ? 1 : 0) }
    var canApply: Bool { count > 0 }
    var characterIDs: [UUID]? {
        // 기본 주인공만 선택한 경우 일기 기본값을 따르는 기존 동작을 유지한다.
        if includesDefault && additionalCharacters.isEmpty { return nil }
        return (includesDefault ? [inherited].compactMap { $0?.id } : []) + additionalCharacters.map(\.id)
    }

    func availableCharacters(in library: [CharacterSnapshot]) -> [CharacterSnapshot] {
        var characters = library.filter { $0.id != inherited?.id }
        for character in additionalCharacters where !characters.contains(where: { $0.id == character.id }) {
            characters.append(character)
        }
        return characters
    }

    func isSelected(_ character: CharacterSnapshot) -> Bool { additionalCharacters.contains { $0.id == character.id } }

    mutating func toggleDefault() {
        guard inherited != nil else { return }
        includesDefault.toggle()
    }

    mutating func updateDefault(_ character: CharacterSnapshot) {
        let hadDefault = inherited != nil
        let wasSelected = isSelected(character)
        inherited = character
        additionalCharacters.removeAll { $0.id == character.id }
        if !hadDefault || wasSelected {
            includesDefault = true
        }
    }

    mutating func toggle(_ character: CharacterSnapshot) {
        guard character.id != inherited?.id else { return }
        if isSelected(character) {
            additionalCharacters.removeAll { $0.id == character.id }
        } else {
            additionalCharacters.append(character)
        }
    }
}
