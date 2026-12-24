# aviron-transformers 모델 통합과 예제 작성

사용자가 공용 저장소 반영을 요청하면 적용한다. 형식 기준은 aviron-transformers의 `examples/alpamayo2_edge/README.md`와 `demo/`다. 기존 모델의 Python 패키지 이름은 유지한다.

## 경로

정식 A0 예제의 `examples/<model>/` 바로 아래에는 **`README.md`와 `demo/`만** 둔다. 기존 경로용 심볼릭 링크, `__init__.py`, 환경 설정 파일, 벤치마크, 메타데이터 폴더를 최상위에 남기지 않는다. 환경 설정은 `demo/env.sh`에 두고, 서빙에 필요한 `vllm_bundle/`은 모델 소스 패키지로 옮겨 wheel에 포함한다. 이전 경로를 사용하는 명령, 문서, import와 테스트를 함께 고친다. 커밋 전 실제 디렉터리와 Git에 기록한 항목을 모두 확인한다.

`<model>`은 소문자와 밑줄로 된 패키지 이름이다. HF ID는 README 제목과 다운로드 명령에 그대로 쓴다.

| 저장소 기준 경로 | 내용 |
| --- | --- |
| `src/tt_transformers/models/<model>/` | 모델, 설정, 가중치 변환, 실행 파이프라인, 모델 전용 커널 |
| `examples/<model>/README.md` | 사용자가 처음 여는 영문 실행 안내 |
| `examples/<model>/demo/` | A0 진입점 `a0.sh`, 관측 재생, 서버나 시뮬레이터 클라이언트 등 필요한 실행 파일 |
| `qualification/tools/<model>/` | 기준 입력 생성, 프로파일링, 탐색과 판정 도구 |
| `tests/hardware/models/<model>/`, `tests/host/` | 실제 장치 검사와 장치 없이 확인하는 계약 |
| `kernels/ops/<op>/`, `kernels/patches/<change>/` | e2에 추가할 연산과 기존 연산 변경 |

재검증 대기 모델은 `examples/staging/<model>/`에서 상태와 남은 조건을 밝힌다. Python 패키지는 같은 자리에 둔다. A0 예제에는 구형 TT `support.json`을 새로 만들지 않는다. 기존 파일을 옮기거나 없앨 때는 읽는 도구와 테스트를 찾아 검증 범위를 유지한다. 실험 로그, 로컬 경로, 계정 정보, 가중치와 평가 입력 원본은 예제에 넣지 않는다.

## README 순서

1. `# <HF ID> on one BOS N1 A0` 다음 줄에 `Updated YYYY-MM-DD`를 쓴다. 기본 실행 방식, 입력과 출력, 장치·호스트·시뮬레이터 역할을 짧게 설명한다.
2. `## Runtime and model code`에서 공통 빌드 안내와 e2 기준 커밋, 모델과 demo 폴더를 연결한다. 주요 파일을 `Source | Responsibility` 표에 상대 링크로 정리한다.
3. `## Device kernels`에서 `Operation | Role` 표로 커널과 패치를 연결한다. 전용 빌드에 필요한 `python kernels/apply.py "$E2" ...`를 등록 순서대로 한 줄로 쓴다. 이미 적용 표시가 있는 빌드의 재사용 조건도 밝힌다.
4. `## Before setup`에서 필요한 장비, 권한, 입력 형상, 시뮬레이터와 도구 버전을 안내한다. `## Setup`에서 저장소 루트 기준 환경 변수와 `export HF_MODEL=...`, 전체 40자리 revision을 고정한 `hf download "$HF_MODEL" --revision ...` 명령을 제공한다. 여러 장비를 쓰면 명령마다 실행 위치를 구분한다.
5. `## Run the demo`에서 준비한 입력으로 바로 실행할 명령을 먼저 쓴다. 서버형은 시작, 클라이언트 실행, 정상 종료를 순서대로 적는다. 오프라인 모델은 재생 입력과 출력 확인 방법을 쓴다.
6. `## Manual build and optional qualification`에서 기본값과 이전 경로 전환법, 가중치와 입력 고정 방법, 정확도·재생 검사를 안내한다. `## Reading timings`에서 측정 구간과 단위, 표본 수, 워밍업과 제외 범위, 실제·합성 입력을 표시한다. 폐루프 성공률, 오프라인 출력 일치, 장치 시간, 요청 전체 시간을 구분한다. 모델에 없는 기능이나 수행하지 않은 검증은 지원한다고 쓰지 않는다.

## 반영 전 확인

- 실험 스크립트의 임시 import, monkey patch, 별도 런타임 의존성을 찾는다. 사용자 명령에서 선택된 설정이 워밍업과 trace 캡처 전에 적용되는지 확인한다. 정확도나 안정성을 확인하지 못한 경로는 명시적 옵션으로 둔다.
- `examples/README.md`, `docs/a0-models.md`, `tests/hardware/test_a0_models.py`, `kernels/a0-models.txt`를 대조한다. 패키지에 포함할 헤더·데이터는 `pyproject.toml`과 `qualification/tools/check_a0_install.py`에 등록하고 설치한 wheel에서 확인한다.
- 공용 모듈 `src/tt_transformers/ops/decode_span/`의 `span.py`와 `kernels/`는 aviron-skills `plugins/aviron-model-optimize/skills/optimize/decode_span/`의 사본이다. 한쪽을 고치면 다른 쪽도 맞추고 해시로 확인한다. run이 모델 패키지 안에 둔 사본은 통합할 때 이 공용 모듈로 바꾸고 출력을 다시 대조한다.
- 새 작업 사본에서 패치를 적용하고 문서 링크, 실행 파일과 옵션, 호스트 테스트를 확인한다. 실제 장치는 [운영 지침](../SKILL.md)에 따라 한 번에 한 작업만 실행한다. 고정 입력에서 변경 전후, 입력 교체와 복귀, eager와 trace를 비교한다.
- 반영한 저장소와 브랜치, 커밋, 푸시 여부, 장치와 런타임, 검증 범위 및 미확인 사항을 보고한다. 상세 실험과 복구 이력은 sungmin 저장소의 `aviron-skills/results/<모델>/`에 남긴다.
