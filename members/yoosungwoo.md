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

## 2026-12-01 — AWS 보안 분리 설계

### 완료 작업
- PR #13 main 반영 확인
- 최신 main 브랜치 동기화
- 기존 Bastion, DB, Monitoring Security Group 분석
- 서버별 허용 통신 정책 설계
- 관리자 IPv4 /32 기반 Bastion SSH 접근 제한 코드 작성
- SSH 허용 CIDR 입력값 검증 기능 추가
- Bastion Source/Destination Check 비활성화 설정
- terraform fmt 및 validate 성공
- 준우님 AWS Ansible Pull 플레이북 연동 요구사항 검토

### 관련 문서
[보안 분리 설계 가이드](../docs/aws-infra/03-security-design.md)

### 다음 작업
- WireGuard VPN 설치 및 설정 자동화
- 팀원별 VPN 접근 권한 분리
- IAM Role 및 DB 인증정보 전달 구조 설계
- S3 백업 및 Route 53 구성

### 현재 상태
보안 관련 Terraform 코드 개발 및 로컬 검증 완료. 실제 AWS 적용 및 접속 검증 예정.

## 2026-12-02 — AWS SSH Key Pair 자동 등록

### 작업 내용

- 로컬 main 및 A 담당 브랜치 최신화
- 최신 main 커밋 df43eea 반영
- 팀원의 ALB health check 관련 변경사항 반영
- 이한님 전달 SSH Key Pair 코드 검토
- key_pair.tf 신규 작성
- SSH 공개키 경로 변수화
- DB, Monitoring, Bastion EC2 Key Pair 참조 변경
- HA 연동용 key_name Output 추가
- SSH Key Pair 구축 가이드 작성

### 검증 결과

- Git fast-forward merge 성공
- 기존 SSH 공개키 Fingerprint 일치
- terraform fmt 완료
- terraform validate 성공

### 미완료 및 후속 작업

- AWS CLI 개인 계정 인증
- Terraform State 및 비용 확인
- Terraform plan 및 apply
- Bastion SSH 접속 검증
- WireGuard 서버 구축 및 VPN 연결
- AWS Organizations 도입 여부 팀 협의

### 변경 목적

기존 AWS 계정에 종속된 SSH Key Pair 설정을
재사용 가능한 Terraform 코드로 개선하였다.

## 2026-12-02 — AWS 실제 구축 및 WireGuard VPN 검증

### 작업 목표

Terraform 기반 AWS 인프라 실제 구축 및 VMware 관리 서버와
AWS Private Network 간 보안 관리 접속 환경 구현.

### AWS 인프라 완료 작업

- PR #16 main 병합 및 로컬 반영 (9fd3229)
- 개인 AWS Free Plan 테스트 계정 사용
- AWS CLI 브라우저 기반 임시 자격 증명 인증
- credential_process 기반 Terraform 인증 연동
- 기존 AWS 리소스 및 Terraform State 확인
- Ubuntu 22.04 및 Rocky Linux 8.10 AMI 조회
- t3.micro 및 t3.small 인스턴스 조회
- 관리자 공인 IPv4 /32 기반 SSH 접근 설정
- Terraform Plan 및 Apply 성공
- AWS 리소스 54개 신규 생성
- Multi-AZ VPC 및 Subnet 6개 구축
- NAT Gateway 및 AZ별 Route Table 구축
- Bastion, DB 2대, Monitoring EC2 구축
- S3 Bucket 및 Gateway Endpoint 생성
- EC2 4대 running 상태 검증
- Terraform State 및 Plan 파일 권한 보호
- Bastion SSH 공개키 인증 성공

### WireGuard VPN 완료 작업

- AWS Ubuntu Bastion WireGuard 설치
- WireGuard 서버 전용 Key Pair 생성
- VMware 기존 클라이언트 Key Pair 검증
- VPN 네트워크 주소 충돌 확인
- WireGuard Server 및 Client 설정
- IP Forwarding 활성화
- MASQUERADE 구성
- iptables 기반 VPN 사용자 접근 제어 구성
- Split Tunnel 구성
- WireGuard Handshake 성공
- Private EC2 3대 SSH 접속 성공
- 미허용 TCP 포트 차단 검증
- systemd 기반 양쪽 VPN 자동 실행 설정
- sysctl 기반 IP Forwarding 영구 설정
- Bastion 재부팅 자동 복구 테스트
- 재부팅 후 방화벽 및 NAT 자동 복구 검증

