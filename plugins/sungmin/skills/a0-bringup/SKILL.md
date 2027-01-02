---
name: a0-bringup
description: BOS N1 A0 모델 브링업(aviron-skills `develop`의 lean 파이프라인) 작업 지침. 작업 시작(현재 기준 요약), lean run 시작·상태 확인·정지·이어 가기, run 전후 운영자 작업(HF 기준값, 벤치마크, 공용 코드 보고), aviron-transformers 모델 통합과 examples README 작성, aviron-skills 플러그인 변경, 문서 기록, 스마트 플러그(plugon·plugoff·plugstatus)로 myA0 보드 전원 확인·조작, myA0 장치 hang 수동 복구, SSH 불통 시 PC 전원 복구(pc_plugstatus·pc_plugoff·pc_plugon) 전에 적용한다.
---

# A0 모델 브링업 (lean)

BOS N1 A0 단일 장치에서 HF 모델을 에이전트로 bring-up하는 작업의 입구다. 11-30부터 단계별 파이프라인(0.57.x, aviron-skills branch `develop-legacy`)을 쓰지 않고 **lean 파이프라인**(aviron-skills branch `develop`)을 쓴다. 12-04에 branch 이름을 바꿨다: 그 전 문서의 `develop-lean`이 지금의 `develop`이고, 그 전의 `develop`이 `develop-legacy`다. run 명령과 wrapper 동작의 원본은 aviron-skills의 README와 plugin skill `aviron-model-bringup:bringup`이다. 이 skill은 거기에 sungmin 운영 값, run 전후에 운영자가 하는 일, 기록 규칙, myA0 전원 복구를 더한다. 둘이 다르면 명령·동작은 aviron-skills, 운영 값·기록은 이 skill을 따른다.

단계별 파이프라인의 지침(run.md, watcher.md, 변경 관문)은 이 plugin 0.3.43까지에 있다(git 기록). 그 run을 다시 돌릴 때만 본다.

## 시작할 때

sungmin 저장소의 `aviron-skills/AGENTS.md`, `TODO.md`, `results/README.md`와 작업할 모델의 `results/<모델>/README.md`를 읽는다. 이어서 작업할 때는 활성 run의 `handoff.md`가 있으면 먼저 확인하고 각 run의 `05_improvements.md`를 읽는다. 공통 조사와 후보 비교는 `aviron-skills/research/README.md`에서 찾는다. 현재 기준(aviron-skills `develop` commit과 plugin version, aviron-transformers `develop` commit, tt-metal-e2 commit, 돌고 있는 run)과 남은 할 일을 먼저 요약한다.

## 구성

네 플러그인의 실행 흐름과 인계 조건은 sungmin 저장소 `aviron-skills/research/tooling/lean/flow_d368b2c_20261222.md`에 정리했다. 실행 전에는 호스트 clone의 커밋과 해당 명령의 `--help`를 대조한다. 같은 버전의 설치 캐시라도 내용이 다를 수 있다.

| 것 | 위치 |
|---|---|
| plugin 네 개 | host clone `~/repo/aviron-skills`, branch `develop`: `aviron-model-bringup`(lean), `aviron-model-optimize`(끝난 포팅의 최적화 run), `aviron-kernel-bringup`(새 device op), `aviron-model-prep`(새 종류 모델의 준비: `packets/<모델>/`) |
| wrapper | `~/repo/aviron-skills/plugins/aviron-model-bringup/bin/lean`. clone에서 실행한다. 설치본은 chat의 skill 목록용이다 |
| run 기록 | host `~/lean_runs/<모델>_<시각>/` (`run.json`, `status.json`, `events.log`, `gate/`, `goal.md`, 커널 run은 `kernel/`) |
| 작업 폴더 | myA0 `/home/bos/bt_work/lean_<run id>/` (포팅 `aviron-transformers/`, `refs/`, run 전용 e2 `e2/`, 에이전트의 `NOTES.md`, `REPORT.md`, `result.json`) |
| 실행 환경 | myA0 `/home/bos/repo` (`tt-metal-e2`, `aviron-transformers`, `python_env`, `vllm-aviron-plugin`). run은 읽기만 한다. 공용 코드 대조와 통합은 이 장비의 checkout에서 한다. 호스트에 같은 저장소가 있다고 가정하지 않는다 |
| 참고 저장소 | myA0 `/home/bos/repo`의 upstream `tt-metal`(`main`만 받음)과 `tt-isa-documentation`(12-10부터). clean-room이 아닌 run의 자료다. wrapper(`lean bringup`, `lean optimize`, `lean resume`, `kb start`)가 run을 시작할 때 이 둘과 `tt-metal-e2`를 fetch한다 |
| 보관본 | 끝난 run의 최종 코드, 기준 commit 대비 diff, 노트·보고서·log. 장치 `/home/bos/bt_work/_archive/<작업 폴더 이름>/`에서 만들고 host `~/lean_runs/_archive/`로 옮겨 검증한다 |
| 커널 모음 | aviron-transformers `kernels/`(12-07부터): 지난 run이 만든 새 device op(`ops/`)과 기존 커널 변경(`patches/`), 적용 도구 `apply.py`. tt-metal-e2에는 올리지 않고 여기에 둔다. run의 에이전트는 새 op이나 커널 요청 전에 여기를 먼저 보고 자기 e2 사본에 적용한다(clean-room run도 읽을 수 있다) |
| 문서 | sungmin `aviron-skills/AGENTS.md`가 배치 기준이다. `results/<모델>/README.md`에서 현재 run과 재현 방법을 찾는다. 모델별 조사는 해당 모델의 `research/`, 공통 조사는 `aviron-skills/research/`에 둔다. `_legacy/`는 보존 전용이다. |

## 장비

| 장비 | 쓰임 |
|---|---|
| myA0 | bring-up run, 처음 돌려 보는 설정의 측정. 스마트 플러그로 보드 전원 복구 가능 |
| 5090_2 (`ssh 5090_2`, `~/lean_ref/venv/bin/python`) | GPU가 필요한 HF 기준값. 보드 PC의 CPU에서 장치 작업 옆에 HF를 돌리지 않는다. 주행 모델의 폐루프 데모는 여기서 AlpaSim을 실행해 A0 서버를 호출한다. 설치 경로와 실행기는 모델별 README에서 확인한다 |
| AI001, AI005 | 벤치마크 병행용. 다른 사람도 쓴다. 전원 복구 수단이 없다. 비어 있는지(`/sys/module/bos/refcnt` 0) 먼저 보고, myA0에서 이미 돌려 본 설정만 돌린다 |

