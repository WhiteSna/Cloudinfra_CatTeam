# 팀원별 WireGuard VPN 접근 제어

## 1. 작업 개요

- 작업일: 2026-12-03
- 담당: A (AWS Infrastructure)
- 관리자 전용 VPN을 팀원 5명으로 확장
- 팀원별 독립적인 WireGuard Key Pair 사용
- 공개키 기반 Peer 등록 및 VPN IP 분리
- Split Tunnel 기반 AWS 관리 네트워크 구성

## 2. 접근 정책

| 접근 대상 | A | B | C | D | E |
|---|---|---|---|---|---|
| Gateway ICMP | Allow | Allow | Allow | Allow | Allow |
| Bastion SSH | Allow | Deny | Deny | Deny | Deny |
| DB-a SSH | Allow | Deny | Deny | Deny | Allow |
| DB-c SSH | Allow | Deny | Deny | Deny | Allow |
| Monitoring SSH | Allow | Deny | Allow | Deny | Deny |
| Grafana 3000 | Deny | Deny | Allow | Deny | Deny |
| Prometheus 9090 | Deny | Deny | Allow | Deny | Deny |

B와 D의 App 접근은 ASG 구축 이후 추가한다.

위 정책은 VPN 직접 접근 기준이며 AWS IAM 및
서버 내부 사용자 권한은 별도로 관리한다.

## 3. 보안 설계

- CT-WG-IN: Gateway 자체 접근 제어
- CT-WG-FWD: Private Network 전달 트래픽 제어
- Peer IP 및 목적지 IP, 프로토콜, 포트 기반 필터링
- MASQUERADE 이전 사용자별 접근 검사
- 미허용 트래픽 Default Deny
- ESTABLISHED, RELATED 응답 트래픽 허용
- 런타임 정책과 영구 설정 동시 관리
- 설정 변경 전 구성 파일 백업
- 개인키 공유 금지

## 4. 검증 명령어

AWS Bastion에서 실행하는 검증 명령어:

    sudo systemctl is-active wg-quick@wg0
    sudo wg show wg0
    sudo iptables -L CT-WG-IN -n -v
    sudo iptables -L CT-WG-FWD -n -v
    sudo iptables -t nat -L POSTROUTING -n -v

## 5. 실제 검증 결과

| 항목 | 결과 |
|---|---|
| VPN Peer | 5명 |
| Handshake | 5/5 확인 |
| 관리자 Gateway Ping | 4/4 성공 |
| 평균 RTT | 5.920ms |
| 패킷 손실률 | 0% |
| 관리자 Private EC2 SSH | 3/3 성공 |
| C Monitoring SSH | 인증 성공 |
| E DB SSH | 2/2 인증 성공 |

## 6. 한계 및 후속 작업

- 단일 Bastion 구조이며 HA 미구현
- 팀원별 정책 확장 후 전체 재부팅 검증 미수행
- 모든 허용 및 차단 조합의 개별 검증은 미수행
- ASG 인스턴스 변경 대응 필요
- 팀원 퇴실 시 Peer 및 ACL 회수 필요

기존 구축 및 복구 테스트:
[06-wireguard-setup.md](06-wireguard-setup.md)
