# myA0 보드와 PC 전원 복구

host의 `~/.bashrc`에 있는 함수는 Home Assistant를 통해 서로 다른 스마트 플러그를 제어한다. **myA0 전용**이다. 다른 서버에서 장애가 나면 사용자에게 알린다.

| 대상 | 상태 조회 | 전원 끄기 | 전원 켜기 | 사용 범위 |
|---|---|---|---|---|
| A0 보드 | `plugstatus` | `plugoff` | `plugon` | 장치 hang 복구. PC는 SSH로 재부팅한다. |
| myA0 PC 본체 | `pc_plugstatus` | `pc_plugoff` | `pc_plugon` | SSH 불통 시 최후 수단. 수동 전용(12-25에 두 번 수행). |

- host의 대화형 Bash에서 실행한다. 예를 들어 `bash -ic 'plugstatus'`는 보드, `bash -ic 'pc_plugstatus'`는 PC의 전원 공급 상태를 조회한다. `on`만으로 OS 부팅이나 장치 인식을 판정할 수 없다.
- 여섯 함수는 `_plug`를 사용한다. HA 주소·entity·터널 대상은 `type _plug`(대화형 shell에서)로 확인한다. 이 문서에 옮겨 적지 않는다.
- 인증 token은 `~/.config/home-assistant/token`에서 읽는다. token 내용은 출력하거나 기록하지 않는다.
- HA API(`127.0.0.1:18123`)가 응답하지 않으면 `_plug`가 ssh local forward를 background로 자동으로 연다. 실패하면 rc 1이다.
- 실패(curl·ssh 오류)는 rc가 0이 아니다. rc를 확인하고, 상태 변경 뒤에는 대상에 맞는 상태 함수로 실제 상태를 다시 본다.

## 보드 hang 복구

**보드 hang이 확인된 경우에만** 아래 절차를 별도 확인 없이 수행한다. 보드 hang 복구 횟수에는 제한이 없다. PC 강제 전원 차단은 이 권한에 포함되지 않는다.

### 언제

기준 구현은 aviron-skills의 `plugins/aviron-model-bringup/bin/lean`과 `plugins/aviron-kernel-bringup/scripts/board_recover.sh`다. lean run에서는 wrapper(`bin/lean`)가 이 절차를 스스로 한다. 장치 명령이 hang하면 job 도구가 작업 폴더에 `state/HANG`을 쓰고, wrapper가 플러그를 껐다 켜고 myA0를 재부팅한 뒤 같은 run의 에이전트를 재개한다(`lean status`의 power cycles, run 폴더 `recoveries/`). 아래 수동 절차는 wrapper가 돌고 있지 않을 때(run이 `STOPPED`, 벤치마크나 수동 측정 중)나 wrapper의 복구가 실패했을 때만 쓴다.

hang으로 보는 경우:

- `/dev/bos/0`이나 PCI `01:00.0`이 사라짐(PCIe 이탈).
- 장치 명령이 timeout을 넘김(job rc 126, 작업 폴더 `state/HANG`).
- 장치를 연 process가 끝나지 않아 장치를 놓지 않음.

하지 않는 경우:

- wrapper가 복구 중임(`lean status`의 phase `power-cycle`). 겹쳐서 재부팅하면 보드가 PCIe에서 빠진다(11-30에 겪음).
- 다른 run이나 다른 사람의 장치 작업이 myA0에서 돌고 있음. 전원을 끊지 않고 사용자에게 알린다.
- SSH가 응답하지 않음. 보드 전원 조작을 중단하고 아래 “PC 전원 복구”를 따른다.

FLR, PCI remove/rescan, `tt-smi` reset은 이 절차로도 하지 않는다. hang 장치를 다시 열지 않는다.

### 전 확인(myA0)

run의 wrapper가 살아 있으면 먼저 멈춘다(`lean stop <run 폴더>`; 복구 중인 wrapper와 겹치지 않게). hang한 명령이 끝나기를 기다리지 않는다. 중지 요청만으로 종료를 단정하지 않는다. lean과 kb 모두 복구나 장치 작업을 진행하지 않는지 확인하고 현재 상태를 기록한다.

```bash
ssh myA0 'date "+%F %T"; cat /proc/sys/kernel/random/boot_id; uptime -s; fuser -v /dev/bos/0; cat /sys/module/bos/refcnt; lspci -nn -s 01:00.0; ls -l /dev/bos/0; cat <작업 폴더>/state/HANG'
```

재부팅 전 boot ID를 보관한다. refcnt가 양수라는 사실만으로 hang을 판정하지 않는다.

### 순서(host)

