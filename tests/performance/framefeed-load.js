import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate, Trend, Counter } from 'k6/metrics';

const feedFailures = new Rate('feed_failures');
const feedLatency = new Trend('feed_latency', true);
const successfulFeeds = new Counter('successful_feeds');

const smoke = __ENV.SMOKE === 'true';

const baseUrl = (__ENV.BASE_URL || '').replace(/\/+$/, '');
const cookie = __ENV.FF_COOKIE || '';

const feeds = [
  {
    name: 'all',
    path: __ENV.ALL_PATH,
    marker: __ENV.ALL_MARKER,
  },
  {
    name: 'photos',
    path: __ENV.PHOTOS_PATH,
    marker: __ENV.PHOTOS_MARKER,
  },
  {
    name: 'reels',
    path: __ENV.REELS_PATH,
    marker: __ENV.REELS_MARKER,
  },
  {
    name: 'posts',
    path: __ENV.POSTS_PATH,
    marker: __ENV.POSTS_MARKER,
  },
];

if (!baseUrl || !cookie) {
  throw new Error('BASE_URL and FF_COOKIE are required');
}

for (const feed of feeds) {
  if (
    !feed.path ||
    !feed.path.startsWith('/') ||
    feed.path.startsWith('//') ||
    !feed.marker
  ) {
    throw new Error(`Invalid path or marker for ${feed.name}`);
  }
}

const thresholds = {
  feed_failures: [
    'rate<0.01',
    {
      threshold: 'rate<0.05',
      abortOnFail: true,
      delayAbortEval: '30s',
    },
  ],

  http_req_failed: ['rate<0.01'],

  feed_latency: [
    'p(95)<500',
    'p(99)<1000',
  ],

  checks: ['rate>0.99'],
};

for (const feed of feeds) {
  thresholds[`feed_latency{feed:${feed.name}}`] = [
    'p(95)<500',
  ];
}

export const options = smoke
  ? {
      vus: 1,
      iterations: 1,
      maxRedirects: 0,
      thresholds: {
        checks: ['rate==1'],
      },
    }
  : {
      stages: [
        { duration: '1m', target: 5 },
        { duration: '2m', target: 15 },
        { duration: '2m', target: 30 },
        { duration: '2m', target: 50 },
        { duration: '3m', target: 50 },
        { duration: '2m', target: 0 },
      ],

      gracefulRampDown: '15s',

      maxRedirects: 0,

      thresholds,

      summaryTrendStats: [
        'avg',
        'min',
        'med',
        'max',
        'p(90)',
        'p(95)',
        'p(99)',
      ],
    };

function requestFeed(feed) {
  const tags = {
    feed: feed.name,
    name: `GET ${feed.name}`,
  };

  const response = http.get(`${baseUrl}${feed.path}`, {
    headers: {
      Cookie: cookie,
      Accept: '*/*',
      'User-Agent': 'FrameFeed-k6-V1-Observability',
    },

    tags,

    redirects: 0,

    timeout: '10s',
  });

  const valid = check(
    response,
    {
      [`${feed.name} returned HTTP 200`]:
        (r) => r.status === 200,

      [`${feed.name} returned expected feed content`]:
        (r) =>
          typeof r.body === 'string' &&
          r.body.includes(feed.marker),
    },
    tags
  );

  feedFailures.add(!valid, tags);

  feedLatency.add(response.timings.duration, tags);

  if (valid) {
    successfulFeeds.add(1, tags);
  }

  if (smoke || (!valid && __ITER === 0 && __VU <= 3)) {
    console.log(
      `feed=${feed.name} status=${response.status} ` +
      `valid=${valid} ` +
      `duration_ms=${response.timings.duration.toFixed(2)}`
    );
  }
}

export default function () {
  const offset = smoke ? 0 : (__VU + __ITER) % feeds.length;

  for (let i = 0; i < feeds.length; i++) {
    const feed = feeds[(offset + i) % feeds.length];

    requestFeed(feed);

    if (!smoke) {
      sleep(0.5 + Math.random());
    }
  }
}