## 에이전트 위치와 계정

- **run 에이전트는 myA0에서 돈다**(model run과 그 run이 띄우는 kernel run 모두. aviron-model-bringup 0.10.0, aviron-kernel-bringup 0.8.0에서 `--agent-on`과 host 배치를 없앴다). wrapper(`lean`, `kb`)는 host에서 돌며 ssh로 에이전트를 띄우고 지켜본다.
- myA0에서 선택한 러너의 로그인을 확인한다. Codex는 `ssh myA0 "~/.local/bin/codex login status"`, Claude Code는 `ssh myA0 "~/.local/bin/claude auth status"`를 쓴다. 로그인하지 않았다면 사용자에게 알린다.
- **host의 Claude 설정은 하나다.** `claude`는 `~/.claude`를 쓴다(12-05에 `~/.claude-a`와 alias `claude_user`를 없앰).
- **sandbox:** Claude Code와 Codex 러너의 에이전트는 도는 PC의 bubblewrap 안에서 돈다. myA0에서는 홈에서 자기 작업 폴더, plugin 사본과 실행 환경 `/home/bos/repo`(둘 다 읽기 전용), HF cache, `~/.ssh`(읽기 전용)만 본다. 다른 run의 작업 폴더, 보관본, `kb_work`는 없다. 에이전트가 띄운 job도 같은 격리 안에서 돈다(12-04 myA0에서 확인: 격리 안에서 A0 open, HF tokenizer, `bos1@5090_2` 접속).
- **Codex 러너의 차이:** 격리는 aviron-model-bringup 0.51.3, aviron-kernel-bringup 0.20.2부터다. 그 전의 Codex run은 격리 없이 사용자 권한 그대로 돌았다. 0.52.0, 0.21.0부터 Codex 홈(`~/.codex`)에서는 로그인, 설정, CLI, plugin, skill만 보이고(로그인 말고는 읽기 전용) 그 PC의 다른 Codex 대화 기록과 DB는 가려진다. run 자신의 기록은 `~/.codex/aviron-runs/<작업 폴더 경로>/`에 따로 쌓이고 작업 폴더를 지워도 남는다. Codex의 리뷰는 같은 격리를 읽기 전용으로 만든 안에서 돈다(작업 폴더 읽기 전용, 보드와 ssh 열쇠 없음, 에이전트의 대화 기록도 안 보임). 12-30 myA0에서 확인: 열린 run과 clean-room run 하나씩(ViT-B/16 실행 05, 06). 남은 차이: Codex 홈의 맨 위 폴더는 쓰기 가능하다(로그인 파일을 다시 쓰는 자리). Codex는 그 PC의 `config.toml`, `AGENTS.md`, 설치된 plugin을 그대로 싣고, 세션을 시작할 때 자기 plugin을 갱신하려다 실패한 경고를 plugin마다 하나씩 낸다(무시한다).
- **clean-room의 범위:** 다른 작업 폴더와 보관본은 sandbox가 막는다. 실행 환경 안의 제외 대상(`/home/bos/repo/aviron-transformers`, `tt-metal-e2/models`)과 web은 guard가 명령의 글자를 대조하는 것뿐이다. 네트워크와 ssh(myA0의 열쇠로 닿는 다른 PC), `/proc/<pid>/root`도 열려 있다. 결과를 "에이전트가 시도해도 못 봤다"는 근거로 쓰지 않는다.
- **GPU PC:** 에이전트가 myA0에서 `ssh bos1@5090_2`(3, 4)로 직접 쓴다(`prompts/gpu.md`).

## run 시작

모델 ID, 러너, max batch, 예산 중 정해지지 않은 값을 확인한다. 사용자가 지정한 목표와 clean-room 범위를 우선한다. 아래는 VLM의 clean-room 예시다.

```bash
plugins/aviron-model-bringup/bin/lean bringup --hf-model <id> --runner claude --model opus --effort high \
  --max-batch 4 --budget-hours 14 --clean-room --exclude '<끝난 포팅의 경로 regex>' \
  --target skeleton,batch,vision,perf
```

Codex는 위 예시의 `--runner claude --model opus --effort high`를 `--runner codex`로 바꾼다. 기본 모델은 `gpt-6.3-astra`이고 모델 브링업은 low, 커널 브링업과 최적화는 medium이다. 변경할 때만 `--model`, `--effort`를 지정한다. Prep은 현재 대화에서 직접 진행한다.

사용자가 목표를 지정하지 않았으면 모델의 입출력을 확인해 에이전트가 다음 인자를 구성한다. CLI는 HF 이름만으로 VLM을 감지하지 않는다.

| 모델 | bringup 목표 |
|---|---|
| LLM | 기본값 `skeleton,batch,perf` |
| VLM | `--target skeleton,batch,vision,perf` 명시 |
| 음성·영상·혼합 입력으로 토큰 생성 | `--media-policy <packet>/media_policy.json`과 패킷의 목표를 명시한다. 예를 들어 Gemma 4 E4B는 `--target skeleton,batch,vision,audio,video,audio_video,perf`이며 미디어 요청은 B1이다 |
| Action | `--target action,perf` 명시. `--action-policy`를 주면 이 목표가 기본값이다 |
| 텍스트도 생성하는 Action | `--target skeleton,action,perf` |
| 이미지 한 장당 클래스 logits 벡터 하나 | `--classify-policy <packet>/classify_policy.json --max-batch <패킷 배치>`로 `classify,perf` 선택. 정확도만 요청하면 `--target classify` |
| 이미지 한 장의 검출 상자 | `--detect-policy <packet>/detect_policy.json --max-batch <패킷 배치>`로 `detect,perf` 선택 |
| 이미지 한 장의 label map과 값 map(분할) | `--segment-policy <packet>/segment_policy.json --max-batch <패킷 배치>`로 `segment,perf` 선택 |

