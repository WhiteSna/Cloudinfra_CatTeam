# WireGuard VPN 구축 및 장애 복구 가이드

## 1. 작업 개요

- 작업일: 2026-12-02
- 담당: A (유성우)
- 목적: VMware 관리 서버와 AWS Private Network 연결
- 방식: WireGuard 기반 Split Tunnel VPN

## 2. 아키텍처

```mermaid
flowchart TD
    A["VMware url-mgmt<br/>WireGuard Client<br/>10.100.0.2"]
    B["AWS Bastion-a<br/>WireGuard Server<br/>10.100.0.1"]
    C["IP Forwarding<br/>iptables ACL / MASQUERADE"]
    D["DB-a<br/>10.0.100.160"]
    E["DB-c<br/>10.0.101.62"]
    F["Monitoring-c<br/>10.0.11.39"]

    A -->|UDP 51820| B
    B --> C
    C -->|TCP 22| D
    C -->|TCP 22| E
    C -->|TCP 22| F
```

## 3. 네트워크 구성

| 항목 | 설정 |
|---|---|
| AWS VPC | 10.0.0.0/16 |
| VPN Network | 10.100.0.0/24 |
| VPN Server | 10.100.0.1/24 |
| VPN Client | 10.100.0.2/24 |
| Bastion Private IP | 10.0.0.27 |
| Bastion Interface | ens5 |
| VPN Interface | wg0 |
| VPN Port | UDP 51820 |
| PersistentKeepalive | 25 seconds |

기존 VMware IPv4 라우팅 테이블을 확인하여
AWS VPC 및 VPN 주소 대역과의 충돌 여부를 검토하였다.

Private IP와 네트워크 인터페이스 이름은
환경에 따라 변경될 수 있으므로 재구축 시 확인한다.

## 4. WireGuard 설치

### AWS Bastion (Ubuntu)

```bash
sudo apt-get update
sudo apt-get install -y wireguard-tools

wg --version
sudo modprobe wireguard
lsmod | grep wireguard

sudo ufw status
sudo iptables -S FORWARD
sudo iptables -t nat -S POSTROUTING
```

### VMware 관리 서버 (Rocky Linux)

기존에 설치한 WireGuard 클라이언트와 키를 재사용하였다.

```bash
wg --version
ip -br addr
ip -4 route show table all
```

Rocky Linux에서는 커널 버전에 적합한
WireGuard 모듈 설치 여부를 확인해야 한다.

## 5. Key Pair 관리

### 서버 키 생성

```bash
sudo install -d -m 700 /etc/wireguard

sudo sh -c '
umask 077
cd /etc/wireguard

if [ ! -e server_private.key ]; then
    wg genkey > server_private.key
fi

wg pubkey < server_private.key > server_public.key
'
```

### 클라이언트 키 검증

```bash
wg pubkey < ~/.wireguard/client_private.key \
  | cmp -s - ~/.wireguard/client_public.key \
  && echo "Key Pair OK"
```

### 보안 원칙

- 서버와 클라이언트는 각각 별도 Key Pair 사용
- 개인키는 생성한 장비 내부에서만 보관
- 공개키만 상대 Peer에 등록
- 개인키 및 wg0.conf 권한은 600
- 키 저장 디렉터리 권한은 700
- SSH Key Pair와 WireGuard Key Pair는 별개
- 팀원별 독립적인 Peer와 SSH Key 사용 예정

## 6. WireGuard 서버 설정

경로: /etc/wireguard/wg0.conf

아래는 실제 검증한 구성의 템플릿이다.
키 자리 표시자는 각 환경의 키로 로컬에서 치환한다.
실제 개인키가 포함된 설정 파일은 Git에 저장하지 않는다.

