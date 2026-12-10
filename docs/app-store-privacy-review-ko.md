# App Store 개인정보 신고 안내

검토 기준: 2026-12-10, GoogleMobileAds 13.13.0 / UMP 3.1.0. 이 문서는 입력 준비 자료이며 App Store Connect에 저장·게시한 상태가 아닙니다.

## 입력 순서

1. App Store Connect → DayCinema → 앱 개인정보에서 개인정보 처리방침 URL을 확인합니다. 현재 앱 링크는 [Notion 정책](https://app.notion.com/p/DayCinema-4311de27cfae80c091b0ca5800b1d427)입니다. [정책 본문](privacy-policy-draft-ko.md)을 실제 공개 페이지에 반영하고 비로그인 접근을 확인합니다.
2. 광고가 활성화되는 배포는 제3자 SDK의 수집을 포함하므로 ‘데이터 수집함’ 기준으로 작성합니다. 서버가 없거나 일부 이용자가 광고 제거를 구매했다고 ‘수집하지 않음’으로 답하지 않습니다.
3. 아래 SDK 선언을 실제 운영 구성 및 새 Archive의 개인정보 보고서와 대조해 데이터 유형·목적·연결·추적 답변을 입력합니다.
4. 맞춤형 광고를 제공하는 구성에서는 광고 식별자를 통한 추적을 신고에 반영합니다. ATT 거부 이용자에게 추적을 강제하지 않으며 UMP 동의는 ATT를 대신하지 않습니다.
5. 입력 내용을 검토한 뒤 저장·게시합니다. 기존 앱 개인정보 답변도 갱신해야 합니다.

## 설치된 SDK의 개인정보 manifest 근거

다음은 SDK가 선언한 처리 범위입니다. 모든 선언이 모든 광고 요청에서 발생한다는 뜻은 아니며, 최종 답변은 실제 광고 파트너·운영 설정을 반영해야 합니다. ‘사용자 연결’과 ‘추적’은 서로 다른 질문입니다.

| App Store 데이터 유형 | SDK 사용자 연결 선언 | SDK 추적 선언 | SDK 목적 선언 |
| --- | --- | --- | --- |
| 대략적인 위치 | Google Ads: 예 / UMP: 아니요 | 아니요 | 타사 광고, 개발자 광고·마케팅, 분석 / UMP: 앱 기능 |
| 기기 ID | 예 | 예 | 타사 광고, 개발자 광고·마케팅, 분석 |
| 광고 데이터 | 예 | 아니요 | 타사 광고, 개발자 광고·마케팅, 분석 |
| 제품 상호작용 | Google Ads: 예 / UMP: 아니요 | 아니요 | 타사 광고, 개발자 광고·마케팅, 분석 / UMP: 앱 기능 |
| 충돌 데이터 | 아니요 | 아니요 | 분석 |
| 성능 데이터 | 아니요 | 아니요 | 타사 광고, 개발자 광고·마케팅, 분석 / UMP: 앱 기능 |
| 기타 진단 데이터 | 아니요 | 아니요 | 타사 광고, 개발자 광고·마케팅, 분석 |

위 표는 설치된 GoogleMobileAds.framework 및 UserMessagingPlatform.framework의 PrivacyInfo.xcprivacy에서 확인했습니다. 실제 추적에 사용되는 데이터가 추가되면 그 유형도 신고해야 합니다. manifest가 개발자의 신고를 자동 완료하지는 않습니다.

## 앱 자체 데이터와 구분

- 일기·사진·캐릭터·녹음은 기기 저장소에서 사용하며 광고 타깃으로 전달하지 않습니다. 기기 안에서만 처리하는 정보를 광고 SDK 수집 항목과 혼동하지 않습니다.
- 이미지 생성은 Apple 시스템을 사용하며 Private Cloud Compute 처리가 가능하므로 ‘모든 데이터가 항상 기기를 떠나지 않음’이라고 안내하지 않습니다.
- 결제는 Apple이 처리하며 StoreKit 거래 검증도 기기에서 수행합니다. 현재 운영자 서버에 구매 내역을 보내는 기능은 없습니다. 광고 SDK나 향후 서버가 구매 정보를 수집하는지 실제 배포 구성을 확인한 뒤 구매 내역 신고 여부를 결정합니다.
- Mac 앱에는 광고 SDK가 없지만 동일한 앱의 iOS 배포가 수집하는 정보까지 포함해 신고 범위를 확인합니다.

공식 근거: [Apple 앱 개인정보](https://developer.apple.com/app-store/app-privacy-details/), [Google SDK 데이터 공개](https://developers.google.com/admob/ios/privacy/data-disclosure), [UMP](https://developers.google.com/admob/ios/privacy).

웹 설정과 배포 검증의 미완료 항목은 [OWNER_FOLLOW_UPS.md](OWNER_FOLLOW_UPS.md), 동의 메시지 설정은 [ADMOB_PRIVACY_SETUP.md](ADMOB_PRIVACY_SETUP.md)를 확인합니다.
