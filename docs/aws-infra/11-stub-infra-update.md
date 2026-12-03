# Terraform Stub 인프라 변경 및 검증

## 1. 작업 개요

- 작업일: 2026-12-03
- 담당: A
- 관련 PR: #19
- 적용 기준 커밋: e289356
- DB 복제 통신 허용 및 S3 백업 수명주기 적용

## 2. 변경 리소스

| Resource | 변경 |
|---|---|
| aws_vpc_security_group_ingress_rule.db_in["db_pg"] | 신규 |
| aws_vpc_security_group_egress_rule.db_repl_out | 신규 |
| aws_s3_bucket_lifecycle_configuration.backup | 신규 |

DB Security Group 자기 참조 방식으로
TCP 5432 Inbound 및 Outbound를 허용하였다.

실제 PostgreSQL Streaming Replication은
DB 담당자의 후속 작업이다.

## 3. S3 Lifecycle

| 항목 | 설정 |
|---|---|
| Rule ID | expire-30d |
| Status | Enabled |
| Expiration | 30일 |
| Filter | 전체 객체 |
| 적용 전 객체 수 | 0 |

실제 백업 및 복구 검증은 별도로 진행한다.
백업 보존 기간은 DB 담당자와 검토한다.

## 4. 적용 절차

1. PR 변경 사항 검토
2. Git Fast-forward Merge
3. Terraform State 백업
4. Terraform Validate
5. 기존 Bastion SSH 변수 유지
6. Terraform Plan 저장 및 검수
7. 저장된 Plan 파일 적용
8. AWS CLI 실제 설정 교차 검증
9. 기존 VPN 및 SSH 재검증

State 및 Plan 파일은 프로젝트 외부에
제한된 파일 권한으로 저장하였다.

## 5. 실제 Terraform 결과

    Plan: 3 to add, 0 to change, 0 to destroy.

    Apply complete! Resources: 3 added, 0 changed, 0 destroyed.

## 6. 적용 후 검증

| 검증 항목 | 결과 |
|---|---|
| 신규 State 항목 | 3개 |
| DB 복제 Inbound | TCP 5432 자기 참조 |
| DB 복제 Outbound | TCP 5432 자기 참조 |
| 기존 Bastion DB 규칙 | 유지 |
| S3 Lifecycle | Enabled |
| S3 만료 정책 | 30일 |
| WireGuard | active |
| VPN Handshake | 5/5 |
| 관리자 Ping | 4/4 성공 |
| 평균 RTT | 5.920ms |
| 패킷 손실률 | 0% |
| 관리자 Private EC2 SSH | 3/3 성공 |
| 기존 리소스 교체 및 삭제 | 없음 |

## 7. 후속 작업

- PostgreSQL 실제 복제 및 장애 전환 검증
- S3 백업 전용 IAM Role
- DB 백업 및 복구 테스트
- HA Terraform Plan 및 Apply
- App 자동 배포 및 모니터링 연동

PR #20의 Ansible-pull, HTTPS 및 Route53 bootstrap
코드는 로컬에 동기화했으며 실제 배포는 미수행 상태이다.

- https://github.com/WhiteSna/Cloudinfra_CatTeam/pull/19
- https://github.com/WhiteSna/Cloudinfra_CatTeam/pull/20
