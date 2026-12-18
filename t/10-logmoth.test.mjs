// Offline example for the Logmoth exporter. Uses only synthetic inputs and an
// in-memory fake transport, so it sends no traffic and needs no ingest key.
// Run:  node --test t/10-logmoth.test.mjs

import test from 'node:test';
import assert from 'node:assert/strict';
import { createLogmothExporter } from '../examples/logmoth-exporter.mjs';

const INSTANCE = 'https://demo.logmoth.sh';
const BATCH_URL = 'https://demo.logmoth.sh/v1/ns/app_logs/events:batch';
const FAKE_KEY = 'synthetic-ingest-key-not-real';
const REQUEST_ID = 'req-offline-0001';

function fakeTransport(responses) {
  const calls = [];
  async function transport(req) {
    calls.push(req);
    const next = responses.shift();
    if (!next) return { status: 500, headers: new Headers(), body: '{}' };
    return next;
  }
  return { calls, transport };
}

function okReply(count) {
  return {
    status: 200,
    headers: new Headers(),
    body: JSON.stringify({ accepted: count, events: { length: count } }),
  };
}

test('retries a rate-limited batch with identical bytes and distinct event IDs', async () => {
  const { calls, transport } = fakeTransport([
    { status: 429, headers: new Headers({ 'retry-after': '1' }), body: '{"error":"rate_limited"}' },
    okReply(2),
  ]);
  const drops = [];
  const sleeps = [];
  const exporter = createLogmothExporter({
    env: { LOGMOTH_INSTANCE_URL: INSTANCE, LOGMOTH_INGEST_KEY: FAKE_KEY },
    transport,
    sleep: async (ms) => {
      sleeps.push(ms);
    },
    batchSize: 2,
    flushIntervalMs: 60_000,
    retryBaseDelayMs: 10,
    maxRetryDelayMs: 5000,
    onDrop: (info) => drops.push(info),
  });

  exporter.log({
    service: 'fzf-complete-example',
    request_id: REQUEST_ID,
    level: 'ERROR',
    status: 500,
    error_type: 'synthetic_failure',
    message: 'SECRET-MESSAGE-1',
    body: 'SECRET-BODY-1',
    headers: { authorization: 'Bearer SECRET-HEADER' },
    email: 'synthetic@example.test',
  });
  exporter.log({
    service: 'fzf-complete-example',
    request_id: REQUEST_ID,
    level: 'info',
    status: 200,
    message: 'SECRET-MESSAGE-2',
    body: 'SECRET-BODY-2',
  });

  // Network I/O stays off the request path: nothing is sent synchronously.
  assert.equal(calls.length, 0, 'log() must not send synchronously');

  const result = await exporter.close();

  assert.equal(calls.length, 2, 'one 429 then one retry');
  assert.deepEqual(sleeps, [1000], 'Retry-After header sets the retry delay');
  assert.equal(drops.length, 0, 'delivered batch is not reported as dropped');
  assert.equal(result.delivered, 2);
  assert.equal(result.droppedBatches, 0);

  const first = calls[0];
  const second = calls[1];
  assert.equal(first.url, BATCH_URL, 'posts to the events:batch path');
  assert.equal(first.method, 'POST');
  assert.equal(first.headers.authorization, `Bearer ${FAKE_KEY}`, 'uses bearer authorization');
  assert.equal(first.headers['content-type'], 'application/x-ndjson');
  assert.equal(first.headers['content-type'], second.headers['content-type']);

  assert.equal(second.body, first.body, 'retry sends identical bytes');

  const lines = first.body.split('\n').filter((line) => line !== '');
  assert.equal(lines.length, 2, 'two NDJSON lines');
  const events = lines.map((line) => JSON.parse(line));

  for (const event of events) {
    assert.deepEqual(Object.keys(event).sort(), ['attrs', 'idempotency_key', 'ts']);
    assert.match(event.ts, /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$/);
    assert.equal(event.attrs.service, 'fzf-complete-example');
    assert.equal(event.attrs.request_id, REQUEST_ID, 'events share the correlation ID');
    assert.equal(typeof event.idempotency_key, 'string');
    assert.ok(event.idempotency_key.length > 0);
  }
  assert.notEqual(events[0].idempotency_key, events[1].idempotency_key, 'per-event keys are distinct');

  assert.deepEqual(Object.keys(events[0].attrs).sort(), ['error_type', 'level', 'request_id', 'service', 'status']);
  assert.equal(events[0].attrs.level, 'error');
  assert.equal(events[0].attrs.status, 500);
  assert.equal(events[0].attrs.error_type, 'synthetic_failure');
  assert.deepEqual(Object.keys(events[1].attrs).sort(), ['level', 'request_id', 'service', 'status']);

  const wire = calls.map((call) => call.body).join('\n');
  for (const forbidden of ['SECRET', 'synthetic@example.test', '"headers"', '"message"', '"body"', FAKE_KEY]) {
    assert.ok(!wire.includes(forbidden), `payload must not contain ${forbidden}`);
  }
});

test('missing or invalid configuration stays disabled and sends nothing', async () => {
  const cases = [
    {},
    { LOGMOTH_INSTANCE_URL: INSTANCE },
    { LOGMOTH_INGEST_KEY: FAKE_KEY },
    { LOGMOTH_INSTANCE_URL: 'http://demo.logmoth.sh', LOGMOTH_INGEST_KEY: FAKE_KEY },
    { LOGMOTH_INSTANCE_URL: 'https://user:pass@demo.logmoth.sh', LOGMOTH_INGEST_KEY: FAKE_KEY },
    { LOGMOTH_INSTANCE_URL: 'https://logmoth.sh', LOGMOTH_INGEST_KEY: FAKE_KEY },
    { LOGMOTH_INSTANCE_URL: 'https://logmoth.example.test', LOGMOTH_INGEST_KEY: FAKE_KEY },
  ];
  for (const env of cases) {
    const { calls, transport } = fakeTransport([]);
    const exporter = createLogmothExporter({ env, transport, batchSize: 1, flushIntervalMs: 1, onError: () => {} });
    assert.equal(exporter.enabled, false, `disabled for ${JSON.stringify(Object.keys(env))}`);
    assert.equal(exporter.log({ service: 'svc', request_id: 'req-offline-0002', level: 'info', status: 200 }), false);
    await exporter.close();
    assert.equal(calls.length, 0, 'no request is made while disabled');
  }
});

test('rejects redirects without following them and surfaces the dropped batch', async () => {
  const { calls, transport } = fakeTransport([
    { status: 302, headers: new Headers({ location: 'https://evil.example.test/' }), body: '' },
  ]);
  const drops = [];
  const exporter = createLogmothExporter({
    env: { LOGMOTH_INSTANCE_URL: INSTANCE, LOGMOTH_INGEST_KEY: FAKE_KEY },
    transport,
    batchSize: 1,
    flushIntervalMs: 60_000,
    sleep: async () => {},
    onDrop: (info) => drops.push(info),
  });
  exporter.log({ service: 'fzf-complete-example', request_id: 'req-offline-0003', level: 'info', status: 200 });
  const result = await exporter.close();
  assert.equal(calls.length, 1, 'redirect is not retried and not followed');
  assert.equal(result.droppedBatches, 1);
  assert.equal(drops.length, 1);
  assert.match(drops[0].reason, /redirect/);
});
