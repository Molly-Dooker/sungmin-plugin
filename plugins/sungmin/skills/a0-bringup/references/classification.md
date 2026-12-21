# 이미지 분류 실행과 최적화

이미지마다 클래스 점수 벡터 하나를 내는 모델에 적용한다. 실행과 재개, 최적화, 보관은 [공통 운영 절차](../SKILL.md)를 따른다.

## 준비와 시작

- 패킷의 `classify_policy.json`에서 HF revision, 가중치와 전처리 파일 해시, 클래스 수, 입력 순서, 배치와 HF 일치 개수 하한을 확인한다. 새 모델은 prep에서 주 배치와 B1의 FP32 안정성 및 BF16 오차를 측정해 하한을 정한다.
- 장비 서버에 고정 revision의 HF 파일 세 개를 캐시한다. 기준값 생성 서버에서 전체 `classify.npz`의 SHA-256을 패킷의 `sha256`과 대조한다. 원본 이미지와 배열은 Git에 넣지 않는다.
- 호스트 clone에서 패킷과 사용자 설정으로 미리 확인한 뒤 실제 실행에서는 `--dry-run`을 뺀다. 소스 제한과 커널 예산은 공통 옵션을 쓴다.

```bash
plugins/aviron-model-bringup/bin/lean bringup --hf-model "$MODEL" --runner "$RUNNER" \
  --max-batch "$BATCH" --budget-hours "$HOURS" \
  --classify-policy "$PACKET/classify_policy.json" --dry-run
```

## 장비 서버의 기준 파일

1. 실행기는 정책을 `plugin/classify_policy.json`으로 복사한다. 공통 절차로 `MODEL.md`를 배치한 뒤, 기준값 생성 서버에서 실행기가 출력한 장비 작업 폴더의 `refs/operator/classify.npz`로 전체 파일을 직접 전송한다. 실행기 호스트에 평가셋을 보관할 필요가 없다.
2. 장비 작업 폴더의 run 환경에서 `python3 plugin/scripts/classify_policy.py verify`를 실행하고 출력과 호스트 `run.json`의 `classify_policy`를 대조한다. 해시가 다르면 원본과 경로를 확인한다. 분리된 기준값을 사용한 이전 run은 보존하고 새 run을 시작한다.
3. 장비에서 전체 HF logits을 읽을 수 있다. 후보 선정은 probe 행만 사용하고 나머지는 최종 검증에만 쓴다. 입력 ID나 정답 조회, 배치 직렬화, 이전 출력 재사용, CPU 모델 대체가 없는지 검토한다.

## 결과 확인

- 장비에서 주 배치와 B1 각각 HF 최상위 일치와 상위 5개 포함을 계산한다. 에이전트가 작성한 명령을 공통 Gate가 재실행한다. 라벨 기반 벤치마크는 별도로 기록한다.
- `perf`는 동기식 logits 전달까지 유효 이미지 수와 세 구간의 중앙 시간으로 FPS를 확인한다. `optimize`는 같은 작업 폴더에서 `optimize-base`와 최종 Default를 세 쌍 교차 측정한다. 배치별 속도비와 이미지별 변화, 같은 리비전의 Fast 비교를 구분한다.
- 측정 형식은 aviron-model-bringup의 `skills/model/references/validation/logits.md`, 정밀도와 Fast 증거는 같은 references 아래 `perf.md`와 `fast.md`를 따른다.
