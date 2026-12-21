# Monitoring - Prometheus & Grafana 통합 모니터링

## 1. 프로젝트 개요

### 1.1 프로젝트명

**Auto Scaling 기반 고가용성 웹서비스 및 통합 모니터링**

본 문서는 Cloudinfra_CatTeam 프로젝트에서 구축한 AWS 모니터링 환경의 구성, 설치, 설정, 데이터 수집, 대시보드, 검증 및 운영 방법을 설명한다.

모니터링 담당 영역은 AWS Monitoring EC2를 중심으로 Prometheus와 Grafana를 구성하고, Web EC2 및 PostgreSQL 서버의 상태와 성능 지표를 통합적으로 확인할 수 있도록 구현하는 것이다.

### 1.2 구축 목적

- Web EC2 및 PostgreSQL 서버의 상태를 중앙에서 확인
- CPU, 메모리, 디스크, 네트워크 등 시스템 자원 모니터링
- PostgreSQL Primary / Standby 상태 및 스트리밍 복제 지표 확인
- Auto Scaling으로 변경되는 Web EC2 인스턴스를 지속적으로 모니터링
- Grafana 대시보드를 통한 통합 시각화
- Ansible을 활용한 모니터링 구성 자동화 및 관리

### 1.3 주요 구성 요소

| 구성 요소 | 역할 |
|---|---|
| Monitoring EC2 | 모니터링 도구 실행 및 통합 관리 |
| Prometheus | Exporter에서 메트릭을 주기적으로 수집하고 저장 |
| Grafana | Prometheus 데이터를 조회하여 대시보드로 시각화 |
| Node Exporter | Linux 서버의 시스템 자원 지표 제공 |
| PostgreSQL Exporter | PostgreSQL 상태 및 데이터베이스 지표 제공 |
| Ansible | 모니터링 소프트웨어 설치 및 설정 자동화 |
| EC2 Service Discovery | AWS EC2 정보를 이용한 Web 모니터링 대상 탐색 |

---

## 2. 모니터링 아키텍처

### 2.1 전체 데이터 수집 구조

```text
                  [ Monitoring EC2 ]
                  10.0.11.39
                  Rocky Linux 8.10
                         |
              +----------+----------+
              |                     |
         Prometheus               Grafana
          :9090                    :3000
              |                     |
              |                Prometheus 조회
              |                     |
      직접 메트릭 수집                |
              |                     |
      +-------+---------+-----------+
      |                 |           |
   Web EC2           DB-a         DB-c
   Node Exporter     Node Exporter Node Exporter
   :9100             :9100         :9100
                     PostgreSQL    PostgreSQL
                     Exporter      Exporter
                     :9187         :9187
```

### 2.2 데이터 수집 방식

본 프로젝트는 Prometheus의 Pull 방식으로 메트릭을 수집한다.

1. 각 Web EC2 및 DB EC2에서 Exporter가 시스템 또는 데이터베이스 지표를 노출한다.
2. Monitoring EC2에서 실행되는 Prometheus가 각 Exporter의 HTTP Endpoint에 주기적으로 접근한다.
3. Prometheus는 수집한 메트릭을 자체 시계열 데이터베이스(TSDB)에 저장한다.
4. Grafana는 Prometheus를 데이터 소스로 사용하여 저장된 메트릭을 조회하고 시각화한다.

**중요:** 별도의 중간 수집·전달 서버는 없다. Prometheus가 Exporter에서 직접 지표를 수집한다. Monitoring EC2는 Prometheus와 Grafana가 실행되는 독립적인 모니터링 호스트다.

### 2.3 구성 요소별 포트

| 서비스 | 포트 | 설명 |
|---|---:|---|
| Prometheus | TCP 9090 | 메트릭 수집 및 조회 |
| Grafana | TCP 3000 | 웹 대시보드 |
| Node Exporter | TCP 9100 | Linux 시스템 메트릭 |
| PostgreSQL Exporter | TCP 9187 | PostgreSQL 메트릭 |

---

## 3. 서버 및 소프트웨어 환경

### 3.1 Monitoring EC2

| 항목 | 구성 |
|---|---|
| 서버 역할 | 통합 모니터링 서버 |
| Private IP | 10.0.11.39 |
| OS | Rocky Linux 8.10 |
| Prometheus | 2.47.0 |
| Grafana | 13.3.2 |
| Ansible | 2.16.3 |
| Python | 3.12.16 |

