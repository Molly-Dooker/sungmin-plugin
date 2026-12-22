# sungmin-plugin

sungmin 저장소(문서 저장소)에 있던 개인 작업 지침을 모두 옮긴 Claude Code·Codex 공용 플러그인 marketplace다. sungmin에는 문서 트리와 작성 규칙(`AGENTS.md`)만 남긴다.

```text
sungmin-plugin/
+-- .claude-plugin/marketplace.json   (Claude Code marketplace)
+-- .agents/plugins/marketplace.json  (Codex marketplace)
+-- plugins/sungmin/
    +-- .claude-plugin/plugin.json
    +-- .codex-plugin/plugin.json
    +-- skills/<name>/SKILL.md
    +-- skills/<name>/references/*.md   (필요할 때만 읽는 세부 문서)
    +-- skills/<name>/scripts/*          (skill이 쓰는 도구)
```

## skills

| skill | 내용 |
|---|---|
| `a0-bringup` | A0 브링업 입구(aviron-skills `develop`의 lean 파이프라인: 구성, 장비, run 시작 값, run 전후 운영자 작업, plugin 변경 기준, 기록). [이미지 분류](plugins/sungmin/skills/a0-bringup/references/classification.md)와 미디어 기준값 배치, Gate 재판정과 독립 리뷰 확인. `references/power.md` myA0 보드 전원 복구와 SSH 불통 시 PC 전원 복구(최후 수단). `scripts/archive_ws.sh` 끝난 run의 작업 폴더 보관 |
| `pi-subagent` | Pi(`pi` CLI)로 BOS LiteLLM의 Gemini에 분석·구현·검증 위임(`--tools` 도구 제한, `-p`·`--mode json`). 예시 요청은 “Pi Neon으로 현재 diff를 리뷰해줘.” |
| `opencode-subagent` | OpenCode로 BOS LiteLLM의 Gemini에 분석·구현·검증 위임. 예시 요청은 “OpenCode Carbon으로 현재 diff를 리뷰해줘.” |

각 skill은 해당 작업을 지시하면 description으로 자동 선택된다. `/sungmin:<skill>`로 부르면 그 skill의 절차(예: "시작할 때")를 바로 실행한다.

작성 규칙:

- sungmin 문서는 상대 링크 대신 "sungmin 저장소 기준 경로"(`aviron-skills/…`)로 적는다. 플러그인 안 링크는 `references/<file>.md`, `../SKILL.md`처럼 상대 경로로 쓴다.
- `description`에 적용 시점을 적어 skill이 자동으로 선택되게 한다.
- 서버 이름과 절대 경로는 skill 본문에 적지 않는다. A0 경로는 `a0-bringup/SKILL.md` "구성" 표에만 기본값으로 두고, 본문 명령은 변수(`$REPO` 등)로 쓴다.
- 같은 규칙은 한 곳에만 둔다. A0 공통 운영 규칙은 `a0-bringup/SKILL.md`다.
- 버전 이력("0.NN부터", 옛 이름·경로)은 skill에 적지 않고 Git 이력에서 확인한다. 모델별 기록과 공통 조사 위치는 sungmin `aviron-skills/AGENTS.md`를 따른다.
- 문서 지도, 차수·단계 폴더 규칙, 기록 규칙, 옛 이름 대조처럼 문서 자체에 대한 규칙은 sungmin 각 폴더의 `AGENTS.md`에 둔다. 서버별 접속·경로·환경처럼 서버마다 바뀌는 사실은 sungmin `aviron-skills/TODO.md` "서버" 표에 둔다. 실행과 복원, 작업 폴더 정리는 [a0-bringup](plugins/sungmin/skills/a0-bringup/SKILL.md)에서 관리한다.

## 설치

upstream은 GitHub `Molly-Dooker/sungmin-plugin`(`main`)이다. marketplace를 upstream에서 추가하고 plugin을 설치한다.

Claude Code:

```bash
claude plugin marketplace add Molly-Dooker/sungmin-plugin
claude plugin install sungmin@sungmin-plugin
```

Codex:

```bash
codex plugin marketplace add Molly-Dooker/sungmin-plugin
codex plugin add sungmin@sungmin-plugin
```

## 업데이트

upstream에 push된 새 버전(`version`이 오른 것)을 받는다.

Claude Code:

```bash
claude plugin marketplace update sungmin-plugin
claude plugin update sungmin@sungmin-plugin
```

Codex:

```bash
codex plugin marketplace upgrade sungmin-plugin
codex plugin add sungmin@sungmin-plugin
```

설치 뒤 Claude Code에서는 `/sungmin:<skill>`(예: `/sungmin:a0-bringup`)로 직접 부를 수 있다.

## 버전

두 `plugin.json`의 `version`을 함께 올린다.
