// Opt-in server-side Logmoth exporter. Node.js built-ins only; no app dependencies.
//
// Configuration is read at runtime from the server environment:
//   LOGMOTH_INSTANCE_URL  HTTPS origin of a running instance under logmoth.sh
//   LOGMOTH_INGEST_KEY    ingest-only API key (never logged, never exported)
// If either variable is missing or the origin is invalid, the exporter stays
// disabled and sends nothing.
//
// Exported events carry only allowlisted attributes: service, request_id,
// level, status, error_type. Bodies, headers, raw messages and personal data
// are never read or sent.

import { randomUUID } from 'node:crypto';

const BATCH_PATH = '/v1/ns/app_logs/events:batch';
const ALLOWED_ATTRS = ['service', 'request_id', 'level', 'status', 'error_type'];
const MAX_ATTR_BYTES = 256;

const DEFAULTS = {
  batchSize: 50,
  flushIntervalMs: 1000,
  timeoutMs: 5000,
  maxRetries: 3,
  retryBaseDelayMs: 500,
  maxRetryDelayMs: 30000,
  maxQueueEvents: 1000,
};

// Validate an HTTPS instance origin under logmoth.sh. Rejects non-HTTPS,
// the apex marketing host, other hosts, paths, and embedded credentials.
export function validateInstanceUrl(raw) {
  if (typeof raw !== 'string' || raw.trim() === '') return null;
  let url;
  try {
    url = new URL(raw.trim());
  } catch {
    return null;
  }
  if (url.protocol !== 'https:') return null;
  if (url.username !== '' || url.password !== '') return null;
  const host = url.hostname.toLowerCase();
  // Require a subdomain of logmoth.sh; the apex host is the marketing site.
  if (!host.endsWith('.logmoth.sh') || host === '.logmoth.sh') return null;
  return url.origin;
}

function truncateUtf8(value, maxBytes) {
  const buf = Buffer.from(value, 'utf8');
  if (buf.length <= maxBytes) return value;
  const decoder = new TextDecoder('utf-8', { fatal: true });
  for (let end = maxBytes; end > 0; end--) {
    try {
      return decoder.decode(buf.subarray(0, end));
    } catch {
      // Try one byte shorter so a multi-byte code point is never split.
    }
  }
  return '';
}

// Keep only allowlisted, short primitive attributes. Objects, arrays, null
// and undefined are dropped so structured payloads cannot leak.
function toAttr(value) {
  if (typeof value === 'number') return Number.isFinite(value) ? value : undefined;
  if (typeof value === 'boolean') return value;
  if (typeof value === 'string') return truncateUtf8(value, MAX_ATTR_BYTES);
  return undefined;
}

function buildAttrs(entry) {
  const attrs = {};
  if (!entry || typeof entry !== 'object') return attrs;
  for (const name of ALLOWED_ATTRS) {
    const value = toAttr(entry[name]);
    if (value !== undefined) attrs[name] = value;
  }
  if (typeof attrs.level === 'string') attrs.level = attrs.level.toLowerCase();
  return attrs;
}

function parseRetryAfter(value) {
  if (typeof value !== 'string' || value.trim() === '') return null;
  const trimmed = value.trim();
  if (/^\d+$/.test(trimmed)) return Number(trimmed) * 1000;
  const date = Date.parse(trimmed);
  if (!Number.isNaN(date)) return Math.max(0, date - Date.now());
  return null;
}

async function defaultTransport({ url, method, headers, body, signal }) {
  // redirect: 'manual' keeps the exporter on the configured origin; the 3xx
  // status is then rejected instead of followed.
  const res = await fetch(url, { method, headers, body, signal, redirect: 'manual' });
  return { status: res.status, headers: res.headers, body: await res.text() };
}

function defaultSleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function disabledExporter(reason) {
  return {
    enabled: false,
    reason,
    log() {
      return false;
    },
    async close() {
      return { delivered: 0, droppedBatches: 0 };
    },
  };
}