이미지 분류는 [분류 실행과 최적화](references/classification.md)를 읽는다. 모델 출력으로 평가 경로를 정하고, 실행 그래프의 각 구간에 필요한 최적화 방법을 고른다. VLM·VLA 안에 합성곱이 있어도 기존 토큰·행동 평가를 유지한다. 검출과 분할은 같은 이미지의 원본 FP32 출력과 비교한다(bring-up 0.49.0부터). 하한은 패킷이 원본을 낮은 정밀도로 돌려 잰 값이고 label 기준 점수(mAP, mIoU)는 Gate 밖의 벤치마크다. 기준은 aviron-skills의 `skills/model/references/validation/dense.md`를 따른다. 시간축 출력에는 전용 평가기가 필요하다.

- HF hub에 없는 checkpoint는 `--hf-model` 대신 `--packet-model <이름>`으로 시작한다. 이름은 run의 표시용이다. 패킷 정책(`--action-policy`, `--detect-policy`, `--segment-policy`)이 기준 파일을 고정하고, 검출·분할은 가중치 파일의 해시와 출처, license도 고정한다. 목표는 `action`, `detect`, `segment`, `perf`와 최적화의 `optimize`만 된다.
- 첫 세션이 읽어야 하는 것은 시작 명령에 넣는다(bring-up 0.49.1부터). `--refs <장치 PC의 폴더>`는 그 내용을 작업 폴더의 `refs/operator/`로 복사하고 `--note <이 PC의 파일>`은 `OPERATOR.md`가 된다. 넣으려고 시작 직후 run을 멈추지 않는다.
- license나 데이터 조건 때문에 공용 branch에 둘 수 없는 포팅과 기준 파일은 작업 폴더와 보관본에만 둔다. 패킷 `README.md`가 그 조건을 적는다.

- 장문·서빙 검증을 요청받으면 `long`·`serving`을 목표에 추가한다. 실행 전에 같은 명령에 `--dry-run`을 붙여 목표, `precision_search`, 커널 잔여량, 남은 시간(`remaining_hours`)과 만료 여부(`expired`)를 확인한다. 예산이 만료됐다면 새 예산을 `--budget-hours`로 지정해야 재개할 수 있다.
- 새 토큰 모델과 이미지 분류는 브링업에서 기본 `fixed`로 정밀도를 유지한다. 브링업부터 탐색할 때는 `--precision-policy search`를 명시한다. Fast를 채택했다면 후보별 정확도와 Default 대비 B1 시간 단축 근거를 확인한다.
- `search`에서 탐색을 생략하면 `skills/model/references/perf.md`에 따른 `reason_code`와 비어 있지 않은 작업 폴더 내 로그(`evidence`)를 확인한다. 전체 생략에는 `precision_reason`도 필요하다. 정확도에서 탈락해 시간을 재지 않은 후보는 `latency_ms`를 생략한다.
- Action은 패킷의 정책을 따른다. 패킷이 없으면 `fixed`로 진행하고 최적화에서는 관측별 `mae_pairs`, `judge_ratio`, `chunk_speedup`을 확인한다. 이 경우 기준 파일 해시 검증은 제공되지 않는다.

시작 전 확인(따로 적지 않은 것은 myA0):

- myA0에 선택한 러너와 `bwrap`이 있고 로그인 확인을 마쳤다.
- 장치가 비어 있고(`/sys/module/bos/refcnt` 0) 다른 run의 wrapper가 없다(`pgrep -af 'lean _loop'`, host).
- `git -C /home/bos/repo/aviron-transformers rev-parse develop`으로 기준을 확인한다. 새 run은 로컬 `develop`에서 복제한다(`--transformers-ref`로 변경 가능). 공용 checkout은 `develop`이 기본이다. 다른 브랜치라면 `git -C /home/bos/repo/aviron-transformers worktree list`로 점유 상태를 확인하고 run을 위해 임의로 전환하지 않는다. 재개와 최적화는 기존 기준을 유지한다. 통합 모델의 설정은 `develop`의 `docs/a0-models.md`(파일이 없는 이전 checkout은 `docs/lean7.md`)와 `examples/<패키지>/README.md`를 참고하고 clean-room에서는 완성된 포팅 경로를 제외한다. Qwen3.5는 `examples/qwen35_9b/README.md`와 내부 모듈 `src/tt_transformers/models/qwen35_9b_lean/`을 구분한다.
- 디스크 여유(run 하나에 weight cache와 e2 사본으로 수십 GB), `plugstatus`가 on.
- myA0 HF cache에 대상 모델이 있다. run은 offline(`HF_HUB_OFFLINE=1`)으로 돈다. 목표 `regression`은 bringup 0.15.0에서 없앴다(12-10): 그 전 run을 재개할 때는 `--target`에서 `regression`을 뺀다(남기면 gate가 "no criteria for this target"으로 실패한다).

- **미디어 모델**은 패킷과 같은 checkout의 검증기를 쓴다. 고정된 HF revision과 토크나이저, 디코더, 입력과 기준값 해시를 확인한다. HF 재현 결과로 정한 그룹별 하한과 측정 ID를 유지한다. 미디어 정책이나 판정 그룹을 바꾸려면 새 run을 시작한다.
- **action 모델의 판정 기준**. 시작 전에 packet의 README와 MODEL.md를 확인한다. 준비한 `action_policy.json`이 있으면 해당 모델의 시작 명령에 `--action-policy <packet>/action_policy.json`을 포함한다. 모델 ID, 기준 파일과 정밀도, 허용 오차의 근거, 최적화 중 형식 변경 허용 여부를 대조한다. 예외는 사용자가 승인한 값과 사유만 전달한다. 형식과 적용 규칙은 bringup plugin의 `skills/model/references/action-policy.md`를 따른다.

시작 직후:

- 패킷의 `MODEL.md`와 기준 파일은 `--refs`로 넣는다. `--refs` 없이 시작했으면 실행기가 출력한 장비 작업 폴더에 `refs/operator/`를 만들고 복사한다. 모델별 입력과 기준 파일은 패킷 `README.md`를 따른다. 이미지 분류는 [분류 기준 파일 배치와 검증](references/classification.md)을 따른다.
- **토큰 모델**의 판정 세트는 perf 전에 장비 작업 폴더의 `judge_refs/`에 둔다. 일반 토큰 모델은 GPU PC에서 `scripts/hf_judge_ref.py`로 생성한다. bring-up 0.53.1부터 이 스크립트는 짧은 세트(`judge_text.json`)와 긴 세트(`judge_text_long.json`: 같은 프롬프트 36개를 문맥 뒤에 붙여 약 250토큰)를 함께 만들고, 그 뒤에 시작한 run의 Gate는 둘을 따로 판정한다(그 전에 시작한 run과 미디어 패킷 run은 짧은 세트만). 두 파일은 같은 날 한 번에 만든 것을 쓴다: chat template에 날짜가 들어가는 모델(Llama 3.2)은 만든 날에 따라 프롬프트 토큰이 달라진다. `refs/operator/`로 전달했으면 에이전트가 복사했는지 확인한다. 장문 프롬프트는 `scripts/hf_long_ref.py`로 만들고 층별 기준값은 오차를 진단할 때만 준비한다.
- **미디어 모델**은 패킷 절차로 검증한 `judge_refs/` 전체를 한 번에 배치한다. 텍스트·이미지 파일도 해당 묶음을 유지한다. 장비 작업 폴더에서 `python3 plugin/scripts/media_policy.py verify`로 확인한다.
- **action 정책을 전달한 run**은 기준 파일 배치 후 작업 폴더에서 `python3 plugin/scripts/action_policy.py`로 파일 수와 해시를 확인한다. 출력과 host `run.json`의 `action_policy`를 대조한다. 불일치하면 원본과 배치 경로를 먼저 확인하고, 실행 중인 정책이나 기준값을 임의로 바꾸지 않는다.
- **기준 토큰은 순수한 greedy여야 한다.** checkpoint의 `generation_config.json`에 `repetition_penalty` 등이 있으면 `model.generate(do_sample=False)`에도 걸린다. 만들 때 keyword로 끄고(`repetition_penalty=1.0`), 만든 토큰이 logits의 argmax와 같은지 확인한다. 에이전트가 만든 기준값(`refs/hf/`)도 같은지 본다.
- 에이전트는 GPU PC를 직접 쓸 수 있다(plugin의 `prompts/gpu.md`: 5090_2 우선, 5090_3·5090_4는 필요하면 venv를 세팅). skeleton용 HF 기준값을 보드 PC의 CPU로 만들기 시작하면 작업 폴더의 `OPERATOR.md`에 그 문서를 가리키는 메모를 쓰고 `lean resume`로 이어 간다.

자동 커널 요청에는 부모 run의 `--power-cycle` 설정이 전달된다. `off`에서 hang이 나면 복구 여부를 확인한 뒤 재개한다.

새 op: 에이전트가 run 첫머리에 "새 메커니즘이고 맞는 op이 없다"고 판정하면 명세를 쓰고 세션을 끝낸다. wrapper가 kernel bring-up run을 띄워(`--kernel-hours`, 기본 6) op을 run 전용 e2에 합치고 에이전트를 재개한다. wrapper는 커널 run 전에 요청의 기준 계산을 CPU에서 돌려 보고, 안 돌면 오류를 에이전트에게 돌려준다. 커널 run이 `BLOCKED`로 끝나면 run은 그 사유로 `STOPPED` 한다: op이 완성돼 있을 수 있으니 사유를 사용자에게 보고하고, 풀리면 `lean resume … --e2-add`로 이어 간다. 이미 있는 op을 주려면 `--e2-add '<git 위치>#<branch>'`를 쓴다. 공용 e2는 건드리지 않는다.

## run이 도는 동안

- **e2의 기준 commit은 checkout이다.** wrapper의 fetch는 `origin/develop` 같은 다른 branch의 기록만 받아 오고 checkout을 옮기지 않는다. 기준은 누가 `git pull`을 할 때만 올라간다. 올릴 때는 e2 build, `matmul_table.json`, `hw_constants.json`, `kernels/`의 op과 patch 적용을 새 commit에서 다시 확인한다(모두 지금 기준에서 잰 것이다). run의 에이전트는 기준보다 앞선 `origin/develop`을 다른 branch와 같은 자료로 읽는다.
- **실행 환경과 gate를 바꾸지 않는다.** myA0 `/home/bos/repo` 아래 checkout(특히 `aviron-transformers`), host clone의 `criteria.json`·`scripts/check_goal.py`를 run 중에 바꾸면 gate가 "환경이 바뀌었다"로 실패한다(11-30 실제로 겪음). wrapper는 gate와 kernel run을 clone에서 돌리므로 run 중에는 clone의 plugin도 고치지 않는다. 설치본은 바꿔도 된다.
- **장치 명령이 도는 중에는 러너를 죽이지 않는다.** `lean stop <run 폴더>`는 중지를 요청한다. 진행 중인 측정은 명령 경계까지, `stages`를 쓰면 구간 경계까지 기다린다. `lean stop --finish <run 폴더>`는 마감 세션과 Gate 한 번 뒤에 `STOPPED`로 끝난다. 독립 리뷰 완료와 구분한다.
- 중단 뒤에는 `lean status`와 실제 작업 상태를 확인한다. `STOPPED`이고 작업 폴더의 `result.json`이 `complete`이면 `lean gate <run 폴더>`로 예산 종료 후에도 작업 에이전트 없이 Gate와 리뷰를 다시 실행할 수 있다. 중단된 측정은 처음부터 다시 한다. 코드나 제출을 고쳐야 하면 `lean resume`을 쓴다. SSH 단절 후에는 실행기가 확인하는 마지막 세션·리뷰·Gate 외에 남은 장치 작업도 확인한다.
- **에이전트에게 전할 메모는 작업 폴더의 `OPERATOR.md`에 덧붙인다**(`NOTES.md` 끝이 아니다). wrapper가 새로 더한 부분을 다음 세션의 prompt에 붙인다. 도는 세션에는 끼어들지 않으므로 바로 전하려면 `lean resume`로 세션을 바꾼다.
- 상태는 `lean status <run 폴더>`와 `NOTES.md`(myA0 작업 폴더)로 본다. 사용자가 물을 때 보고, 스스로 반복해서 묻지 않는다. 시각은 `date`로 확인해 적는다(에이전트 노트의 시각은 추정이다).
- 기술적인 다음 단계는 스스로 정해 진행하고 보고한다. 단 push, 데이터 삭제, 공용 branch 변경은 사용자 확인을 받는다. 끝난 run의 커널을 `kernels/`에 넣어 올리는 일은 확인 없이 한다("run이 끝나면" 4번).
- 자동 전원 복구가 켜진 run에서 장치 hang은 wrapper가 복구한다(플러그 off → on → 재부팅 → 같은 run 재개). 보드용 `plugoff`·`plugon`과 PC 본체용 `pc_plugoff`·`pc_plugon`은 서로 다른 플러그를 제어한다. SSH와 일반 재부팅이 모두 불가능할 때만 PC 전원 차단을 최후 수단으로 검토한다. PC 절차는 한 번(12-25) 수행했고 자동 복구에 포함하지 않는다. 전원 조작 전 [복구 절차](references/power.md)를 읽는다.