### 3.2 모니터링 대상 서버

| 대상 | Private IP | 수집 지표 |
|---|---|---|
| Monitoring EC2 | 10.0.11.39 | 서버 시스템 지표 및 Prometheus 상태 |
| DB-a (Primary) | 10.0.100.160 | 시스템 및 PostgreSQL 지표 |
| DB-c (Standby) | 10.0.101.62 | 시스템 및 PostgreSQL 지표 |
| Web EC2 | Auto Scaling에 따라 변경 | 시스템 지표 |

Web EC2의 IP는 Auto Scaling 인스턴스 교체 및 확장에 따라 변경될 수 있다. 따라서 고정 IP 목록에만 의존하지 않고 AWS EC2 Service Discovery를 사용한다.

### 3.3 설치 및 설정 관련 주요 경로

| 파일 및 디렉터리 | 설명 |
|---|---|
| `monitoring/inventory/hosts.ini` | Ansible 인벤토리 |
| `monitoring/playbooks/prometheus_setup.yml` | Prometheus 설치 및 설정 플레이북 |
| `monitoring/playbooks/grafana_setup.yml` | Grafana 설치 및 설정 플레이북 |
| `monitoring/playbooks/node_exporter_setup.yml` | Node Exporter 설치 플레이북 |
| `/etc/prometheus/prometheus.yml` | Prometheus 주 설정 파일 |
| `/etc/prometheus/file_sd/node.yml` | Node Exporter File Service Discovery 대상 |
| `/etc/grafana/provisioning/datasources/prometheus.yml` | Grafana Prometheus 데이터 소스 설정 |

실제 배포 시 설정 파일의 위치와 이름은 대상 서버의 설치 구성에 따라 확인한다.

---

## 4. Prometheus 구성

### 4.1 설치 및 실행

Prometheus는 Monitoring EC2에 설치하고 systemd 서비스로 실행한다.

- 버전: 2.47.0
- 실행 파일: `/usr/local/bin/prometheus`
- 설정 파일: `/etc/prometheus/prometheus.yml`
- 기본 포트: 9090

서비스 상태 확인:

```bash
sudo systemctl status prometheus
```

서비스 시작 및 부팅 시 자동 실행:

```bash
sudo systemctl enable --now prometheus
```

재시작:

```bash
sudo systemctl restart prometheus
```

설정 파일 문법 검사:

```bash
sudo promtool check config /etc/prometheus/prometheus.yml
```

설정 변경 후에는 문법 검사를 먼저 수행하고 서비스를 재시작한다.

### 4.2 Prometheus 수집 Job

본 프로젝트에서 구성한 주요 수집 Job은 다음과 같다.

| Job 이름 | 수집 대상 | 수집 목적 |
|---|---|---|
| `prometheus` | `127.0.0.1:9090` | Prometheus 자체 상태 |
| `node` | Monitoring 및 DB 서버 Node Exporter | Linux 시스템 자원 |
| `postgres` | DB-a, DB-c의 `:9187` | PostgreSQL 상태 및 지표 |
| `web-servers` | AWS EC2 Service Discovery | Auto Scaling Web EC2 시스템 지표 |

### 4.3 Node Exporter File Service Discovery

Monitoring EC2와 DB 서버의 Node Exporter 대상은 File Service Discovery를 사용한다.

설정 파일:

```text
/etc/prometheus/file_sd/node.yml
```

이 방식은 수집 대상 정보를 별도 YAML 파일로 관리하므로 Prometheus 주 설정과 대상 목록을 분리할 수 있다.

대상 서버가 추가되거나 변경되면 해당 파일을 갱신하여 관리한다.

### 4.4 AWS EC2 Service Discovery

Web EC2는 Auto Scaling에 따라 인스턴스 IP가 변경되므로 EC2 Service Discovery를 사용한다.

구성 특징:

- AWS EC2 인스턴스 정보를 조회하여 모니터링 대상을 탐색
- EC2의 Private IP와 Node Exporter 포트를 이용해 수집
- Auto Scaling으로 인스턴스가 교체되어도 대상 목록을 동적으로 갱신
- Monitoring EC2의 IAM 역할을 통해 AWS 리소스 조회 권한을 사용

사용 IAM Role:

```text
catteam-mon-discovery-role
```

