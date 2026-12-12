import SwiftUI

struct WelcomeView: View {
    let store: DayCinemaStore
    var body: some View {
        GeometryReader { geometry in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    DayCinemaWordmark(height: 23)
                        .accessibilityIdentifier("welcome-brand-logo")
                    Spacer(minLength: 30)
                    CinemaStageArtwork()
                        .frame(height: min(max(geometry.size.height * 0.28, 190), 250))
                    VStack(spacing: 12) {
                        Text("오늘을\n한 편으로.")
                            .font(.system(.title, design: .serif, weight: .semibold))
                            .foregroundStyle(ReelStyle.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 24)
                    Spacer(minLength: 30)
                    Button("나의 첫 하루 시작하기") {
                        store.perform { try store.finishWelcome() }
                    }
                    .buttonStyle(ReelButtonStyle())
                    .accessibilityIdentifier("welcome-start")
                    Text("회원가입 없이, 이 기기에 소중히 보관해요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)
                }
                .padding(.horizontal, 28)
                .padding(.top, 28)
                .padding(.bottom, 24)
                .frame(maxWidth: 650)
                .frame(minHeight: geometry.size.height, alignment: .top)
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
        .background(ReelStyle.paper)
    }
}


struct DiaryRoute: Identifiable { let id: UUID }
struct TheaterRoute: Identifiable {
    let diary: DiaryRecord
    var isMonth = false
    var id: UUID { diary.id }
}

struct DayCinemaHomeView: View {
    let store: DayCinemaStore
    @State private var editor: DiaryRoute?
    @State private var editingDiaryID: UUID?
    @State private var creatingDiary = false
    @State private var theater: TheaterRoute?
    @State private var characterSetup = false
    @State private var settings = false
    @State private var deleting: DiaryRoute?
    @State private var selectedDay = DiaryDay.today
    @State private var mode = ArchiveDisplayMode.month
    @State private var selectingDate = false
    @State private var loadingTheaterMonth: DiaryMonth?

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    CinemaArchiveBanner()
                    ArchiveNavigation(year: selectedDay.year, mode: $mode) { selectingDate = true }
                    if store.library.character == nil {
                        Button {
                            store.perform {
                                try store.beginCharacterSetup()
                                characterSetup = true
                            }
                        } label: {
                            Label("이야기의 주인공을 만들어 볼까요?", systemImage: "person.crop.circle.badge.plus")
                                .font(.subheadline)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(15)
                                .modifier(ReelGlassSurface(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("setup-character")
                    }
                    if mode == .month {
                        ArchiveMonthCalendar(
                            month: selectedDay.monthKey,
                            selectedDay: selectedDay,
                            index: store.diaryIndex,
                            selectDay: { selectedDay = $0 },
                            changeMonth: { selectedDay = selectedDay.monthKey.shifted(by: $0).selecting(day: 1) },
                            today: { selectedDay = .today }
                        )
                        Divider()
                        if let message = store.monthLoadError {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("이 달의 기록을 불러오지 못했어요")
                                    .font(.headline)
                                Text(message)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                Button("다시 불러오기") {
                                    Task { await store.selectMonth(selectedDay.monthKey) }
                                }
                                .accessibilityIdentifier("archive-month-retry")
                            }
                        } else if store.loadedMonth != selectedDay.monthKey {
                            ProgressView("이 달의 기록을 불러오는 중")
                                .frame(maxWidth: .infinity)
                                .padding(24)
                                .accessibilityIdentifier("archive-month-loading")
                        } else {
                            ArchiveDayRecords(
                                day: selectedDay, records: store.records(on: selectedDay),
                                directory: store.imagesDirectory,
                                open: { diary in
                                    if diary.isPublished && !diary.readyScenes.isEmpty {
                                        theater = TheaterRoute(diary: diary)
                                    } else {
                                        openEditor(diary.id)
                                    }
                                }, edit: { openEditor($0.id) }, play: { theater = TheaterRoute(diary: $0) },
                                delete: { deleting = DiaryRoute(id: $0.id) })
                        }
                    } else {
                        ArchiveYearGrid(
                            year: selectedDay.year,
                            index: store.diaryIndex,
                            directory: store.imagesDirectory,
                            play: { month in
                                guard loadingTheaterMonth == nil else { return }
                                loadingTheaterMonth = month
                                Task {
                                    defer { loadingTheaterMonth = nil }
                                    do {
                                        if let diary = try await store.monthTheaterDiary(month) {
                                            theater = TheaterRoute(diary: diary, isMonth: true)
                                        }
                                    } catch {
                                        store.errorMessage = error.localizedDescription
                                    }
                                }
                            }
                        )
                        if loadingTheaterMonth != nil {
                            ProgressView("장면을 준비하는 중")
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .task(id: mode == .month ? selectedDay.monthKey : nil) {
                if mode == .month { await store.selectMonth(selectedDay.monthKey) } else { store.releaseMonth() }
            }
            .accessibilityIdentifier("archive-scroll")
            .frame(maxWidth: .infinity)
            .background(ReelStyle.paper)
            .navigationTitle("")
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .safeAreaInset(edge: .top) { ReelErrorBanner(store: store) }
            .toolbar {
#if os(macOS)
                ToolbarItem(placement: .automatic) {
                    DayCinemaWordmark(height: 22)
                        .accessibilityIdentifier("home-brand-logo")
                }
                .sharedBackgroundVisibility(.hidden)
#else
                ToolbarItem(placement: .navigationBarLeading) {
                    DayCinemaWordmark(height: 22)
                        .accessibilityIdentifier("home-brand-logo")
                }
                .sharedBackgroundVisibility(.hidden)
#endif
                ToolbarItem(placement: .primaryAction) {
                    Button("설정", systemImage: "slider.horizontal.3") { settings = true }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("\(selectedDay.displayTitle) 기록하기", systemImage: "plus") {
                    store.perform { openEditor(try store.beginNewDiary(on: selectedDay), isNew: true) }
                }
                .buttonStyle(ArchivePrimaryButtonStyle())
                .disabled(store.loadingMonth != nil)
                .accessibilityIdentifier("new-diary")
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .frame(maxWidth: 760)
                .background(
                    ReelStyle.paper
                        .opacity(0.96))
            }
            .sheet(
                item: $editor,
                onDismiss: {
                    if let id = editingDiaryID, let record = store.diary(id) {
                        selectedDay = record.calendarDay
                        mode = .month
                    }
                    editingDiaryID = nil
                    creatingDiary = false
                }
            ) { route in DiaryEditorView(store: store, diaryID: route.id, isNew: creatingDiary).appToast() }
            .reelTheater(item: $theater) {
                TheaterView(diary: $0.diary, directory: store.imagesDirectory, isMonth: $0.isMonth)
            }
            .sheet(isPresented: $characterSetup) { CharacterSetupView(store: store).appToast() }
            .sheet(isPresented: $settings) { SettingsView(store: store).appToast() }
            .sheet(isPresented: $selectingDate) {
                let years = Array(Set(store.diaryIndex.years + [DiaryDay.today.year, selectedDay.year])).sorted(by: >)
                ArchiveDateSelectionView(
                    selected: selectedDay, years: years, index: store.diaryIndex,
                    selectYear: {
                        selectedDay = DiaryMonth(year: $0, month: selectedDay.month).selecting(day: selectedDay.day)
                    },
                    selectDate: {
                        selectedDay = $0
                        mode = .month
                    })
                    .appToast()
            }
            .alert("이 하루를 삭제할까요?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
                Button("취소", role: .cancel) { deleting = nil }
                Button("삭제", role: .destructive) {
                    if let deleting { store.perform { try store.deleteDiary(deleting.id) } }
                    deleting = nil
                }
            } message: {
                Text("일기와 장면을 이 기기에서 삭제합니다. 되돌릴 수 없어요.")
            }
        }
    }

    private func openEditor(_ id: UUID, isNew: Bool = false) {
        editingDiaryID = id
        creatingDiary = isNew
        editor = DiaryRoute(id: id)
    }
}

private struct ArchiveDayRecords: View {
    let day: DiaryDay
    let records: [DiaryRecord]
    let directory: URL
    let open: (DiaryRecord) -> Void
    let edit: (DiaryRecord) -> Void
    let play: (DiaryRecord) -> Void
    let delete: (DiaryRecord) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("\(day.displayTitle)의 기록")
                    .font(.headline)
                Spacer()
                Text("\(records.count)편")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityIdentifier("archive-day-summary")
            if records.isEmpty {
                VStack(spacing: 12) {
                    CinemaPopcornMark()
                    Text("아직 남긴 장면이 없어요")
                        .font(.subheadline)
                    Text("이날의 기억을 기록해 보세요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .modifier(ReelGlassSurface(cornerRadius: 20))
                .accessibilityIdentifier("archive-empty-cinema")
            } else {
                LazyVStack(spacing: 16) {
                    ForEach(records) { diary in
                        VStack(spacing: 0) {
                            Button {
                                open(diary)
                            } label: {
                                DiaryPoster(diary: diary, directory: directory)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("archive-record-\(diary.id)")
                            HStack {
                                if !diary.isPublished {
                                    Label("작성 중 · 이어서 쓰기", systemImage: "pencil.line")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if !diary.readyScenes.isEmpty {
                                    Button("상영", systemImage: "play.fill") { play(diary) }
                                        .font(.caption.bold())
                                        .buttonStyle(.plain)
                                        .frame(minHeight: 44)
                                }
                                Menu {
                                    Button("수정", systemImage: "pencil") { edit(diary) }
                                    Button("삭제", systemImage: "trash", role: .destructive) { delete(diary) }
                                } label: {
                                    Image(systemName: "ellipsis")
                                        .foregroundStyle(ReelStyle.ink)
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                #if os(macOS)
                                .menuStyle(.borderlessButton)
                                .menuIndicator(.hidden)
                                #endif
                                .tint(ReelStyle.ink)
                                .accessibilityLabel("기록 더보기")
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 8)
                        }
                        .modifier(ReelGlassSurface(cornerRadius: 22, flat: true))
                    }
                }
            }
        }
    }
}

struct DiaryPoster: View {
    let diary: DiaryRecord
    let directory: URL
    var featured = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if featured {
                ReelImage(
                    url: diary.readyScenes.compactMap(\.image).first.map { directory.appending(path: $0.filename) }, fill: true
                )
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 20))
            }
            HStack(alignment: .top, spacing: 16) {
                if !featured {
                    Group {
                        if let image = diary.readyScenes.compactMap(\.image).first {
                            ReelImage(url: directory.appending(path: image.filename))
                        } else {
                            Image(systemName: "film.stack")
                                .font(.system(size: 30, weight: .light))
                                .foregroundStyle(ReelStyle.accent.opacity(0.65))
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(ReelStyle.soft)
                                .accessibilityLabel("이미지 준비 전")
                        }
                    }
                    .frame(width: 82, height: 100)
                    .clipShape(RoundedRectangle(cornerRadius: 13))
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(diary.calendarDay.date() ?? diary.date, format: .dateTime.year().month().day())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(diary.displayTitle)
                        .font(.system(featured ? .title2 : .headline, design: .serif, weight: .semibold))
                        .foregroundStyle(ReelStyle.ink)
                        .lineLimit(2)
                    if !diary.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(diary.summary)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(5)
                    }
                    Text("\(DiaryMood.title(diary.mood)) · \(diary.readyScenes.count)장면")
                        .font(.caption)
                        .foregroundStyle(ReelStyle.accent)
                }
                Spacer(minLength: 0)
                Image(systemName: featured ? "play.circle.fill" : "chevron.right")
                    .font(featured ? .title : .footnote)
            }
        }
        .padding(16)
    }
}