## run 밖의 장치 작업

끝난 run의 포팅으로 운영자가 데모, 시험, 실험, closed loop 서버를 돌릴 때다. 사용자가 작업 폴더에서 실험을 해 보자고 하면 이 절의 방식으로 직접 한다. `lean optimize`나 `lean resume`은 run을 요청받았을 때만 시작한다.

- 그 run의 작업 폴더에서 job tool로 돌린다: `LEAN_WS=<작업 폴더> bash <작업 폴더>/plugin/device/job start --device <새 label> <최대 초> "<명령>"`. 명령 앞에 환경 script(작업 폴더의 `plugin/device/env.sh`를 부르고 cache를 따로 두는 것)를 source한다. log는 `<작업 폴더>/jobs/<label>.log`다.
- 장치 명령은 한 번에 하나다. job tool이 `/tmp/tt-a0-host-work-<uid>.lock`을 잡는다. 시작 전 `/sys/module/bos/refcnt`가 0인지, 도는 run이 없는지 본다.
- `--device` job에는 `job stop`을 쓰지 않는다. 서버는 자기 종료 요청(예: AlpaSim 서버의 `quit`)으로 장치를 닫고 끝나게 한다.
- 새로 쓴 커널이 들어간 프로그램의 첫 실행은 짧은 제한 시간으로 따로 돌리고, 시작 전에 미커밋 변경을 host에도 둔다. 프로그램이 끝나지 않으면 보드 복구가 필요하고 PC까지 멈춘 적이 있다(12-25). 커널에서 NoC 읽기·쓰기의 목적지는 L1 버퍼로 한다. 커널 전역 변수는 NoC가 닿지 않는다.
- 고치는 곳은 작업 폴더의 clone이고, commit은 local에 둔다. `/home/bos/repo`는 고치지 않는다. e2를 다시 빌드할 때도 같은 환경 script를 source한다.
- 바꾼 설정과 측정은 해당 run의 흐름 문서에서 연결한다. 상세 실험과 CSV는 `experiments/<주제>/`, 시연 설정과 스크립트는 `demo/<환경>/`에 둔다. 세션을 넘길 때는 run의 `handoff.md`에 현재 커밋, 재개 명령, 미확인 사항과 다음 작업을 적고 모델 README에서 연결한다.

## run이 끝나면

공용 aviron-transformers에 모델이나 최적화를 반영하거나 예제를 정리할 때는 [모델 통합과 예제 작성](references/model-integration.md)을 따른다.

1. `lean status`, gate log(`gate/<n>.log`), `REPORT.md`(myA0 작업 폴더)로 결과를 확인해 보고한다. `STOPPED`는 사유를 그대로 전한다.
2. **벤치마크는 운영자가 따로 잰다**. MMLU, VLM은 MMMU, 긴 답은 MMLU-Pro. Start·기본·빠른 설정을 재고 Start와 답이 바뀐 문항 수를 본다. 벤치마크는 후보 선정에 쓰지 않는다.
3. run이 고친 공용 코드(`SHARED_CHANGES.md`, aviron-transformers의 `modules/` 등)는 `develop`과 대조해 사용자에게 보고한다. `develop`에는 사용자를 거쳐 올린다.
4. **run이 만든 새 op과 커널 변경은 `kernels/`에 넣어 `develop`에 올린 뒤 보고한다.** 넣을지는 묻지 않는다. `kernels/README.md` "Adding one"대로 한다: op은 파일 그대로와 `register.patch`, 기존 커널 변경은 commit별 patch, 각 폴더에 README(무엇을, 어느 모델에서, 측정값). base 사본에 모두 적용해 build하고 단위 시험을 장치에서 돌린다(`pytest --noconftest -p pytest_a0_device`). 그 뒤 `develop`에 올리고, myA0에서 해당 브랜치의 worktree를 확인해 갱신한다.
   - 이미 있는 op이나 patch를 바꿨으면 `develop`에서 그것을 부르는 모델을 확인한다. 같은 base에 변경 전 `a0-models.txt` 통합본과 변경 후 통합본을 빌드하고, 모델마다 예제의 확인 명령과 시간 측정을 두 빌드에서 돌려 출력(digest, HF 대비 오차)과 시간을 비교한다. 1% 안쪽의 시간 차이는 두 빌드에서 여러 번 다시 잰 범위가 겹치는지로 판단한다. 출력이 달라진 모델은 그 모델의 gate 기준과 함께 보고한다.
   - 포팅이 `develop`에 없는 모델만 쓰는 항목은 `a0-models.txt`에 넣지 않는다. 한 모델의 운영 선택(draft check, LM head 축소 등)과 사용자가 두 저장소에서 빼기로 한 모델의 것은 넣지 않는다.
   - op 파일이 바뀌면 이전 통합본에는 `apply.py`가 덧적용을 거부한다. 통합 e2는 base에서 다시 만든다고 보고에 적는다.