이를 통해 Web EC2의 고정 IP를 Prometheus 설정에 매번 수동으로 입력하지 않아도 된다.

---

## 5. Exporter 구성

### 5.1 Node Exporter

Node Exporter는 Linux 서버의 시스템 자원 지표를 Prometheus에 제공한다.

주요 수집 항목:

| 지표 | 설명 |
|---|---|
| CPU | CPU 사용률 및 코어별 상태 |
| Memory | 메모리 사용량 및 사용 가능량 |
| Disk | 파일 시스템별 용량 및 사용률 |
| Network | 네트워크 수신 및 송신량 |
| Load Average | 시스템 부하 |
| Uptime | 서버 가동 시간 |

Node Exporter 기본 포트:

```text
9100
```

주요 확인 명령어:

```bash
sudo systemctl status node_exporter
```

Exporter 메트릭 확인:

```bash
curl -s http://localhost:9100/metrics | head
```

### 5.2 PostgreSQL Exporter

PostgreSQL Exporter는 DB 서버의 PostgreSQL 상태와 데이터베이스 관련 지표를 Prometheus에 제공한다.

| 항목 | 구성 |
|---|---|
| Exporter 버전 | 0.17.1 |
| 기본 포트 | 9187 |
| 대상 DB | DB-a / DB-c |
| DB 버전 | PostgreSQL 16.16 |

주요 수집 지표:

- PostgreSQL 연결 및 가용성
- 데이터베이스별 통계
- 트랜잭션 관련 지표
- 복제 역할 및 복제 상태
- 복제 지연 관련 지표

DB-a와 DB-c 양쪽에 Exporter를 구성하여 Primary와 Standby 상태를 각각 확인할 수 있도록 했다.

Exporter 상태 확인:

```bash
sudo systemctl status postgres_exporter
```

메트릭 확인:

```bash
curl -s http://localhost:9187/metrics | head
```

---

## 6. Grafana 구성

### 6.1 설치 및 실행

Grafana는 Monitoring EC2에서 실행하며 Prometheus를 데이터 소스로 사용한다.

| 항목 | 구성 |
|---|---|
| 버전 | 13.3.2 |
| 서비스 | `grafana-server` |
| 접속 포트 | 3000 |
| 데이터 소스 | Prometheus |
| Prometheus URL | `http://127.0.0.1:9090` |

서비스 확인:

```bash
sudo systemctl status grafana-server
```

Grafana Health API 확인:

```bash
curl -s http://localhost:3000/api/health
```

정상 상태에서는 다음과 같은 정보를 확인할 수 있다.

- `database`: `ok`
- Grafana version: `13.3.2`

### 6.2 Prometheus 데이터 소스

Grafana 데이터 소스 설정 파일:

```text
/etc/grafana/provisioning/datasources/prometheus.yml
```

Prometheus 접속 주소:

```text
http://127.0.0.1:9090
```

Grafana와 Prometheus가 같은 Monitoring EC2에서 실행되므로 내부 Loopback 주소를 사용한다.

### 6.3 구축한 대시보드

#### ① 클라우드 인프라 - 서버 통합 모니터링

Web EC2, DB EC2, Monitoring EC2의 시스템 상태를 한 화면에서 확인하기 위한 대시보드다.

주요 패널:

- CPU 사용률
- 메모리 사용률
- 디스크 사용량
- 네트워크 수신량(RX)
- 네트워크 송신량(TX)
- System Load
- 서버 Uptime

이를 통해 서버별 자원 사용 상태를 비교하고 자원 부족이나 비정상적인 사용량 증가를 파악할 수 있다.

#### ② 클라우드 인프라 - PostgreSQL 통합 모니터링

DB-a와 DB-c의 PostgreSQL 상태 및 복제 관련 지표를 확인하기 위한 대시보드다.

주요 패널 및 확인 항목:

- PostgreSQL 연결 상태
- DB별 Primary / Standby 역할
- DB 연결 관련 지표
- 복제 지연 시간
- PostgreSQL 주요 상태 지표

특히 DB-a가 Primary인지, DB-c가 Standby인지 구분하고 복제 상태를 지속적으로 확인할 수 있도록 구성했다.

---

## 7. PostgreSQL 스트리밍 복제 모니터링

### 7.1 DB 구성

