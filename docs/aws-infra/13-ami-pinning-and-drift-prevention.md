# 13. AMI Pinning 및 Terraform 변경사항 예방

## 1. 작업 개요

- 작업일: 2026-12-08
- 담당: A (유성우)
- 대상: AWS Terraform Stub 인프라
- 작업 목적: 의도하지 않은 EC2 교체 및 SSH 접근 규칙 삭제 예방

## 2. 기존 인프라 재가동

2026-12-04 비용 절감을 위해 중지했던 프로젝트 EC2
4대를 2026-12-08에 순차적으로 재가동하였다.

| 서버 | 역할 | 재가동 결과 |
|---|---|---|
| stub-bastion-a | WireGuard VPN | 정상 |
| stub-db-a | PostgreSQL Primary | 정상 |
| stub-db-c | PostgreSQL Standby | 정상 |
| stub-mon-c | Monitoring | 정상 |

주요 검증 결과:

- EC2 4대 System/Instance Status Check 통과
- 기존 Elastic IP 및 Private IP 유지
- WireGuard 서비스 및 기존 ACL 복구
- VPN Gateway Ping 4/4 성공
- VPN 패킷 손실률 0%
- VPN 평균 RTT 6.609ms
- 관리자 SSH 접속 4대 성공
- PostgreSQL Streaming Replication 정상
- 조회 시점 DB 복제 지연량 0 Bytes
- DB-a/c S3 백업 경로 목록 조회 성공
- Prometheus/Grafana/Node Exporter 정상 응답
- Monitoring 자체 Prometheus Target 2개 UP

## 3. 문제 발견

기존 인프라 재가동 후 Terraform Plan을 실행하였다.

GitHub 코드 및 브랜치 변경사항은 없었지만
다음과 같은 실행 계획이 확인되었다.

    Plan: 1 to add, 1 to change, 2 to destroy.
    Terraform Plan Exit Code: 2

변경 대상:

1. 기존 Bastion EC2 삭제 및 신규 생성
2. Bastion Elastic IP 연결 변경
3. 기존 관리자 SSH 허용 규칙 삭제

실제 Terraform Apply는 실행하지 않았다.

## 4. 원인 분석

### 4.1 Ubuntu AMI 자동 변경

기존 AMI 조회 코드는 most_recent = true를
사용하여 조건에 맞는 최신 이미지를 선택하였다.

| 구분 | AMI ID | 생성일 |
|---|---|---|
| 기존 Ubuntu AMI | ami-05c9f734cdafdd03a | 2026-11-28 |
| 신규 Ubuntu AMI | ami-031bc6e0dabe4e6b4 | 2026-12-05 |

신규 AMI 등록으로 기존 Bastion의 ami 속성이
변경되어 Terraform 교체 계획이 발생하였다.

### 4.2 SSH 허용 변수 누락

bastion_ssh_allowed_cidrs 변수의 기본값은
빈 집합이다.

기존 관리자 IP를 전달하지 않은 상태에서
Terraform Plan을 실행하여 기존 SSH 규칙이
삭제 대상으로 판단되었다.

## 5. 위험 분석

Bastion 교체 계획을 적용할 경우 다음과 같은
운영 장애가 발생할 수 있었다.

- 기존 WireGuard 서버 설정 손실
- VPN 서버 키 및 Peer 등록 정보 손실
- 팀원별 ACL 및 MASQUERADE 설정 손실
- 기존 VPN 접속 중단
- Private EC2 관리 경로 중단

기존 Bastion 루트 EBS의 delete_on_termination
설정은 true로 확인되었다.

## 6. 해결 방법

### 6.1 AMI Pinning

terraform/stub/main.tf의 AMI 조회 조건에서
most_recent 설정을 제거하고 image-id 필터를
사용하여 기존 운영 AMI를 명시적으로 고정하였다.

| OS | 고정 AMI |
|---|---|
| Ubuntu 22.04 | ami-05c9f734cdafdd03a |
| Rocky Linux 8.10 | ami-015dc263f405fc73c |

기존 AMI 소유자 및 OS 이름 필터는 유지하였다.

Rocky Linux의 아키텍처 필터도 유지하였다.

### 6.2 관리자 SSH 변수 관리

다음 로컬 변수 파일을 생성하였다.

    terraform/stub/admin.local.auto.tfvars

설정 형식 예시:

    bastion_ssh_allowed_cidrs = ["192.0.2.10/32"]

위 IP는 문서용 예시이다.
실제 적용 시 승인된 관리자 Public IP를 사용한다.

보안 관리:

- 파일 권한 600 적용
- Git Ignore 적용 확인
- 실제 관리자 IP를 공용 저장소에 추가하지 않음
- 기존 승인된 SSH 접근 규칙 유지

다른 관리 환경에서 Terraform을 실행하는 경우에도
승인된 관리자 IP 변수값을 별도로 설정해야 한다.

## 7. 검증 결과

검증 명령어:

    terraform fmt -check -recursive
    terraform validate
    terraform plan -detailed-exitcode

최종 결과:

    Success! The configuration is valid.

    No changes. Your infrastructure matches the configuration.

    Terraform Plan Exit Code: 0

| 항목 | 수정 전 | 수정 후 |
|---|---|---|
| 생성 | 1 | 0 |
| 변경 | 1 | 0 |
| 삭제 | 2 | 0 |
| Plan Exit Code | 2 | 0 |

기존 EC2 교체 없이 Terraform 구성과 실제
AWS 인프라가 일치하는 것을 확인하였다.

Terraform Apply는 필요하지 않았다.

## 8. 백업 및 형상 관리

수정 전 main.tf 및 security.tf 파일을
관리 서버의 별도 백업 디렉터리에 보관하였다.

Git 변경사항은 main.tf 및 본 기술 문서로 제한한다.

로컬 tfvars, Terraform State, 인증 정보,
WireGuard 개인 키는 GitHub에 업로드하지 않는다.

## 9. 향후 운영 방안

- 신규 AMI 적용은 계획된 유지보수 작업으로 관리
- Terraform Apply 전 Plan 필수 검토
- 관리자 Public IP 변경 여부 확인
- 임시 SSH 허용 규칙의 필요성 주기적 검토
- EC2 삭제 방지 정책 및 EBS Snapshot 검토
- Bastion Active-Standby 이중화 구축

AMI Pinning은 OS 보안 업데이트를 대체하지 않는다.
고정 AMI의 등록 해제 가능성도 고려해야 한다.

EC2 삭제 방지 정책과 자동 Failover는
본 작업에서 구현하지 않았다.

## 10. 결론

동적 AMI 조회 및 Terraform 입력 변수 누락으로
발생할 수 있었던 운영 서버 교체와 SSH 규칙 삭제를
실제 적용 전에 발견하였다.

AMI Pinning과 로컬 변수 관리를 통해
기존 AWS 인프라 변경 없이 문제를 해결하였다.
