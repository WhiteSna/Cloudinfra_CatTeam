# AWS 인프라 실제 구축 가이드

## 1. 작업 개요

- 작업일: 2026-12-02
- 담당: A (유성우)
- 프로젝트: CatTeam 단축 URL 서비스
- AWS Region: ap-northeast-2
- 구축 방식: Terraform IaC
- 테스트 환경: 개인 AWS Free Plan 계정

## 2. 개발 환경

| 항목 | 구성 |
|---|---|
| 관리 서버 | VMware url-mgmt |
| OS | Rocky Linux 8.10 |
| Terraform | 1.17.1 |
| AWS CLI | 2.42.7 |
| AWS Provider | 6.74.0 |
| 개발 도구 | VS Code Remote SSH |
| 작업 경로 | ~/CatTeam-A/terraform/stub |

## 3. AWS 인증 구성

장기 Access Key를 별도로 생성하지 않고
AWS CLI 브라우저 로그인 기반 임시 자격 증명을 사용한다.

```bash
aws login --remote --profile catteam-test

aws configure set credential_process \
  "aws configure export-credentials --profile catteam-test --format process" \
  --profile catteam-terraform

aws configure set region ap-northeast-2 \
  --profile catteam-terraform

export AWS_PROFILE=catteam-terraform
export AWS_PAGER=""

aws configure list
aws sts get-caller-identity
```

### 검증 결과

- AWS CLI 브라우저 인증 성공
- credential_process 기반 임시 자격 증명 연동 성공
- Terraform AWS Provider 인증 성공
- 서울 리전 및 대상 계정 확인
- 장기 Access Key를 Terraform 코드에 저장하지 않음

인증 URL, 인증 코드 및 자격 증명은 공유하지 않는다.

## 4. 구축 전 검증

- 기존 VPC 및 EC2 확인
- NAT Gateway 및 Elastic IP 확인
- 기존 SSH Key Pair 이름 충돌 확인
- S3 Bucket 확인
- ALB 및 Auto Scaling Group 확인
- Terraform State 존재 여부 확인
- Ubuntu 및 Rocky Linux AMI 조회
- t3.micro 및 t3.small FreeTierEligible 확인
- Terraform fmt 및 validate 성공

기존 수업용 리소스는 변경하거나 삭제하지 않았다.

FreeTierEligible은 모든 리소스가 무료라는 의미가 아니다.

## 5. 네트워크 구성

VPC CIDR: 10.0.0.0/16

| Subnet | AZ | CIDR |
|---|---|---|
| Public-a | ap-northeast-2a | 10.0.0.0/24 |
| Public-c | ap-northeast-2c | 10.0.1.0/24 |
| App-a | ap-northeast-2a | 10.0.10.0/24 |
| App-c | ap-northeast-2c | 10.0.11.0/24 |
| Data-a | ap-northeast-2a | 10.0.100.0/24 |
| Data-c | ap-northeast-2c | 10.0.101.0/24 |

### 라우팅 설계

- Public Subnet은 Internet Gateway 사용
- Private Subnet은 NAT Gateway 사용
- AZ별 Private Route Table 분리
- 비용 절감을 위해 NAT-a만 생성
- NAT-c는 필요 시 선택적으로 생성 가능
- S3 Gateway Endpoint로 S3 접근 경로 구성

단일 NAT Gateway 구성은 완전한 AZ 장애 대응 구조가 아니다.

## 6. Terraform Plan 및 Apply

아래 명령어는 신규 구축 시 사용하는 절차이다.
기존 환경에 재적용할 경우 State와 변경 계획을 먼저 확인한다.

```bash
cd ~/CatTeam-A/terraform/stub

export AWS_PROFILE=catteam-terraform
umask 077

terraform init
terraform fmt -check
terraform validate

aws sts get-caller-identity
terraform workspace show

export MY_PUBLIC_IP="$(curl -4 -fsS \
  --max-time 15 https://checkip.amazonaws.com)"

echo "${MY_PUBLIC_IP}/32"
```

공인 IPv4 주소가 정상적으로 조회됐는지 확인한 후 진행한다.

```bash
git check-ignore -v tfplan terraform.tfstate

terraform plan \
  -input=false \
  -var="bastion_ssh_allowed_cidrs=[\"${MY_PUBLIC_IP}/32\"]" \
  -var="enable_nat_c=false" \
  -out=tfplan

terraform show -no-color tfplan
```

