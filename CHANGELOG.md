# Changelog - EzWoW - Chat Translator

## v2.0.32

### 한국어
- 채팅 클릭 복사를 제거했습니다. 아이템·퀘스트 링크는 게임의 상세 정보를 엽니다.
- 툴팁 번역 표시를 제거했습니다. 미번역 문장은 설정의 **수집 문장**에서 볼 수 있습니다.
- 채팅 사전을 보강하고 미등록 표현과 아이템 링크 색상 코드 처리를 개선했습니다.

### English
- Removed click-to-copy from chat messages. Item and quest links open their game details.
- Removed tooltip translation display. Untranslated text is available under **Collected** in settings.
- Expanded the chat dictionary and improved unknown-expression and item-link color handling.

## v2.0.0

### English

- Fixed icon and window dragging offsets at different UI scales.
- Added German and French output dictionaries and outgoing translation commands, for nine output languages in total.
- Expanded the built-in dictionary to 23,116 WoW terms and abbreviations.
- Added combined built-in/custom dictionary search and quick translation on/off commands.
- Improved tooltip translation and background scanning performance.

### 한국어

- UI 배율에 따라 아이콘·창을 끌 때 위치가 어긋나는 문제를 수정했습니다.
- 독일어·프랑스어 출력 사전과 발신 번역을 추가해 총 9개 출력 언어를 지원합니다.
- 와우 용어·약어 내장 사전을 23,116개 항목으로 확장했습니다.
- 내장·사용자 사전 통합 검색과 번역 빠른 켜기·끄기 명령을 추가했습니다.
- 툴팁 번역과 백그라운드 검색 성능을 개선했습니다.

## v1.5.0
- 드래그 시 마우스 포인터와 아이콘/프레임 좌표가 어긋나거나 벌어지는 스케일 오차(`EffectiveScale`) 및 초기 점프 현상 수정
- **아키텍처 재구성 (`Core/`, `Data/`, `Modules/`, `UI/`) 및 성능 최적화**:
  - `Core/Init.lua`, `Core/LocaleCore.lua`, `Core/LocaleExtra.lua`, `Core/LocaleUI.lua`, `Core/UIKit.lua` 분리
  - `Modules/TranslatorEngine.lua`(인덱스·토크나이저·번역 캐시), `Modules/ChatFilter.lua`, `Modules/OutgoingAndDict.lua`, `Modules/TooltipTranslator.lua`, `Modules/PlayerTooltip.lua`, `Modules/BackgroundScanner.lua`, `Modules/UnknownChat.lua` 모듈화
  - 툴팁 번역 결과 메모이제이션 캐시 및 백그라운드 스캐너 제로 클로저 적용으로 프레임 드랍 방지
- **다국어 확장 및 기능 보강**:
  - 독일어(`de`)·프랑스어(`fr`) 대상 언어 번역표(각 965개 항목) 및 `/ezct de`, `/ezct fr` 발신 번역 추가 (총 9개 출력 언어 지원)
  - `/ezct search <단어>`(`/ezct 검색 <단어>`) 내장·사용자 사전 통합 검색 및 `/ezct on|off`(`켜기|끄기`) 빠른 토글 명령어 추가
  - 신규 던전, 공격대, 직업/특성, 전투/거래/소통 약어 등 전체 내장 사전 23,116개 항목으로 확장

## v1.4.10
- 발신 번역 혼합 문장 처리 개선 및 사용자 사전 복원 보강
- `Shift+좌클릭` 캐릭터 조회 툴팁 및 미등록 외국어 채팅 예문 수집 정밀도 개선
- 세트 효과 및 12개 전문기술 숙련도·재료·획득처 툴팁 번역 보강
