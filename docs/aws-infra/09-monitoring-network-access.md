# Monitoring 네트워크 접근 정책

## 1. 작업 개요

- 작업일: 2026-12-03
- 담당: A/C 협업
- VPN 기반 Monitoring 관리 및 Exporter 수집 환경 제공

## 2. 네트워크 정책

| 출발지 | 목적지 | TCP Port | 목적 |
|---|---|---|---|
| C VPN Peer | Monitoring | 22 | SSH |
| C VPN Peer | Monitoring | 3000 | Grafana |
| C VPN Peer | Monitoring | 9090 | Prometheus |
| Monitoring | DB | 9100 | Node Exporter |
| Monitoring | DB | 9187 | PostgreSQL Exporter |
| Monitoring | Bastion | 9100 | Node Exporter |
| Monitoring | App | 9100 | HA 연동 예정 |
| Monitoring | App | 9113 | HA 연동 예정 |
| Monitoring | App | 80 | HA 연동 예정 |

## 3. 보안 설계

- Grafana 및 Prometheus 인터넷 직접 노출 방지
- VPN Peer 단위 접근 제어
- Security Group과 Bastion 방화벽 동시 적용
- Exporter 접근은 Monitoring SG 기준으로 제한
- Alertmanager 접근은 별도 요구사항 확인

## 4. 적용 상태

| 검증 항목 | 상태 |
|---|---|
| Monitoring SSH | 검증 완료 |
| Monitoring sudo | 검증 완료 |
| Grafana VPN 정책 | 적용 완료 |
| Prometheus VPN 정책 | 적용 완료 |
| DB/Bastion Exporter SG | 구성 완료 |
| Grafana UI 연결 | 검증 예정 |
| Prometheus Target UP | 검증 예정 |
| App Exporter | HA 구축 이후 |

## 5. 서비스 구축 후 검증

Monitoring 서버에서 실행:

    sudo ss -lntp
    curl -fsS http://127.0.0.1:3000/api/health
    curl -fsS http://127.0.0.1:9090/-/ready

네트워크 접근 정책 구성과 실제 서비스 동작은
별개의 검증 항목으로 관리한다.
