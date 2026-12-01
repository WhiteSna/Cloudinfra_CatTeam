# ansible-pull용 플레이북 조건 (`url-infra/aws-api.yml`)

| # | 조건 | 이유 |
|---|---|---|
| 1 | `hosts: localhost`, `connection: local`, `become: true` | 웹서버가 부팅할 때 **자기 자신**에게 실행 |
| 2 | 내용은 지금 `site.yml`의 **api 부분 그대로** (nginx, venv, FastAPI, systemd, firewalld, SELinux) | 설치 내용은 VMware 때와 같음 |
| 3 | **db 부분은 빼기** | DB는 따로 설치 |
| 4 | DB 주소·비밀번호는 실행할 때 `-e db_host=…`, `-e db_password=…`로 넘겨줌 → 플레이북에서는 **`{{ db_host }}`, `{{ db_password }}`로 앱 설정 파일**(DATABASE_URL 등)을 만들기 | `172.16.1.12` 같은 고정값 대신. 값은 Terraform이 user_data로 자동 전달 |
| 5 | **묻는 것 없이** 끝까지 실행 (`-K`, `--ask-vault-pass` 없이) | 부팅 중이라 입력할 사람이 없음. 실행은 이미 root |
| 6 | 계정 이름을 쓰는 곳은 변수로 | AWS Rocky 기본 계정은 `user1`이 아니라 `rocky` |
| 7 | firewalld가 켜져 있으면 **80, 9100, 9113** 허용 | 80 = ALB, 9100 · 9113 = 모니터링 수집 |
| 8 | **`/health`가 200** | ALB 헬스체크 경로 (지금 앱 그대로) |
