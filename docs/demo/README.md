# CatTeam 시연영상

- 파일: `CatTeam_시연영상_전체.mp4` (12분 38초 · 약 34MB · 1920×1080 · 자막 포함)
- 계정 ID는 가림 처리

| 장면 | 내용 |
|---|---|
| 01 소개 | 단축 URL 서비스와 전체 구성도 |
| 01-2 설계와 장애 대응 | a·c 두 영역 설계, 영역 장애 시 동작 |
| 02 단축 URL 서비스 | https 자동 전환, 짧은 주소 생성·이동 |
| 03 인프라 자동화 | Terraform `plan` No changes, Ansible |
| 04 서버 배치 | ALB · Auto Scaling · 서버 분산 배치 |
| 05 보안 | `/metrics` 403, 보안그룹, VPN 접근 통제 |
| 06 DB | `/health` 연결, PostgreSQL 스트리밍 복제(Primary → Standby) |
| 07 자동 복구 | 웹서버 1대 강제 종료 → 약 5분 만에 2대 정상 복구 |
| 08 자동 확장 | k6 12분 부하 → 2대 → 4대 확장, 187,828건 · 실패 0% · 평균 20ms |
| 09 모니터링 | Grafana 서버·DB 대시보드, CloudWatch 알람 |
| 10 마무리 | 장면 요약 |
