# DayCinema 이미지 일관성 실험

이 실험은 Debug 빌드 전용입니다. 앱 본체는 Debug와 Release 모두 실행되며, 실험 화면은 설정 > 개발 도구 > 이미지 일관성 실험에서 열 수 있습니다.

## 실제 이미지 생성·비교

1. Xcode에서 `DayCinema` scheme과 Debug를 선택하고 Image Playground를 지원하는 기기에서 실행한 뒤 설정 > 개발 도구 > 이미지 일관성 실험을 엽니다.
2. `외형 정보 수정`에서 성별 표현, 키, 체형, 얼굴, 피부, 머리, 특징, 의상을 입력합니다.
3. 선택적으로 `사진에서 참고 이미지 선택` 또는 `파일에서 참고 이미지 선택`을 누릅니다. 앱이 자체 서버로 업로드하는 기능은 없습니다.
4. `기준 캐릭터 생성`을 누르고 OS 생성 화면에서 결과를 선택합니다. 가져온 이미지는 이 단계의 참고 입력입니다.
5. 상단 가로 카드에서 출근길·카페·공원·주방·귀갓길을 차례로 엽니다. 각 장면의 `생성`을 누르고 OS 화면에서 결과를 선택합니다.
6. 기준 캐릭터와 장면 결과를 나란히 보며 얼굴·안경, 머리·색상, 의상, 체형·비율, 장면 반영을 판정합니다. 보이지 않는 특징은 `미확인`으로 남깁니다.
7. 결과와 이미지를 JSON으로 내보냅니다. OS 버전, 생성 입력, 원본 참고 이미지, 기준 이미지, 장면 이미지, 수동 판정을 포함합니다. JSON의 `images` 값은 base64 인코딩된 원본 데이터입니다.

기준 캐릭터 확정 후에는 외형과 참고 이미지를 잠급니다. 새 실험을 시작하기 전에 필요한 결과를 내보내세요. 초안과 판정은 기기에 저장되며 다음 실행에서 불러옵니다. 새 실험은 기존 로컬 파일을 삭제하지 않지만 이전 실험으로 돌아가는 UI는 제공하지 않습니다.

## 자동 테스트

Xcode에서 Product > Test (`⌘U`). `DayCinemaTests`에서 Swift Testing 테스트를 실행합니다.

```sh
xcodebuild -project DayCinema.xcodeproj -scheme DayCinema \
  -configuration Debug -destination 'platform=macOS' test
```

자동 테스트는 기준 이미지 전달, 장면별 입력 분리, 오래된 완료 거부, 재생성 판정 초기화, 임시 파일 보존, 잘못된 이미지 거부, 저장 실패 시 복구, 참고 이미지 변경 잠금, 보고서의 이미지 포함을 검증합니다. 네트워크 이미지 생성을 자동 호출하지 않습니다. 입출력 테스트의 단색 PNG는 실제 캐릭터 이미지가 아닙니다.

## 판정의 한계

- 자동 테스트 통과는 **실제 생성 이미지의 동일 인물 일관성 통과가 아닙니다.**
- OS 생성 화면에서 사용자가 프롬프트를 수정할 수 있습니다. 보고서에는 앱이 전달한 초기 입력만 저장되며, 시스템 화면 내부에서 수정한 전체 입력은 수집할 수 없습니다. 재현 실험 시 같은 입력과 화풍을 유지하고, 내부 수정을 했다면 판정 메모에 기록하세요.
- 기준 이미지는 시각적 참고 입력입니다. 얼굴이나 체형을 고정하는 제약으로 보장되지 않습니다.
- 화풍은 일러스트로 제한합니다. 라이브러리 인물 선택은 실험 입력 통제를 위해 비활성화합니다.
- 완전 자동 일괄 생성이나 임의의 유사도 임곗값으로 동일 인물을 판정하지 않습니다. 모든 항목을 확인해야 수동 판정이 완료됩니다.
- 자체 서버가 없어도 OS 이미지 생성은 Apple 서비스의 가용성·네트워크·계정 설정 등에 영향을 받을 수 있습니다.

Apple 자료:
- https://developer.apple.com/news/?id=dz9wvq0r
- https://developer.apple.com/documentation/imageplayground/imageplaygroundviewcontroller/sourceimage

## ATT 네이티브 알림과 거부 후 이용 확인

`TrackingAuthorizationUITests`는 네트워크를 사용하는 선택 실행 UI 테스트입니다. 추적 권한을 아직 선택하지 않은 **새 전용 iOS 시뮬레이터**의 UUID로 아래 명령을 실행합니다. 기존 기기를 재사용하면 시스템이 알림을 다시 표시하지 않을 수 있습니다.

```sh
TEST_RUNNER_DAYCINEMA_VERIFY_ATT=1 xcodebuild \
  -project DayCinema.xcodeproj -scheme DayCinema-UI \
  -configuration Debug \
  -destination 'platform=iOS Simulator,id=<새 전용 시뮬레이터 UUID>' \
  -only-testing:DayCinemaUITests/TrackingAuthorizationUITests \
  ADMOB_APP_ID='ca-app-pub-3940256099942544~1458002511' \
  CODE_SIGNING_ALLOWED=NO test
```

App ID는 이 빌드 명령에서만 Google 공식 샘플 값으로 덮어쓰며 프로젝트의 운영 ID를 수정하지 않습니다. 앱은 임시 일기 저장소와 Debug 테스트 광고를 사용합니다. Google UMP 샘플 사전 안내가 표시되면 `Continue`를 누른 다음, 한국어 시스템 ATT 문구를 확인하고 추적을 거부합니다. 이어서 보관함·일기 작성·설정 이동을 확인하고 스크린샷과 UI 계층을 테스트 결과에 남깁니다.

광고 수신 여부는 로그와 화면을 별도로 확인해야 합니다. 이 UI 테스트 자체가 광고 요청의 실제 서버 처리나 맞춤형 광고 분류를 증명하지는 않습니다. 일반 테스트 실행에서는 이 테스트를 건너뜁니다. 검증 후 생성한 전용 시뮬레이터를 정리해 주세요.
