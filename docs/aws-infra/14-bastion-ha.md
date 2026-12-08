# Multi-AZ Bastion HA 및 관리자 복구 경로 구축

- 담당: A - AWS Infrastructure / 유성우
- 구축 및 검증일: 2026-12-08

## 1. 구축 목적

단일 Bastion 서버의 장애로 인해 팀원 전체의 AWS 내부 서버 접근이 중단되는 문제를 개선한다.

Multi-AZ Active-Standby 구조와 Elastic IP 재연결을 활용하여 기존 VPN Endpoint를 유지하면서 관리 인프라의 가용성을 확보한다.

## 2. 아키텍처

    VPN Clients
        |
    Elastic IP
        |
        +-- Bastion-a (Active / AZ-a)
        |
        +-- Bastion-c (Standby / AZ-c)
                |
                +-- DB-a
                +-- DB-c
                +-- Monitoring

    VMware url-mgmt
        |
        +-- AWS API
        |
        +-- EICE
              +-- Bastion-a
              +-- Bastion-c

| 항목 | Bastion-a | Bastion-c |
|---|---|---|
| AZ | ap-northeast-2a | ap-northeast-2c |
| Private IP | 10.0.0.27 | 10.0.1.226 |
| Instance Type | t3.micro | t3.micro |
| OS | Ubuntu 22.04 LTS | Ubuntu 22.04 LTS |
| 기본 역할 | Active | Standby |
| WireGuard | active / enabled | inactive / disabled |

## 3. 주요 구현 사항

- Terraform 기반 Standby Bastion EC2 구축
- WireGuard 서버 인증 및 Peer 설정 동기화
- 팀원별 iptables ACL 및 MASQUERADE NAT 유지
- Elastic IP 기반 VPN Endpoint 유지
- EICE 기반 VPN 독립 관리자 SSH 복구 경로
- SSH Host Key 검증 및 서버별 Host Key Alias
- Terraform EIP 외부 변경 충돌 방지
- 기존 Active 비활성화 후 Standby 활성화

## 4. Terraform Drift 방지

Elastic IP 리소스에 다음 lifecycle 설정을 적용했다.

    lifecycle {
      ignore_changes  = [instance]
      prevent_destroy = true
    }

EIP를 Standby로 재연결한 이후 Terraform Plan에서 기존 Active로 반환하는 변경 계획이 발생하지 않는 것을 확인했다.

Failover 및 Failback 이후 Plan Exit Code 0을 확인했다.

## 5. 실제 양방향 전환 테스트

| 측정 항목 | Failover | Failback |
|---|---:|---:|
| 전환 방향 | a -> c | c -> a |
| 인프라 전환 시간 | 12.243초 | 12.334초 |
| VPN Ping 응답 공백 | 17.405초 | 17.391초 |
| 복구 후 내부 SSH | 3/3 | 3/3 |
| Terraform Plan | No changes | No changes |

두 차례의 계획된 전환에서 평균 VPN 응답 공백 약 17.398초를 측정했다.

이는 단일 관리자 VPN의 측정 결과이며 보장된 RTO를 의미하지 않는다.

## 6. 내부 서버 통합 검증

- DB-a, DB-c, Monitoring 서버 SSH 접속 성공
- Bastion 전환에 따른 SNAT 출발지 IP 변경 확인
- PostgreSQL 16.16 Primary-Standby 역할 유지
- Streaming Replication 정상
- 조회 시점 WAL 복제 지연 0 Bytes
- Prometheus Readiness 정상
- Grafana Health API 정상

DB와 Monitoring은 상태 조회만 수행했으며 다른 담당자의 서비스 설정은 변경하지 않았다.

## 7. 장애 감지 및 전환 자동화

| 스크립트 | 기능 |
|---|---|
| common.sh | AWS 및 EICE 공통 함수 |
| health-check.sh | AWS, EC2, VPN 상태 검사 |
| wg-check.sh | WireGuard 역할 및 서비스 검사 |
| watchdog.sh | 연속 장애 감지 및 로그 기록 |
| failover-precheck.sh | 장애 전환 후보 판정 |
| failover.sh | 장애 격리 및 EIP 전환 실행 |

검증 결과:

- Watchdog 가상 상태 판정 테스트 성공
- 실제 AWS 환경 3회 연속 Health Check 성공
- Failover 사전 판정 Self Test 9/9 성공
- 정상 환경 Dry Run 성공
- flock 기반 중복 실행 방지 성공
- 유지보수 및 불완전 복구 보호 로직 구현

자동화 스크립트는 VMware 관리 서버 로컬에 보관한다.
이번 Terraform PR에는 포함하지 않는다.

## 8. 트러블슈팅

| 오류 | 해결 방법 |
|---|---|
| AMI 변경에 따른 EC2 교체 위험 | AMI Pinning |
| SSH Host Key 불일치 위험 | 검증된 서버별 Alias 사용 |
| EICE 일시적 WebSocket 오류 | 연결 재검사 및 정상 접속 확인 |
| Ping SO_BINDTODEVICE 권한 오류 | 강제 인터페이스 지정 제거 |
| Bash 조건문 줄바꿈 오류 | 조건식 문법 수정 |
| Python 3.6 호환성 오류 | 호환 가능한 subprocess 옵션 사용 |

## 9. 보안 및 운영 원칙

- WireGuard Private Key 및 SSH Private Key는 Git에 저장하지 않는다.
- Terraform State와 AWS 인증정보는 Git에 저장하지 않는다.
- Standby WireGuard는 기본적으로 비활성화한다.
- 기존 Active 격리 확인 후 대상 서버를 활성화한다.
- AWS 인증 또는 관리 경로 검사 실패 시 자동 전환을 차단한다.
- 자동 Failback은 사용하지 않는다.

## 10. 현재 한계 및 후속 개선

- 실제 수동 Failover 및 Failback 검증 완료
- 자동 Failover 스크립트 구현 및 Dry Run 검증 완료
- 실제 자동 전환 실행 및 systemd 자동 실행 미검증
- 실제 EC2 및 AZ 장애 자동 복구 미검증
- VMware 관리 서버 및 EICE 의존성 존재
- 전체 팀원의 양방향 전환 후 접근 권한 재검증 필요
- WireGuard 설정 동기화는 별도 관리 절차 필요

웹 서비스 ALB 및 ASG 고가용성은 B 담당 영역이며,
본 작업은 관리자 VPN 접근 인프라의 이중화에 한정한다.
