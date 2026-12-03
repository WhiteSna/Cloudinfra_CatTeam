// k6 부하 테스트: 20명이 0.1초마다 /healthz 요청 (약 200 req/s) → ASG 2 → 4대 확장 확인
// 실행: k6 run -e ALB=cloud-play.site terraform/ha/k6/load.js
import http from 'k6/http';
import { sleep } from 'k6';

export const options = {
  stages: [
    { duration: '1m',  target: 20 },
    { duration: '10m', target: 20 },
    { duration: '1m',  target: 0 },
  ],
};

export default function () {
  http.get(`http://${__ENV.ALB}/healthz`);
  sleep(0.1);
}
