# CatTeam AWS 보안 분리 설계

- 작성일: 2026-12-01
- 작성자: 유성우
- 담당: A — AWS 인프라 및 Terraform

## 1. 작업 목적

기존 Security Group 구조를 유지하면서 Bastion 초기 관리 접속의 보안을 강화하고 WireGuard VPN 게이트웨이 구성을 준비한다.

## 2. 보안 설계 원칙

- 최소 권한 원칙 적용
- Public, App, Data 계층 분리
- Private EC2의 외부 직접 접근 제한
- Security Group 참조 기반 내부 통신
- 승인된 관리자만 초기 SSH 접속 허용
- 팀원별 VPN 인증 및 접근 권한 분리

## 3. 주요 통신 정책

| 출발지 | 목적지 | 포트 | 용도 |
|---|---|---|---|
| 승인된 관리자 IP | Bastion | TCP 22 | 초기 관리 접속 |
| VPN 사용자 | Bastion | UDP 51820 | WireGuard |
| Bastion | App | TCP 22 | SSH 및 Ansible |
| Bastion | DB | TCP 22, 5432 | DB 관리 |
| Bastion | Monitoring | TCP 22, 3000, 9090 | 관제 관리 |
| ALB | App | TCP 80 | 웹 요청 전달 |
| App | DB | TCP 5432 | PostgreSQL |
| Monitoring | App | TCP 9100, 9113 | 지표 수집 |
| Monitoring | DB | TCP 9100, 9187 | 지표 수집 |

App 및 ALB 관련 보안 규칙은 B 담당 Terraform과 연동한다.

## 4. Bastion 초기 SSH 접근 제한

security.tf에 bastion_ssh_allowed_cidrs 변수를 추가한다.

- 기본값: 빈 집합
- IPv4 /32 주소만 입력 허용
- 승인된 관리자 IP마다 SSH 인바운드 규칙 생성
- VPN 관리 접속 검증 후 임시 SSH 규칙 제거

기존에 AWS 콘솔에서 수동으로 생성한 SSH 규칙은 별도로 확인해야 한다.

## 5. VPN 게이트웨이 설정

기존 Bastion EC2에 source_dest_check = false 설정을 추가한다.

이후 WireGuard 설치, IP Forwarding, MASQUERADE 및 사용자별 방화벽 정책을 적용할 예정이다.

## 6. 변경 파일

- terraform/stub/main.tf
- terraform/stub/security.tf

## 7. 검증 결과

- Terraform v1.17.1
- AWS Provider v6.74.0
- terraform fmt 완료
- terraform validate 성공
- 실제 AWS apply 미실행

## 8. 향후 작업

- WireGuard 서버 및 클라이언트 설정
- 팀원별 VPN 키 및 접근 권한 분리
- IAM 최소 권한 정책
- S3 백업 보안 정책
- Route 53 DNS 연동

## 9. 주의사항

기존 AWS 리소스와 Terraform State를 확인한 후 변경 사항을 적용한다.

AWS 인증정보, SSH 개인키, WireGuard 개인키 및 실제 terraform.tfvars는 GitHub에 업로드하지 않는다.

현재 문서는 로컬 코드 개발 및 목표 보안 설계에 관한 문서이며 실제 AWS 통신 검증은 아직 완료되지 않았다.