| 서버 | IP | 역할 |
|---|---|---|
| DB-a | 10.0.100.160 | Primary |
| DB-c | 10.0.101.62 | Standby |

DB-a에서 발생한 변경 사항은 PostgreSQL Streaming Replication을 통해 DB-c로 전달된다.

### 7.2 주요 Prometheus 메트릭

| 메트릭 | 의미 | 확인 기준 |
|---|---|---|
| `pg_up` | PostgreSQL 연결 및 Exporter 수집 상태 | 정상 시 1 |
| `pg_replication_is_replica` | Standby 여부 | Primary 0, Standby 1 |
| `pg_replication_lag_seconds` | 복제 지연 시간(초) | 낮을수록 지연이 적음 |
| `pg_stat_replication_pg_wal_lsn_diff` | Primary 측 WAL 위치 차이 관련 지표 | 복제 상태와 함께 확인 |

### 7.3 주요 검증 쿼리

PostgreSQL 연결 상태:

```promql
pg_up
```

복제 역할 확인:

```promql
pg_replication_is_replica
```

복제 지연 시간 확인:

```promql
pg_replication_lag_seconds
```

Primary 측 복제 상태 관련 지표:

```promql
pg_stat_replication_pg_wal_lsn_diff
```

### 7.4 검증 결과

프로젝트 최종 점검 당시 다음 결과를 확인했다.

| 검증 항목 | DB-a | DB-c |
|---|---:|---:|
| `pg_up` | 1 | 1 |
| `pg_replication_is_replica` | 0 | 1 |
| `pg_replication_lag_seconds` | 0초 | 0초 |

추가로 DB-a의 복제 관련 지표에서 DB-c의 주소 `10.0.101.62`, 복제 상태 `streaming`을 확인했다.

**해석 시 주의사항**

- `pg_replication_is_replica = 0`은 Primary를 의미하고, `1`은 Standby를 의미한다.
- `pg_replication_lag_seconds`는 복제 지연 시간 지표다.
- `pg_replication_last_replay_seconds`는 마지막 재생 시점 관련 경과 시간 지표이므로 복제 지연 시간과 동일하게 해석하면 안 된다.
- 복제 지연이 0초로 표시된 것은 해당 검증 시점의 관측 결과이며, 모든 운영 상황에서 지연이 항상 0초라는 의미는 아니다.

---

## 8. 최종 모니터링 검증 결과

### 8.1 Prometheus Target 상태

프로젝트 최종 점검 당시 Prometheus에서 총 8개의 Target이 정상 수집 중인 것을 확인했다.

| Job | 대상 | Endpoint | 상태 |
|---|---|---|---|
| prometheus | Monitoring EC2 | `127.0.0.1:9090` | UP |
| node | Monitoring EC2 | `127.0.0.1:9100` | UP |
| node | DB-a | `10.0.100.160:9100` | UP |
| node | DB-c | `10.0.101.62:9100` | UP |
| postgres | DB-a | `10.0.100.160:9187` | UP |
| postgres | DB-c | `10.0.101.62:9187` | UP |
| web-servers | Web EC2 | `10.0.10.134:9100` | UP |
| web-servers | Web EC2 | `10.0.11.142:9100` | UP |

위 Web EC2 IP는 해당 검증 시점에 EC2 Service Discovery를 통해 확인된 인스턴스 주소다. Auto Scaling에 따른 교체 및 확장으로 이후 변경될 수 있다.

**최종 확인 결과: 8 / 8 Targets UP**

### 8.2 Grafana 검증

- Grafana 서비스 정상 실행 확인
- Grafana Health API에서 데이터베이스 상태 `ok` 확인
- Prometheus 데이터 소스 연결 및 쿼리 동작 확인
- 서버 통합 모니터링 대시보드 데이터 표시 확인
- PostgreSQL 통합 모니터링 대시보드 데이터 표시 확인

### 8.3 PostgreSQL 검증

- DB-a PostgreSQL Exporter 정상 수집
- DB-c PostgreSQL Exporter 정상 수집
- Primary / Standby 역할 구분 확인
- 스트리밍 복제 상태 확인
- 복제 지연 관련 메트릭 수집 확인

---

## 9. 운영 및 점검 명령어

아래 명령어는 Monitoring EC2에서 실행하는 것을 기준으로 한다.

### 9.1 서비스 상태 확인

```bash
sudo systemctl status prometheus
sudo systemctl status grafana-server
```

