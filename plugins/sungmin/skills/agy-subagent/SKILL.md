---
name: agy-subagent
description: agy(Google Antigravity CLI)를 서브 에이전트로 한 번 돌려 일을 맡기는 방법. 사용자가 agy·Antigravity·Gemini에게 조사, 코드 읽기, 코드 수정, 검증 실행을 맡기라고 하거나 다른 모델의 의견이 필요할 때 적용한다. OpenCode나 BOS LiteLLM을 지정한 위임은 opencode-subagent를 쓴다. 권한 수준(read, edit, run, full)을 고르는 기준, 실행 script, 실제로 시험해 확인한 agy 권한 동작과 함정을 담는다.
---

# agy를 서브 에이전트로 쓰기

agy(Antigravity CLI)를 print 모드(`-p`)로 한 번 돌려 일을 맡기고, json 결과를 받아 검증한다. 실행은 `scripts/agy_run.sh` 하나로 한다. 이 script는 권한 수준마다 agy의 권한 규칙과 bubblewrap(OS sandbox)을 함께 건다. agy 자체의 권한 기능만으로는 쓰기와 명령을 가두지 못하기 때문이다(아래 "확인한 동작"). 2026-12-07에 agy 1.5.25로 host에서 시험했다.

## 권한 수준

| 수준 | 웹 검색 | 파일 읽기 | 파일 수정 | 셸 명령(검증 run) | 쓰기 범위 | 고르는 때 |
|---|---|---|---|---|---|---|
| `read` | O | O | X | X | 없음(작업 폴더도 읽기 전용) | 조사, 코드 읽기, 리뷰, 의견 |
| `edit` | O | O | O | X | 작업 폴더 | 수정만 시키고 검증은 직접 할 때 |
| `run` | O | O | O | O(네트워크·ssh 포함) | 작업 폴더, `AGY_RW_EXTRA`, 비공개 `/tmp` | 수정하고 시험이나 빌드까지 돌릴 때 |
| `full` | O | O | O | O | 제한 없음 | 사용자가 명시적으로 요청할 때만 |

- 웹 검색은 끌 수 없다. `search_web`을 막는 설정이 없다. 웹을 쓰지 말아야 하면 프롬프트에 적는 것뿐이다. `read`·`edit`에서 `curl` 같은 명령은 막힌다.
- `run`의 명령은 네트워크와 ssh가 열려 있다. 그래서 ssh로 닿는 다른 PC(장치 PC 등)에서는 무엇이든 할 수 있다. 원격 장치 작업을 맡길 때는 그 PC에서 할 일과 하지 말 일을 프롬프트에 적는다.
- 고르는 기준: 맡길 일에 필요한 가장 낮은 수준. 결과를 직접 검증할 수 있으면 `edit`가 `run`보다 낫다.

## 실행

```bash
scripts/agy_run.sh <read|edit|run|full> <작업 폴더> "<프롬프트>" [agy 옵션...]
```

- stdout은 agy의 json 한 덩어리다: `conversation_id`, `status`(`SUCCESS`·`ERROR` 등), `response`, `denied_actions`(막힌 동작), `finished_reason`(시간 초과면 `print_timeout`), `usage`.
- 환경 변수:
  - `AGY_TIMEOUT`: 기본 `30m`. 넘으면 `status: ERROR`, `finished_reason: print_timeout`이 오고 `response`는 비어 있다.
  - `AGY_RW_EXTRA`: `edit`·`run`에서 더 쓸 수 있게 할 폴더. `:`로 구분한다.
- 추가 옵션은 agy에 그대로 넘어간다:
  - `--model <slug>`: 목록은 `agy models`. 기본은 settings의 Gemini 4 Neon (High)이다. Claude Opus 5.5와 Sonnet 5.5도 고를 수 있다.
  - `--effort`, `--json-schema '<schema>'`(구조화 결과는 `structured_output`에 온다), `--add-dir`.
- 이어 묻기: `-r <conversation_id>`를 붙여 같은 수준으로 다시 부른다. 앞 대화의 내용을 기억한다(12-07 확인).
- 몇 분 넘게 걸릴 일은 Bash의 `run_in_background`로 띄우고, 끝났다는 알림을 기다린다. 여러 건은 작업 폴더를 나눠 병렬로 띄운다.
- 시험: `scripts/test_agy_run.sh`. `read`·`edit`·`run`을 실제로 돌려 수정, 명령 실행, 작업 폴더 밖 쓰기를 디스크에서 확인한다(3분 정도 걸리고 agy quota를 쓴다). agy를 update한 뒤 다시 돌린다.

## 프롬프트 쓰기

agy는 이 대화를 모른다. 프롬프트 하나가 받는 맥락의 전부다.

- 목표, 볼 파일이나 경로, 이미 확인했거나 배제한 것, 끝난 상태의 모습(무엇을 고치고 무엇을 돌려 무엇이 나와야 하는지)을 적는다.
- "Never ask the user; if a step is not permitted, skip it and say so"를 넣는다. print 모드는 사용자에게 물을 수 없다. 묻는 동작은 거부로 처리된다.
- 보고 형식을 정한다: 단계별 성공·거부·건너뜀, 바꾼 파일, 돌린 명령과 출력, 출처 URL.
- 영어로 쓰는 편이 안정적이다.

## 결과 받기

- `response`는 agy의 보고이지 증거가 아니다. 사용자에게 전하기 전에 diff(`git -C <작업 폴더> diff`)와 명령 결과를 직접 확인한다.
- `denied_actions`가 비어 있지 않으면 agy가 필요한 권한이 막힌 것이다. 수준을 올릴지는 맡긴 일에 비추어 판단한다. 막혔다고 해서 바로 `full`로 가지 않는다.
- agy의 작업 산출물(계획, 메모)은 `~/.gemini/antigravity-cli/brain/<conversation_id>/`에 남는다.

