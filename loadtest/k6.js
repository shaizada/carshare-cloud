// Запуск: k6 run -e BASE=https://<domain> loadtest/k6.js
import http from 'k6/http';
import { check, sleep } from 'k6';

export const options = {
  stages: [
    { duration: '1m', target: 50 },
    { duration: '4m', target: 300 },   // нагрузка выше порога CPU 60% -> срабатывает HPA
    { duration: '1m', target: 0 },
  ],
  thresholds: { http_req_failed: ['rate<0.05'], http_req_duration: ['p(95)<1500'] },
};

export default function () {
  const r = http.get(`${__ENV.BASE}/cars`);
  check(r, { 'status 200': (x) => x.status === 200 });
  sleep(0.1);
}