```ini
[Interface]
Address = 10.100.0.1/24
ListenPort = 51820
PrivateKey = <SERVER_PRIVATE_KEY>

PreUp = iptables -N CT-WG-IN
PreUp = iptables -N CT-WG-FWD
PreUp = iptables -A CT-WG-IN -s 10.100.0.2/32 -d 10.100.0.1/32 -p icmp --icmp-type echo-request -j ACCEPT
PreUp = iptables -A CT-WG-IN -s 10.100.0.2/32 -d 10.100.0.1/32 -p tcp --dport 22 -j ACCEPT
PreUp = iptables -A CT-WG-IN -j DROP
PreUp = iptables -A CT-WG-FWD -i ens5 -o %i -d 10.100.0.2/32 -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
PreUp = for dst in 10.0.100.160 10.0.101.62 10.0.11.39; do iptables -A CT-WG-FWD -i %i -o ens5 -s 10.100.0.2/32 -d $dst/32 -p tcp --dport 22 -j ACCEPT; done
PreUp = iptables -A CT-WG-FWD -j DROP
PreUp = iptables -I INPUT 1 -i %i -j CT-WG-IN
PreUp = iptables -I FORWARD 1 -i %i -j CT-WG-FWD
PreUp = iptables -I FORWARD 1 -o %i -j CT-WG-FWD

PostUp = iptables -t nat -A POSTROUTING -s 10.100.0.2/32 -d 10.0.0.0/16 -o ens5 -j MASQUERADE

PostDown = iptables -t nat -D POSTROUTING -s 10.100.0.2/32 -d 10.0.0.0/16 -o ens5 -j MASQUERADE
PostDown = iptables -D INPUT -i %i -j CT-WG-IN
PostDown = iptables -D FORWARD -i %i -j CT-WG-FWD
PostDown = iptables -D FORWARD -o %i -j CT-WG-FWD
PostDown = iptables -F CT-WG-IN
PostDown = iptables -F CT-WG-FWD
PostDown = iptables -X CT-WG-IN
PostDown = iptables -X CT-WG-FWD

[Peer]
PublicKey = <CLIENT_PUBLIC_KEY>
AllowedIPs = 10.100.0.2/32
```

### IP Forwarding 설정

```bash
sudo sysctl -w net.ipv4.ip_forward=1
sysctl net.ipv4.ip_forward
```

Terraform에서 Bastion Source/Destination Check를
비활성화하도록 구성하였다.

## 7. MASQUERADE 및 접근 제어

VPN 클라이언트의 출발지 주소를
Bastion의 Private IP로 변환한다.

통신 경로:

    10.100.0.2
        -> WireGuard
        -> Bastion iptables 접근 제어
        -> MASQUERADE (10.0.0.27)
        -> Private EC2

사용자별 접근 제어는 주소 변환 전에 수행한다.

### 현재 VPN 접근 정책

| 목적지 | 포트 | 정책 |
|---|---|---|
| VPN Server | ICMP Echo | ALLOW |
| VPN Server | TCP 22 | ALLOW |
| DB-a | TCP 22 | ALLOW |
| DB-c | TCP 22 | ALLOW |
| Monitoring-c | TCP 22 | ALLOW |
| DB-a | TCP 5432 | DROP |
| Monitoring-c | TCP 3000 | DROP |
| 기타 미허용 VPN 전달 트래픽 | ALL | DROP |

이 정책은 VPN을 경유하는 직접 통신에 대한 제어이다.
SSH 로그인 후의 사용자 권한, SSH 터널링 및 서버 간
접근 정책은 별도로 관리해야 한다.

## 8. WireGuard 클라이언트 설정

경로: /etc/wireguard/wg0.conf

```ini
[Interface]
Address = 10.100.0.2/24
PrivateKey = <CLIENT_PRIVATE_KEY>

[Peer]
PublicKey = <SERVER_PUBLIC_KEY>
Endpoint = <BASTION_ELASTIC_IP>:51820
AllowedIPs = 10.100.0.1/32, 10.0.0.0/16
PersistentKeepalive = 25
```

AWS VPC 및 VPN 서버 트래픽만 VPN을 사용한다.
기존 인터넷 및 VMware 실습망 트래픽은
기존 라우팅 경로를 유지한다.