보드 off → 5초 → on → 5초 → myA0 재부팅이다. 보드를 켠 직후 바로 재부팅하면 부팅 뒤 보드가 bus에 없었다(11-25 실증). 그래서 켠 뒤 5초를 둔다.

```bash
date '+%F %T'
bash -ic 'wait_board_power(){ for i in 1 2 3 4 5; do [ "$(plugstatus)" = $1 ] && return; sleep 2; done; return 1; }; [ "$(plugstatus)" = on ] || exit 5; plugoff || exit 1; wait_board_power off || exit 2; sleep 5; plugon || exit 3; wait_board_power on || exit 4; sleep 5' 2>/dev/null; echo rc=$?
```

`wait_board_power`는 상태를 2초 간격으로 최대 5번 본다. 플러그 상태가 명령 뒤 몇 초 늦게 바뀔 수 있다(11-24 17:08: `plugoff` 직후 `on`, 몇 초 뒤 `off`).

| rc | 뜻 | 할 일 |
|---|---|---|
| 0 | off → 5초 → on 확인 → 5초 | 재부팅으로 간다 |
| 1·2 | 끄기 실패, 또는 off가 확인되지 않음 | 상태를 재조회한다. off면 3·4처럼 켜고, 불명이면 중단한다. on이면 위 명령을 한 번 더 한다. 또 1·2면 재부팅하지 않고 사용자에게 알린다(플러그·HA 문제) |
| 5 | 시작 시 on 확인 실패 | 조작하지 않고 상태와 원인을 확인한다. |
| 3·4 | 꺼진 뒤 켜기 실패 | `plugon`을 다시 하고 `plugstatus`가 `on`이면 5초 뒤 재부팅한다. 켜지지 않으면 사용자에게 알린다(보드가 꺼진 채로 남음) |

```bash
ssh myA0 sudo -n /usr/sbin/reboot; echo rc=$?
```

- 연결이 끊기면서 rc 255가 나와도 정상이다. 재부팅됐는지는 아래 boot ID로 본다.
- `sudo: a password is required`(rc 1)이면 아래 "sudo 설정"이 안 된 것이다. 비밀번호를 묻거나 다른 방법으로 넣지 않는다. 사용자에게 알린다(보드는 켜져 있으나 PCIe 재인식 전이므로 장치를 열지 않는다).

### 뒤 확인

최대 15분 동안 10초 간격으로 `ssh -o BatchMode=yes -o ConnectTimeout=5 myA0 'cat /proc/sys/kernel/random/boot_id'`를 실행한다. 이전과 다른 비어 있지 않은 ID가 확인되면 드라이버가 올라오도록 10초 기다린다. 이전 ID를 얻지 못했다면 `uptime -s`와 조작 시각을 대조한다.

```bash
ssh myA0 'uptime -s; lspci -nn -s 01:00.0; ls -l /dev/bos/0; lsmod | grep -w bos; cat /sys/module/bos/refcnt; pgrep -af "[r]un_bringup|[g]raph_controller" || true'
```

PCI `01:00.0`에 `16c3:abcd`, 문자 장치 `/dev/bos/0`, 모듈 `bos`, refcnt 0, 다른 bring-up 프로세스 없음을 모두 확인한다. 부팅 또는 검사 실패 시 장치를 열거나 run을 재개하지 않는다. 실패 항목을 보고하고 원인을 확인한다. SSH 불통이나 장치 점유만으로 전원을 반복 차단하지 않는다.

### 재개

wrapper가 복구했으면 할 일이 없다. 수동으로 복구했으면:

- 작업 폴더의 `state/HANG`을 `state/recoveries/`로 옮긴다. 남아 있으면 다음 `lean resume`가 전원을 한 번 더 끊는다.
- run이 `STOPPED`면 `lean resume <run 폴더> --runner <러너> [--budget-hours <h>]`로 같은 run을 잇는다.

hang을 일으킨 명령은 원인을 검토하고 수정한 뒤 다시 실행한다. 몇 번째인지와 hang한 명령을 보고에 적는다.

### 기록

시각, 명령별 rc, 플러그 전후 상태, `uptime -s` 전후, 뒤 확인 결과, 몇 번째 복구인지를 sungmin `aviron-skills/results/<모델>/`의 그 run 문서(운영 기록)에 적고 사용자에게 보고한다. wrapper가 한 복구는 run 폴더 `events.log`와 `recoveries/`에 남는다.

## PC 전원 복구

