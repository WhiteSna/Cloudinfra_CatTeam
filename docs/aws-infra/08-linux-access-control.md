# Linux SSH 계정 및 권한 분리

## 1. 작업 개요

- 작업일: 2026-12-03
- 담당: A
- 관리자 SSH 개인키 공유 없이 팀원별 접근 제공

## 2. 인증 및 권한 설계

- 팀원별 Ed25519 SSH Key Pair 사용
- 승인된 공개키만 서버에 등록
- 관리자 계정과 팀원 계정 분리
- 팀원 계정 비밀번호 잠금
- 공개키 인증 기반 접속
- authorized_keys에 restrict,pty 적용

| 항목 | 설정 |
|---|---|
| Home Directory | 700 |
| .ssh Directory | 700 |
| authorized_keys | 600 |
| SELinux | Enforcing |
| sudoers 파일 | root 소유, 440 |

## 3. 서버별 접근 정책

| 담당 | 대상 | SSH | sudo |
|---|---|---|---|
| A | Bastion, DB, Monitoring | 허용 | 관리자 |
| B | App | 예정 | 협의 예정 |
| C | Monitoring | 허용 | NOPASSWD ALL |
| D | App | 예정 | 협의 예정 |
| E | DB-a, DB-c | 허용 | 요청 확인 중 |

C 담당자의 패키지 설치 및 서비스 관리를 위해
별도의 sudoers 파일을 구성하였다.

NOPASSWD ALL은 root와 동등한 권한이며,
엄격한 최소 권한 구성은 아니다.

## 4. 검증 결과

- C Monitoring SSH 공개키 인증 성공
- E DB-a 및 DB-c 공개키 인증 성공
- SSH 인증 로그와 공개키 Fingerprint 비교
- sudoers 문법 검사 성공
- C 담당 sudo 실행 결과 root 확인
- 관리자 Private EC2 SSH 3/3 재접속 성공

## 5. 후속 작업

- E 담당 sudo 권한 요구사항 확인
- B/D App 서버 계정 구성
- Launch Template 기반 계정 초기화 자동화
- ASG 인스턴스 교체 이후 계정 유지
- 프로젝트 종료 시 SSH 및 sudo 권한 회수
