# Google AdMob 연결 및 배포 설정

## 적용한 구성

- Google 공식 Swift Package Manager: GoogleMobileAds 13.13.0, UserMessagingPlatform 3.1.0. 실제 해석 버전은 `Package.resolved`에 보관합니다.
- iPhone·iPad만 광고 SDK를 연결합니다. 네이티브 Mac 앱은 광고 SDK를 링크하거나 초기화하지 않습니다.
- 앱 실행마다 UMP 동의 정보를 갱신하고 필요한 양식을 표시합니다. `canRequestAds`가 허용된 뒤 광고 SDK를 한 번 초기화합니다. 오류가 발생하고 유효한 동의도 없으면 광고를 요청하지 않습니다.
- 보관함 하단에 화면 너비에 맞는 적응형 배너를 배치했습니다. 기록하기 버튼과 별도 영역이며 작성·상영 화면에 배너를 추가하지 않았습니다. 로드 실패 시 영역을 접습니다. 화면 너비가 바뀌면 새 크기로 요청합니다.
- UMP에서 요구하는 경우 설정에 ‘광고 개인정보 설정’을 표시합니다. 설정 양식을 여는 동안 배너를 제거하며, 완료 후 현재 동의를 다시 확인합니다.
- 일기 본문·이미지·캐릭터·녹음은 광고 요청의 타깃 정보로 전달하지 않습니다. 광고 SDK 자체가 처리하는 기기·광고 데이터와는 별개입니다.
- UMP 처리 후 iOS ATT를 요청합니다. 추적 미허용 시 개인화를 제한하며, 허용하더라도 UMP·지역별 동의를 따릅니다. 동의 메시지 게시와 공개 정책 갱신은 [ADMOB_PRIVACY_SETUP.md](ADMOB_PRIVACY_SETUP.md)를 확인하세요.

## 개발과 배포 ID

Xcode에서 **DayCinema target → Build Settings → User-Defined**를 확인합니다.

| 항목 | Debug | Release |
| --- | --- | --- |
| `ADMOB_APP_ID` | 실제 iOS 앱 ID | 실제 iOS 앱 ID |
| `ADMOB_BANNER_UNIT_ID` | 코드에서 Google 테스트 배너 ID를 항상 사용 | 실제 배너 광고 단위 ID |

앱 ID는 `ca-app-pub-…~…`, 광고 단위 ID는 `ca-app-pub-…/…` 형식이며 서로 다릅니다. Info.plist는 `Configuration/iOS-Info.plist`에서 두 빌드 설정을 읽습니다. SDK 설치용 GoogleService-Info.plist나 Firebase 프로젝트는 필요하지 않습니다.

Release 앱 ID가 예제 ID이면 앱 코드에서 SDK를 초기화하거나 광고를 요청하지 않습니다. Google SDK는 `start()`를 호출하기 전에도 Info.plist를 검사하므로 **앱 ID를 비우거나 잘못된 문자열을 넣으면 실행 시 크래시가 발생할 수 있습니다.** 광고를 사용하지 않을 때도 기본 예제 ID를 유지하세요. 배너 ID가 없거나 테스트 배너 ID이면 Release 배너를 요청하지 않습니다. 현재 Debug·Release 앱 ID는 `ca-app-pub-7771687908708101~3923955522`, Release 배너 ID는 `ca-app-pub-7771687908708101/7038746017`입니다. 서버상 승인·게재 상태는 별도 확인해야 합니다.

현재 Debug도 실제 앱 ID로 UMP를 검증할 수 있도록 설정되어 있습니다. 광고 단위는 계속 Google 테스트 ID를 사용합니다. Google 예제 앱 ID로는 운영 계정의 메시지 게시 상태를 검증할 수 없습니다.

## 사용자가 웹에서 해야 할 작업

