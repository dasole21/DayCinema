# DayCinema 운영자 후속 작업

최종 정리: 2026-12-10. 코드 구현과 웹 계정 설정 완료는 구분합니다. 체크되지 않은 항목은 실제 계정에서 확인하지 않은 상태이며, 구현 완료만으로 체크하지 않습니다. 이후 “내가 해야 할 설정”, “후속 작업”, “출시 준비”를 물으면 이 문서의 미완료 항목을 기준으로 안내합니다. 계정 ID나 실제 완료 사실을 전달받으면 해당 항목을 갱신합니다.

## 1. 광고 설정 — 미완료

- [x] `https://dasole21.github.io/app-ads.txt` 공개 응답 HTTP 200 및 판매자 코드 `pub-7771687908708101` 일치 확인(2026-12-10). GitHub 저장소 파일 보기 주소와 별개의 실제 Pages 게시 주소입니다. AdMob 검증 완료는 미확인입니다.
- [x] 후속 공개 점검에서 홈페이지 `https://dasole21.github.io/`와 `/app-ads.txt` 모두 HTTP 200, GitHub Pages 배포 성공 및 판매자 코드 일치를 확인했습니다(2026-12-10).
- [ ] App Store 마케팅 URL을 `https://dasole21.github.io/`로 연결하고, AdMob의 앱 확인·준비 심사 상태를 확인합니다. App Store 미공개 앱이면 공개 후 스토어 연결과 최종 검증을 마무리합니다.

- [x] 사용자 제공 판매자 코드로 저장소 루트의 [app-ads.txt](../app-ads.txt) 생성: `pub-7771687908708101` (2026-12-10). 웹사이트 게시 완료는 확인했으며, AdMob 검증 완료는 아직 확인하지 않았습니다.

- [ ] AdMob 계정 승인·지급 설정 확인.
- [ ] iOS 앱 등록: 번들 ID `com.kangdasol.daycinema`.
- [x] 앱 ID(`~` 포함)와 보관함 배너 광고 단위 ID(`/` 포함) 발급 및 프로젝트 입력 확인.
- [x] Xcode DayCinema target Build Settings의 Release `ADMOB_APP_ID` 및 `ADMOB_BANNER_UNIT_ID`를 실제 값으로 교체. Debug 배너는 항상 Google 테스트 단위를 사용.
- [ ] AdMob 개인정보 보호 및 메시지에서 대상 지역에 맞는 메시지 구성·게시.
- [ ] 개발자 사이트 루트 `/app-ads.txt` 게시, App Store 마케팅 URL 연결, AdMob 앱 확인/준비 상태 검토.
- [ ] 공개 Notion 개인정보 처리방침과 App Store 개인정보 답변에 광고 SDK 처리 정보 반영.
- [ ] 실제 앱 ID로 지역별 동의·거부·설정 변경과 테스트 기기 동작 확인.

현재 프로젝트의 앱 ID는 `ca-app-pub-7771687908708101~3923955522`로 변경됐습니다. `ADMOB_BANNER_UNIT_ID`는 `ca-app-pub-7771687908708101/7038746017`로 입력됐습니다. 앱 ID가 운영 값이어서 SDK 초기화는 동의·구매 상태에 따라 가능하며, 서버상 등록/승인 상태는 별도 확인해야 합니다. **앱 ID를 빈 문자열로 바꾸면 SDK의 실행 시 검사로 크래시가 발생할 수 있습니다.** 상세 절차: [ADMOB_SETUP.md](ADMOB_SETUP.md).

## 2. 광고 제거 인앱결제 설정 — 미완료

**선택한 판매 가격: 미국 기준 $1.99, 광고 영구 제거 1회 구매(2026-12-10 사용자 결정).** App Store Connect에서 실제 가격 설정이 완료됐는지는 별도 확인이 필요합니다. 한국 등 다른 국가의 가격은 App Store Connect 가격표에서 확인합니다. 로컬 StoreKit 테스트 가격도 $1.99로 맞췄습니다. 로컬 설정 변경은 App Store Connect의 운영 가격에 자동 반영되지 않습니다.

심사용 영문 캡처: [DayCinema_AdRemoval_Review_en-US.png](../output/design/DayCinema_AdRemoval_Review_en-US.png). iPhone 시뮬레이터의 로컬 StoreKit $1.99 상품 화면을 실제 캡처한 1206×2622 원본 PNG입니다. 운영 상품 조회나 가격 설정 완료를 증명하는 자료는 아닙니다.