### 9.2 서비스 재시작

```bash
sudo systemctl restart prometheus
sudo systemctl restart grafana-server
```

설정 변경 후에는 서비스 재시작 전에 설정 파일의 문법과 내용을 먼저 확인한다.

### 9.3 Prometheus Target 상태 확인

```bash
curl -s http://localhost:9090/api/v1/targets
```

Target의 `health` 값이 `up`인지 확인한다.

간단히 상태를 확인하려면:

```bash
curl -s http://localhost:9090/api/v1/targets \
| python3 -c '
import json, sys
data = json.load(sys.stdin)["data"]["activeTargets"]
for target in data:
    print(
        target["labels"].get("job"),
        target["scrapeUrl"],
        target["health"]
    )
'
```

### 9.4 Prometheus 설정 검사

```bash
sudo promtool check config /etc/prometheus/prometheus.yml
```

정상적인 설정이면 성공 메시지가 출력된다.

### 9.5 Prometheus API Health 확인

```bash
curl -s http://localhost:9090/-/healthy
```

### 9.6 Grafana Health 확인

```bash
curl -s http://localhost:3000/api/health
```

### 9.7 로그 확인

Prometheus:

```bash
sudo journalctl -u prometheus -n 100 --no-pager
```

Grafana:

```bash
sudo journalctl -u grafana-server -n 100 --no-pager
```

실시간 로그 확인:

```bash
sudo journalctl -u prometheus -f
```

```bash
sudo journalctl -u grafana-server -f
```

---

## 10. Ansible을 통한 구성 자동화

모니터링 서버의 소프트웨어 설치와 기본 설정은 Ansible Playbook을 통해 관리한다.

### 10.1 주요 Playbook

| Playbook | 역할 |
|---|---|
| `monitoring/playbooks/prometheus_setup.yml` | Prometheus 설치 및 설정 |
| `monitoring/playbooks/grafana_setup.yml` | Grafana 설치 및 데이터 소스 설정 |
| `monitoring/playbooks/node_exporter_setup.yml` | Node Exporter 설치 및 서비스 설정 |

### 10.2 Ansible 실행 예시

아래 명령은 프로젝트 저장소 루트에서 실행하는 예시다.

```bash
ansible-playbook \
  -i monitoring/inventory/hosts.ini \
  monitoring/playbooks/prometheus_setup.yml
```

Grafana 설정:

```bash
ansible-playbook \
  -i monitoring/inventory/hosts.ini \
  monitoring/playbooks/grafana_setup.yml
```

Node Exporter 설정:

```bash
ansible-playbook \
  -i monitoring/inventory/hosts.ini \
  monitoring/playbooks/node_exporter_setup.yml
```

실제 실행 전에는 인벤토리와 Playbook의 대상 그룹 및 변수 설정을 확인한다.

### 10.3 Ansible 실행 결과

Grafana 설정 Playbook 적용 당시 다음 결과를 확인했다.

```text
ok=9
changed=3
unreachable=0
failed=0
```

이는 해당 실행 시점의 Ansible 작업 결과이며, 이후 설정 변경에 따라 결과는 달라질 수 있다.

---

## 11. 접근 및 보안 구성

### 11.1 Grafana 접근

Grafana는 Monitoring EC2의 Private IP를 통해 접근한다.

```text
http://10.0.11.39:3000
```

Monitoring EC2는 Private Subnet에 위치하므로 일반적인 인터넷 공개 접속이 아니라 승인된 내부 네트워크 경로를 통해 접근한다.

### 11.2 WireGuard VPN 및 관리 접근

운영자는 승인된 WireGuard VPN 및 Bastion 접근 경로를 이용하여 내부 AWS 리소스에 접근한다.

관리 접속 경로:

```text
운영자 PC
   |
VMware url-mgmt
   |
AWS EC2 Instance Connect Endpoint (EICE)
   |
Bastion
   |
WireGuard VPN
   |
내부 AWS 서버
```

Grafana 접근은 팀에서 승인한 VPN 및 네트워크 접근 정책에 따라 허용한다.

### 11.3 계정 및 권한 관리