**최후 수단이다. 실제로 수행한 것은 두 번(12-25, 둘 다 ping과 ARP 응답이 없던 PC 정지)이다.** 두 번째는 새로 쓴 커널의 프로그램이 끝나지 않아 장치 timeout이 난 직후였다. PC 전원 차단은 모든 프로세스를 즉시 종료하고 저장하지 않은 데이터 손실과 파일시스템 손상을 일으킬 수 있다. lean·kb의 자동 복구나 정기 시험에 넣지 않는다.

1. host에서 `timeout 15s ssh -o BatchMode=yes -o ConnectTimeout=5 myA0 'uptime; cat /proc/sys/kernel/random/boot_id'`를 간격을 두고 재시도한다. 인증·호스트 키 오류, 로컬 네트워크·SSH 설정 문제, 정상 부팅 중인 경우를 먼저 배제한다. 앞서 재부팅했다면 위의 15분 대기를 마친다. 콘솔 등으로 정상 재부팅이 가능하면 그 방법을 우선한다.
2. SSH 명령이 계속 응답하지 않고 정상 종료·재부팅 수단이 없을 때만 검토한다. host에서 wrapper 상태와 마지막 로그를 확인한다. 복구가 진행 중이거나 다른 작업이 확인되면 중단한다. 확인할 수 없는 작업과 손실 위험을 알리고 이번 PC 강제 차단에 대한 사용자 승인을 받는다.
3. `bash -ic 'pc_plugstatus'`와 `bash -ic 'plugstatus'`를 각각 확인한다. 조회 실패나 상태 불명이면 중단한다. 보드는 부팅 전에 on이 확인돼야 한다. 보드가 꺼져 있으면 원인을 먼저 확인한다. PC가 이미 off라면 차단 단계를 건너뛰고 의도된 종료인지 확인한다.
4. 승인된 대상이 myA0 PC이고 PC가 on일 때만 host에서 `bash -ic 'pc_plugoff'`를 한 번 실행한다. `bash -ic 'pc_plugstatus'`로 off를 확인한다. 상태 전환은 2초 간격으로 최대 5회 조회한다. off가 확인되지 않으면 재차 차단하지 말고 실제 상태와 오류를 보고한다.
5. PC가 off로 확인되면 5초 이상 기다린 뒤 `bash -ic 'pc_plugon'`을 실행하고 같은 방식으로 `pc_plugstatus`가 on인지 확인한다. 각 명령의 종료 코드와 상태를 기록한다. `pc_plugon`의 rc 0은 켜졌다는 뜻이 아니다. 12-25에는 rc 0인데 플러그가 off로 남았고, 약 90초 뒤 두 번째 `pc_plugon`에서 켜졌다. 같은 날 두 번째 복구에서는 첫 `pc_plugon`에 켜졌다. 조회에서 off가 이어지면 90초 기다린 뒤 한 번 더 켜고, 그래도 off이면 사용자에게 알린다.
6. 위 “뒤 확인”을 수행한다. 전원 공급이 돌아와도 BIOS 설정에 따라 PC가 스스로 켜지지 않을 수 있다. SSH가 돌아오지 않으면 전원을 반복 조작하지 않고 현장 확인을 요청한다. 부팅 뒤 보드가 PCI에 보이지 않으면(12-25의 두 번 모두 그랬다) 위 보드 hang 복구 절차(보드 플러그 off/on, `sudo reboot`)를 한 번 수행한 뒤 다시 확인한다. 부팅과 장치 검사를 통과한 뒤 작업 파일과 로그의 무결성을 확인하고 원래 진행 중이던 작업만 재개한다. PC 차단 사유와 승인, 전후 상태, 부팅 및 검사 결과를 기록한다.

## sudo 설정(myA0, 사용자가 한 번)

재부팅 명령은 비밀번호 없이 `reboot` 하나만 허용하는 sudoers 규칙으로 돌린다. 에이전트는 sudo 비밀번호를 받거나 저장하지 않는다(파일·환경변수·명령줄·log 모두). myA0에는 `/etc/sudoers.d/a0-reboot`로 설정돼 있다(11-24 확인: `sudo -n -l /usr/sbin/reboot` → `/usr/sbin/reboot`, rc 0).

다시 설정해야 하면 사용자가 host에서 한 번 실행한다(비밀번호는 사용자가 직접 입력한다).

```bash
ssh -t myA0 'echo "bos ALL=(root) NOPASSWD: /usr/sbin/reboot" | sudo tee /etc/sudoers.d/a0-reboot >/dev/null && sudo chmod 440 /etc/sudoers.d/a0-reboot && sudo visudo -cf /etc/sudoers.d/a0-reboot'
```

확인(재부팅하지 않음): `ssh myA0 sudo -n -l /usr/sbin/reboot`가 `/usr/sbin/reboot`를 출력하면 된다.
