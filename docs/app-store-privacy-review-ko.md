# App Store 개인정보 입력 검토

이 문서는 현재 소스코드 기준의 검토 초안이며, 배포 전 실제 빌드 및 운영 방식을 확인해야 합니다.

## 확인한 사항

- 일기·장면·캐릭터 정보와 선택한 이미지, 음성 녹음은 앱의 Application Support에 저장됩니다.
- 앱 운영자의 서버로 일기 데이터를 전송하는 코드나 계정 기능은 없습니다. iOS에 Google Mobile Ads 및 UMP SDK가 추가되었습니다. Release 기본값은 예제 앱 ID로 광고 초기화·요청을 차단하며, 운영 ID를 설정하면 동의 확인 후 SDK를 초기화합니다. Mac 앱에서는 광고 SDK를 사용하지 않습니다.
- 사진은 시스템 사진 선택기로 이용자가 선택합니다. 녹음은 마이크 권한을 요청합니다.
- 이미지 생성에는 Apple Image Playground를 사용합니다. Apple의 안내에 따르면 이미지 생성 설명은 Private Cloud Compute에서 처리될 수 있습니다. 기기 백업 또한 이용자의 설정에 따라 별도로 이루어질 수 있습니다.
- 프로젝트 소스 검토만으로 Apple Developer/App Store Connect 설정, 외부 배포 도구, 향후 추가 SDK 또는 운영자의 다른 데이터 수집을 검증할 수는 없습니다.

## 입력 방향

광고 SDK를 활성화하는 iOS 배포에서는 기존 **수집하지 않음** 가정을 사용할 수 없습니다. Google 문서를 기준으로 대략적 위치(IP에서 파생될 수 있음), 기기 식별자, 광고 데이터, 사용/상호작용 데이터, 진단 및 성능 데이터 등 실제 구성의 수집·사용 목적을 검토하여 App Store Connect에 답해야 합니다. 추적 여부와 사용자 연결 여부도 실제 설정에 따라 확인합니다. 일기·이미지·녹음을 광고 타깃 정보로 전달하는 코드는 없습니다. Mac과 iOS를 함께 배포할 때 앱의 전체 데이터 처리 범위를 확인합니다.

ATT 요청은 추가하지 않았으며 IDFA 접근 허용을 요청하지 않습니다. UMP는 광고 요청 가능 여부를 확인하는 데 사용하고, 필요하면 설정에서 개인정보 선택을 다시 열 수 있습니다. SDK 자체의 개인정보 manifest가 개발자의 공개 방침과 App Store 답변을 대신하지 않습니다. [Google의 SDK 데이터 공개 안내](https://developers.google.com/admob/ios/privacy/data-disclosure)와 실제 Archive의 개인정보 보고서를 대조합니다. 구체적인 설정 절차는 [ADMOB_SETUP.md](ADMOB_SETUP.md)를 참고합니다.

개인정보 처리방침은 운영자와 연락처를 확정한 뒤 누구나 로그인 없이 접근할 수 있는 공개 URL로 게시하고 App Store Connect의 개인정보 처리방침 URL에 입력합니다. 앱 내에서도 동일한 방침에 접근할 수 있도록 연결이 필요합니다. 초안: [privacy-policy-draft-ko.md](privacy-policy-draft-ko.md).

참고: [Apple 앱 개인정보 세부사항](https://developer.apple.com/app-store/app-privacy-details/), [Apple Intelligence 및 개인정보 보호](https://www.apple.com/legal/privacy/data/en/intelligence-engine/), [App Store Connect 개인정보 관리](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/).

## 광고 제거 구매 정보

광고 제거 상품은 StoreKit 2가 검증한 거래와 현재 권한을 기기에서 확인합니다. 앱 운영자의 서버나 광고 요청에 거래 내역을 전달하는 코드는 추가하지 않았습니다. 결제는 Apple이 처리하며, 실제 신고는 광고 SDK를 포함한 배포 구성 전체와 공개 방침을 대조하여 확정합니다. 상품·가격·계약·심사 후속 항목은 [OWNER_FOLLOW_UPS.md](OWNER_FOLLOW_UPS.md)를 참고합니다.
