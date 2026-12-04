# DB 백업 인프라 및 Monitoring 접근 환경 구축

## 1. 작업 개요

- 작업일: 2026-12-04
- 담당: A (인프라)
- 협업: C (Monitoring), E (DB)
- 기준 커밋: 766b657
- AWS Region: ap-northeast-2

DB EC2의 S3 백업 권한을 구성하고,
장기 Access Key 없이 IAM Role을 이용한
백업 파일 업로드 및 다운로드를 검증하였다.

Monitoring EC2에서 DB EC2로 Ansible을 이용한
Exporter 설치 및 관리가 가능하도록
SSH 접근 환경을 추가 구성하였다.

## 2. 대상 서버

| 서버 | Private IP | 역할 |
|---|---|---|
| stub-db-a | 10.0.100.160 | PostgreSQL Primary |
| stub-db-c | 10.0.101.62 | PostgreSQL Standby |
| stub-mon-c | 10.0.11.39 | Monitoring / Ansible |

DB 담당자의 보고 기준 PostgreSQL 버전은
16.16이며 비동기 Streaming Replication이
구성된 상태이다.

실제 DB 복제 및 장애 전환 검증은
DB 담당자의 별도 작업으로 관리한다.

## 3. Terraform 변경 파일

| 파일 | 변경 내용 |
|---|---|
| terraform/stub/main.tf | DB Instance Profile 연결 및 S3 삭제 안전성 개선 |
| terraform/stub/iam_backup.tf | DB 백업 IAM Role, Policy, Instance Profile |
| terraform/stub/monitoring_ssh.tf | Monitoring-DB SSH 접근 허용 |

## 4. DB 백업 IAM 구성

| 항목 | 설정 |
|---|---|
| IAM Role | catteam-db-backup-role |
| IAM Policy | catteam-db-backup-policy |
| Instance Profile | catteam-db-backup-profile |
| Trusted Service | ec2.amazonaws.com |
| S3 Bucket Prefix | catteam-db-backup- |
| Backup Object Prefix | postgresql/ |

DB-a 및 DB-c 모두 동일한 Instance Profile을 연결한다.

### 허용 권한

- s3:GetBucketLocation
- s3:ListBucket (postgresql/ Prefix 조건)
- s3:PutObject
- s3:GetObject
- s3:AbortMultipartUpload
- s3:ListMultipartUploadParts