5. run에서 본 문제는 해당 run의 `05_improvements.md`에 기록한다. 번호는 `results/README.md`를 확인한다. 모델 README에는 현재 설정과 커밋, 측정 범위와 최종 수치, 재현 경로와 남은 일을 갱신한다. 흐름별 기록, 개선 후보, 공유용 요약, 부속 자료는 sungmin `aviron-skills/AGENTS.md`의 “결과 폴더” 규칙을 따른다.
6. **행렬곱 탐색 결과가 있으면 사용자에게 공용 표 반영 검토를 안내한다.** `DONE` 또는 `STOPPED` 후 작업 폴더를 보관하거나 삭제하기 전에 `matmul_sweep/`을 확인한다. 완료된 탐색이 있으면 종료 보고에 로그 경로를 적고, 실제 측정에 쓴 e2 커밋과 측정 조건을 공용 표의 기준과 대조한 뒤 새 항목과 최속 설정·실패 목록의 변화를 검토하도록 안내한다. 사용자가 요청하기 전에는 `matmul_table.json`을 수정하거나 커밋하지 않는다.
7. **작업 폴더를 보관한다.** 보관 도구는 일반 clone과 연결된 Git 작업 트리의 HEAD까지 보관한다. 미커밋 변경이나 추적되지 않은 파일이 있으면 중단한다. 이때 변경은 별도 패치(`git diff --binary HEAD`)로, 필요한 미추적 파일은 따로 복사해 복원 여부를 확인한다. 보관을 위해 원본 변경을 버리지 않는다. `scripts/archive_ws.sh`를 myA0에 복사해 `bash archive_ws.sh <작업 폴더> [이름]`으로 돌린다(커널 run의 작업 폴더 `…_kernel/kb_<op>_<시각>/`도 따로: 새 op 자체는 그쪽 diff에 있다). 보관본은 최종 코드, 기준 commit 대비 diff(적용하면 HEAD의 tree가 나오는지 검증함), 노트·보고서·결과·log이고, 아무것도 지우지 않는다. 보관본을 host `~/lean_runs/_archive/`로도 복사한다.
8. 삭제 요청이 있으면 승인된 항목만 아래 절차로 정리한다. 범위가 불분명하면 남길 실행 환경과 삭제 대상을 먼저 확인한다.

## 작업 폴더 정리와 복원 검증

- 실행 중인 작업과 외부 의존성을 먼저 확인한다. 장치가 비어 있어도 다른 데모나 실험이 작업 폴더를 쓸 수 있다. 실행 스크립트의 기본 경로와 환경 변수, 심볼릭 링크, Git 작업 트리와 공유 객체, 라이브러리의 RPATH·RUNPATH를 확인한다. 가중치는 다른 모델의 참조와 오프라인 실행에 필요한지 확인한다.
- 보존할 모델과 커널은 변경 파일과 미추적 소스를 포함해 대조한다. 별도 사본 또는 임시 Git 인덱스에서 기준 커밋에 패치를 적용하고 `git write-tree`로 원본 트리와 비교한다. 이력을 변경했다면 새로 받을 수 있는 기준 커밋으로 복원을 반복한다. 원래 측정 커밋과 현재 복원용 커밋을 구분해 기록한다.
- 계속 쓰는 실행 환경은 작업 폴더 밖에 둔다. 기존 경로를 임시로 분리하고 실제로 로드된 라이브러리와 가중치 위치를 확인한다. 빈 캐시의 장치 시험과 서비스 초기화를 확인한 뒤 이전 사본을 지운다. 소스 일치, 장치 시험, 전체 모델 평가 중 수행한 범위를 보고한다.
- 백업을 옮기면 대상에서 파일 목록과 SHA-256을 대조한다. 고유한 파일은 보존하고 확인된 중복만 정리한다. 정리 전후 같은 파일시스템의 `df -B1` 가용량 차이와 남은 경로를 기록한다.
- 작업 폴더를 지울 때 그 run의 대화 기록 폴더도 삭제 대상에 넣어 함께 승인받는다. 러너가 에이전트의 PC(myA0)에 작업 폴더별로 쌓고, 작업 폴더를 지워도 남는다. Codex는 `~/.codex/aviron-runs/<작업 폴더 경로>/`(aviron-model-bringup 0.52.0부터), Claude Code는 `~/.claude/projects/<작업 폴더 경로>/`다. 폴더 이름은 작업 폴더의 절대 경로에서 영문자와 숫자 말고는 모두 `-`로 바꾼 것이고, kernel run의 작업 폴더는 따로 하나를 가진다. `--agent-env`로 다른 홈을 준 run은 그 홈 아래에 있다. run이 끝나면 파이프라인은 이 기록을 읽지 않는다(`lean resume`과 `lean optimize`는 새 대화로 시작한다). 세션의 이벤트 기록은 보관본의 `jobs.tar.gz`(`agent-<n>.log`)에 남는다. `aviron-runs/none`은 러너가 쓰는 빈 파일이니 둔다. 0.52.0 전의 Codex 기록은 `~/.codex/sessions/`에 그 PC의 다른 대화와 섞여 있으니 건드리지 않는다.

## 장문 prefill과 배치 회귀 확인

- 토큰 모델 최적화 전에 run.json의 `target`, `max_batch`, `prefill_evidence`, `length_evidence`와 작업 폴더에 복사된 plugin을 확인한다. 새 검사 적용 여부는 시작 시 기록으로 판별한다. 이전 결과를 새 기준으로 재생하면 별도 검산으로 표시한다.
- `long` 목표는 기록과 재실행 모두 `long_counts`에 프롬프트별 `[prompt_tokens, top1_hits, top5_hits, steps]`를 남긴다. 8K와 16K 입력을 모두 포함하고 각 64단계를 검증한다. 기존 명령에 집계값만 있으면 원래 입력으로 다시 측정해 명령을 갱신한다.
- `long`이 포함된 새 최적화에서는 8,192·16,384토큰 각각 B1과 최대 배치의 TTFT를 기록한다. 전후 입력, 정밀도, KV, trace 설정을 맞추고 따로 예열한 뒤 교대로 각 3회 이상 잰다. 모든 요청의 첫 토큰이 준비된 시점을 사용한다. `long_ttft_ms`의 각 조건별 중앙값 비율과 HF 장문 정확도를 함께 확인한다. 가장 큰 prefill 구간 길이의 직전·경계·직후의 첫 토큰과 logits도 비교한다.
- `length_evidence`가 켜진 토큰 run에서 `batch` 목표와 최대 배치 2 이상이면 Default와 Fast 후보 모두 각 prefill 구간에서 동일 슬롯의 단독·동시 출력을 확인한다. 최적화 TTFT에는 선언된 모든 버킷이 있어야 한다. 용량 자체를 1로 바꿨을 때의 차이는 별도로 보고한다. 형식과 적용 조건은 bringup의 `skills/model/references/validation/tokens.md`와 `scripts/measurement.py`를 따른다.
- 배치 묶음 변경 뒤 정확도가 달라지면 동일 표본에서 prefill만 한 행씩 실행하고 기존 묶음도 재현한다. 최대 입력 길이가 분할 경계를 넘었는지와 최초 차이 위치를 기록한다. 모델별 수치와 검산 예는 sungmin의 `aviron-skills/results/llama32_3b_w8a8/01_20261218/experiments/longprefill/`에 있다.

