## 2026-12-01 — AWS 인프라 개발 환경 구축

### 작업 목표
A 담당 AWS 인프라 및 Terraform 개발 환경 구축과 팀 협업 환경 준비

### 완료 작업
- VMware Rocky Linux 8.10 관리 서버 활용
- VS Code Remote SSH 개발 환경 구성
- Git 2.43.7 설치 확인
- CatTeam-A 전용 작업 디렉터리 생성
- 팀 공용 GitHub 저장소 Clone
- feat/yoosungwoo-aws-infra 작업 브랜치 전환
- Terraform v1.17.1 설치 및 검증
- AWS CLI v2.42.7 설치 및 검증
- 이한님 인프라 설계서 v3 검토
- A/B Terraform 업무 범위 및 Output 연동 구조 확인
- 팀원용 관리 서버 개발 환경 구축 가이드 작성

### 개발 환경

| 항목 | 구성 |
|---|---|
| OS | Rocky Linux 8.10 |
| 관리 서버 | url-mgmt |
| 개발 도구 | VS Code Remote SSH |
| Git | 2.43.7 |
| Terraform | 1.17.1 |
| AWS CLI | 2.42.7 |
| AWS Region | ap-northeast-2 |
| 작업 브랜치 | feat/yoosungwoo-aws-infra |

### 다음 작업
- AWS 계정 및 인증 방식 협의
- 기존 stub Terraform 코드 인수 및 분석
- Terraform State 관리 방식 확정
- VPC, Subnet, IGW, NAT, Route Table 구축
- Security Group 및 EC2 구축
- WireGuard VPN 구성
- IAM, S3, Route 53 구축
- B 담당 ALB 및 ASG 연동

### 관련 문서
[관리 서버 개발 환경 구축 가이드](../docs/aws-infra/01-management-setup.md)

### 현재 상태
로컬 개발 환경 구축 완료.
AWS 인증 및 실제 클라우드 리소스 구축 전.


## 2026-12-01 — AWS 네트워크 라우팅 최적화

### 작업 목적
기존 AWS 인프라 구조를 유지하면서 AZ별 라우팅을 분리하고, NAT Gateway를 선택적으로 생성하여 비용 및 가용성을 개선한다.

### 완료 작업
- 최신 main 브랜치 동기화 (419e697)
- Terraform 및 AWS 인증정보 보호를 위한 .gitignore 보완
- 기존 stub Terraform 코드 인수
- AWS Provider v6.74.0 초기화
- Terraform Provider Lock 파일 생성
- 기존 코드 terraform validate 성공
- 기준 코드 Commit 생성 (364749e)
- AZ-c 전용 Private Route Table 추가
- enable_nat_c 변수를 통한 NAT-c 및 EIP 조건부 생성
- Private Subnet 4개의 AZ별 Route Table 연결
- S3 Gateway Endpoint에 두 Private Route Table 연결
- 변경 코드 terraform fmt 및 validate 성공

### 변경 파일
- terraform/stub/main.tf
- terraform/stub/network_az_c.tf
- terraform/stub/.terraform.lock.hcl
- .gitignore

### 검증 결과
- Terraform 문법 및 구성 검증 성공
- 기존 VPC, Subnet, EC2 선언 유지
- 평상시 NAT-a 1개 사용하도록 기본값 설정
- 실제 AWS 리소스 변경 없음

### 관련 문서
[네트워크 라우팅 최적화 가이드](../docs/aws-infra/02-network-routing.md)

### 다음 작업
- Security Group 보안 분리 설계
- WireGuard VPN 설치 및 접속 자동화
- IAM Role 및 S3 백업 정책
- Route 53 DNS 구성
- AWS 인증 및 기존 Terraform State 확보 후 실제 적용 검증