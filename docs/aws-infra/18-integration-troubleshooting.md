# 통합 서비스 트러블슈팅 및 접근 제어

- 작업일: 2026-12-14 (KST)
- 담당: A (AWS 인프라 / 접근 제어), B (HA), C (모니터링), D (Ansible), E (API/DB)
- 범위: HTTPS, PostgreSQL 인증 및 복제, App 운영자 접근 제어

## 1. HTTPS Listener 복구

- 증상: ALB HTTPS Listener 생성 시 AccessDenied. HTTP Listener는 HTTPS로 리다이렉트하지만 당시 HTTPS Listener가 없었음.
- 대응: 기존 권한 및 CloudTrail 요청을 비교하고, A 운영자 계정으로 동일한 Listener 구성을 생성하여 HTTPS 경로 복구.
- 검증: TLS 검증 성공, HTTP 리다이렉트 및 HTTPS `/healthz` HTTP 200 확인.
- 제한: 최초 AccessDenied의 근본 원인은 미확정. HA Terraform State의 수동 생성 Listener import 및 외부 metrics 접근 차단 복원은 B 담당 확인 필요.

## 2. PostgreSQL 인증 장애 (RCA-002)

- 증상: `/healthz` HTTP 200, DB 연결을 확인하는 `/health` HTTP 503.
- 분석: App→DB TCP 5432 연결은 가능했으나 PostgreSQL에서 App 서브넷의 `pg_hba.conf` 인증 규칙이 누락되어 있었음. 규칙 추가 및 reload 후에는 비밀번호 인증 실패를 확인함.
- 대응: 양쪽 DB의 기존 인증 규칙을 백업하고 App 서브넷에 대한 SCRAM-SHA-256 규칙 추가. Primary에서 서비스 DB 사용자 비밀번호 변경 및 Standby 반영 검증. B 담당이 App 인증정보를 갱신하고 Launch Template v2 및 Instance Refresh를 적용.
- 검증: 양쪽 DB에서 신규 인증 성공, Primary/Standby 역할 유지. 신규 App 두 대 각각 `/healthz`, `/health` HTTP 200. 외부 `/health` 5회 연속 HTTP 200.
- API 연동: B 담당이 단축 URL 생성·조회·리다이렉트 성공을 보고. A 담당이 양쪽 DB에서 해당 테스트 레코드 1건, 원본 URL, 생성 시각, 클릭 횟수(1)의 일치를 직접 확인. WAL streaming 상태 및 async 복제 확인.
- 제한: 비동기 복제이므로 무손실 복구를 보장하지 않으며, DB 자동 Failover 및 장애 시 RPO/RTO는 이번 검증 범위가 아님. 공개 문서에는 비밀번호, 인증키, 실제 테스트 단축 코드, 계정 ID 및 환경 식별자를 기재하지 않음.

## 3. Bastion 공동 관리 및 EICE (RCA-006)

- Cross-account 역할, MFA, 특정 EICE 및 Bastion 목적지 IP, TCP 22, 최대 터널 시간 조건으로 접근 권한 구성. PR #37 병합 완료.
- 기존 Bastion 양쪽 SSH 및 sudo 검증 성공. 이후 EICE AccessDenied 보고에 대해 실제 IAM 정책, 시뮬레이션, CloudTrail 확인. 정책 누락은 발견되지 않았으며 이전 성공 요청은 300초, 실패 요청은 3600초였음. 시간 조건의 정확한 실패 원인은 미확정.
- 기존 성공 방식(Endpoint ID, Private IP 직접 지정 및 300초 명시)을 안내. DescribeInstances 권한은 추가하지 않음.
- C 담당이 이후 양쪽 Bastion WireGuard 설정 백업 및 E 담당 신규 VPN 공개키 교체, Active runtime 무중단 반영, 양쪽 DB 신규 SSH 공개키 등록을 보고함. 신규 Client 접속 및 기존 DB SSH 키 제거는 완료 보고 대기.

## 4. App 운영자 SSH 접근 (RCA-004)

- 증상: D 담당 VPN 연결 및 App 라우팅은 확인됐으나 SSH timeout 발생.
- 원인: Bastion forwarding chain에 해당 VPN Peer의 App 접근 허용 규칙 및 NAT 규칙 누락.
- 대응: 양쪽 App에 개인 Linux 계정 및 승인된 ED25519 공개키 등록, home/.ssh/authorized_keys 권한 각각 700/700/600. 당시 sudo 미부여. 양쪽 Bastion 최신 설정 백업 후 App 두 대에 대한 TCP 22만 허용하고 응답 트래픽 및 NAT 규칙 추가. Active runtime 반영, Standby 영구 설정 반영. WireGuard 재시작 없음.
- 검증: 양쪽 설정 SHA256 일치, 기존 Peer 유지, Active/Standby 역할 유지. 변경 후 A 담당 VPN ping 5/5 성공(0% 손실, 평균 6.205 ms), DB 및 Monitoring TCP 22 접근 정상, 외부 health endpoints HTTP 200.
- 제한: D 담당 본인 SSH 로그인 및 금지 목적지 접근 차단은 별도 검증 필요. Standby 전환 이후 신규 정책 동작도 미검증.

## 5. ASG 접근 권한 재조정 개선

Instance Refresh에 의해 App 인스턴스 및 IP가 변경되면 수동 계정과 기존 IP 기반 접근 정책이 최신 상태를 유지하지 못한다. 종료된 인스턴스 IP의 재사용에도 주의해야 한다.

- ASG 및 EC2 동적 조회 dry run 성공: 인스턴스 ID, 상태, VPC, App SG, App 서브넷 검증 및 /32 단위 TCP 22 정책 생성.
- 관리 서버에 수동 운영용 Python 스크립트 준비: 기본 plan, 명시적인 apply, 최신 ASG 확인, Host Key 검증, 계정/공개키 구성, 임시 sudo 구성 및 Bastion 정책 재조정. 실제 신규 인스턴스에 대한 통합 apply는 미검증.
- 후속 Refresh가 진행 중이므로 스크립트가 안전하게 중단됨. 최신 Refresh 성공, 추가 교체 계획 없음, 공동 작업 조율 및 임시 root 권한 승인 확인 후 plan 검토 및 apply 예정.
- D 담당은 Ansible의 계정/공개키 지속성 및 HTTPS URL 반환 문제를 협업하여 해결. 임시 전체 sudo는 팀장 승인 후 작업 기간에만 사용하고 회수할 것. 자동화의 영구 적용 및 무인 실행은 미검증 상태에서 사용하지 않음.
- 운영 스크립트에는 환경별 값이 포함되어 있으므로 공개 저장소에 직접 커밋하지 않음.

## 6. 추가 검증 및 잔여 작업

- `short_url` HTTP 반환: 저장소의 Nginx 템플릿이 ALB의 X-Forwarded-Proto를 `$scheme`으로 덮어쓰는 코드 확인. 실제 런타임 설정 및 수정 후 HTTPS 반환은 D/B 담당 검증 필요.
- 신규 App 계정 및 방화벽 재조정, 실제 D 담당 SSH/sudo 테스트, 금지된 VPN 직접 접근 테스트, 작업 완료 후 임시 sudo 회수.
- E 담당 신규 VPN/DB SSH 접속, 이전 DB SSH 키 제거 확인.
- HA Terraform 정합성, 통합 모니터링, 최종 장애 대응 및 발표 자료 정리.

본 문서는 확인된 결과와 팀원 보고, 미검증 사항을 구분한다. 개별 성공 테스트는 전체 서비스 가용성이나 자동 복구 보장을 의미하지 않는다.
