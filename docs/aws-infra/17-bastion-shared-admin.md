# Bastion 공동 관리자 및 Cross-Account IAM 구성

- 담당: A - AWS Infrastructure / 유성우
- 구축일: 2026-12-14
- 협업: C 담당 Monitoring / 팀장

## 1. 구축 목적

기존 인프라 관리자 부재 시에도 팀장이
Bastion-a 및 Bastion-c를 관리할 수 있도록
독립적인 관리 접근 경로를 구축한다.

AWS Access Key 및 SSH 개인키를 공유하지 않고
개별 AWS 계정과 Linux 사용자 계정으로 접근한다.

## 2. 접근 아키텍처

    관리자 VMware
        |
        v
    AWS CLI 인증 및 MFA
        |
        v
    STS Cross-Account AssumeRole
        |
        v
    EC2 Instance Connect Endpoint
        |
        +-- Bastion-a
        |
        +-- Bastion-c
        |
        v
    개인 Linux 계정 및 sudo

기존 WireGuard VPN 접근 경로와 별도로
EICE 기반 관리 접근 경로를 사용한다.

## 3. IAM 구성

- Role: catteam-sanghoon-bastion-role
- Policy: catteam-sanghoon-eice-policy
- Trusted Principal: 승인된 외부 IAM 사용자
- MFA: 필수
- Role 최대 세션: 3600초

### Permission Policy

| Action | 허용 범위 |
|---|---|
| ec2:DescribeInstanceConnectEndpoints | 서울 리전 |
| ec2-instance-connect:OpenTunnel | 지정된 EICE Endpoint |

OpenTunnel 조건:

- Bastion-a/c Private IP만 허용
- TCP 22만 허용
- 최대 터널 연결 시간 3600초

EC2 생성, 삭제, 중지 및 EIP 이동 권한은
이번 Role에 부여하지 않는다.

## 4. Linux 접근 권한

양쪽 Bastion에 별도의 sanghoon 계정을 생성했다.

- 개인 SSH 공개키 등록
- sudo 권한 부여
- sudoers 문법 검증
- SSH 공개키 지문 검증

Linux sudo 권한은 전체 시스템 관리 권한이므로
AWS API 최소 권한과 별도로 관리한다.

## 5. Terraform 변경 사항

신규 파일:

- terraform/stub/iam_bastion_access.tf

관리 리소스:

- aws_iam_role.sanghoon_bastion_access
- aws_iam_role_policy.sanghoon_bastion_access

최초 Apply 결과:

    2 added, 0 changed, 0 destroyed.

## 6. 트러블슈팅

### 6-1. EICE Endpoint 조회 권한 누락

최초 EICE 접속 테스트에서 다음 오류가 발생했다.

    UnauthorizedOperation:
    ec2:DescribeInstanceConnectEndpoints

STS AssumeRole 및 SSH Key 검증은 성공했으나
AWS CLI의 EICE Endpoint 조회 권한이 누락되어 있었다.

기존 MFA 및 OpenTunnel 제한 정책을 유지하면서
서울 리전으로 제한된 조회 권한만 추가했다.

추가 Apply 결과:

    0 added, 1 changed, 0 destroyed.

IAM Policy Simulation:

- ap-northeast-2: allowed
- us-east-1: implicitDeny

Post-Apply Plan: No Changes.

### 6-2. Terraform Sensitive Metadata 변경

IAM Principal ARN을 변수로 분리하는 과정에서
sensitive 속성을 설정했다.

Terraform Plan에서 IAM Role 변경이 감지됐으나
Trust Policy JSON 비교 결과 실제 정책은 동일했다.

변경 원인을 분석한 후 sensitive 속성만 제거하고
로컬 tfvars 변수 분리 방식은 유지했다.

최종 Terraform Plan Exit Code: 0.

## 7. 실제 접속 검증

