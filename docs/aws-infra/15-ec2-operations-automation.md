# AWS EC2 통합 운영 자동화

- 담당: A - AWS Infrastructure / 유성우
- 구현일: 2026-12-08
- 실제 Stop/Start 검증 완료일: 2026-12-09

## 1. 구축 목적

AWS 콘솔에서 개별 EC2를 반복적으로 시작하거나
중지하는 작업을 Bash와 AWS CLI로 자동화한다.

프로젝트 운영 편의성을 높이고 미사용 시간의
EC2 컴퓨팅 비용을 절감한다.

## 2. 자동화 대상

| 서버 | 역할 |
|---|---|
| stub-bastion-a | Active VPN |
| stub-bastion-c | Standby VPN |
| stub-db-a | PostgreSQL Primary |
| stub-db-c | PostgreSQL Standby |
| stub-mon-c | Monitoring |

B 담당 ALB 및 ASG와 개인 실습 인스턴스는
직접적인 자동화 대상에서 제외한다.

## 3. 운영 명령어

실행 환경: VMware url-mgmt / user1

    ~/catteam-ops/catteam.sh start
    ~/catteam-ops/catteam.sh stop
    ~/catteam-ops/catteam.sh status
    ~/catteam-ops/catteam.sh health

AWS 인증 만료 시 다음 명령어로 갱신한다.

    aws login --profile catteam-test --remote

## 4. 시작 및 중지 순서

시작:

    Bastion-a
      -> Bastion-c
      -> DB-a
      -> DB-c
      -> Monitoring
      -> Health Check

중지:

    Monitoring
      -> DB-c
      -> DB-a
      -> Bastion-c
      -> Bastion-a

## 5. 주요 안전장치

- AWS 계정 및 대상 인스턴스 ID 검증
- VPC ID와 Name 태그 일치 검증
- flock 기반 중복 실행 방지
- maintenance.lock 기반 유지보수 관리
- recovery-required.lock 존재 시 작업 차단
- ha-app-asg 운영 상태 확인
- 중지 전 관리자 STOP 입력 확인
- EC2 Waiter 기반 상태 전환 완료 확인
- 재가동 후 VPN 및 WireGuard 상태 검증

## 6. 실제 검증 결과

| 검증 항목 | 결과 |
|---|---|
| Status 명령어 | PASS |
| Health 명령어 | PASS |
| EC2 5대 순차 중지 | PASS |
| EC2 5대 순차 시작 | PASS |
| Elastic IP 연결 유지 | PASS |
| 유지보수 모드 자동 관리 | PASS |
| VPN Ping | 3/3 성공 |
| VPN 패킷 손실률 | 0% |
| VPN 평균 RTT | 6.420ms |
| WireGuard Peer | 5개 |
| DB-a Primary 역할 유지 | PASS |
| DB-c Standby 역할 유지 | PASS |
| Streaming Replication | streaming / async |
| 조회 시점 WAL 복제 지연 | 0 Bytes |
| Prometheus Readiness | PASS |
| Grafana Health API | PASS |
| Node Exporter | active |

2026-12-08 실제 EC2 5대 중지 성공.
2026-12-09 실제 EC2 5대 재가동 성공.

DB 및 Monitoring은 별도의 조회 명령어로 검증했다.

## 7. 운영 시 주의사항

- 팀원 작업 종료 확인 후 서버를 중지한다.
- Terraform Destroy를 일일 종료 수단으로 사용하지 않는다.
- EC2 중지 후에도 NAT Gateway, EBS, Public IPv4,
  S3 등의 비용은 계속 발생할 수 있다.
- AWS 인증정보 및 개인키는 Git에 저장하지 않는다.
- 자동화 스크립트와 환경 설정은 관리 서버에 보관한다.

## 8. 현재 한계

- Bastion-a Active 상태를 기준으로 동작한다.
- EC2 교체 시 인스턴스 ID 갱신이 필요하다.
- AWS 로그인 세션 만료 시 재인증이 필요하다.
- Health 기능은 Bastion 및 VPN 중심이다.
- DB와 Monitoring은 별도의 서비스 검증이 필요하다.
- 전체 애플리케이션 및 알림 기능은 별도 통합 검증 대상이다.
- 실제 무인 자동 Failover는 활성화하지 않는다.
