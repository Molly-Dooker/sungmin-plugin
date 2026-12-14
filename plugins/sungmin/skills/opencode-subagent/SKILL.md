---
name: opencode-subagent
description: 사용자가 OpenCode를 지정해 BOS LiteLLM·BOS Gemini(Hydrogen, Neon, Carbon)에 코드 분석·리뷰·수정·검증을 맡기라고 할 때 쓴다. Claude Code나 Codex에서 opencode run으로 작업을 위임하고 결과를 검증한다. 설치·설정 문의나 Pi 지정 요청 및 하네스 미지정 일반 위임(pi-subagent)에는 쓰지 않는다.
---

# OpenCode로 BOS Gemini에 작업 맡기기

사용자가 위임한 범위만 넘긴다. 호출 방법만 물으면 실행하지 않는다. 일반 Gemini·BOS LiteLLM 위임 요청에서 Pi와 OpenCode를 동시에 부르지 않는다.

## 작업 준비

- 사용자가 지정한 작업 폴더에서 `opencode models`로 `bos/` 모델을 확인한다. Hydrogen은 `bos/gemini-4-hydrogen`, Neon은 `bos/gemini-4-neon`, Carbon은 `bos/gemini-4-carbon`이다. 모델 미지정 시 Neon을 쓴다. 모델이 없거나 인증에 실패하면 다른 공급자로 전환하지 말고 원인을 알린다.
- OpenCode는 상위 대화를 모른다. 목표, 대상 파일, 허용한 작업, 제외할 작업, 완료 조건을 독립적인 요청으로 작성한다. 회사에서 전송을 허용한 자료만 사용한다. 키와 인증 파일은 프롬프트나 출력에 넣지 않는다.
- 리뷰와 조사는 `plan`으로 시작한다. 모드는 OS 수준의 격리를 보장하지 않는다. 엄격한 접근 제한이 필요하면 허용된 자료만 있는 격리 환경에서 실행한다.

## 호출

아래 예시의 작업 폴더, 모델, 요청을 실제 작업에 맞춘다. 프롬프트는 인용한 heredoc으로 작성해 셸이 코드 조각을 실행하지 않게 한다.

```bash
(
  cd -- "$WORKDIR" || exit 1
  prompt=$(cat <<'PROMPT'
현재 git diff를 검토해 회귀 가능성이 높은 문제를 찾아줘.
파일 변경과 외부 요청은 하지 말고 파일명, 줄 번호, 재현 조건을 보고해줘.
근거가 없으면 발견 사항 없음으로 답하고 확인하지 못한 부분을 밝혀줘.
PROMPT
)
  opencode run --agent plan --model bos/gemini-4-neon -- "$prompt"
)
```

- 구현이나 명령 실행을 맡겼을 때만 `--agent build`를 사용한다. 기존 변경을 먼저 확인하고 수정 가능한 파일과 실행할 검사를 명시한다. `--auto`를 붙이지 않는다. 병렬 수정은 독립된 작업 트리에서 진행한다.
- 결과를 프로그램으로 처리할 때는 `--format json`을 `--` 앞에 붙인다. 후속 작업은 해당 호출에서 확인한 세션 ID로 `--session "$SESSION_ID"`를 지정한다. 다른 작업과 섞일 수 있는 `--continue`는 피한다.
- 종료 코드와 응답을 함께 확인한다. 실패하거나 중단되면 부분 변경을 확인한 뒤 남은 작업을 알린다. 성공 시에도 리뷰 근거를 원본과 대조하고 수정 결과는 diff와 관련 테스트로 검증한다. 최종 답변에서 위임한 모델의 의견과 직접 검증한 사실을 구분한다.
