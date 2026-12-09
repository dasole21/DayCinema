import Foundation

struct SceneCastBinding: Codable, Equatable {
    var usesDiaryDefault: Bool
    var additionalCharacters: [CharacterSnapshot]

    func resolved(defaultCharacter: CharacterSnapshot?) -> [CharacterSnapshot] {
        let candidates = (usesDiaryDefault ? defaultCharacter.map { [$0] } ?? [] : []) + additionalCharacters
        return candidates.reduce(into: []) { result, character in
            if !result.contains(where: { $0.id == character.id }) { result.append(character) }
        }
    }
}
