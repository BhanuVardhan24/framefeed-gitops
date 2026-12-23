import http from 'k6/http';

import { check } from 'k6';

import {
  Counter,
  Rate,
  Trend,
} from 'k6/metrics';

const baseUrl = (__ENV.BASE_URL || '').replace(/\/+$/, '');

const cookie = __ENV.FF_COOKIE || '';

const smoke = __ENV.SMOKE === 'true';

if (!baseUrl || !cookie) {
  throw new Error(
    'BASE_URL and FF_COOKIE are required'
  );
}

const injectedErrors = new Counter(
  'v4_injected_errors'
);

const unexpectedErrors = new Counter(
  'unexpected_errors'
);

const regressionRate = new Rate(
  'v4_regression_rate'
);

const latency = new Trend(
  'timeline_latency',
  true
);

export const options = smoke
  ? {
      vus: 1,
      iterations: 1,
      thresholds: {
        checks: ['rate==1'],
        http_req_failed: ['rate==0'],
      },
    }
  : {
      scenarios: {
        incident: {
          executor: 'constant-arrival-rate',
          rate: 5,
          timeUnit: '1s',
          duration: '15m',
          preAllocatedVUs: 5,
          maxVUs: 15,
          gracefulStop: '5s',
        },
      },

      summaryTrendStats: [
        'avg',
        'med',
        'p(95)',
        'p(99)',
        'max',
      ],
    };

export default function () {
  const response = http.get(
    `${baseUrl}/feed/all?author=`,
    {
      headers: {
        Cookie: cookie,
        'X-FrameFeed-Drill': 'phase16',
        'User-Agent': 'FrameFeed-Incident-Drill',
        Accept: 'application/json',
      },

      tags: {
        name: 'V4 incident timeline',
      },

      redirects: 0,
      timeout: '10s',
    }
  );

  const body = response.body || '';

  const healthy = (
    response.status === 200 &&
    body.includes('"items"')
  );

  const injected = (
    response.status === 500 &&
    body.includes('FF-V4-001')
  );

  check(response, {
    'timeline request successful': () => healthy,
  });

  regressionRate.add(injected);

  latency.add(response.timings.duration);

  if (injected) {
    injectedErrors.add(1);

    console.log(
      `${new Date().toISOString()} ` +
      'INCIDENT V4 HTTP 500 FF-V4-001'
    );

  } else if (!healthy) {
    unexpectedErrors.add(1);

    console.error(
      `${new Date().toISOString()} ` +
      `UNEXPECTED HTTP ${response.status}`
    );

  } else if (smoke || __ITER % 20 === 0) {
    console.log(
      `${new Date().toISOString()} ` +
      'HEALTHY HTTP 200'
    );
  }
}