## 실험용 e2 의존성 보관

- 모델 코드와 e2의 기준·실험 커밋, 커널 바인딩, 실제 측정 환경을 구분한다. 기본 e2에 해당 연산이 없으면 실험 수치를 기본 환경의 성능으로 인용하지 않는다.
- 작업 폴더를 유지하며 캐시만 정리할 때도 사용자 승인 범위를 지킨다. 로컬 전용 커밋은 원본 외에 증분 Git 번들로 보관할 수 있다. 기준 커밋을 남기고 `git bundle verify`와 복사본 체크섬을 확인한다. 미커밋 변경과 미추적 소스는 별도로 보관한다.
- 장치 작업과 빌드가 없을 때 전용 경로의 재생성 가능한 파일만 정리한다. 실행 라이브러리와 소스, HF 가중치, 원본 로그를 보존한다. JIT 캐시를 정리했다면 다시 예열하고 첫 호출 비용을 분리한다.

## 최적화 run

끝난(`DONE`) bring-up run을 같은 run 폴더와 작업 폴더에서 이어 간다. 명령과 옵션의 원본은 plugin skill `aviron-model-optimize:optimize-run`이다.

- 시작 전에 `DONE` 상태와 해당 세션의 `gate/<n>.log` 통과 기록, `gate/<n>.result.json`의 모델 ID와 목표를 확인한다. 중단된 작업은 `lean resume`으로 잇는다. 같은 clone을 변경하므로 먼저 작업 폴더를 보관한다.
- `lean optimize <run 폴더> --runner <러너> --budget-hours <h>`는 기존 목표에 optimize를 추가하고 최적화 플러그인을 불러온다. 모델별 최적화 제약과 근거는 패킷 `MODEL.md`의 `Optimization` 절에 둔다. 공통 최적화 플러그인을 사용하고 인계 전에 작업 폴더의 `refs/operator/MODEL.md`에 반영됐는지 확인한다. 새 토큰·분류 run은 첫 최적화에서 기본 `search`로 전환한다. 형식을 유지하려면 `--precision-policy fixed`를 명시한다. INT8로 양자화된 체크포인트(W8A8 등)는 `fixed`로 시작해 INT8 층을 INT8로 둔다. `search`는 INT8 층에 BFP4 후보를 만든다(12-31 Llama 3.2 1B W8A8). 재개는 해당 단계의 정책을 상속한다. `stage_defaults`가 없는 이전 run은 `--dry-run`으로 확인한다. 이전 Default와 Fast가 있으면 둘 다 재측정한다.
- 최적화 run은 컨텍스트가 85%에 이르면 대화를 새로 바꾼다(bringup 0.46.0부터, 한 번 자동 요약된 대화는 1시간 조건 없이). 시작 전 `--dry-run`의 `conversation_handoff=` 줄로 확인한다. 리뷰 지적은 작업 폴더의 `REVIEW.md`에 남으므로 재개 때 따로 전하지 않는다. `lean status`의 `gates N (failed rounds M)`에서 N은 돈 gate 수, M은 실패해 되돌린 횟수다. `--agent-env`는 러너가 같으면 재개 때 유지되고 `--agent-env ''`로 지운다(0.47.0부터).
- 퓨징 후보는 첫 프로파일에서 찾고 전용 커널을 요청하기 전에 같은 구간의 기존 구현과 비교한다. 적용 순서와 검증 방법은 aviron-skills의 `plugins/aviron-model-optimize/skills/optimize/fusion.md`를 따른다. 디코드에서 어텐션 사이 구간은 같은 폴더의 `decode-span.md`에 e2 빌드 없이 쓰는 구현이 있다. 기존 구현을 비교하는 데는 모델 run 시간을 쓰며 새 커널 요청 횟수는 차감하지 않는다.
- 퓨징 전후 가중치 읽기 방식을 맞춘다. 6포트 기준선은 실행에 사용한 e2 빌드에 `kernels/patches/noc2axi_six_ports`가 포함됐는지와 실행 시 설정을 모두 확인한다. 읽기 방식까지 달라지면 같은 방식의 대조군을 추가하고, 분리 측정이 어려우면 전체 경로의 개선율로 보고한다.
- 일반 최적화에서는 현재 dispatch 모드를 유지한다. FD 예약 코어 회수나 상주 실행을 따로 시험할 때는 제출 방식과 코어 수를 구분해 기록한다. 연산마다 호스트가 제출한 결과와 한 프로그램이 여러 스텝을 실행한 결과를 구분한다. myA0 사례는 sungmin의 `aviron-skills/research/tooling/lean/fuse_FD_24core_20261223.md`와 `aviron-skills/results/lfm3_vl_2b/02_20261225/experiments/megakernel/README.md`(상주 프로그램이 FD와 SD에서 같은 속도, 믹서를 스팬에 넣은 결과)를 참고한다.
- 이미 시작한 작업은 `lean resume <run 폴더> --runner <러너>`로 잇는다. 새 예산은 `--budget-hours`를 명시할 때만 시작한다. 커널 옵션을 생략하면 잔여량과 시간을 유지한다. 양수 `--max-ops`는 그 시점부터 새로 센다. `--max-ops 0` 또는 `--kernel-hours 0`은 자동 커널 작업을 끈다.
- action 정책은 인계 시 자동으로 이어진다. 정책 없는 기존 run에 처음 적용할 때는 새 plugin 사본을 받는 인계 명령에 `--action-policy <packet>/action_policy.json`을 추가한다. 재개 전에 이전 정밀도 실험 기록과 대기 중인 작업, OPERATOR.md에 남은 지시를 확인한다. `precision=search`는 검증한 혼합 정밀도를 채택할 수 있고 `fixed`는 기존 형식을 유지한다. 구체적인 탐색 순서는 optimize skill을 따른다.
- 이전 측정 명령을 이어 쓸 때는 공용 `skills/model/references/perf.md`의 Gate evidence를 확인한다. 기록과 재실행에 출력별 원본 시간을 남기고 속도비를 요구하는 단계에서는 반올림 전 값을 쓴다. `run.json`의 `precision_history`에서 이전 Default를 확인하고 최적화의 `base_precision`과 대조한다. perf와 optimize는 같은 최종 Default를 측정한다.
- Action은 패킷 유무에 관계없이 새 검증 규칙이 적용된 perf와 optimize에서 `chunk_ms` 시간 쌍과 입력별 `mae_pairs`를 기록한다. 정밀도 판정을 생략한 perf도 포함한다. 호스트의 `action_start.json`에 저장된 최초 Start MAE는 유지하고 재측정 변동은 별도로 기록한다. 기존 run의 입력별 값은 원본 로그에서 복원하고 집계값으로 추정하지 않는다. 자세한 형식은 공용 `skills/model/references/action-policy.md`를 따른다.
- 최종 수치는 해당 세션의 `gate/<n>.log`, `gate/<n>.result.json`과 생성된 `gate/<n>.replay.json`에서 대조한다. `REPORT.md`의 실험값과 Gate 측정값을 구분하고 별도 벤치마크는 요청받았을 때만 진행한다.