1. [AdMob](https://admob.google.com/) 계정을 만들고 계정 승인·지급 관련 정보를 설정합니다.
2. **앱 → 앱 추가 → iOS**로 DayCinema를 등록합니다. 아직 스토어에 공개되지 않았다면 미출시 앱으로 등록하고 이후 스토어 항목을 연결합니다. 번들 ID는 `com.kangdasol.daycinema`입니다. 앱 설정에서 **앱 ID**를 복사합니다.
3. 해당 앱의 **광고 단위 → 광고 단위 추가 → 배너**에서 ‘보관함 하단’ 광고 단위를 만들고 **광고 단위 ID**를 복사합니다. 자동 새로고침 주기는 AdMob에서 관리합니다.
4. **개인정보 보호 및 메시지**에서 앱에 맞는 유럽 규정·미국 주 규정 등의 메시지를 구성·게시합니다. 개인정보 처리방침 URL, 광고 파트너 및 운영 방식에 맞는 선택 항목도 확인합니다. 현재 앱은 게시된 UMP 메시지를 받아 표시하도록 연결되어 있습니다. 대상 이용자·서비스 지역 정책은 운영자가 확정해야 합니다.
5. **앱 → app-ads.txt**에서 계정에 제공되는 판매자 행을 복사하고, 개발자 사이트 루트의 `/app-ads.txt`에 게시합니다. App Store Connect의 **마케팅 URL**에 그 사이트를 등록합니다. AdMob에서 앱 확인을 요청하고 검증·앱 준비 상태를 확인합니다. 개인정보 처리방침을 Notion에 게시하는 것과 app-ads.txt용 사이트를 마련하는 것은 별개입니다.
6. 공개 개인정보 처리방침과 App Store Connect의 **앱 개인정보** 답변을 광고 SDK의 실제 동작에 맞춰 갱신합니다. 기존 ‘데이터 수집하지 않음’ 답변을 그대로 유지하면 안 됩니다. 검토 초안은 `docs/app-store-privacy-review-ko.md`, `docs/privacy-policy-draft-ko.md`입니다. 공개 Notion 페이지는 이 저장소 수정으로 갱신되지 않습니다.
7. 앱 ID와 배너 ID를 위 Release 설정에 입력하고 새 Archive로 테스트·배포합니다. 심사/계정/앱 준비 상태에 따라 실광고 제공이 제한될 수 있습니다.

## 검증 방법과 범위

- 일반 UI 테스트와 단위 테스트 실행 중에는 광고 초기화를 막습니다. DEBUG에서 `DAYCINEMA_TEST_ADS=1`을 명시하면 임시 일기 라이브러리와 함께 Google 테스트 광고를 검증할 수 있습니다. Release에서는 이 환경변수로 활성화할 수 없습니다.
- 실기기 개발 테스트에서도 실제 광고를 클릭하지 마세요. Debug는 전용 테스트 광고 단위를 사용합니다.
- 실제 계정 ID, 메시지 게시, 지역별 동의/거부·설정 변경, 광고 로드 실패, 회전, App Store 개인정보 보고서를 배포 전 확인합니다. 이번 소스 작업만으로 계정 승인을 확인하거나 웹 설정을 완료하지는 않습니다.

## 이번 작업에서 확인한 결과

- iOS Debug·Release 빌드 성공, Mac Release 아카이브 성공.
- 기존 테스트와 광고 설정 테스트를 포함하여 단위 테스트 89개 통과.
- iPhone·iPad 시뮬레이터에서 실제 Google 테스트 배너 표시, 세로·가로의 화면 내 배치, 기록하기·편집 진입·이탈·설정 동작 확인. UI 검증은 초기 크기 측정이 끝난 뒤 화면 내 배치를 검사합니다.
- 과거 검증 기록: Release의 빈 앱 ID로 발생하던 `GADInvalidInitializationException`을 재현했습니다. 기본값을 유효한 예제 앱 ID로 수정한 뒤 Release 앱이 정상 실행되고 20초 이상 유지되는 것을 확인했습니다. 당시 예제 ID로 광고 요청 차단을 확인했습니다. 현재 운영 ID 설정 이후의 실광고 승인과는 별개입니다.
- 실제 계정 ID·지역별 동의 양식·실광고 및 App Store 서버 업로드 검증은 수행하지 않았습니다.

## Mac 업로드 오류 수정

- 앱 카테고리: `public.app-category.lifestyle`.
- `Configuration/macOS-Info.plist`의 `CFBundleIconFile`은 `DayCinemaMac`을 지정합니다.
- `DayCinema/Resources/DayCinemaMac.icns`에는 512pt @2x(1024px, `ic10`)를 포함한 Mac 아이콘이 들어 있습니다. iOS에서는 이 파일을 제외합니다.
- Xcode 27에서 asset catalog가 생성한 ICNS에 큰 표현이 빠지는 것을 실제 아카이브에서 확인하여, 전체 표현이 있는 ICNS를 명시적으로 사용합니다. 로고 원본을 변경할 때 Mac ICNS도 함께 다시 만들어야 합니다.
- 수정 전 아카이브는 바뀌지 않습니다. **새 Archive**를 만들고 배포해야 합니다. 로컬 서명 없는 아카이브의 메타데이터·아이콘 검증과 App Store 서버의 업로드 검증은 구분합니다.

공식 참고: [SDK 설치](https://developers.google.com/admob/ios/quick-start), [배너](https://developers.google.com/admob/ios/banner), [UMP](https://developers.google.com/admob/ios/privacy), [iOS 개인정보 전략](https://developers.google.com/admob/ios/privacy/strategies), [SDK 데이터 공개](https://developers.google.com/admob/ios/privacy/data-disclosure), [app-ads.txt](https://developers.google.com/admob/ios/app-ads).

## 광고 제거 구매 연동

광고 요청은 StoreKit 현재 구매 권한을 확인한 미구매자에게만 허용합니다. 구매 확인 중·검증 실패·광고 제거 구매자는 배너 영역을 표시하지 않습니다. 상품 등록과 결제 관련 운영 설정은 [OWNER_FOLLOW_UPS.md](OWNER_FOLLOW_UPS.md)를 확인하세요. 과거 광고 검증 기록은 결제 연동 전 결과이며, 결제 연동 검증은 별도로 수행합니다.