## 9. 서비스 실행 및 검증

### Bastion

```bash
sudo chmod 600 /etc/wireguard/wg0.conf
sudo systemctl start wg-quick@wg0

sudo systemctl status wg-quick@wg0 --no-pager
sudo wg show wg0
ip -br addr show wg0
```

### VMware 클라이언트

```bash
sudo chmod 600 /etc/wireguard/wg0.conf
sudo wg-quick up wg0

ping -c 4 -W 2 10.100.0.1
sudo wg show wg0
ip route get 10.0.100.160

curl -4 -fsS --max-time 15 https://checkip.amazonaws.com
```

### 최초 검증 결과

- WireGuard Handshake 성공
- Ping 4회 전송 및 4회 수신
- 패킷 손실률 0%
- 평균 RTT 6.152ms
- 기존 인터넷 공인 IP 유지
- Split Tunnel 정상 작동

## 10. Private EC2 SSH 접속 테스트

```bash
for IP in 10.0.100.160 10.0.101.62 10.0.11.39
do
    ssh -i ~/.ssh/catteam_aws \
        -o IdentitiesOnly=yes \
        -o BatchMode=yes \
        -o ConnectTimeout=10 \
        rocky@"$IP" 'hostname; whoami; uptime' \
        && echo "SSH SUCCESS" \
        || echo "SSH FAILED"
done
```

최초 접속 시 호스트 키를 별도로 검증하고 등록한다.

### 테스트 결과

| 서버 | 결과 |
|---|---|
| DB-a | SSH SUCCESS |
| DB-c | SSH SUCCESS |
| Monitoring-c | SSH SUCCESS |

## 11. 미허용 포트 차단 테스트

### VMware 클라이언트

```bash
timeout 5 bash -c 'echo > /dev/tcp/10.0.100.160/5432' \
  && echo "UNEXPECTED ACCESS" \
  || echo "Connection failed or blocked"

timeout 5 bash -c 'echo > /dev/tcp/10.0.11.39/3000' \
  && echo "UNEXPECTED ACCESS" \
  || echo "Connection failed or blocked"
```

### Bastion

```bash
sudo iptables -L CT-WG-FWD -n -v -x --line-numbers
sudo iptables -t nat -L POSTROUTING -n -v -x
```

포트 접속 실패만으로는 방화벽 차단을 확정할 수 없다.
방화벽 DROP 카운터를 테스트 전후 비교하여 검증한다.

## 12. 재부팅 후 영구 설정

### Bastion

```bash
echo 'net.ipv4.ip_forward = 1' \
  | sudo tee /etc/sysctl.d/99-catteam-wireguard.conf

sudo sysctl -p /etc/sysctl.d/99-catteam-wireguard.conf
sudo systemctl enable wg-quick@wg0
```

### VMware 클라이언트

수동 실행 중인 wg0를 systemd 방식으로 전환하였다.
이 과정에서 VPN 연결이 일시 중단된다.

```bash
sudo wg-quick down wg0
sudo systemctl enable --now wg-quick@wg0
```

### 확인

```bash
sudo systemctl is-enabled wg-quick@wg0
sudo systemctl is-active wg-quick@wg0
```

## 13. Bastion 장애 복구 테스트

### 테스트 방법

VMware 클라이언트에서 1초 간격 Ping을 실행한다.

```bash
ping -D -O -i 1 10.100.0.1
```

팀원 사용 여부 확인 후 Bastion을 재부팅한다.

```bash
sudo reboot
```

VPN 자동 복구 여부 및 Private EC2 SSH 접속을 검증한다.

### 실제 측정 결과

