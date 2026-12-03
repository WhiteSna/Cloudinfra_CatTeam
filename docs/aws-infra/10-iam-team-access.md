# AWS IAM 팀원 계정 및 CLI 인증

## 1. 작업 개요

- 작업일: 2026-12-03
- 담당: A
- 대상: B 담당 HA 인프라 엔지니어
- 관리자 계정 공유 없이 독립 인증 제공

## 2. 계정 구성

- 개별 IAM User 생성
- Console Access 활성화
- 최초 로그인 시 비밀번호 변경 요구
- 본인 MFA 등록 정책 구성
- MFA 등록 확인 후 관리형 정책 연결
- 장기 Access Key 미발급

## 3. 연결된 정책

| AWS 관리형 정책 | 목적 |
|---|---|
| AmazonEC2FullAccess | EC2 및 관련 인프라 관리 |
| ElasticLoadBalancingFullAccess | ALB 관리 |
| AutoScalingFullAccess | Auto Scaling 관리 |
| CloudWatchFullAccessV2 | 모니터링 및 Alarm 관리 |
| AmazonSNSFullAccess | 알림 관리 |
| SignInLocalDevelopmentAccess | CLI 로그인 |
| IAMUserChangePassword | 본인 비밀번호 변경 |

CatTeamSelfMFA 인라인 정책을 별도로 구성하였다.

## 4. CLI 인증 안내

팀원 VMware에서 실행할 인증 절차:

    aws --version
    aws configure set region ap-northeast-2 --profile team-login
    aws login --remote --profile team-login

브라우저에서 본인 IAM 계정 및 MFA를 인증한다.

Terraform 인증 연동:

    aws configure set credential_process "aws configure export-credentials --profile team-login --format process" --profile team-terraform
    aws configure set region ap-northeast-2 --profile team-terraform
    export AWS_PROFILE=team-terraform
    export AWS_PAGER=""
    aws sts get-caller-identity

프로파일 이름은 예시이다.
실제 자격 증명 출력 및 공유는 금지한다.

## 5. 실제 검증 결과

| 항목 | 결과 |
|---|---|
| IAM 사용자 | 생성 완료 |
| Console Access | 활성화 |
| MFA 등록 | 1개 |
| 관리형 정책 | 7개 |
| 인라인 정책 | 1개 |
| 장기 Access Key | 0개 |
| 팀원 CLI 인증 | 검증 예정 |
| HA Terraform Apply | 미수행 |

## 6. 보안 한계 및 개선

- AdministratorAccess 미부여
- 서비스별 FullAccess는 프로젝트 리소스에만 한정되지 않음
- 리소스 삭제 및 추가 비용 발생 가능
- MFA 등록과 API 요청의 MFA 강제는 별개
- 엄격한 최소 권한 및 역할 기반 접근 개선 필요
- 프로젝트 종료 시 정책과 활성 세션 회수
- ACM, Route53 및 S3 Role 권한 별도 검토

## 7. 참고 문서

- https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-sign-in.html
- https://docs.aws.amazon.com/aws-managed-policy/latest/reference/AmazonEC2FullAccess.html