- Grafana 조회 전용 사용자는 Viewer 권한을 사용한다.
- 대시보드 조회 사용자에게 관리자 권한을 부여하지 않는다.
- 계정 비밀번호 및 인증정보는 Git 저장소에 포함하지 않는다.
- Grafana 3000 포트를 불특정 인터넷에 공개하지 않는다.
- AWS IAM Role은 필요한 리소스 조회 권한만 사용하도록 관리한다.

---

## 12. 문제 해결 및 주의사항

### 12.1 Prometheus Target이 DOWN인 경우

확인 순서:

1. 대상 서버의 Exporter 서비스 상태 확인
2. Exporter 포트가 정상적으로 열려 있는지 확인
3. Monitoring EC2에서 대상 Endpoint 접근 가능 여부 확인
4. AWS Security Group 및 네트워크 접근 정책 확인
5. Prometheus 설정 파일 및 Target 주소 확인
6. Prometheus 로그 확인

Node Exporter 접근 확인:

```bash
curl -s http://<대상서버-IP>:9100/metrics | head
```

PostgreSQL Exporter 접근 확인:

```bash
curl -s http://<DB-IP>:9187/metrics | head
```

### 12.2 Grafana 화면에 데이터가 표시되지 않는 경우

확인 순서:

1. Grafana 서비스 상태 확인
2. Prometheus 서비스 상태 확인
3. Grafana 데이터 소스 URL 확인
4. Prometheus Targets 상태 확인
5. Grafana 패널의 PromQL 쿼리 확인
6. 시간 범위 및 대시보드 변수 확인

Prometheus 데이터 소스 URL:

```text
http://127.0.0.1:9090
```

### 12.3 PostgreSQL 복제 지표가 표시되지 않는 경우

확인 순서:

1. DB-a / DB-c PostgreSQL 서비스 상태
2. 각 서버의 PostgreSQL Exporter 상태
3. Exporter의 메트릭 Endpoint
4. Prometheus `postgres` Job 상태
5. PromQL 메트릭 이름 및 라벨 확인

복제 지연 지표는 실제 구성된 메트릭 이름인 `pg_replication_lag_seconds`를 사용한다.

### 12.4 Auto Scaling 이후 Web EC2가 표시되지 않는 경우

확인 순서:

1. AWS EC2 인스턴스 상태 확인
2. 신규 인스턴스의 Node Exporter 서비스 확인
3. Monitoring EC2의 IAM Role 확인
4. EC2 Service Discovery 설정 확인
5. Security Group 및 네트워크 접근 확인
6. Prometheus `web-servers` Job의 Target 상태 확인

Auto Scaling으로 인스턴스가 교체되면 IP가 변경될 수 있으므로 기존 IP를 고정해서 관리하지 않는다.

---

## 13. 최종 성과 및 향후 개선 사항

### 13.1 구현 성과

- Monitoring EC2 기반 중앙 모니터링 환경 구축
- Prometheus를 이용한 Web / DB / Monitoring 서버 메트릭 수집
- Grafana 기반 서버 및 PostgreSQL 통합 대시보드 구축
- EC2 Service Discovery를 이용한 Auto Scaling Web 인스턴스 모니터링
- PostgreSQL Primary / Standby 및 복제 지표 수집
- Ansible을 통한 모니터링 구성 자동화
- Prometheus Target 8개 정상 수집 확인

### 13.2 향후 개선 사항

- 모니터링 대시보드의 운영 지표 및 시각화 개선
- CPU, 메모리, 디스크 등 자원 사용량에 대한 알림 기준 구체화
- 장애 발생 및 복구 시나리오에 대한 정기 검증
- Prometheus 데이터 보존 및 백업 정책 검토
- Grafana 계정 및 접근 권한 정기 점검
- 신규 환경에서도 동일한 모니터링 구성을 재현할 수 있도록 문서화 보완

---

## 14. 문서 관리

| 항목 | 내용 |
|---|---|
| 프로젝트 | Cloudinfra_CatTeam |
| 담당 영역 | Prometheus / Grafana 통합 모니터링 |
| 담당 업무 | 모니터링 서버 구축, 메트릭 수집, 대시보드 구성, 검증 |
| 문서 경로 | `monitoring/README.md` |
| 최종 검증 기준 | 2026-12-15 프로젝트 점검 결과 |

본 문서는 프로젝트에서 실제로 구축하고 검증한 모니터링 환경을 기준으로 작성했다. IP 주소, 인스턴스, Exporter 대상 및 설정은 인프라 변경에 따라 갱신이 필요하다.