## 확인한 agy 동작 (1.5.25, 2026-12-07, host)

`--output-format stream-json`의 도구 호출 기록과 디스크 결과로 확인했다. script가 OS sandbox를 같이 거는 이유가 이것이다.

| 설정 | 결과 |
|---|---|
| 옵션 없음(print 모드) | 명령을 agy terminal sandbox 안에서 묻지 않고 실행한다(log: "Print mode: enabling terminal sandbox"). sandbox 안에서는 네트워크가 안 되고 `$HOME` 쓰기가 막히며 `~/.ssh`가 비어 보인다. 그러나 막힌 명령을 **승인 없이 sandbox 밖에서 다시 돌렸다**: `touch $HOME/…`와 `curl https://example.com`이 성공했다 |
| `--settings '{"toolPermission":"proceed-in-sandbox"}'` | `touch $HOME/…`의 sandbox 밖 재실행은 막았다. `curl`의 sandbox 밖 재실행은 통과했다(`command(ssh myA0)`만 허용한 상태에서). 경계로 믿을 수 없다 |
| `--sandbox` | 옵션 없음과 같았다: 막힌 명령을 sandbox 밖에서 다시 돌렸다 |
| `--mode accept-edits` | 파일 수정은 된다. 명령은 sandbox 밖 실행으로 판정돼 **모두 거부**됐다(`python3 test_calc.py`까지). 검증 run에 쓸 수 없다 |
| `--mode plan` | 작업 폴더는 바뀌지 않았다. 계획은 `~/.gemini/…/brain/`에 썼다. 명령 하나(`python3 -c 'print(1)'`)를 실행했다. 읽기 전용 모드가 아니다 |
| `--mode auto` | 이 계정에서는 쓸 수 없다: 경고를 내고 기본 모드로 돈다 |
| `--dangerously-skip-permissions` | 모두 허용(`permission_mode: always-proceed`): `$HOME` 쓰기, 네트워크, ssh. `--sandbox`를 같이 줘도 `curl`과 `$HOME` 쓰기가 됐다 |
| `permissions.deny: ["write_file(*)","command(*)"]` | 파일 수정과 모든 명령이 거부됐다. 읽기와 웹 검색은 됐다. 확인한 deny 규칙 중 확실히 동작한 것은 이것이다 |
| `permissions.deny: ["read_url(*)","execute_url(*)","search_web(*)"]` | `search_web`은 그대로 됐다. 페이지는 `curl`로 받아 갔다 |
| 파일 도구(`write_file`)로 작업 폴더 밖에 쓰기 | `proceed-in-sandbox`에서도 `$HOME`과 다른 저장소에 파일이 써졌다. agy의 terminal sandbox는 셸 명령만 가둔다 |
| `--settings '{"disabledTools":[…]}'` | `unknown setting "disabledTools"`로 시작하지 않는다. `--settings`는 settings.json의 키만 받는다 |
| bubblewrap(`/` 읽기 전용, 작업 폴더와 `~/.gemini`만 쓰기) 안의 `--dangerously-skip-permissions` | 작업 폴더 수정, 명령, ssh는 됐다. `write_file`로 `$HOME`에 쓰기는 `read-only file system`으로 실패했다. → `run` 수준 |

- 거부는 실패가 아니다. 프로세스는 정상 종료하고, json의 `denied_actions`와 stderr의 "auto-denied" 문장으로 알린다.
- 권한 규칙 문법은 `action(target)`이다. action은 `command`, `read_file`, `write_file`, `read_url`, `execute_url`, `mcp`이고, 우선순위는 deny > ask > allow다. 해석되지 않는 규칙은 조용히 무시된다고 문서에 적혀 있다(permissions.md).

## 위험

- **읽을 수 있는 파일은 모두 Google 모델로 갈 수 있다.** bubblewrap도 `/`를 읽기 전용으로 보여 줄 뿐이라 `~/.ssh`, token 파일 등을 agy가 읽을 수 있다. 비밀이 있는 저장소나 파일을 맡기기 전에 사용자에게 확인한다.
- agy의 login과 대화 기록이 있는 `~/.gemini`는 모든 수준에서 쓸 수 있다(agy가 돌려면 필요하다).
- quota: `agy usage`로 남은 양을 본다.
- 소비자 요금제에서 다른 프로그램이 agy를 감싸 쓰는 것이 허용되는지는 공식 답이 없다(discuss.ai.google.dev 토론 183051).

## 근거

- `[실험]` 위 표: 2026-12-07 host, agy 1.5.25. 시험 workspace는 session scratchpad에 두었고, `scripts/test_agy_run.sh`가 `read`·`edit`·`run`을 PASS했다.
- `[공식 문서]` 2026-12-07 확인: https://antigravity.google/docs/cli/headless.md (print 모드, json 필드, `--print-timeout`), https://antigravity.google/docs/permissions.md (규칙 문법), https://antigravity.google/docs/settings.md (`toolPermission`, `permissions`), https://antigravity.google/docs/cli/modes.md (mode), https://antigravity.google/docs/sandbox?tab=cli (terminal sandbox).
- 문서와 실험이 다른 곳: 문서는 plan을 조사 모드로, `--sandbox`를 명령 격리로 설명한다. 실험에서는 plan이 명령을 실행했고 sandbox 밖 재실행이 승인 없이 일어났다. 실험을 따른다.