- [ ] App Store Connect **비즈니스**에서 Paid Apps Agreement 수락 및 세금·은행 정보 확인. 앱 자체는 무료로 두고 광고 제거 상품만 유료로 설정합니다.
- [ ] DayCinema 앱의 **수익화 → 앱 내 구입**에서 **비소모성(Non-Consumable)** 상품 생성.
- [ ] 상품 ID를 **`com.kangdasol.daycinema.removeads`**로 등록. 코드 `AdRemovalStore.productID` 및 로컬 StoreKit 설정과 정확히 일치해야 합니다.
- [ ] 참조 이름(예: DayCinema Remove Ads), 판매 국가·지역, 세금 카테고리, 실제 판매 가격 확정. `Configuration/DayCinema.storekit`의 1.99는 선택한 미국 가격과 맞춘 로컬 테스트 값입니다. App Store Connect에서도 별도로 $1.99를 설정해야 합니다.
- [ ] 상품 표시 이름·설명 등록(영어·한국어·스페인어·일본어·중국어 간체·번체). 예: “광고 제거” / “한 번 구매하고 광고 없이 하루를 기록하세요.”
- [ ] 가족 공유 허용 여부 결정. 현재 로컬 테스트 상품은 가족 공유를 켜지 않았으며, 운영 설정은 아직 확정하지 않았습니다.
- [ ] 심사 정보에 설정의 광고 제거 화면 스크린샷과 동작 설명 등록. Mac은 광고가 없으므로 Mac에 광고 제거 판매 UI를 제공하지 않는다는 점도 필요한 경우 안내.
- [ ] Sandbox 테스트 계정과 실제 App Store Connect 상품으로 구매·취소·승인 대기·복원·재설치·환불 및 다른 기기 구매 반영 검증.
- [ ] 첫 비소모성 인앱결제는 새 앱 버전과 함께 심사에 포함하여 제출. 상품 메타데이터·계약·판매 가능 상태 확인.

단순 광고 제거는 StoreKit 2의 검증된 거래와 현재 권한을 기기에서 확인합니다. 자체 구매 서버, 서버 API 키 또는 알림 웹훅을 이번 구현의 전제조건으로 추가하지 않았습니다. Apple 계정 계약이나 이후 서버 연동에 따라 요구되는 설정은 별도로 확인합니다.

## 3. 구현된 동작

- 미구매 확인 후 기본 보관함 하단 광고 제공. 작성·상영 화면에는 배너를 추가하지 않음.
- 앱 시작 시 현재 구매 권한을 먼저 확인. 확인 중·검증 실패·구매자는 광고 요청 금지.
- 구매 성공 시 즉시 배너와 광고 영역 제거. 구매 내역을 확인한 구매자는 UMP/광고 SDK 초기화도 건너뜀. 이미 시작한 Google SDK를 종료하는 API를 구현한 것은 아니며 이후 광고 요청과 배너 갱신을 막는 방식.
- 설정에 실제 StoreKit 표시 가격, 구매, 구매 복원, 상품 조회 실패/재시도, 구매 완료 상태 제공. 미등록 상품은 구매 버튼 비활성화.
- Apple의 거래 업데이트와 포그라운드 복귀 시 현재 권한 확인. 환불·취소된 권한은 광고 제거 혜택 해제. 구매 승인 대기나 결제창 취소만으로 혜택을 주지 않음.
- UserDefaults의 임의 구매 플래그를 쓰지 않음. `AppStore.sync()`는 사용자가 구매 복원을 누를 때만 호출.
- Mac은 원래 광고가 없으며 광고 제거 판매 UI도 없음.

## 4. 로컬 테스트와 운영 구분

수동 구매 테스트는 **DayCinema-Purchases** scheme을 선택합니다. `Configuration/DayCinema.storekit`의 가상 상품을 사용하며 실제 결제는 발생하지 않습니다. 일반 DayCinema scheme에는 로컬 상품을 연결하지 않았습니다. TestFlight/Sandbox/운영 결제는 App Store Connect에 실제 상품을 등록해야 하며, 로컬 테스트 통과만으로 해당 설정이 완료되지는 않습니다.

광고 테스트는 Google 전용 테스트 광고를 사용합니다. 실제 광고 클릭으로 결제 전후를 검증하지 않습니다. 배포 전 상품 ID와 App Store 표시 가격, 구매 복원 안내가 모두 실제 구성과 맞는지 확인합니다.

### 로컬 자동 테스트 재현

