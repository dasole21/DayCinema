import Foundation
@testable import DayCinema

/// 전체 데이터 보존을 검사하는 기존 테스트만 본문을 명시적으로 요청한다.
@MainActor
func loadAllBodiesForTesting(_ store: DayCinemaStore) throws {
    let entries = store.diaryIndex.allEntries
    for entry in entries { try store.loadDiary(entry.id) }
}
