# TUPICK 안정성·보안 개선 인수인계 (1~4차)

- 기준 커밋: `e6bb9e9` (부모 `88a7f50`), 로컬 커밋만 존재 — **push 안 됨**
- 작성일: 2026-11-18
- 범위: 신규 기능 없음. 로컬 데이터 안전성, 동시성, 공유 콘텐츠 보안만 다룸.

---

## 1. 1~4차 개선 요약

| 차수 | 목표 | 결과 |
|---|---|---|
| 1차 | 로컬 저장소 손상·동시 쓰기 | 손상 시 덮어쓰기 차단, 콘텐츠 백업 복구, 저장소 작업 직렬화 |
| 2차 | 복구 정책 일원화·사용자 안내 | 채널 저장소에도 같은 백업/복구 정책, 복구·차단 안내 배너, 큐 결함 2건 수정, 채널 삭제 순서 변경 |
| 3차 | 캐시·Firestore 규칙 | 삭제 채널 캐시 제거, 규칙 구멍 3건 수정(로컬), 에뮬레이터 공격 테스트 |
| 4차 | 공유 스냅샷 입력 검증 | 영상 ID 검증, 외부 썸네일 요청 차단, 위조 순서값 크래시 차단, 실제 개수 표시 |

### 저장소 복구 정책 (채널·콘텐츠 공통, `lib/core/storage/recoverable_json_list.dart`)

| 원본 | 백업 | 동작 |
|---|---|---|
| 정상 | (무관) | 원본 사용, 백업 건드리지 않음 |
| 손상 | 정상 | 원본을 `<키>_corrupt_<µs>[_n]`에 보관 → 백업으로 복원 |
| 손상 | 손상/없음 | 읽기는 빈 목록, **쓰기 거부**, 아무것도 쓰지 않음 |
| 없음 | (무관) | 빈 목록 (백업으로 자동 복원하지 않음) |

- 쓰기 시 이전 값이 **정상 리스트일 때만** 백업으로 교체 → 손상값이 정상 백업을 덮지 않음.
- 파싱 불가 항목은 다음 저장 때 그대로 다시 기록(조용히 삭제하지 않음).
- 격리 키는 자동 삭제하지 않음.

---

## 2. 수정 파일과 주요 변경

### 신규

| 파일 | 역할 |
|---|---|
| `lib/core/storage/recoverable_json_list.dart` | 공용 읽기/복구·백업 쓰기 |
| `lib/core/storage/storage_health.dart` | `StorageHealth`(복구됨/차단됨 상태) + Scope |
| `lib/core/widgets/storage_health_banner.dart` | 홈 안내 배너 (차단 시 버튼 없음) |
| `lib/core/utils/serial_task_queue.dart` | 순차 실행 큐 (실행 중 작업 토큰 기반 재진입, `Future.sync`) |
| `lib/core/utils/youtube_media.dart` | 영상 ID 검증, 공식 썸네일 URL 생성, 순서값 클램프 |
| `firestore/rules.attack.test.js` | 에뮬레이터 공격 시나리오 23건 + 한계 확인 4건 |
| `test/*` 11개 | 아래 3절 참고 |

### 수정

| 파일 | 변경 |
|---|---|
| `lib/features/channels/data/local_channel_repository.dart` | 백업(`tupic_user_channels_v1_backup`)·복구, 손상 시 `ChannelStoreCorruptException`, 파싱 불가 항목 보존, 직렬화, `storageHealth` |
| `lib/features/content/data/local_content_repository.dart` | 공용 복구 정책 사용, 파싱 불가 항목 보존, 전 메서드 직렬화, `storageHealth`, 빈 저장소 `getVideos()` 크래시 수정 |
| `lib/shared/repositories/channel_repository.dart` | `ChannelStoreCorruptException` |
| `lib/features/channels/presentation/channels_controller.dart` | 삭제 순서: 채널 기록 → 진행 기록 → 콘텐츠, 정리 실패는 로그만, 항상 `load()`, 삭제 리스너 |
| `lib/features/content/presentation/content_controller.dart` | 실제 삭제 시에만 캐시 제거, 진행 중이던 로드 결과 폐기 |
| `lib/features/channels/presentation/channel_manage_page.dart`, `create_channel_dialog.dart` | 저장 차단/오류 안내 |
| `lib/app/app.dart`, `lib/features/home/presentation/home_page.dart` | `StorageHealth` 연결, 배너 1줄 |
| `lib/l10n/app_{en,ko}.arb` + 생성 파일 | `storageRestoredNotice`, `storageWriteBlockedNotice`, `storageNoticeDismiss` |
| `lib/shared/models/share_models.dart` | 신뢰 경계: ID 형식 검증, 썸네일은 ID로 재생성, 순서 클램프, 항목별 예외 격리 |
| `lib/features/explore/domain/shared_playback_queue.dart` | 썸네일 재생성, 순서 클램프 (이중 방어) |
| `lib/features/explore/presentation/shared_channel_preview_page.dart`, `lib/shared/models/shared_channel_listing.dart` | 표시 개수 = 검증된 영상 수 |
| `firestore.rules` | sharePosts create 조건 3개 (5절) |
| `firestore/rules.test.js` | 게시물 fixture `createdAt`을 `serverTimestamp()`로 (앱과 동일) |