### 실제 검증 결과

| 검증 항목 | 결과 |
|---|---|
| Terraform Apply | 54 added, 0 changed, 0 destroyed |
| Terraform State 항목 | 56 |
| EC2 구축 | 4대 |
| VPN 최초 Ping | 4/4 성공 |
| VPN 최초 평균 RTT | 6.152ms |
| 정상 상태 패킷 손실률 | 0% |
| Private EC2 SSH | 3/3 성공 |
| 미허용 포트 접근 제한 | TCP 5432, 3000 |
| Bastion 재부팅 복구 응답 간격 | 17.372초 |
| 재부팅 테스트 전송/수신 | 48/32 |
| 재부팅 테스트 손실 패킷 | 16 |
| 재부팅 후 Private EC2 SSH | 3/3 성공 |
| WireGuard 자동 복구 | 성공 |
| IP Forwarding 자동 복구 | 성공 |
| iptables 및 NAT 자동 복구 | 성공 |
| 재부팅 후 DROP 카운터 | 0 -> 6 packets |

### 트러블슈팅

- Bastion 재부팅 직후 SSH Connection refused 발생
- 재접속 실패 상태에서 관리 서버에 검증 명령어 실행
- hostname 및 프롬프트로 실행 대상 확인
- Bastion 정상 접속 이후 방화벽 및 NAT 재검증
- 수동 WireGuard 종료 후 systemd 서비스로 전환

### 기술적 성과

- Terraform 기반 실제 클라우드 인프라 프로비저닝
- VMware와 AWS를 연결하는 하이브리드 관리 네트워크 구현
- VPN Peer 및 목적지 포트 기반 네트워크 접근 제어 구현
- Private EC2 관리 접속 및 차단 정책 실측 검증
- 단일 Bastion 재부팅 시 VPN 자동 복구 검증
- 서비스 부팅 로그 및 패킷 카운터 기반 검증 근거 확보

### 관련 문서

- [AWS 실제 인프라 구축 가이드](../docs/aws-infra/05-aws-deployment.md)
- [WireGuard VPN 구축 및 복구 가이드](../docs/aws-infra/06-wireguard-setup.md)

### 후속 작업

- 팀원별 독립적인 VPN Peer 및 SSH 사용자 구성
- IAM 최소 권한 정책 및 Role 설계
- S3 백업 보호 정책 및 실제 복구 검증
- Route 53 DNS 구성
- B 담당 ALB 및 ASG 연동
- DB Active-Standby 복제 및 장애 전환 검증
- Bastion 이중화 및 장애 전환 설계
- WireGuard 설정 자동화
- Terraform Remote State 관리 검토
- AWS 리소스 유지 비용 및 팀 계정 운영 방식 협의

### 현재 상태

AWS 기반 인프라 및 단일 Bastion VPN 구축과
재부팅 복구 테스트 완료.

Bastion HA, 팀원별 권한 분리, DB 복제,
전체 서비스 통합 구축은 후속 작업으로 진행한다.


## 2026-12-03 — 팀원별 접근 제어 및 AWS 인프라 확장

### 작업 목표

팀원별 독립적인 AWS 개발 환경을 제공하고
VPN, Linux SSH, IAM 접근 권한을 분리한다.

### WireGuard VPN 및 네트워크

- 팀원 5명의 독립적인 VPN Peer 구성
- 사용자별 VPN IP 및 공개키 등록
- 목적지 및 포트 기반 iptables 접근 제어
- Default Deny 및 Peer별 MASQUERADE 구성
- 런타임 정책과 영구 설정 동시 관리
- WireGuard 설정 변경 전 백업 수행

### Linux SSH 및 Monitoring

- Monitoring 및 DB 담당자 개별 SSH 계정 생성
- Ed25519 공개키 인증 구성
- authorized_keys 파일 권한 및 SELinux 검증
- SSH 인증 로그와 공개키 Fingerprint 비교
- Monitoring 담당자 sudo 권한 부여
- Grafana 3000 및 Prometheus 9090 VPN 정책 추가
- DB 및 Bastion Exporter 통신 정책 유지

