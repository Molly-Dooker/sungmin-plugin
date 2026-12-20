# 이미지 분류 실행과 최적화

## 준비

1. 새 모델은 prep으로 HF revision, 전처리, 클래스 순서, 이미지 순서와 해시를 고정한다. 같은 FP32 기준으로 주 배치와 B1의 FP32 안정성 및 BF16 오차를 측정한다. 모델마다 근거가 있는 일치 개수 하한을 정한다. 라벨 기반 구형 패킷은 새로 준비한다.
2. 패킷의 MODEL.md, cv_policy.json과 원격 HF 캐시를 대조한다. 장치의 `<ws-root>/cv_refs/<SHA256 앞 12자>.npz`에 둔 파일의 전체 해시를 검사한다. ids, pixels, HF FP32 logits만 사용한다. 원본 이미지와 참조 배열은 Git에 넣지 않는다.
3. 개발 입력으로만 후보를 고른다. 고정 검증 입력에서는 물리 배치와 B1 각각 HF 최상위 일치와 상위 5개 포함을 확인한다. 데이터셋 정답률과 별도 벤치마크는 판정에서 제외한다. 배치 직렬화, 이전 호출 출력 재사용, CPU 분류기 대체를 확인한다.

## 실행

러너와 예산은 사용자 설정을 따른다. 다음은 search와 Fast를 선택한 경우의 사전 확인이다. 변수는 해당 모델의 값으로 설정한다.

```bash
lean bringup --hf-model "$MODEL" --runner "$RUNNER" --max-batch "$BATCH" \
  --budget-hours "$HOURS" --cv-policy "$PACKET/cv_policy.json" \
  --precision-policy search --cv-fast --dry-run
```

시작 시 정밀도 생략은 fixed다. Fast는 search에서만 허용하며 최적화에서 상속한다. 실행 전 target, Fast, 커널 한도와 소스 제한을 확인하고 실제 실행에서는 `--dry-run`을 뺀다. clean-room이면 승인된 제외 목록을 함께 전달한다.

## 다음 차수

- 보관 검증 후 새 차수의 `lean optimize`가 깨끗한 scratch HEAD를 `plugin/cv_base`에 고정했는지 확인한다. 이전 태그를 보존한다. 기존 모델의 실제 Default를 새 탐색의 첫 후보로 두고 Fast 선택도 다시 확인한다.
- search에서는 가중치·활성 저장 형식과 연산 정밀도·누산 방식을 분리해 대조한다. 일부 전용 연산이 맞지 않으면 지원되는 경계 연산으로 대체해 연결된 구간을 시험한다. 샤드 배치, 분기 수명, 실제 실행 경로와 최대 메모리 사용을 확인한다. hang 설정은 반복하지 않는다.
- 최종 후보를 고정하기 전에 바뀐 생산자에서 과거 기각 근거를 확인한다. 최종 Gate의 동기식 호스트 전달 FPS, 같은 차수의 Default 전후 교차 측정 비율, 같은 리비전의 Default와 Fast 비교를 구분한다. 장치 상주 시간과 스트리밍 처리량도 별도로 기록한다. Fast 미채택과 Gate 실패를 구분한다.
- 판정과 실행 명령은 aviron-skills의 `plugins/aviron-model-bringup/skills/model/references/cv.md`와 `plugins/aviron-model-optimize/skills/optimize/cv.md`를 따른다.