### 공식 측정과 종료 판정

- 전체 HF 기준값을 갖춘 `fixed` 토큰 브링업은 `perf`를 `ready`로 제출한다. 최적화에서 호스트에 `judge_start.json`이 고정돼 있으면 `perf`와 `optimize`를 같은 `combined` 명령으로 제출한다. Gate가 공식 측정 후 기록을 채운다. 나머지 경로는 `skills/model/references/qualification.md`의 `pass` 제출과 재실행 조건을 확인한다.
- 정확도는 원래 Start, 최적화 속도는 직전 통과한 Default와 비교한다. 두 기준 설정이 같을 수 있다. 미디어는 각 그룹의 정확도와 B1 TTFT를 확인하고, 토큰 판정은 전체 그룹 중 가장 큰 `judge_ratio`를 쓴다.
- `lean status`, `gate/<n>.log`, `gate/<n>.review.txt`에서 Gate와 독립 정확성 리뷰를 구분한다. 지적을 수정하면 Gate와 리뷰를 다시 거친다. 예산 종료 시에도 통과한 제출은 리뷰를 거치며 지적이 남으면 중단된다.
- 최적화에서 남은 후보는 `REPORT.md`의 비용표와 실험 로그로 확인한다. 후속 실험은 자동 시작하지 않는다. 새 차수를 진행할 때 작업 폴더를 보관하고 `OPERATOR.md`에 후보를 적은 뒤 `lean optimize`로 시작한다.
- 리뷰가 CLEAN도 FINDING도 내지 않으면 실행기가 한 번 다시 돌리고, 그래도 없으면 `STOPPED` 한다. `jobs/review.log`를 보고 원인을 고친 뒤 `lean resume`으로 잇는다.
- 상위 병목의 실험에서 고정 비용이나 기존 연산 조합으로 제거할 수 없는 계산이 확인되면 기존 커널부터 검토한다. 새 op이 필요하면 하위 항목 분류와 앞선 1~3단계를 모두 마치기 전에도 요청할 수 있다. 출력별 선행 조건과 참조 검증, 요청 한도는 유지한다.

## plugin을 바꿀 때

run에서 본 문제로 aviron-skills를 고치기 전에 확인한다.

- **근거:** 몇 run에서 몇 건이었나. 측정으로 확인한 것과 추정을 나눈다.
- **결함 종류:** 지침의 빈칸인가, 같은 지침에서 에이전트가 한 번 한 실수인가. 실수 한 건이면 고치지 않는다.
- **수정 성격:** 원인을 고친다. 사고 하나에 규칙·기록 필드·검사 하나씩 붙이지 않는다. 지우는 쪽이 더하는 쪽보다 낫다.
- **gate에 넣는 조건:** 에이전트가 적은 기록이 아니라 장치에서 다시 돌려 판정할 수 있는 것만.
- **한 모델에 맞춘 숫자**(후보 선정 기준선 등)는 그렇다고 적어 두고, 다른 모델의 측정으로만 바꾼다.

commit 메시지는 영어로 `aviron-model-bringup <version>: …` 형식을 쓴다. 버전은 고친 plugin만 올린다: 한 번에 넣는 commit 묶음의 첫 commit은 minor(0.2.x → 0.3.0), 그 뒤 commit은 patch(0.3.1, 0.3.2 …). skills 수정과 시험은 host clone에서 한다(`tests/test_lean.sh`, `tests/test_job.sh`, pytest). push는 사용자 확인 뒤에 한다.

## 작업별 문서

| 작업 | 읽을 문서 |
|---|---|
| run 명령, 옵션, wrapper 동작 | aviron-skills `README.md`, plugin skill `aviron-model-bringup:bringup` |
| 에이전트가 따르는 지침(출력별 검증, 후보 선정, op) | aviron-skills `plugins/aviron-model-bringup/skills/model/` |
| 최적화 run | plugin skill `aviron-model-optimize:optimize-run`, 에이전트 지침은 `plugins/aviron-model-optimize/skills/optimize/` |
| 새 종류 모델의 준비(새 action 방식, modality, 출력) | plugin skill `aviron-model-prep:prep`, 결과는 aviron-skills `packets/<모델>/` |
| 새 device op 하나만 만들기 | plugin skill `aviron-kernel-bringup:kernel-run` |
| 벤치마크 | 별도로 측정한 결과를 `results/<모델>/<run>/04_benchmark.md`에 기록 |
| myA0 보드와 PC 전원 구분, hang·SSH 불통 복구, sudo 설정 | [references/power.md](references/power.md) |
| Alpamayo2-Edge의 공식 DFlash2, A0 서버, AlpaSim 폐루프 데모와 영상 생성 | sungmin `aviron-skills/results/alpamayo2_edge/README.md`의 현재 실행 경로를 따른다. 영상의 최신 6장 이후 A0 시간과 전체 지연을 구분한다. 폐루프 결과를 보고할 때 드라이버의 지연 보상과 궤적 혼합 여부를 함께 밝힌다 |
