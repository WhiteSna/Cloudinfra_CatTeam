# CatTeam AWS 관리 서버 개발 환경 구축 가이드

- 작성일: 2026-12-01
- 작성자: 유성우
- 담당: A - AWS 인프라 및 IaC
- 프로젝트: 단축 URL 서비스 자동 배포 및 통합 모니터링

## 1. 구축 목적

VMware 기반 관리 서버에서 Terraform, AWS CLI,
Git, Ansible을 활용해 AWS 인프라를 구축하고 관리한다.

## 2. 실습 환경

| 항목 | 환경 |
|---|---|
| 가상화 | VMware |
| OS | Rocky Linux 8.10 |
| Architecture | x86_64 |
| Hostname | url-mgmt |
| 개발 도구 | VS Code Remote SSH |
| AWS Region | ap-northeast-2 |
| Git | 2.43.7 |
| AWS CLI | 2.42.7 |
| Terraform | 1.17.1 |

관리 서버의 IP와 사용자 계정은 각자의 환경에 맞게 설정한다.

## 3. Git 설치 확인

```bash
git --version
```

Git이 설치되지 않은 경우:

```bash
sudo dnf install -y git
```

## 4. 팀 저장소 다운로드

```bash
git clone --branch main https://github.com/WhiteSna/Cloudinfra_CatTeam.git ~/CatTeam-A
cd ~/CatTeam-A
git status
git branch -a
```

각자 본인의 담당 브랜치에서 작업한다.

A 담당 브랜치:

```bash
git switch feat/yoosungwoo-aws-infra
```

## 5. Terraform 설치 준비

HashiCorp 공식 패키지 저장소를 이용한다.

```bash
sudo dnf install -y yum-utils
sudo yum-config-manager --add-repo https://rpm.releases.hashicorp.com/RHEL/hashicorp.repo
dnf list --showduplicates terraform
sudo dnf install -y terraform-1.17.1
```

팀 Terraform 코드의 required_version 조건과
설치 가능한 버전을 확인한 후 설치한다.

```bash
terraform version
```

A 담당 환경에서 Terraform v1.17.1 설치 및 실행을 확인하였다.

## 6. AWS CLI v2 설치

```bash
sudo dnf install -y curl unzip
uname -m
```

아래 설치 파일은 x86_64 환경 기준이다.

```bash
mkdir -p ~/Downloads/awscli-install
cd ~/Downloads/awscli-install

curl -fL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o awscliv2.zip

unzip -q awscliv2.zip
sudo ./aws/install
aws --version
```

A 담당 설치 검증 결과:

```text
aws-cli/2.42.7 Python/3.14.10
Linux/4.18.0-553.el8_10.x86_64 exe/x86_64.rocky.8
```

## 7. 최종 확인

```bash
cd ~/CatTeam-A

hostname
pwd
git branch --show-current
git status
git --version
terraform version
aws --version
```

## 8. 보안 및 주의사항

- AWS 계정 인증정보는 개인별로 발급받아 관리한다.
- Access Key, Secret Key, SSH 개인키를 GitHub에 올리지 않는다.
- Terraform State와 실제 비밀번호가 포함된 tfvars를 공개하지 않는다.
- 팀 합의 전 terraform apply 및 destroy를 실행하지 않는다.
- 실제 AWS 인프라는 팀 공용 환경에서 중복 없이 구축한다.

## 9. 현재 작업 결과

- [x] VMware 관리 서버 준비
- [x] VS Code Remote SSH 접속
- [x] Git 설치 확인
- [x] 팀 저장소 Clone
- [x] AWS CLI v2 설치
- [x] Terraform 설치 버전 최종 확인
- [x] A 담당 브랜치 최종 확인
- [ ] AWS 인증 및 권한 검증
- [ ] Terraform 인프라 코드 검증

## 10. 다음 작업

AWS 인증 및 Terraform 검증을 완료한 후
이한님이 작성한 stub 인프라 코드를 인수하여 개발한다.