객체 관련 권한은 백업 버킷의
postgresql/* 경로로 제한하였다.

s3:DeleteObject 권한은 부여하지 않았다.

별도의 IAM 사용자 Access Key를 DB 서버에
저장하지 않고 EC2 IAM Role을 사용한다.

## 5. AWS CLI 설치 및 인증

DB-c에서 먼저 설치 및 인증을 확인한 후
DB-a에 동일하게 적용하였다.

### 설치 결과

| 항목 | DB-a | DB-c |
|---|---|---|
| OS | Rocky Linux 8.10 | Rocky Linux 8.10 |
| Architecture | x86_64 | x86_64 |
| unzip | 6.0-48.el8_10 | 6.0-48.el8_10 |
| AWS CLI | 2.43.2 | 2.43.2 |
| 설치 경로 | /usr/local/bin/aws | /usr/local/bin/aws |
| STS 인증 | 성공 | 성공 |
| Credential Source | iam-role | iam-role |
| Region Source | imds | imds |

### 인증 확인 명령어

    aws --version

    aws sts get-caller-identity \
        --region ap-northeast-2 \
        --no-cli-pager

    aws configure list

두 서버 모두 catteam-db-backup-role을
Assume Role한 임시 자격 증명을 사용하였다.

AWS CLI는 현재 서버에 직접 설치한 상태이며,
향후 Ansible 자동화 대상으로 검토한다.

## 6. S3 접근 및 파일 무결성 검증

### 버킷 조회

DB-a와 DB-c 양쪽에서 다음 명령어를 검증하였다.

- aws s3api get-bucket-location
- aws s3api list-objects-v2 --prefix postgresql/

두 서버 모두 정상 조회되었다.

### 파일 전송 테스트

1. DB-a에서 83 Bytes 테스트 파일 생성
2. SHA256 해시 계산
3. S3 postgresql/infra-test/ 경로에 업로드
4. DB-c에서 동일한 객체 다운로드
5. SHA256 및 cmp 파일 내용 비교

### 실제 검증 결과

| 항목 | 결과 |
|---|---|
| DB-a PutObject | 성공 |
| DB-c GetObject | 성공 |
| ContentLength | 83 Bytes |
| SHA256 | 원본과 다운로드 파일 일치 |
| cmp | 성공 |
| ServerSideEncryption | AES256 |
| Lifecycle Rule | expire-30d |

원본 및 다운로드 SHA256:

    3509a8fb83bb79f433e67f123de602f407580883a62713049329600b575e5a71

실제 PostgreSQL 데이터가 아닌 테스트 파일로
백업 인프라의 전송 및 무결성을 검증하였다.

## 7. IAM 권한 제한 검증

| 검증 항목 | DB-a | DB-c |
|---|---|---|
| 허용 Prefix 조회 | 성공 | 성공 |
| 버킷 전체 목록 조회 | AccessDenied | AccessDenied |
| 미허용 Prefix 조회 | AccessDenied | AccessDenied |
| 테스트 객체 삭제 요청 | AccessDenied | AccessDenied |
| HeadObject | 성공 | 성공 |

삭제 요청은 검증용 테스트 객체에만 수행하였다.

두 서버 모두 삭제가 거부되었으며,
테스트 객체가 유지되는 것을 확인하였다.

## 8. S3 Gateway Endpoint 검증

기존 설계의 S3 Gateway Endpoint를 유지하였다.
이번 작업에서 Endpoint를 새로 생성하지 않았다.

| 항목 | 결과 |
|---|---|
| Endpoint Type | Gateway |
| State | available |
| Service | com.amazonaws.ap-northeast-2.s3 |
| 연결 Private Route Table | 2개 |
| S3 Prefix List Route | active |
| 기존 NAT-a Route | active |

두 Private Route Table에 S3 Prefix List 경로가
연결된 것을 AWS CLI로 검증하였다.

서울 리전 S3 통신은 해당 Endpoint 경로를 사용하고,
일반 외부 통신은 기존 NAT Gateway를 사용하도록
구성되어 있다.

실제 패킷 추적이 아닌 AWS 라우팅 구성 검증이다.

## 9. Monitoring EC2의 DB 접근 환경

Monitoring Security Group에서 DB Security Group으로
TCP 22 Egress를 허용하였다.

DB Security Group에서 Monitoring Security Group의
TCP 22 Ingress를 허용하였다.

### 추가 리소스

- aws_vpc_security_group_egress_rule.mon_db_ssh
- aws_vpc_security_group_ingress_rule.db_mon_ssh

C 담당자의 DB 전용 SSH 공개키 및
sanghoon 계정을 DB-a/c에 등록하였다.

Monitoring 서버를 경유하여 DB 서버를 관리한다.

기존 VPN 사용자별 직접 접근 정책은 유지하였다.

### 협업 검증 결과

| 항목 | DB-a | DB-c |
|---|---|---|
| Monitoring에서 SSH 접속 | 성공 | 성공 |
| sanghoon sudo 권한 | 성공 | 성공 |
| Ansible Ping | pong | pong |

C 담당자 실행 명령어:

    ansible aws-db-a \
        -i monitoring/inventory/hosts.ini \
        -m ansible.builtin.ping

    ansible aws-db-c \
        -i monitoring/inventory/hosts.ini \
        -m ansible.builtin.ping

두 서버 모두 SUCCESS 및 ping: pong을
확인하였다.

DB Exporter 설치와 실제 Prometheus 메트릭 수집은
Monitoring 담당자의 후속 작업이다.

## 10. S3 삭제 안전성 개선

기존 설정:

    force_destroy = true

변경 설정:

    force_destroy = false

백업 객체가 존재하는 버킷을 Terraform으로
강제 삭제하지 않도록 변경하였다.

기존 S3 Lifecycle 30일 정책은 유지하였다.

force_destroy=false는 Terraform의 강제 객체
삭제를 제한하는 설정이며 모든 삭제를 차단하는
설정은 아니다.

### Terraform 적용 결과

    Plan: 0 to add, 1 to change, 0 to destroy.

    Apply complete! Resources: 0 added, 1 changed, 0 destroyed.

State에서 force_destroy=false를 확인하였다.

### 최종 Terraform 검증

    No changes. Your infrastructure matches the configuration.

기존 EC2 및 네트워크의 교체 또는 삭제 없이
S3 force_destroy 설정을 변경하였다.

Terraform State 및 Plan은 프로젝트 외부의
제한된 권한을 가진 디렉터리에 저장하였다.

실제 Destroy 테스트는 수행하지 않았다.

## 11. 완료 및 후속 작업

### 완료

- DB 백업 IAM Role 및 Policy 구성
- DB-a/c Instance Profile 연결
- DB-a/c AWS CLI 설치 및 IAM 인증
- S3 접근 및 파일 전송 검증
- SHA256 파일 무결성 검증
- IAM 권한 제한 검증
- S3 Gateway Endpoint 라우팅 검증
- S3 force_destroy 안전성 개선
- Monitoring-DB SSH 및 Ansible 접근 검증
- Terraform 최종 No changes 확인

### 후속 작업

- 실제 PostgreSQL pg_dump 및 복원 검증
- DB 백업 스케줄 및 보존 기간 협의
- DB 백업 파일 복구 절차 검증
- DB Exporter 설치 및 Prometheus 연동
- DB AWS CLI 및 접근 환경 구성 자동화
- Bastion 장애 대응 및 이중화
- App 서버와 DB 통합 검증

## 관련 문서

- [AWS 인프라 실제 구축](05-aws-deployment.md)
- [WireGuard VPN](06-wireguard-setup.md)
- [팀원별 VPN 접근 제어](07-team-vpn-access.md)
- [Linux 접근 제어](08-linux-access-control.md)
- [Monitoring 네트워크 접근](09-monitoring-network-access.md)
- [Terraform Stub 인프라 변경](11-stub-infra-update.md)
