# App Store 개인정보 입력 검토

이 문서는 현재 소스코드 기준의 검토 초안이며, 배포 전 실제 빌드 및 운영 방식을 확인해야 합니다.

## 확인한 사항

- 일기·장면·캐릭터 정보와 선택한 이미지, 음성 녹음은 앱의 Application Support에 저장됩니다.
- 프로젝트 소스에서 앱 운영자의 서버로 정보를 전송하는 코드, 분석·광고 SDK, 계정 기능은 확인되지 않았습니다.
- 사진은 시스템 사진 선택기로 이용자가 선택합니다. 녹음은 마이크 권한을 요청합니다.
- 이미지 생성에는 Apple Image Playground를 사용합니다. Apple의 안내에 따르면 이미지 생성 설명은 Private Cloud Compute에서 처리될 수 있습니다. 기기 백업 또한 이용자의 설정에 따라 별도로 이루어질 수 있습니다.
- 프로젝트 소스 검토만으로 Apple Developer/App Store Connect 설정, 외부 배포 도구, 향후 추가 SDK 또는 운영자의 다른 데이터 수집을 검증할 수는 없습니다.

## 입력 방향

현재 검토 범위가 실제 배포 구성과 일치하고, 운영자나 제3자 파트너가 앱 데이터를 별도로 수집하지 않는다면 App Store Connect의 데이터 수집 질문에 **수집하지 않음**을 선택하는 방향을 검토합니다. Apple은 기기에서만 처리되는 데이터는 수집에 해당하지 않으며 Apple이 수집하는 데이터는 개발자의 신고 대상이 아니라고 설명합니다. 다만 Apple 서비스 사용이 곧 모든 데이터 흐름을 면제한다는 뜻은 아니므로, 실제 전달·수집 주체와 파트너를 확인한 뒤 최종 답변을 선택해야 합니다.

개인정보 처리방침은 운영자와 연락처를 확정한 뒤 누구나 로그인 없이 접근할 수 있는 공개 URL로 게시하고 App Store Connect의 개인정보 처리방침 URL에 입력합니다. 앱 내에서도 동일한 방침에 접근할 수 있도록 연결이 필요합니다. 초안: [privacy-policy-draft-ko.md](privacy-policy-draft-ko.md).

참고: [Apple 앱 개인정보 세부사항](https://developer.apple.com/app-store/app-privacy-details/), [Apple Intelligence 및 개인정보 보호](https://www.apple.com/legal/privacy/data/en/intelligence-engine/), [App Store Connect 개인정보 관리](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/).
