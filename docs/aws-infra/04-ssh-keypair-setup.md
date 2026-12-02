# 04. AWS EC2 SSH Key Pair 자동 등록

## 1. 구축 목적

기존 Terraform 코드에서는 AWS에 미리 등록된
ec2-key-seoul 키 페어를 사용했다.

이를 Terraform 기반 공개키 자동 등록 방식으로 개선하여
다른 AWS 계정에서도 인프라를 재구축할 수 있도록 한다.

## 2. 변경 파일

- terraform/stub/main.tf
- terraform/stub/key_pair.tf

## 3. SSH 키 생성

기존 SSH 키가 없다면 다음 명령어를 실행한다.

    ssh-keygen -t ed25519 -f ~/.ssh/catteam_aws -C "catteam-aws"

기존 키가 존재하면 덮어쓰지 않는다.

## 4. SSH 키 파일

- 개인키: ~/.ssh/catteam_aws
- 공개키: ~/.ssh/catteam_aws.pub

공개키의 Fingerprint 확인:

    ssh-keygen -lf ~/.ssh/catteam_aws.pub

개인키는 GitHub 또는 다른 팀원에게 공유하지 않는다.

## 5. Terraform 구성

key_pair.tf에서 admin_public_key_path 변수를 통해
관리자의 SSH 공개키 경로를 지정한다.

기본 경로:

    ~/.ssh/catteam_aws.pub

Terraform은 공개키를 읽어 catteam-admin이라는
AWS EC2 Key Pair를 등록한다.

DB, Monitoring, Bastion EC2는 다음 값을 참조한다.

    aws_key_pair.admin.key_name

HA 모듈 연동을 위해 key_name Output을 제공한다.

## 6. 코드 검증

    cd ~/CatTeam-A/terraform/stub
    terraform fmt -check
    terraform validate

다른 공개키 경로를 사용한다면 plan 단계에서
admin_public_key_path 변수를 지정한다.

## 7. 검증 결과

2026-12-02 기준:

- 기존 SSH 공개키 Fingerprint 확인 완료
- Key Pair 등록 코드 작성 완료
- DB, Monitoring, Bastion 참조 변경 완료
- terraform fmt 완료
- terraform validate 성공

실제 AWS plan 및 apply는 아직 수행하지 않았다.

## 8. 보안 및 주의사항

- 개인키를 공유하거나 GitHub에 업로드하지 않는다.
- 기존 EC2의 key_name 변경은 인스턴스 교체를
  유발할 수 있으므로 Terraform plan을 확인한다.
- 기존 AWS 계정과 신규 테스트 계정의 State를 혼용하지 않는다.
- Bastion SSH 접속은 승인된 공인 IP /32만 허용한다.
- 팀원별 SSH 계정 및 키 분리는 후속 작업에서 진행한다.