로컬 StoreKit 구성은 테스트용 scheme과 test plan에만 연결했습니다. 테스트 시뮬레이터를 선택한 뒤 아래와 같이 실행할 수 있습니다. `TEST_RUNNER_DAYCINEMA_VERIFY_PURCHASES=1`은 실제 결제가 아닌 로컬 StoreKit 검증을 명시적으로 켜는 플래그입니다.

```sh
TEST_RUNNER_DAYCINEMA_VERIFY_PURCHASES=1 xcodebuild \
  -project DayCinema.xcodeproj \
  -scheme DayCinema-Purchases-UI \
  -destination 'platform=iOS Simulator,id=<시뮬레이터 UUID>' \
  -only-testing:DayCinemaUITests/AdRemovalUITests \
  CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- test
```

StoreKit 통합 단위 테스트는 scheme을 `DayCinema-Purchases`, 선택 대상을 `DayCinemaTests/AdRemovalStoreTests`로 바꿉니다. 일반 scheme에는 테스트용 StoreKit 설정을 연결하지 않습니다. Mac 앱에는 구매 UI가 없으며, 실제 StoreKit 통합 테스트는 iOS에서 실행합니다.

초기 테스트에서는 잘못된 scheme 상대 경로·테스트 설정 및 서명 없는 실행으로 StoreKit 서비스 오류가 있었습니다. scheme은 `.xcodeproj` 기준 `../Configuration/DayCinema.storekit`, test plan은 `storeKitConfiguration: DayCinema.storekit`을 사용하고 로컬 임시 서명으로 검증했습니다. 이 테스트 설정을 운영 ID나 운영 결제 설정으로 혼동하지 않습니다.

## 5. 이번 작업의 검증 결과

- 일반 단위 테스트 90개 통과(Mac 실행, 기존 저장·작성·상영 로직 포함).
- iOS StoreKit 통합 단위 테스트 4개 통과: 구매·재실행·복원, 취소·실패, 환불 알림에 따른 권한 해제, 복원할 구매 없음.
- iPhone 시뮬레이터 UI 검증 통과: 실제 로컬 구매→재실행 유지→구매 복원, 테스트 결제창 취소, 상품 조회 실패 시 비활성화→재시도 성공.
- iOS Debug 테스트 빌드와 최종 Release 빌드 통과, 결제 문구 6개 언어 리소스 확인.
- 실제 과금 상품, 운영 계정, 실기기 Sandbox/TestFlight, 국가별 판매·가격, 실광고와 구매의 결합 동작 및 App Store 심사는 별도 확인 필요. 위 운영자 체크박스는 이 검증 결과로 자동 완료 처리하지 않습니다.

## 6. Mac 배포 시 참고

Mac 업로드 오류의 앱 카테고리와 ICNS(1024px 포함)는 수정되었습니다. 이전 Archive는 바뀌지 않으므로 새 Archive로 업로드합니다. App Store 서버에서 재업로드/검증에 통과했는지는 아직 운영자 확인이 필요합니다.