| 검증 항목 | 결과 |
|---|---|
| CloudShell AssumeRole | PASS |
| VMware AWS CLI 인증 | PASS |
| VMware AssumeRole | PASS |
| SSH Key Fingerprint | PASS |
| EICE Endpoint 조회 | PASS |
| Bastion-a SSH | PASS |
| Bastion-c SSH | PASS |
| Bastion-a sudo UID 0 | PASS |
| Bastion-c sudo UID 0 | PASS |

팀장 본인의 관리 환경에서
양쪽 Bastion에 대한 SSH 및 sudo 검증을 완료했다.

실제 접속 결과:

    whoami: sanghoon
    sudo -n id -u: 0
    PASS: SSH AND SUDO

최종 결과:

    EICE SSH TEST COMPLETE

## 8. 코드 리팩토링

공개 저장소에 외부 계정 식별 정보가 포함되지 않도록
Trusted Principal ARN을 로컬 변수로 분리했다.

EICE ARN 및 Bastion Private IP는
Terraform 리소스 속성을 참조하도록 개선했다.

리팩토링 결과:

- IAM Principal ARN 변수화
- EICE Endpoint ARN 리소스 참조
- Bastion-a Private IP 리소스 참조
- Bastion-c Private IP 리소스 참조
- 기존 MFA 및 OpenTunnel 조건 유지
- 실제 AWS 리소스 변경 없음

최종 Plan Exit Code: 0.

IAM Role의 inline_policy 조회값에 대한
State Drift는 관찰되었으나,
실제 AWS IAM 정책과 최종 Plan의 정책이 일치하고
추가 리소스 변경 계획은 없음을 검증했다.

리팩토링에 대한 추가 Apply는 수행하지 않았다.

## 9. 로컬 변수 설정

stub Terraform 실행 전 승인된 외부 IAM 사용자 ARN을
다음 로컬 파일에 설정해야 한다.

    terraform/stub/bastion_access.auto.tfvars

설정 예시:

    sanghoon_trusted_principal_arn = "arn:aws:iam::<ACCOUNT_ID>:user/<IAM_USER>"

예시의 값을 실제 승인된 사용자 정보로 교체한다.

이 변수는 필수 변수이며 실제 값은
GitHub에 등록하지 않는다.

기존 .gitignore의 *.tfvars 규칙으로 제외된다.

변수값이 없으면 Terraform Plan 및 Apply 실행 시
필수 변수 입력이 필요하다.

## 10. 운영 및 보안 주의 사항

- AWS 및 SSH 개인 인증정보 공유 금지
- WireGuard 개인키 공유 금지
- Terraform State 및 Plan 파일 공개 금지
- Terraform 로그 공개 전 민감 정보 검수
- Trust Policy 변경 전 승인된 사용자 확인
- Bastion 전체 sudo 권한은 신뢰된 관리자에게만 부여
- 기존 Active/Standby 운영 상태 유지
- VPN Peer 교체 시 양쪽 Bastion 설정 일관성 유지
- 키 교체 전 설정 백업 및 접속 경로 검증

## 11. 팀원 접속 권한 교체 업무 인계

공동 관리자 접속 검증 완료 후
기존 팀원의 VPN 및 SSH 키 교체 업무를
팀장에게 인계할 수 있도록 구성했다.

업무 인계 시 확인 사항:

- 기존 VPN IP 유지
- 신규 WireGuard 공개키 등록
- 신규 SSH 공개키 등록
- 양쪽 Bastion 영구 설정 일관성 유지
- Active Bastion VPN 연결 영향 최소화
- Standby Bastion 비활성 상태 유지
- DB-a/c SSH 접속 검증
- 교체 완료 후 기존 키 폐기

기존 키 유출이 의심되는 경우에는
해당 키를 우선 폐기한다.

실제 키 교체 및 DB 접속 검증 결과는
별도로 확인한다.

## 12. 참고 문서

- https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/permissions-for-ec2-instance-connect-endpoint.html
- https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/connect-using-eice.html
- https://developer.hashicorp.com/terraform/cli/commands/plan
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role
- https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy
