# Prometheus EC2 Service Discovery IAM 구성

- 담당: A - AWS Infrastructure / 유성우
- 구축일: 2026-12-09
- 요청: C 담당 Monitoring

## 1. 구축 목적

ASG에 의해 동적으로 생성 및 삭제되는 App EC2를
Prometheus에서 자동 탐색할 수 있도록 IAM 권한을 구성한다.

## 2. IAM 구성

- Role: catteam-mon-discovery-role
- Policy: catteam-mon-discovery-policy
- Instance Profile: catteam-mon-discovery-profile
- 대상: stub-mon-c
- Action: ec2:DescribeInstances
- Region: ap-northeast-2

장기 Access Key 대신 EC2 IAM Role의 임시 인증정보를 사용한다.

EC2 조회 API의 특성상 Resource는 "*"로 설정하며,
허용 Action과 Region을 제한한다.
Role=app 태그 필터링은 Prometheus에서 처리한다.

## 3. Terraform 변경 사항

- iam_monitoring.tf 신규 작성
- main.tf의 Monitoring EC2에 Instance Profile 연결

Apply 결과: 3 added, 1 changed, 0 destroyed.

기존 EC2 교체 및 재시작 없이 적용했다.

## 4. 검증 결과

| 항목 | 결과 |
|---|---|
| Terraform Validate | PASS |
| Instance Profile Association | associated |
| IMDS Role 조회 | HTTP 200 |
| IAM Role 인식 | PASS |
| Prometheus 서비스 | active |
| Prometheus Readiness | Ready |

최초 연결 시 associating 상태였으며,
재조회에서 associated 상태와 IMDS 응답을 확인했다.

AWS CLI 미설치로 실제 DescribeInstances API 호출은
별도로 검증하지 않았다.

Prometheus 자동 탐색 설정과 메트릭 수집 검증은
C 담당에서 진행한다.