### 실제 Plan 결과

    Plan: 54 to add, 0 to change, 0 to destroy.

계정, State, 변경 계획, 비용 및 팀원 협의 결과를
확인한 이후에만 Apply를 실행한다.

```bash
terraform apply tfplan
```

저장된 Plan을 적용하면 별도 승인 질문 없이 실행된다.

### 실제 Apply 결과

    Apply complete! Resources: 54 added, 0 changed, 0 destroyed.

## 7. 생성 리소스

| 리소스 | 수량 |
|---|---:|
| VPC | 1 |
| Subnet | 6 |
| Internet Gateway | 1 |
| NAT Gateway | 1 |
| Elastic IP | 2 |
| Route Table | 3 |
| Route Table Association | 6 |
| EC2 | 4 |
| Security Group | 3 |
| Security Group Rules | 24 |
| EC2 Key Pair | 1 |
| S3 Bucket | 1 |
| S3 Gateway Endpoint | 1 |
| 합계 | 54 |

## 8. EC2 구축 결과

| 서버 | OS | Type | Private IP | AZ |
|---|---|---|---|---|
| Bastion-a | Ubuntu 22.04 | t3.micro | 10.0.0.27 | 2a |
| DB-a | Rocky Linux 8.10 | t3.micro | 10.0.100.160 | 2a |
| DB-c | Rocky Linux 8.10 | t3.micro | 10.0.101.62 | 2c |
| Monitoring-c | Rocky Linux 8.10 | t3.small | 10.0.11.39 | 2c |

위 Private IP는 이번 테스트 환경의 실제 할당 결과이다.
재구축 시 변경될 수 있다.

### 검증 명령어

```bash
terraform state list
terraform output

aws ec2 describe-instances \
  --filters "Name=vpc-id,Values=$(terraform output -raw vpc_id)" \
  --query 'Reservations[].Instances[].{Name:Tags[?Key==`Name`]|[0].Value,State:State.Name,PrivateIP:PrivateIpAddress,PublicIP:PublicIpAddress}' \
  --output table

chmod 600 terraform.tfstate tfplan
```

### 검증 결과

- Terraform State 항목 56개 확인
- 관리 리소스 54개 및 AMI 조회 데이터 소스 포함
- EC2 4대 running 상태 확인
- Bastion에만 공인 IP 할당
- DB 및 Monitoring 공인 IP 미할당 확인

## 9. Bastion SSH 접속

```bash
export BASTION_IP="$(terraform output -raw bastion_public_ip)"

ssh -i ~/.ssh/catteam_aws \
  -o IdentitiesOnly=yes \
  ubuntu@"$BASTION_IP"
```

최초 접속 시 SSH Host Key Fingerprint를
신뢰할 수 있는 AWS 콘솔 정보와 대조한다.

### 접속 검증 결과

- SSH Key Pair 인증 성공
- Ubuntu 22.04.5 LTS 접속 성공
- ens5 네트워크 인터페이스 확인
- 인터넷 연결 및 Elastic IP 확인

## 10. 보안 및 비용 관리

- Bastion 초기 SSH는 승인된 IPv4 /32만 허용
- Private EC2는 공인 IP 없이 운영
- Terraform State 및 Plan 파일 Git 제외
- SSH 개인키 및 AWS 인증정보 Git 제외
- NAT Gateway 및 Elastic IP 비용 지속 발생 주의
- EC2 중지 상태에서도 EBS 비용 발생 가능
- 팀원 협의 없이 기존 리소스를 삭제하지 않음
- 실제 백업 저장 전 S3 force_destroy 설정 개선 필요

## 11. 후속 작업

- 팀원별 WireGuard 및 SSH 권한 분리
- IAM Role 및 최소 권한 설계
- S3 백업 정책 및 복구 테스트
- Route 53 DNS 구성
- ALB 및 ASG 연동
- DB Active-Standby 구성 및 검증
- Bastion 이중화 및 장애 전환 설계
- Terraform Remote State 관리 검토

## 관련 문서

- [관리 서버 구축](01-management-setup.md)
- [네트워크 라우팅](02-network-routing.md)
- [보안 설계](03-security-design.md)
- [SSH Key Pair](04-ssh-keypair-setup.md)
- [WireGuard VPN](06-wireguard-setup.md)
