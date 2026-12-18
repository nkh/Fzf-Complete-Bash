#!/usr/bin/env node
// Isolated server-side example for the Logmoth exporter. This project is a
// client-side Bash tool, so this small Node HTTP handler stands in for a
// server request handler with synthetic requests.
//
// Run:  node examples/logmoth-server.mjs
// Then: curl -H 'x-request-id: req-offline-0001' http://127.0.0.1:8787/api/items
//
// The handler keeps its existing console log line and also calls the opt-in
// exporter. Nothing leaves the machine unless both LOGMOTH_INSTANCE_URL and
// LOGMOTH_INGEST_KEY are set in the server environment. The ingest key is read
// only by the exporter and never reaches this file, the response or the logs.

import { createServer } from 'node:http';
import { randomUUID } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { createLogmothExporter } from './logmoth-exporter.mjs';

const SERVICE = 'fzf-complete-example';

export function createRequestHandler({ exporter = createLogmothExporter() } = {}) {
  return function handleRequest(req, res) {
    // Existing correlation ID: reuse the incoming x-request-id header.
    const incoming = req.headers['x-request-id'];
    const requestId = typeof incoming === 'string' && incoming.trim() !== '' ? incoming.trim() : randomUUID();
    const startedAt = Date.now();

    let status = 404;
    let errorType = null;
    let payload = { error: 'not_found' };
    if (req.method === 'GET' && req.url === '/health') {
      status = 200;
      payload = { ok: true };
    } else if (req.method === 'GET' && req.url === '/api/items') {
      status = 200;
      payload = { items: ['synthetic-a', 'synthetic-b'] };
    } else if (req.method === 'GET' && req.url === '/boom') {
      status = 500;
      errorType = 'synthetic_failure';
      payload = { error: 'internal_error' };
    }

    const level = status >= 500 ? 'error' : 'info';

    // Existing logging path stays in place (no bodies, headers or query data).
    console.log(JSON.stringify({ service: SERVICE, request_id: requestId, level, status, duration_ms: Date.now() - startedAt }));

    // Opt-in Logmoth export: allowlisted fields only, never a raw message.
    exporter.log({
      service: SERVICE,
      request_id: requestId,
      level,
      status,
      ...(errorType ? { error_type: errorType } : {}),
    });

    res.writeHead(status, { 'content-type': 'application/json', 'x-request-id': requestId });
    res.end(JSON.stringify(payload));
  };
}

const isMain = process.argv[1] && pathToFileURL(process.argv[1]).href === import.meta.url;
if (isMain) {
  const port = Number(process.env.PORT) || 8787;
  const exporter = createLogmothExporter();
  const server = createServer(createRequestHandler({ exporter }));
  server.listen(port, '127.0.0.1', () => {
    console.log(`example server listening on http://127.0.0.1:${port} (logmoth export ${exporter.enabled ? 'enabled' : 'disabled'})`);
  });
  const shutdown = () => {
    server.close(async () => {
      await exporter.close();
      process.exit(0);
    });
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}
