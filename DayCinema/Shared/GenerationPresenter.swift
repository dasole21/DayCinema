import SwiftUI
import ImagePlayground

struct GenerationPresenter: ViewModifier {
    @Binding var input: ImageGenerationInput?
    let directory: URL
    let onImage: (URL, ImageGenerationInput) throws -> Void
    let onError: (Error) -> Void
    var onSuccessDismissed: () -> Void = {}
    @AppStorage(ContentRightsPolicy.generationNoticeKey) private var acknowledgedRights = false
    @State private var showingRights = false
    @State private var presented = false
    @State private var reference: Image?
    @State private var concepts: [ImagePlaygroundConcept] = []
    @State private var awaitingSuccessDismissal = false

    private var options: ImagePlaygroundOptions {
        var options = ImagePlaygroundOptions()
        options.personalization = .disabled
        if #available(iOS 27.0, macOS 27.0, visionOS 27.0, *) {
            options.sizeSpecification = .closest(to: CGSize(width: 768, height: 1024))
        }
        return options
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: input?.id) { _, id in
                guard id != nil, let input else { return }
                if acknowledgedRights { prepare(input) } else { showingRights = true }
            }
            .sheet(
                isPresented: $showingRights,
                onDismiss: {
                    // 안내가 닫힌 뒤 시스템 생성 화면을 열어 두 시트의 동시 표시를 피한다.
                    if acknowledgedRights, let input { prepare(input) } else { input = nil }
                }
            ) {
                NavigationStack {
                    ContentRightsGuide()
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("취소", role: .cancel) {
                                    input = nil
                                    showingRights = false
                                }
                            }
                        }
                        .safeAreaInset(edge: .bottom) {
                            Button("확인하고 계속") {
                                acknowledgedRights = true
                                showingRights = false
                            }
                            .buttonStyle(ReelButtonStyle())
                            .padding()
                            .background(.regularMaterial)
                            .accessibilityIdentifier("content-rights-continue")
                        }
                }
                .appToast()
            }
            .imagePlaygroundSheet(isPresented: $presented, concepts: concepts, sourceImage: reference) { url in
                if let input {
                    // 생성 결과 URL은 임시 영역이므로 부모의 저장 처리가 끝난 후 닫는다.
                    do {
                        try onImage(url, input)
                        awaitingSuccessDismissal = true
                    } catch {
                        onError(error)
                    }
                }
                input = nil
                reference = nil
                presented = false
            } onCancellation: {
                input = nil
                reference = nil
                presented = false
            }
            .task(id: presented) {
                guard !presented, awaitingSuccessDismissal else { return }
                do {
                    try await Task.sleep(for: .milliseconds(500))
                } catch {
                    return
                }
                guard awaitingSuccessDismissal else { return }
                awaitingSuccessDismissal = false
                onSuccessDismissed()
            }
            .imagePlaygroundGenerationStyle(.illustration, in: [.illustration])
            .imagePlaygroundOptions(options)
    }

    private func prepare(_ input: ImageGenerationInput) {
        if let source = input.sourceFile {
            guard let image = LocalImageFiles.image(at: directory.appending(path: source)) else {
                self.input = nil
                onError(DayCinemaError.invalidImage)
                return
            }
            reference = image
        } else {
            reference = nil
        }
        do {
            concepts = try GenerationConceptBuilder.concepts(for: input, directory: directory)
            presented = true
        } catch {
            self.input = nil
            reference = nil
            concepts = []
            onError(error)
        }
    }

}

// sourceImage는 첫 인물을, 추가 image concept는 나머지 인물의 기준 이미지를 전달한다.
// 캐릭터 생성의 단일 참고 사진 입력과는 구분한다.
enum GenerationConceptBuilder {
    static func concepts(for input: ImageGenerationInput, directory: URL) throws -> [ImagePlaygroundConcept] {
        var concepts = input.concepts.map { ImagePlaygroundConcept.text($0) }
        for file in input.additionalSourceFiles ?? [] {
            let url = directory.appending(path: file)
            guard LocalImageFiles.image(at: url) != nil,
                let concept = ImagePlaygroundConcept.image(url)
            else {
                throw DayCinemaError.invalidImage
            }
            concepts.append(concept)
        }
        return concepts
    }
}