### 호환성

- 기존 SharedPreferences 키·JSON 형식 변경 없음. 새 키는 채널 백업 키와 격리 키뿐.
- 규칙 변경은 **create 전용**이며 현재 앱의 게시 경로와 호환(에뮬레이터에서 정상 게시·취소 회귀 확인).
- `local_content_repository.dart`의 diff 대부분은 메서드 본문을 `_queue.run`으로 감싸며 생긴 들여쓰기/줄바꿈(동작 무관).

---

## 3. 테스트 결과 (최종, 커밋 직전)

| 항목 | 결과 |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test` | **260/260 통과** (기준 169 → +91) |
| 에뮬레이터 `firestore/rules.test.js` | PASS (기존 정상 게시·취소·권한 회귀) |
| 에뮬레이터 `firestore/rules.attack.test.js` | **23/23 secure** (수정 전 19/23) |

신규 Dart 테스트 파일: `channel_repository_corruption_test`, `channel_repository_backup_test`, `content_repository_recovery_test`, `recoverable_json_list_test`, `local_store_concurrency_test`, `serial_task_queue_test`, `storage_health_test`, `storage_health_app_test`, `channel_delete_failure_test`, `content_cache_invalidation_test`, `shared_snapshot_validation_test`.

### 에뮬레이터 실행 방법 (실제 Firebase에 접속하지 않음)

`demo-*` 프로젝트 ID는 Firebase CLI가 실서버 접근을 하지 않는다. Java는 Android Studio 번들 JDK 사용.

```bash
export JAVA_HOME="/c/Program Files/Android/Android Studio/jbr"
export PATH="$JAVA_HOME/bin:$PATH"
export NODE_PATH="C:/Tupic/tool/firestore-rules-harness/node_modules"
firebase emulators:exec --only firestore --project demo-tupic "node firestore/rules.test.js && node firestore/rules.attack.test.js"
```

---

## 4. 남은 보안·데이터 위험

### 공유 콘텐츠

- **키즈 적합성은 규칙·클라이언트 어디에서도 판별 불가.** 규칙은 구조·소유권만 검사하고, 클라이언트 검증도 형식 검증뿐.
- 외부에서 Firestore에 직접 쓰면 임의 영상을 `isKids: true`로 게시 가능(값 일치만 강제).
- 한 batch 안에서 같은 버전 게시물 2개 생성 가능(규칙으로 형제 쓰기를 볼 수 없음). 해결은 게시물 ID 고정 필요(앱 변경 + 순차 배포).
- `snapshot.videos` 항목 내용은 규칙이 반복 검사 못 함 → 클라이언트 파서가 방어.
- 공유 게시 시 영상 연령 제한을 재검증하지 않음(등록 시점 검증만).
- 신고·숨김·운영자 검수 없음.
- 게시 측 `ShareSnapshotBuilder`는 임의 http(s) 썸네일을 저장(읽는 측에서 무시하므로 보안 영향 없음).
- 두 저장소에 중복된 `_postFrom` 존재(둘 다 같은 검증 파서를 거침).

### 로컬 데이터

- 백업은 한 단계 이전 상태 → 복구 시 마지막 1회 변경 유실 가능(안내 배너로 고지).
- `LocalPlaybackProgressRepository`는 아직 복구 정책 미적용(손상 시 `{}`로 읽고 다음 저장에서 덮어씀). 데이터 가치는 낮음.
- 삭제 도중 실패 시 고아 데이터, 손상 시 격리 키가 누적(자동 삭제 금지 원칙).
- 저장소 내 두 키(소스·영상) 쓰기, 저장소 간 작업은 원자적이지 않음.
- 잠금은 저장소 인스턴스 단위(앱은 각 1개 인스턴스).
- 모든 검증은 SharedPreferences 목업 기준 — **실기기·웹 localStorage 미검증**.

---

## 5. 아직 배포되지 않은 Firestore 규칙

`firestore.rules`는 로컬에서만 수정되었고 **실제 프로젝트에는 이전 규칙이 적용 중**이다.

`sharePosts` create에 추가된 조건:

1. `request.resource.data.isKids == request.resource.data.snapshot.isKidsChannel`
2. `request.resource.data.createdAt == request.time` (앱은 `serverTimestamp()` 사용)
3. `shareVersionBumpedInThisRequest(groupId, version)`: 그룹이 요청 전에 없으면 `version == 1`, 있으면 요청 전 `latestVersion == version - 1`

- 기존 게시물 읽기·취소(update)에는 영향 없음.
- 게시물 생성 시 규칙의 문서 조회가 1회 늘어남(그룹 `get`). Spark 한도 영향 미미 예상.
- 배포 여부·시점은 사용자 결정. 배포 전 3절 에뮬레이터 테스트를 다시 실행할 것.

---

## 6. 키즈 공유 카테고리 문제와 수정 방향

**문제 (앱의 정상 경로, 공격 불필요):**
공유 화면(`lib/features/share/presentation/share_channel_page.dart`)은 채널 종류와 무관하게 모든 카테고리를 제공하고, 탐색의 "키즈" 필터는 `isKids`가 아닌 `category` 필드로 동작한다. 따라서 **일반 채널(연령 제한 영상 허용)이 "키즈" 카테고리에 노출**될 수 있다.

**수정 방향 (정책 변경이라 이번에는 미적용):**

1. 앱: 일반 채널이면 `kids` 카테고리를 선택 목록에서 제외(또는 비활성화). 키즈 채널은 기본값을 `kids`로.
2. 탐색: 키즈 필터는 `category == 'kids' && isKids == true`로 조회하거나, 결과에서 `isKids`로 한 번 더 거름(인덱스 추가 여부 검토).
3. 규칙: `category == 'kids'`이면 `isKids == true` 강제.
4. 배포 순서: **앱 업데이트 먼저 → 충분히 보급 후 규칙 배포**(구버전 앱이 일반 채널을 kids로 게시하면 실패하므로).
5. 이미 게시된 "일반 채널 + kids 카테고리" 게시물은 삭제하지 말고, 탐색 쪽 2번 필터로 숨김.

---

## 7. Cursor에서 이어서 할 작업 우선순위

| 순위 | 작업 | 완료 조건 |
|---|---|---|
| 1 | 키즈 카테고리 정합성 (6절 1·2번, 앱 측) | 일반 채널에서 kids 선택 불가, 키즈 필터에 일반 채널 미노출 위젯 테스트 |
| 2 | 키즈 탐색 정책 결정: 운영자 승인 노출 또는 신고·숨김 | 정책 문서 + 최소 구현 |
| 3 | 실기기(Android)·웹에서 손상 데이터 주입 → 배너/복구/삭제 실패 수동 점검 | 체크리스트(8절) 통과 기록 |
| 4 | `LocalPlaybackProgressRepository`에 같은 복구 정책(맵용 헬퍼) | 손상/백업 테스트 |
| 5 | `_postFrom` 중복 제거(공용 파서) | 두 저장소가 같은 함수 사용, 기존 테스트 통과 |
| 6 | `ShareSnapshotBuilder` 썸네일 정규화(ID로 생성) | 게시 데이터에 외부 URL 없음 |
| 7 | 게시물 ID 고정(`groupId__v{version}`) 계획 — 앱 선배포 후 규칙 | 배포 순서 문서 + 규칙 테스트 |
| 8 | 고아 데이터·격리 키 진단 화면(보기/내보내기만, 삭제 없음) | 자동 삭제 없음 확인 |

※ 감사 보고서의 P0(릴리스 빌드에서 영상 등록 불가)와 공유 가져오기 미구현은 이번 범위 밖이며 여전히 남아 있다.

---

## 8. 배포 전 검증 체크리스트

### 코드·테스트
- [ ] `flutter analyze` 무경고
- [ ] `flutter test` 전부 통과
- [ ] 에뮬레이터 `rules.test.js` PASS, `rules.attack.test.js` 23/23
- [ ] 비밀정보 미포함 확인 (`.env`, API 키, 토큰)

### 실기기 (Android 릴리스 빌드) / 웹
- [ ] 정상 데이터로 앱 실행 → 배너 없음
- [ ] 채널 저장소 손상 + 백업 있음 → "복구" 배너, 확인 후 사라짐, 데이터 백업 상태
- [ ] 손상 + 백업 없음 → "변경 중단" 배너, 채널 생성 시 같은 문구, 원본 바이트 보존
- [ ] 채널 삭제 정상/실패 시 화면 목록과 저장 데이터 일치
- [ ] 위조 공유 게시물(에뮬레이터 데이터) 재생 시 이미지 요청 호스트가 `i.ytimg.com`뿐
- [ ] 잘못된 영상 ID가 섞인 공유 채널 미리보기가 크래시 없이 표시

### 규칙 배포 (사용자 승인 후에만)
- [ ] 현재 앱 버전의 게시·취소가 새 규칙과 호환됨을 에뮬레이터로 재확인
- [ ] 배포 전 콘솔의 기존 규칙 백업
- [ ] 배포 후 실제 앱에서 게시 1회·취소 1회 스모크 테스트
- [ ] Spark 사용량(읽기 수) 모니터링
