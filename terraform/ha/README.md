# HA 웹 계층 매뉴얼 (ALB · Auto Scaling · HTTPS)

담당: B 이한 · 기준: 2026-12-03 · 코드: `terraform/ha`

---

## 1. 구성

```
사용자 ──▶ https://cloud-play.site ──▶ ALB ──▶ 웹서버 2~4대 (ASG) ──▶ DB (stub-db-a)
           http 는 https 로 301                 └ 부팅 시 ansible-pull 로 앱 자동 설치
```

| 기능 | 내용 |
|---|---|
| HTTPS | `cloud-play.site` → Route53 + ACM 인증서, TLS 1.3 정책 |
| HTTP → HTTPS | 80 리스너가 443 으로 301 리다이렉트 |
| 로드밸런싱 | ALB `ha-alb` → 대상 그룹 `ha-app-tg` (헬스체크 `/healthz`, 15초 간격) |
| 자동 확장 | ASG `ha-app-asg` 2~4대 · 서버당 분당 요청 100개 또는 CPU 60% 기준 |
| 자동 복구 | `/healthz` 실패 서버는 ASG 가 종료 후 새로 생성 |
| 무중단 교체 | 설정 변경 시 instance refresh 로 한 대씩 교체 (최소 50% 유지) |
| 자동 설치 | 부팅 시 GitHub main 의 `url-infra/aws-api.yml` 을 ansible-pull 로 실행 (nginx + FastAPI) |
| /metrics 차단 | 외부에서 `/metrics` 요청 시 ALB 가 403 (모니터링 서버만 내부 접근) |
| 알람 | 정상 서버가 0대가 되면 SNS 메일 |
| 설치 로그 | 서버 콘솔에 출력 → SSH 없이 `get-console-output` 으로 확인 |
| 방화벽 | 보안그룹: 80 은 ALB, 9100·9113 은 mon, 22 는 bastion 만 허용. 웹서버는 프라이빗 서브넷 |

---

## 2. 켜기 (약 15~20분)

필요: 본인 IAM (EC2 · ELB · AutoScaling · CloudWatch · SNS · Route53 · ACM 권한), Terraform 1.17

```bash
git clone https://github.com/WhiteSna/Cloudinfra_CatTeam.git     # 있으면 git pull origin main
cd Cloudinfra_CatTeam/terraform/ha

cat > terraform.tfvars <<'EOF'
alert_email  = "알람받을메일"
db_name      = "재민님 값"
db_user      = "재민님 값"
db_password  = "재민님 값"
enable_https = true
domain       = "cloud-play.site"
EOF

export AWS_PROFILE=본인프로파일
terraform init
terraform apply
```

- `terraform.tfvars` 는 깃헙 · 디코에 올리지 않기 (DB 비번), DB 값은 DM 으로
- apply 후 알람 메일 주소로 오는 **Subscription Confirmation** 의 Confirm 클릭
- 서버가 앱을 설치하는 동안(약 10분)은 502 가 정상

## 3. 끄기

```bash
terraform destroy
```

- **켠 사람이 끄기** (state 가 켠 사람 PC 에만 있음)
- `terraform/bootstrap` (Route53 영역) 은 지우지 않기

---

## 4. 확인 · 시연

```bash
curl -I http://cloud-play.site                 # 301 → https
curl -i https://cloud-play.site/healthz        # 200 {"status":"ok"}
curl -i https://cloud-play.site/metrics        # 403
curl -i https://cloud-play.site/health         # DB 연결 상태 (DB 연결 시 ok)
```

| 시연 | 방법 |
|---|---|
| HTTPS | 브라우저로 `http://cloud-play.site/healthz` → 자물쇠 + https |
| 로드밸런싱 | 콘솔 → EC2 → 대상 그룹 `ha-app-tg` → 대상 2대 healthy |
| 자동 복구 | 콘솔에서 `ha-app` 서버 1대 종료 → 몇 분 뒤 새 서버로 2대 |
| 자동 확장 | 아래 k6 → ASG 활동 탭에서 2 → 4대 |

### k6 부하 테스트

```bash
k6 run -e ALB=cloud-play.site terraform/ha/k6/load.js
```
다른 터미널에서 대수 확인:
```bash
watch -n 30 'aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names ha-app-asg --query "AutoScalingGroups[0].[DesiredCapacity,length(Instances)]" --output text'
```
3~5분 뒤 `2 2` → `4 4`, 부하 종료 15분쯤 뒤 `2 2`. (우리 도메인에만 사용)

---

## 5. 테스트 결과 (2026-12-03)

| 테스트 | 결과 |
|---|---|
| HTTP → HTTPS 리다이렉트 | ✅ 301 |
| HTTPS `/healthz` | ✅ 200 (ACM 인증서 정상) |
| `/metrics` 외부 차단 | ✅ 403 |
| ansible-pull 자동 설치 | ✅ 새 서버가 혼자 설치 후 healthy |
| 무중단 교체 (instance refresh) | ✅ |
| 자동 복구 (unhealthy 서버 교체) | ✅ |
| k6 부하 12분, 최대 20 VU | ✅ 요청 233,606건 · **실패 0%** · 평균 6.3ms · p95 8.6ms |
| 자동 확장 | ✅ 부하 중 **2 → 4대** (19:21) |
| 자동 축소 | ⏳ 부하 종료 15분 후 4 → 2대 확인 |

---

## 6. 남은 것

| 누구 | 할 것 |
|---|---|
| 재민님 | DB 설치 후 **DB 이름 / 유저 / 비번** 전달 → `terraform.tfvars` 에 넣고 `terraform apply` 하면 `/health` 가 `ok` |
