---
name: a0-bringup
description: BOS N1 A0 모델 브링업(aviron-skills `develop-lean`의 lean 파이프라인) 작업 지침. 작업 시작(현재 기준 요약), lean run 시작·상태 확인·정지·이어 가기, run 전후 운영자 작업(HF 기준값, 벤치마크, 공용 코드 보고), aviron-skills 플러그인 변경, 문서 기록, 스마트 플러그(plugon·plugoff·plugstatus)로 myA0 보드 전원 확인·조작, myA0 장치 hang 수동 복구 전에 적용한다.
---

# A0 모델 브링업 (lean)

BOS N1 A0 단일 장치에서 HF 모델을 에이전트로 bring-up하는 작업의 입구다. 11-30부터 단계별 파이프라인(0.57.x, `develop`)을 쓰지 않고 **lean 파이프라인**(aviron-skills branch `develop-lean`)을 쓴다. run 명령과 wrapper 동작의 원본은 aviron-skills의 README와 plugin skill `aviron-model-bringup:bringup`이다. 이 skill은 거기에 sungmin 운영 값, run 전후에 운영자가 하는 일, 기록 규칙, myA0 전원 복구를 더한다. 둘이 다르면 명령·동작은 aviron-skills, 운영 값·기록은 이 skill을 따른다.

단계별 파이프라인의 지침(run.md, watcher.md, 변경 관문)은 이 plugin 0.3.43까지에 있다(git 기록). 그 run을 다시 돌릴 때만 본다.

## 시작할 때

sungmin 저장소의 `aviron-skills/AGENTS.md`, `aviron-skills/장기검토/lean/문제정리.md`, `aviron-skills/rounds/001/`을 읽는다. 현재 기준(aviron-skills `develop-lean` commit과 plugin version, aviron-transformers `develop` commit, tt-metal-e2 commit, 돌고 있는 run)과 남은 할 일을 먼저 요약한다.

## 구성

| 것 | 위치 |
|---|---|
| plugin 셋 | host clone `~/repo/aviron-skills`, branch `develop-lean`: `aviron-model-bringup`(lean), `aviron-kernel-bringup`(새 device op), `aviron-model-benchmark`(끝난 포팅의 벤치마크) |
| wrapper | `~/repo/aviron-skills/plugins/aviron-model-bringup/bin/lean`. clone에서 실행한다. 설치본은 chat의 skill 목록용이다 |
| run 기록 | host `~/lean_runs/<모델>_<시각>/` (`run.json`, `status.json`, `events.log`, `gate/`, `goal.md`, 커널 run은 `kernel/`) |
| 작업 폴더 | myA0 `/home/bos/bt_work/lean_<run id>/` (포팅 `aviron-transformers/`, `NOTES.md`, `REPORT.md`, `result.json`, `refs/`, run 전용 e2 `e2/`) |
| 실행 환경 | myA0 `/home/bos/repo` (`tt-metal-e2`, `aviron-transformers`, `python_env`, `vllm-aviron-plugin`). run은 읽기만 한다 |
| 문서 | sungmin `aviron-skills/rounds/001/`(lean 차수), `aviron-skills/장기검토/lean/`(문제 정리, 검토), `aviron-skills/_legacy/rounds/`(단계별 파이프라인, 고치지 않는다) |

## 장비

| 장비 | 쓰임 |
|---|---|
| myA0 | bring-up run, 처음 돌려 보는 설정의 측정. 스마트 플러그로 보드 전원 복구 가능 |
| 5090_2 (`ssh 5090_2`, `~/lean_ref/venv/bin/python`) | GPU가 필요한 HF 기준값. 보드 PC의 CPU에서 장치 작업 옆에 HF를 돌리지 않는다 |
| AI001 | 벤치마크 병행용. 다른 사람도 쓴다. 전원 복구 수단이 없다. 비어 있는지(`/sys/module/bos/refcnt` 0) 먼저 보고, hang 위험이 낮은 작업만 한다 |

## run 시작

사용자가 따로 말하지 않으면 아래 값으로 띄운다. 모델 id, 러너, max batch, 예산은 묻는다.

```bash
plugins/aviron-model-bringup/bin/lean start --hf-model <id> --agent-on device --runner claude --model opus --effort high \
  --max-batch 4 --budget-hours 14 --blind --exclude '<끝난 포팅의 경로 regex>' \
  --target skeleton,vision,regression,batch,perf,long,serving     # 텍스트 모델은 vision을 뺀다
```

시작 전 확인(myA0):

- 장치가 비어 있고(`/sys/module/bos/refcnt` 0) 다른 run의 wrapper가 없다(`pgrep -af 'lean _loop'`, host).
- `/home/bos/repo/aviron-transformers`가 `develop`의 기대 commit에 있다. run은 이 checkout에서 시작한다.
- 디스크 여유(run 하나에 weight cache와 e2 사본으로 수십 GB), `plugstatus`가 on.

시작 직후:

- 운영자 HF 기준값을 작업 폴더 `refs/operator/`에 넣는다: 긴 프롬프트(`scripts/hf_long_ref.py`), 판정 세트(`scripts/hf_judge_ref.py`: 텍스트 36개, 이미지 28개). 5090_2에서 만든다. 보드 PC RAM(30 GiB)에 HF weight가 안 들어가는 모델은 반드시 이렇게 준다.

새 op: 에이전트가 run 첫머리에 "새 메커니즘이고 맞는 op이 없다"고 판정하면 명세를 쓰고 세션을 끝낸다. wrapper가 kernel bring-up run을 띄워(`--kernel-hours`, 기본 6) op을 run 전용 e2에 합치고 에이전트를 재개한다. 이미 있는 op을 주려면 `--e2-add '<git 위치>#<branch>'`를 쓴다. 공용 e2는 건드리지 않는다.

## run이 도는 동안

- **실행 환경과 gate를 바꾸지 않는다.** myA0 `/home/bos/repo` 아래 checkout(특히 `aviron-transformers`), host clone의 `criteria.json`·`scripts/check_goal.py`를 run 중에 바꾸면 gate가 "환경이 바뀌었다"로 실패한다(11-30 실제로 겪음). 그 밖의 plugin 파일과 설치본은 바꿔도 된다(run은 시작 때 복사한 사본을 쓴다).
- **장치 명령이 도는 중에는 러너를 죽이지 않는다.** 멈출 때는 `lean stop <run 폴더>`를 쓴다. 이미 도는 장치 명령은 끝까지 간다.
- 상태는 `lean status <run 폴더>`와 작업 폴더 `NOTES.md`로 본다. 사용자가 물을 때 보고, 스스로 반복해서 묻지 않는다. 시각은 `date`로 확인해 적는다(에이전트 노트의 시각은 추정이다).
- 기술적인 다음 단계는 스스로 정해 진행하고 보고한다. 단 push, 데이터 삭제, 공용 branch 변경은 사용자 확인을 받는다.
- 장치 hang은 wrapper가 묻지 않고 복구한다(플러그 off → on → 재부팅 → 같은 run 재개). 수동 복구는 [references/power.md](references/power.md).

## run이 끝나면

1. `lean status`, gate log(`gate/<n>.log`), 작업 폴더 `REPORT.md`로 결과를 확인해 보고한다. `STOPPED`는 사유를 그대로 전한다.
2. **벤치마크는 운영자가 따로 잰다**(plugin `aviron-model-benchmark`의 `bin/bench ref|device|report`): MMLU, 이미지 모델은 MMMU, 긴 답은 MMLU-Pro. Start·기본·빠른 설정을 재고 Start와 답이 바뀐 문항 수를 본다. 벤치마크는 후보 선정에 쓰지 않는다.
3. run이 고친 공용 코드(`SHARED_CHANGES.md`, aviron-transformers의 `modules/` 등)는 `develop`과 대조해 사용자에게 보고한다. `develop`에는 사용자를 거쳐 올린다.
4. sungmin `aviron-skills/장기검토/lean/문제정리.md`를 고친다(세션이 바뀔 때마다). 결과 표는 `aviron-skills/rounds/001/측정/`에 둔다.

## plugin을 바꿀 때

run에서 본 문제로 aviron-skills를 고치기 전에 확인한다.

- **근거:** 몇 run에서 몇 건이었나. 측정으로 확인한 것과 추정을 나눈다.
- **결함 종류:** 지침의 빈칸인가, 같은 지침에서 에이전트가 한 번 한 실수인가. 실수 한 건이면 고치지 않는다.
- **수정 성격:** 원인을 고친다. 사고 하나에 규칙·기록 필드·검사 하나씩 붙이지 않는다. 지우는 쪽이 더하는 쪽보다 낫다.
- **gate에 넣는 조건:** 에이전트가 적은 기록이 아니라 장치에서 다시 돌려 판정할 수 있는 것만.
- **한 모델에 맞춘 숫자**(후보 선정 기준선 등)는 그렇다고 적어 두고, 다른 모델의 측정으로만 바꾼다.

commit 메시지는 영어로 `aviron-model-bringup <version>: …` 형식을 쓴다. skills 수정과 시험은 host clone에서 한다(`tests/test_lean.sh`, `tests/test_job.sh`, pytest). push는 사용자 확인 뒤에 한다.

## 작업별 문서

| 작업 | 읽을 문서 |
|---|---|
| run 명령, 옵션, wrapper 동작 | aviron-skills `README.md`, plugin skill `aviron-model-bringup:bringup` |
| 에이전트가 따르는 지침(일곱 목표, 후보 선정, op) | aviron-skills `plugins/aviron-model-bringup/skills/model/` |
| 새 device op 하나만 만들기 | plugin skill `aviron-kernel-bringup:kernel-run` |
| 벤치마크 | plugin skill `aviron-model-benchmark:benchmark` |
| 보드 전원: 스마트 플러그 명령, myA0 수동 복구, sudo 설정 | [references/power.md](references/power.md) |
