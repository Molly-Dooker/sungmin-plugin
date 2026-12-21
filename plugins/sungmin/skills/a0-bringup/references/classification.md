# 이미지 분류 실행과 최적화

## 준비

1. 새 모델은 prep으로 HF revision, 전처리, 클래스 순서, 이미지 순서와 해시를 고정한다. 같은 FP32 기준으로 주 배치와 B1의 FP32 안정성 및 BF16 오차를 측정한다. 모델마다 근거가 있는 일치 개수 하한을 정한다. 라벨 기반 구형 패킷은 새로 준비한다.
2. 패킷의 MODEL.md, classify_policy.json과 myA0의 HF 캐시(고정 revision의 세 파일)를 대조한다. 전체 참조 묶음은 호스트 `~/lean_runs/_classify_refs/<SHA256 앞 12자>.npz`에 두고 해시를 패킷과 대조한다(호스트에 NumPy 필요). 실행기는 장치에 pixels, ids와 probe의 logits만 보내고, 나머지 행은 Gate가 호스트에서 채점한다. 원본 이미지와 참조 배열은 Git에 넣지 않는다.
3. 개발 입력으로만 후보를 고른다. 고정 검증 입력에서는 물리 배치와 B1 각각 HF 최상위 일치와 상위 5개 포함을 확인한다. 데이터셋 정답률과 별도 벤치마크는 판정에서 제외한다. 배치 직렬화, 이전 호출 출력 재사용, CPU 분류기 대체를 확인한다.

## 실행

러너와 예산은 사용자 설정을 따른다. 다음은 search를 선택한 경우의 사전 확인이다. 변수는 해당 모델의 값으로 설정한다.

```bash
lean bringup --hf-model "$MODEL" --runner "$RUNNER" --max-batch "$BATCH" \
  --budget-hours "$HOURS" --classify-policy "$PACKET/classify_policy.json" \
  --precision-policy search --dry-run
```

시작 시 정밀도 생략은 fixed다. search에서는 평가기가 B1 지연용 후보(Fast)를 probe에서 하나까지 골라 호스트 채점으로 판정한다(별도 옵션 없음). 실행 전 target, 커널 한도와 소스 제한을 확인하고 실제 실행에서는 `--dry-run`을 뺀다. clean-room이면 승인된 제외 목록을 함께 전달한다.

## 다음 차수

- 보관 검증 후 새 차수의 `lean optimize`가 깨끗한 scratch HEAD를 `plugin/classify_base`에 고정했는지 확인한다. 이전 태그를 보존한다. 기존 모델의 실제 Default를 새 탐색의 첫 후보로 두고 Fast 선택도 다시 확인한다.
- search에서는 가중치·활성 저장 형식과 연산 정밀도·누산 방식을 분리해 대조한다. 일부 전용 연산이 맞지 않으면 지원되는 경계 연산으로 대체해 연결된 구간을 시험한다. 샤드 배치, 분기 수명, 실제 실행 경로와 최대 메모리 사용을 확인한다. hang 설정은 반복하지 않는다.
- 최종 후보를 고정하기 전에 바뀐 생산자에서 과거 기각 근거를 확인한다. 최종 Gate의 동기식 호스트 전달 FPS, 같은 차수의 Default 전후 교차 측정 비율, 같은 리비전의 Default와 Fast 비교를 구분한다. 장치 상주 시간과 스트리밍 처리량도 별도로 기록한다. Fast 미채택과 Gate 실패를 구분한다.
- 판정과 실행 명령은 aviron-skills의 `plugins/aviron-model-bringup/skills/model/references/validation/logits.md`를 따른다. 구간별 수단 선택은 같은 폴더의 `regions.md`와 `execution.md`다.
