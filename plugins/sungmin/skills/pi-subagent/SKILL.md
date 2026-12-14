---
name: pi-subagent
description: 사용자가 Pi(pi CLI), BOS LiteLLM 또는 BOS Gemini(Hydrogen, Neon, Carbon) 서브 에이전트에 코드 분석·리뷰·수정·검증을 맡기라고 할 때 쓴다. Claude Code나 Codex에서 pi 비대화형 모드(-p)로 작업을 위임하고 결과를 검증한다. 설치·설정 문의나 OpenCode 지정 요청(opencode-subagent)에는 쓰지 않는다.
---

# Pi로 BOS Gemini에 작업 맡기기

사용자가 위임한 범위만 넘긴다. 호출 방법만 물으면 실행하지 않는다. 일반 Gemini·BOS LiteLLM 위임 요청에서 Pi와 OpenCode를 동시에 부르지 않는다.

## 작업 준비

- `pi --list-models bos`로 `bos` 공급자 모델을 확인한다. Hydrogen은 `bos/gemini-4-hydrogen`, Neon은 `bos/gemini-4-neon`, Carbon은 `bos/gemini-4-carbon`이다. 모델 미지정 시 Neon을 쓴다. 추론 강도가 필요하면 `--thinking <low|medium|high>`(또는 모델 뒤에 `:high`)를 지정한다. 모델이 없거나 인증에 실패하면 다른 공급자로 전환하지 말고 원인을 알린다.
- Pi는 상위 대화를 모른다. 목표, 대상 파일, 허용한 작업, 제외할 작업, 완료 조건을 독립적인 요청으로 작성한다. 비대화형(`-p`) 실행은 사용자에게 되물을 수 없으므로 판단이 막히면 임의로 범위를 넓히지 말고 확인하지 못한 부분을 보고하게 한다. 회사에서 전송을 허용한 자료만 사용한다. 키와 인증 파일은 프롬프트나 출력에 넣지 않는다.
- 작업 성격에 맞춰 허용 도구(`--tools`)를 최소로 제한하고, 별도 지시가 없으면 `--no-mcp`로 외부 MCP 도구 연결과 노출을 막는다.
  - 분석·리뷰·조사(읽기 전용): `--tools read,grep,find,ls --no-mcp`
  - 파일 수정만 위임(검증 실행은 직접 수행): `--tools read,grep,find,ls,edit,write --no-mcp`
  - 수정과 명령 실행(빌드·테스트)까지 위임: `--tools read,grep,find,ls,edit,write,bash --no-mcp`
- 도구 제한은 Pi의 도구 선언만 줄일 뿐 OS 수준의 격리를 보장하지 않는다(`read`와 `bash`는 실행 계정의 권한을 그대로 쓴다). 엄격한 접근 제한이 필요하면 허용된 자료만 있는 격리 환경에서 실행한다.

## 호출

아래 예시의 작업 폴더, 모델, 허용 도구, 요청을 실제 작업에 맞춘다. 프롬프트는 인용한 heredoc으로 작성해 셸이 코드 조각을 실행하지 않게 한다.

```bash
(
  cd -- "$WORKDIR" || exit 1
  prompt=$(cat <<'PROMPT'
현재 변경 사항을 검토해 회귀 가능성이 높은 문제를 찾아줘.
파일 변경과 외부 요청은 하지 말고 파일명, 줄 번호, 재현 조건을 보고해줘.
근거가 없으면 발견 사항 없음으로 답하고 확인하지 못한 부분을 밝혀줘.
PROMPT
)
  git diff | pi -p --no-session --no-mcp --tools read,grep,find,ls \
    --model bos/gemini-4-neon -- "$prompt"
)
```

- `bash`를 뺀 읽기 전용 호출은 `git diff` 같은 명령을 스스로 실행하지 못한다. diff 검토는 위처럼 표준 입력 파이프로 넘기고(파이프 입력은 프롬프트 앞에 자동으로 붙는다), 파일·폴더 조사는 표준 입력을 `</dev/null`로 닫은 뒤 대상 경로를 프롬프트에 적는다.
- 단발 위임은 `--no-session`으로 세션 파일을 남기지 않는다. 후속 질문을 이어갈 작업만 호출마다 고유 ID를 정해 `--session-id "$SESSION_ID"`(영숫자로 시작·끝, 영숫자·`.`·`_`·`-` 허용)로 지정한다. 다른 작업과 섞일 수 있는 `--continue`는 피한다.
- 구현이나 명령 실행을 맡길 때는 기존 변경(`git status`, `git diff`)을 먼저 확인하고 수정 가능한 파일과 실행할 검사를 명시한다. 병렬 수정은 독립된 작업 트리에서 진행한다.
- 도구 호출이나 진행 이벤트를 프로그램으로 처리할 때는 `-p` 대신 `--mode json`을 쓴다(JSONL 스트림이며 응답 오류만으로는 종료 코드가 0일 수 있으므로 `message_end`·`agent_settled` 이벤트를 확인한다).
- 종료 코드와 응답을 함께 확인한다(`-p`는 오류·중단·출력 토큰 상한 도달 시 0이 아닌 종료 코드를 반환한다). 실패하거나 중단되면 부분 변경을 확인한 뒤 남은 작업을 알린다. 성공 시에도 리뷰 근거를 원본과 대조하고 수정 결과는 diff와 관련 테스트로 검증한다. 최종 답변에서 위임한 모델의 의견과 직접 검증한 사실을 구분한다.