export function createLogmothExporter(options = {}) {
  const env = options.env ?? process.env;
  const instanceRaw = env.LOGMOTH_INSTANCE_URL;
  const key = env.LOGMOTH_INGEST_KEY;
  if (!instanceRaw || !key) return disabledExporter('missing_config');

  const origin = validateInstanceUrl(instanceRaw);
  if (!origin) {
    if (options.onError) options.onError('invalid_instance_url');
    return disabledExporter('invalid_instance_url');
  }

  const cfg = { ...DEFAULTS, ...options };
  const endpoint = origin + BATCH_PATH;
  const transport = options.transport ?? defaultTransport;
  const sleep = options.sleep ?? defaultSleep;
  const reportDrop = options.onDrop ?? ((info) => console.error('[logmoth] dropped batch:', info.reason, info.events));

  const queue = [];
  const batches = [];
  let pumpPromise = null;
  let timer = null;
  let schedTimer = null;
  let closed = false;
  let delivered = 0;
  let droppedBatches = 0;

  function pendingEvents() {
    let total = queue.length;
    for (const batch of batches) total += batch.count;
    return total;
  }

  function drop(reason, count) {
    droppedBatches++;
    reportDrop({ reason, events: count });
  }

  async function sendOnce(batch) {
    const controller = new AbortController();
    const abortTimer = setTimeout(() => controller.abort(), cfg.timeoutMs);
    if (typeof abortTimer.unref === 'function') abortTimer.unref();
    let res;
    try {
      res = await transport({
        url: endpoint,
        method: 'POST',
        headers: {
          authorization: `Bearer ${key}`,
          'content-type': 'application/x-ndjson',
        },
        body: batch.body,
        signal: controller.signal,
      });
    } catch {
      return { kind: 'retry', reason: controller.signal.aborted ? 'timeout' : 'network' };
    } finally {
      clearTimeout(abortTimer);
    }

    const status = res.status;
    const retryAfterMs = parseRetryAfter(res.headers?.get?.('retry-after'));

    if (status === 200) {
      // Success requires HTTP 200 with accepted and events.length both equal
      // to the batch size. Duplicates count as delivered; partial or malformed
      // replies are rejected.
      let parsed;
      try {
        parsed = JSON.parse(String(res.body));
      } catch {
        return { kind: 'retry', reason: 'malformed_reply' };
      }
      const accepted = parsed?.accepted;
      const eventsLen = parsed?.events?.length;
      if (accepted === batch.count && eventsLen === batch.count) return { kind: 'ok' };
      return { kind: 'retry', reason: 'partial_reply' };
    }
    if (status >= 300 && status < 400) return { kind: 'drop', reason: `redirect_${status}` };
    if (status === 408 || status === 429 || (status >= 500 && status <= 599)) {
      return { kind: 'retry', reason: `http_${status}`, retryAfterMs };
    }
    return { kind: 'drop', reason: `http_${status}` };
  }

  async function sendBatch(batch) {
    let attempt = 0;
    let backoffMs = cfg.retryBaseDelayMs;
    for (;;) {
      const result = await sendOnce(batch);
      if (result.kind === 'ok') {
        delivered += batch.count;
        return;
      }
      if (result.kind === 'drop') {
        drop(result.reason, batch.count);
        return;
      }
      if (attempt >= cfg.maxRetries) {
        drop(`retries_exhausted_${result.reason}`, batch.count);
        return;
      }
      let waitMs = Math.min(backoffMs, cfg.maxRetryDelayMs);
      if (result.retryAfterMs != null) {
        waitMs = Math.min(result.retryAfterMs, cfg.maxRetryDelayMs);
      }
      attempt++;
      backoffMs = Math.min(backoffMs * 2, cfg.maxRetryDelayMs);
      await sleep(waitMs);
    }
  }

  // Serialize sends so batches leave in order and one failure cannot overlap
  // with the next attempt; retries reuse the stored body bytes.
  function pump() {
    if (pumpPromise) return pumpPromise;
    pumpPromise = (async () => {
      try {
        while (batches.length > 0) {
          await sendBatch(batches[0]);
          batches.shift();
        }
      } finally {
        pumpPromise = null;
      }
    })();
    return pumpPromise;
  }

  function drainQueue() {
    while (queue.length > 0) {
      const events = queue.splice(0, cfg.batchSize);
      const body = events.map((event) => JSON.stringify(event)).join('\n') + '\n';
      batches.push({ body, count: events.length });
    }
    if (batches.length > 0) pump();
  }

  function clearTimers() {
    if (timer) clearTimeout(timer);
    if (schedTimer) clearTimeout(schedTimer);
    timer = null;
    schedTimer = null;
  }

  function schedule() {
    if (closed) return;
    if (queue.length >= cfg.batchSize) {
      // Size trigger: start the flush off the request path. It replaces a
      // pending time trigger so a full batch does not wait for the interval.
      if (timer) {
        clearTimeout(timer);
        timer = null;
      }
      if (schedTimer) return;
      schedTimer = setTimeout(() => {
        schedTimer = null;
        drainQueue();
      }, 0);
      if (typeof schedTimer.unref === 'function') schedTimer.unref();
      return;
    }
    if (timer || schedTimer) return;
    // Time trigger: flush partial batches after the interval.
    timer = setTimeout(() => {
      timer = null;
      drainQueue();
    }, cfg.flushIntervalMs);
    if (typeof timer.unref === 'function') timer.unref();
  }

  function log(entry) {
    if (closed) return false;
    const event = {
      ts: new Date().toISOString(),
      idempotency_key: randomUUID(),
      attrs: buildAttrs(entry),
    };
    if (pendingEvents() >= cfg.maxQueueEvents) {
      // Bounded queue: drop the oldest queued event rather than grow forever.
      if (queue.length > 0) queue.shift();
      drop('queue_overflow', 1);
      if (queue.length === 0) return false;
    }
    queue.push(event);
    schedule();
    return true;
  }

  async function close() {
    closed = true;
    clearTimers();
    drainQueue();
    while (batches.length > 0 || pumpPromise) {
      if (pumpPromise) await pumpPromise;
      else if (batches.length > 0) await pump();
      drainQueue();
    }
    return { delivered, droppedBatches };
  }

  return {
    enabled: true,
    reason: null,
    endpoint,
    log,
    close,
    stats() {
      return { delivered, droppedBatches, pending: pendingEvents() };
    },
  };
}