### AWS IAM

- HA 담당 전용 IAM User 생성
- Console Access 활성화
- 최초 로그인 비밀번호 변경 설정
- 본인 MFA 등록 정책 구성
- MFA 확인 후 서비스별 FullAccess 부여
- 장기 Access Key 미발급
- CLI 및 Terraform 임시 자격 증명 연동 안내

### Terraform 인프라 업데이트

- PR #18 및 #19 변경 사항 확인
- Git Fast-forward Merge
- Terraform State 백업 및 Validate
- 기존 Bastion 관리자 SSH 허용 변수 유지
- DB 복제용 TCP 5432 Inbound 및 Outbound 추가
- S3 백업 버킷 30일 Lifecycle 적용
- 저장된 Plan 파일 기반 Apply
- AWS CLI 기반 적용 결과 교차 검증
- 기존 VPN 및 SSH 연결 재검증
- PR #20 코드 동기화 완료

### 실제 검증 결과

| 검증 항목 | 결과 |
|---|---|
| 팀원 VPN Handshake | 5/5 확인 |
| Monitoring 담당자 SSH | 성공 |
| DB 담당자 SSH | 2/2 성공 |
| Monitoring sudo | root 확인 |
| Terraform Plan | 3 added, 0 changed, 0 destroyed |
| Terraform Apply | 3 added, 0 changed, 0 destroyed |
| DB 복제 SG | Inbound/Outbound 확인 |
| S3 Lifecycle | Enabled, 30일 |
| 관리자 VPN Ping | 4/4 성공 |
| 평균 RTT | 5.920ms |
| 패킷 손실률 | 0% |
| 관리자 Private EC2 SSH | 3/3 성공 |
| HA 담당 IAM 관리형 정책 | 7개 |
| HA 담당 MFA | 1개 |
| HA 담당 장기 Access Key | 0개 |

### 기술적 성과

- 팀원별 독립적인 VPN 및 SSH 인증 환경 구성
- 네트워크, OS, IAM 계층별 접근 제어
- 기존 AWS 리소스 교체 없이 인프라 변경 적용
- Terraform State 및 AWS 실제 설정 교차 검증
- 변경 전 백업 및 변경 후 접속 검증 절차 수행

### 관련 문서

- [팀원별 VPN 접근 제어](../docs/aws-infra/07-team-vpn-access.md)
- [Linux SSH 및 권한 분리](../docs/aws-infra/08-linux-access-control.md)
- [Monitoring 네트워크 정책](../docs/aws-infra/09-monitoring-network-access.md)
- [IAM 팀원 계정 및 CLI 인증](../docs/aws-infra/10-iam-team-access.md)
- [Terraform Stub 업데이트](../docs/aws-infra/11-stub-infra-update.md)

### 현재 한계

- 단일 Bastion 구조이며 HA 미구현
- 팀원별 정책 확장 후 전체 재부팅 검증 미수행
- FullAccess 및 sudo 권한은 엄격한 최소 권한이 아님
- 모든 AWS API 요청에 MFA 강제 정책은 미적용
- Grafana 및 Prometheus 서비스 연결 검증 예정
- PostgreSQL 복제 및 S3 백업 복구 미구현
- HA 담당 CLI 및 Terraform 인증 결과 확인 예정

### 후속 작업

- HA 담당 AWS 인증 및 Terraform Plan 검증
- DB 담당 sudo 권한 요구사항 확인
- App VPN 및 SSH 접근 제어
- ASG 인스턴스 계정 초기화 자동화
- S3 백업 전용 IAM Role
- Route53 및 HTTPS 연동
- Bastion 이중화 및 장애 전환
- 전체 인프라 통합 테스트
- 프로젝트 종료 후 권한 회수 및 비용 정리

### 현재 상태

기본 AWS 인프라 및 팀원별 관리 접근 환경 구축 완료.
HA, DB 복제, 자동 배포, 통합 모니터링은
팀원별 후속 작업과 연동하여 진행한다.
