import http from 'k6/http';
import { check, sleep } from 'k6';

export const options = {
  vus: 5,
  duration: '30s',
  thresholds: {
    http_req_failed: ['rate<0.05'],
    http_req_duration: ['p(95)<800'],
  },
};

const base = __ENV.API_URL || 'http://localhost:3021';

export default function () {
  const health = http.get(`${base}/api/v1/health`);
  check(health, { 'health ok': (r) => r.status === 200 });

  const search = http.get(`${base}/api/v1/search?q=tech`);
  check(search, { 'search ok': (r) => r.status === 200 });

  sleep(1);
}