공식 근거: [인앱결제 구성](https://developer.apple.com/help/app-store-connect/configure-in-app-purchase-settings/overview-for-configuring-in-app-purchases/), [인앱결제 제출](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase/), [구매 복원](https://developer.apple.com/documentation/storekit/appstore/sync()), [현재 구매 권한](https://developer.apple.com/documentation/storekit/transaction/currententitlements), [Google 광고 설치](https://developers.google.com/admob/ios/quick-start).


## 7. 광고·상품 판매 출시 설정 재점검 (2026-12-10)

### 저장소에서 확인한 현재 상태

- 최신 프로젝트 점검에서 `ADMOB_APP_ID`는 `ca-app-pub-7771687908708101~3923955522`로 입력됐고, `ADMOB_BANNER_UNIT_ID`는 `ca-app-pub-7771687908708101/7038746017`로 입력됐습니다. 변경한 개인정보 처리와 함께 새 Archive가 필요합니다. 실제 AdMob 앱 승인 상태는 미확인입니다.
- 구매 상품 ID는 `com.kangdasol.daycinema.removeads`, 선택한 미국 가격과 로컬 테스트 값은 $1.99입니다. App Store Connect의 실제 상품·가격·심사 승인 완료는 저장소만으로 확인할 수 없습니다.
- 설정의 공개 개인정보 처리방침 링크는 Notion 주소를 사용합니다. 비로그인 상태에서 열리는지와 광고 SDK·구매 처리 안내가 실제 공개 문서에 반영됐는지 운영자가 확인해야 합니다. 저장소 초안 수정은 Notion을 갱신하지 않습니다.
- GoogleMobileAds 13.13.0의 배포 SDK privacy manifest를 확인했습니다. 대략적 위치, 기기 ID, 광고 데이터, 제품 상호작용, 충돌·성능·기타 진단 데이터 선언이 있으며 기기 ID 선언에는 추적 용도가 포함됩니다. 이 선언만으로 실제 운영 앱의 최종 데이터 처리 여부를 단정하거나 App Store 답변을 자동 확정하지 않습니다.
- 2026-12-10 운영 방향: 동의한 이용자에게 맞춤형 광고 제공. UMP 이후 ATT 요청, 미허용 시 개인화 제한, 권한 변경 시 배너 재요청을 구현했습니다. UMP 동의와 ATT는 별개이며 Google 동의가 더 제한적이면 해당 제한을 따릅니다. 지역별 실제 메시지 검증은 미완료입니다.

### App Store Connect 추가 입력·확인

- [ ] 비즈니스: 유료 앱 계약 유효, Apple에서 요구하는 세금 정보와 은행/예금주 정보 완료. 앱 자체 가격은 무료, 광고 영구 제거만 비소모성 유료 상품으로 유지.
- [ ] 상품 상세: 정확한 상품 ID·비소모성 유형·미국 $1.99·국가별 가격/판매 지역·세금 카테고리 확인. `App Store 현지화`에 최소 한 언어의 표시 이름과 설명을 추가하고 상품 페이지 저장. 앱 내 번역/식별 정보/심사 메모는 상품 현지화를 대체하지 않음.
- [ ] 심사 제출: 심사용 캡처와 설명을 등록하고, 첫 비소모성 상품은 광고 제거 기능이 포함된 iOS 앱 버전 및 해당 업로드 빌드와 함께 제출. TestFlight 업로드만으로 심사 제출 항목에 앱 버전이 자동 추가되지는 않음.
- [ ] 앱 개인정보: Google 광고 SDK를 활성화할 실제 배포에 맞춰 수집 항목·용도·사용자 연결·추적 여부를 검토. 기존 ‘데이터 수집하지 않음’ 답변을 그대로 사용하지 않음. `docs/app-store-privacy-review-ko.md`와 Google 공개 자료, 최종 Archive 개인정보 보고서 대조.
- [ ] 개인정보 처리방침 URL: 비로그인 접근 확인, 운영자 연락처·Google 광고 데이터 처리·이용자 선택·StoreKit 구매 안내 반영.
- [ ] 앱 정보/연령 등급: 광고 포함 등 관련 설문 답변을 실제 앱과 일치하도록 갱신.
- [ ] EU에도 배포하는 경우: DSA 거래자 상태 신고 확인. 거래자에 해당하면 Apple이 요구하는 공개 주소·전화번호·이메일 및 검증 완료. 거래자 여부는 운영자가 실제 사업·배포 상황을 기준으로 결정.
- [ ] 선택 사항: 자격에 해당한다면 App Store Small Business Program 신청·승인 여부 확인. 가입 완료를 확인하기 전에는 낮은 수수료율 적용을 전제하지 않음.

### AdMob 추가 입력·확인

- [ ] AdMob 앱: iOS DayCinema 등록, 번들 ID 확인, 공개된 App Store 항목과 연결. 미출시 앱으로 등록했으면 공개 후 스토어 연결 확인.
- [ ] 광고 단위: 보관함 하단용 배너 생성. 앱 ID(`~`)와 광고 단위 ID(`/`)를 구분하여 Release 설정에 반영.
- [ ] 개인정보 보호 및 메시지: 공개 처리방침 URL과 대상 지역/이용자 정책에 맞는 메시지를 구성·게시. 국가별 동의·거부·설정 재열기 동작 검증.
- [ ] 개발자 사이트: AdMob의 계정별 판매자 행을 사이트 루트 `/app-ads.txt`에 게시. App Store 마케팅 URL에서 그 개발자 사이트를 연결. 앱용 API 서버는 필요하지 않으며 공개 정적 사이트로도 파일 게시 가능. Notion 처리방침 URL 등록만으로 app-ads.txt 설정이 완료되는 것은 아님.
- [ ] 앱 확인/준비 상태: app-ads.txt 검증 및 app readiness 심사 승인 상태 확인. 계정/정책 센터에 광고 게재 제한이나 미처리 항목이 없는지 확인.
- [ ] 지급: AdMob에서 요구하는 지급 프로필·본인 확인·세금·은행 정보 및 표시되는 추가 확인 완료. Apple 정산 정보와 Google 정산 정보는 별개로 관리.
- [ ] 배포 전 실제 설정 검증: 일반 DayCinema 빌드의 TestFlight에서 운영 상품 조회/구매/복원 확인. 승인된 테스트 기기/테스트 광고로 미구매→구매→복원/재실행 후 광고 차단 및 권한 취소 처리 확인. 웹 설정 완료만으로 이 검증을 완료 처리하지 않음.

공식 확인 자료: [Apple 인앱결제 설정](https://developer.apple.com/help/app-store-connect/configure-in-app-purchase-settings/overview-for-configuring-in-app-purchases/), [첫 인앱결제 심사](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase), [연령 등급](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating), [EU 거래자 정보](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements), [Google SDK 데이터 공개](https://developers.google.com/admob/ios/privacy/data-disclosure), [UMP 설정](https://developers.google.com/admob/ios/privacy), [app-ads.txt](https://developers.google.com/admob/ios/app-ads), [AdMob 앱 확인](https://support.google.com/admob/answer/14538460), [AdMob 앱 준비 심사](https://support.google.com/admob/answer/10564477).

## 8. 파일 게시 완료 이후 다음 순서

1. 실제 앱·배너 ID 입력은 확인했습니다. 개인정보 변경을 포함한 새 Archive를 만들고 승인된 테스트 기기로 검증합니다. 테스트 파일의 잘못된 앱 ID 예시와 실제 빌드 설정은 구분합니다.
2. App Store 마케팅 URL 등록, AdMob 앱의 스토어 연결·app-ads.txt 확인·앱 준비 심사 상태 확인. 웹 파일 공개와 AdMob 검증 완료는 별개이며, 앱이 아직 App Store에 공개되지 않았다면 공개 후 연결 상태를 재확인합니다.
3. AdMob 동의 메시지 게시, 공개 개인정보 처리방침 및 App Store 개인정보 신고를 실제 광고 운영 구성에 맞춰 확인.
4. 운영 광고 제거 상품의 $1.99 가격·현지화·계약 상태 확인 후, 일반 DayCinema 빌드로 Sandbox/TestFlight에서 상품 조회·구매·재실행·복원 확인. 광고 차단 결합 동작은 테스트 광고/승인된 테스트 기기로 검증합니다.
5. 첫 비소모성 구매 상품과 결제 구현이 포함된 iOS 앱 버전·빌드를 같은 제출에 포함하여 심사 진행.

## 9. 개인정보 안내 갱신 현황 (2026-12-10)

- [x] 운영자 표시 이름 **깅디솔**, 개인정보 문의 **dasole21@naver.com** 사용자 확인.
- [x] 공개 정책 원고 [privacy-policy-draft-ko.md](privacy-policy-draft-ko.md)에 연락처·Google 광고 처리·동의/ATT 선택·StoreKit 구매 안내 반영.
- [x] [AdMob 메시지 게시 가이드](ADMOB_PRIVACY_SETUP.md)와 [App Store 신고 항목표](app-store-privacy-review-ko.md) 작성.
- [ ] 공개 Notion 페이지에 원고 게시 및 실제 시행일 표시, 비로그인 접근 확인.
- [ ] AdMob의 해당 지역 메시지 구성·게시 및 실제 앱 ID로 검증.
- [ ] App Store Connect 앱 개인정보 답변 저장·게시.

브라우저 연결이 불가능하여 위 외부 세 곳에는 직접 저장하지 않았습니다. 코드·원고 준비와 외부 게시 완료를 구분합니다.

### 이번 개인정보 변경의 로컬 검증

- iOS Debug 시뮬레이터 빌드 및 iOS Release 기기용 빌드 성공.
- Mac 단위 테스트 90개 / 19개 suite 통과.
- 컴파일된 추적 권한 문구의 영어·스페인어·일본어·한국어·중국어 간체/번체 리소스 확인.
- 운영 계정의 지역별 UMP 메시지와 실광고 게재 승인 검증은 별도 필요.
- 격리된 iPhone 시뮬레이터 UI 테스트 통과: Google 예제 앱 ID의 UMP 안내 → 한국어 시스템 ATT 설명 → 추적 금지 → 보관함·일기 편집·이탈 확인·설정 이동. 새 거부 흐름에서는 배너 컨테이너만 확인했고 실제 광고 소재 표시는 확인하지 못했습니다. 운영 계정의 메시지 게시·실광고·네트워크 개인화 여부를 입증하는 테스트는 아닙니다.
