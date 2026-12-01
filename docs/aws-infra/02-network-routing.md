# CatTeam AWS 네트워크 라우팅 최적화

- 작성일: 2026-12-01
- 작성자: 유성우
- 담당: A — AWS 인프라 및 Terraform

## 1. 작업 목적

평상시에는 NAT Gateway 1개를 사용하여 비용을 절감하고, 최종 시연 시에는 AZ-c에 NAT Gateway를 추가할 수 있도록 Terraform 코드를 개선한다.

## 2. 기존 구성

- VPC: 10.0.0.0/16
- Availability Zone: ap-northeast-2a, ap-northeast-2c
- Public Subnet: 2개
- Private App Subnet: 2개
- Private Data Subnet: 2개
- NAT Gateway: AZ-a 1개
- Private Route Table: 1개

기존에는 모든 Private Subnet이 하나의 Route Table과 NAT Gateway를 공유했다.

## 3. 개선 내용

- AZ별 Private Route Table 분리
- enable_nat_c 변수 추가
- NAT-c 및 Elastic IP 조건부 생성
- Private Subnet의 AZ별 Route Table 연결
- S3 Gateway Endpoint에 두 Private Route Table 연결
- 기존 VPC, Subnet, EC2 및 Output 선언 유지

## 4. Subnet별 라우팅

| Subnet | CIDR | Route Table |
|---|---|---|
| App-a | 10.0.10.0/24 | private_rt |
| App-c | 10.0.11.0/24 | private_rt_c |
| Data-a | 10.0.100.0/24 | private_rt |
| Data-c | 10.0.101.0/24 | private_rt_c |

## 5. NAT Gateway 동작 모드

| 변수 | NAT 구성 |
|---|---|
| enable_nat_c = false | NAT-a 1개 공유 |
| enable_nat_c = true | NAT-a, NAT-c 각각 사용 |

기본값은 false이며, 시연 시 팀 협의 후 true로 변경한다.

## 6. 변경 파일

- terraform/stub/main.tf
- terraform/stub/network_az_c.tf

## 7. 로컬 검증 환경

- Rocky Linux 8.10
- Terraform 1.17.1
- AWS Provider 6.74.0

검증 명령어: terraform fmt 및 terraform validate

## 8. 주의사항

- 기존 Terraform State 확인 후 Plan을 검토한다.
- VPC, Subnet, EC2의 의도하지 않은 교체 및 삭제 여부를 확인한다.
- 팀 협의 없이 apply 또는 destroy를 실행하지 않는다.
- NAT-c 생성 시 추가 비용이 발생한다.
- NAT-c 비활성화 시 라우팅 전환과 외부 통신을 검증한다.

## 9. 현재 상태

네트워크 최적화 코드 개발 단계. 실제 AWS 적용 및 통신 검증은 별도로 진행한다.