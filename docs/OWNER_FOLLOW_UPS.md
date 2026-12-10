# DayCinema 운영자 후속 작업

최종 정리: 2026-12-10. 코드 구현과 웹 계정 설정 완료는 구분합니다. 체크되지 않은 항목은 실제 계정에서 확인하지 않은 상태이며, 구현 완료만으로 체크하지 않습니다. 이후 “내가 해야 할 설정”, “후속 작업”, “출시 준비”를 물으면 이 문서의 미완료 항목을 기준으로 안내합니다. 계정 ID나 실제 완료 사실을 전달받으면 해당 항목을 갱신합니다.

## 1. 광고 설정 — 미완료

- [ ] AdMob 계정 승인·지급 설정 확인.
- [ ] iOS 앱 등록: 번들 ID `com.kangdasol.daycinema`.
- [ ] 앱 ID(`~` 포함)와 보관함 배너 광고 단위 ID(`/` 포함) 발급.
- [ ] Xcode DayCinema target Build Settings의 Release `ADMOB_APP_ID` 및 `ADMOB_BANNER_UNIT_ID`를 실제 값으로 교체. Debug 배너는 항상 Google 테스트 단위를 사용.
- [ ] AdMob 개인정보 보호 및 메시지에서 대상 지역에 맞는 메시지 구성·게시.
- [ ] 개발자 사이트 루트 `/app-ads.txt` 게시, App Store 마케팅 URL 연결, AdMob 앱 확인/준비 상태 검토.
- [ ] 공개 Notion 개인정보 처리방침과 App Store 개인정보 답변에 광고 SDK 처리 정보 반영.
- [ ] 실제 앱 ID로 지역별 동의·거부·설정 변경과 테스트 기기 동작 확인.

현재 Release는 유효한 Google 예제 앱 ID를 유지하되 앱 코드에서 광고 초기화·요청을 차단합니다. **앱 ID를 빈 문자열로 바꾸면 SDK의 실행 시 검사로 크래시가 발생할 수 있습니다.** 상세 절차: [ADMOB_SETUP.md](ADMOB_SETUP.md).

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