| 항목 | 결과 |
|---|---|
| 테스트 일자 | 2026-12-02 |
| 테스트 유형 | Bastion OS 재부팅 |
| 전체 Ping 전송 | 48 |
| 수신 패킷 | 32 |
| 손실 패킷 | 16 |
| 전체 테스트 패킷 손실률 | 33.3333% |
| 마지막 정상 응답 | ICMP seq 11 |
| 응답 손실 구간 | ICMP seq 12~27 |
| 최초 복구 응답 | ICMP seq 28 |
| 정상 응답 간 복구 간격 | 17.372초 |
| 수신 패킷 평균 RTT | 6.487ms |
| Private EC2 SSH 재접속 | 3/3 성공 |

복구 간격 계산:

    1796200293.960290 - 1796200276.588240
    = 17.372050 seconds

위 수치는 마지막 정상 응답과 최초 복구 응답 사이의
실측 간격이며 보장된 RTO 수치가 아니다.

## 14. 재부팅 후 보안 정책 검증

| 검증 항목 | 결과 |
|---|---|
| WireGuard 자동 실행 | enabled / active |
| wg0 인터페이스 | 정상 생성 |
| IP Forwarding | 1 |
| iptables CT-WG-IN | 정상 복구 |
| iptables CT-WG-FWD | 정상 복구 |
| MASQUERADE | 정상 복구 |
| VPN Handshake | 정상 |
| Private EC2 SSH | 3/3 성공 |
| TCP 5432 및 3000 제한 | 정상 |
| DROP 카운터 | 0 -> 6 packets |
| DROP Bytes | 360 bytes |

두 포트 테스트의 합산 DROP 카운터를 확인하였다.

부팅 로그에서 WireGuard 서비스 및 방화벽 규칙,
MASQUERADE 자동 적용까지 확인하였다.

```bash
sudo journalctl -b -u wg-quick@wg0 --no-pager
```

## 15. 트러블슈팅

### Connection refused

Bastion 재부팅 직후 SSH 접속이 일시적으로 실패하였다.
부팅 및 SSH 서비스 초기화 이후 정상 접속을 확인하였다.

### iptables: Incompatible with this kernel

Bastion 재접속 실패 이후 관리 서버에서
Bastion용 검증 명령어를 실행한 상황에서 발생하였다.

hostname 및 whoami로 실행 대상을 확인한 후
AWS Ubuntu Bastion에서 정상적인 규칙을 확인하였다.

관리 서버의 iptables 자체는 변경하지 않았다.

### wg0 is not a WireGuard interface

이미 종료한 wg0에 다시 down 명령어를 실행하여 발생하였다.
systemd를 통한 재실행 이후 정상 동작을 확인하였다.

## 16. 현재 한계 및 후속 개선

- 단일 Bastion 재부팅 복구 검증이며 HA 구현은 아님
- VMware 클라이언트 OS 재부팅 검증은 미수행
- WireGuard Peer는 현재 관리자 1명 기준
- 팀원별 VPN 및 SSH 사용자 권한 분리 필요
- 초기 공인 SSH 접근 정책은 아직 유지
- Bastion 장애 시 대체 게이트웨이 전환 설계 필요
- 서버별 IP 변경에 대응하는 설정 자동화 필요
- 대용량 전송 및 MTU 관련 검증 미수행
- 최초 SSH Host Key 신뢰성 별도 확인 필요

WireGuard 설정을 자동화하는 Ansible 역할 및
Bastion 이중화 구성은 후속 작업으로 진행한다.


## 17. 후속 업데이트 (2026-12-03)

본 문서는 2026-12-02 관리자 단독 VPN 구축 및
Bastion 재부팅 복구 테스트 당시의 기록이다.

이후 팀원 5명의 VPN Peer 등록 및
사용자별 접근 제어 정책을 추가하였다.

최신 팀원 접근 정책은 아래 문서를 참고한다.

- [팀원별 VPN 접근 제어](07-team-vpn-access.md)
- [Linux SSH 및 권한 분리](08-linux-access-control.md)
- [Monitoring 네트워크 접근 정책](09-monitoring-network-access.md)

팀원별 정책 확장 이후의 전체 재부팅 검증 및
Bastion 이중화는 후속 작업으로 진행한다.
