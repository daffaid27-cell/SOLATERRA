import test from 'node:test';
import assert from 'node:assert/strict';

import worker from '../src/index.ts';
import {
  MAX_SOLALY_HISTORY_ITEMS,
  MAX_SOLALY_MESSAGE_CHARS,
} from '../src/solaly_chat.ts';

const TEST_ENV = {
  GEMINI_API_KEY: 'AIzaTestFakeKey1234567890Secret',
  GEMINI_MODEL: 'gemini-3.8-flash',
  GEMINI_FALLBACK_MODEL: 'gemini-3.5-flash-lite',
};

function makeJsonRequest(
  path: string,
  body: unknown,
  method = 'POST',
): Request {
  return new Request(`https://worker.test${path}`, {
    method,
    headers: { 'Content-Type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
}

test('1. Pesan valid dengan konteks mengembalikan 200 dan mengirim konteks + aturan ke Gemini tanpa membocorkan API key', async () => {
  const originalFetch = globalThis.fetch;
  let capturedUrl = '';
  let capturedBody: Record<string, unknown> | null = null;
  let capturedApiKeyHeader = '';

  globalThis.fetch = (async (input: RequestInfo | URL, init?: RequestInit) => {
    capturedUrl = String(input);
    capturedApiKeyHeader =
      (init?.headers as Record<string, string>)['x-goog-api-key'] ?? '';
    capturedBody = JSON.parse(String(init?.body ?? '{}')) as Record<
      string,
      unknown
    >;

    return new Response(
      JSON.stringify({
        candidates: [
          {
            content: {
              parts: [
                {
                  text: 'Berdasarkan data SOLASOIL Anda untuk Cabai Merah Besar (skor 78/100), kondisi tanah cukup baik.',
                },
              ],
            },
          },
        ],
      }),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }) as typeof fetch;

  try {
    const req = makeJsonRequest('/solaly-chat', {
      message: 'Jelaskan hasil analisis tanah saya untuk cabai.',
      history: [
        { role: 'user', text: 'Halo SOLALY' },
        { role: 'assistant', text: 'Halo! Ada yang bisa saya bantu?' },
      ],
      moduleContext: {
        solasoil: { crop: 'Cabai Merah Besar', score: 78, ph: 6.2 },
        solagrow: { monitoredPlants: 2 },
      },
    });

    const res = await worker.fetch(req, TEST_ENV);
    assert.equal(res.status, 200);
    const json = (await res.json()) as Record<string, unknown>;

    assert.equal(json.model, 'gemini-3.8-flash');
    assert.equal(json.usedFallback, false);
    assert.equal(json.hasModuleContext, true);
    assert.equal(json.processedHistoryCount, 2);
    assert.equal(json.historyTruncated, false);
    assert.match(String(json.reply), /Cabai Merah Besar/);
    assert.equal(JSON.stringify(json).includes(TEST_ENV.GEMINI_API_KEY), false);

    assert.match(capturedUrl, /models\/gemini-3\.8-flash:generateContent/);
    assert.equal(capturedApiKeyHeader, TEST_ENV.GEMINI_API_KEY);
    const sysParts = (
      capturedBody?.systemInstruction as { parts: Array<{ text: string }> }
    ).parts[0].text;
    assert.match(sysParts, /SOLALY/);
    assert.match(sysParts, /Bahasa Indonesia/);
    assert.match(sysParts, /Cabai Merah Besar/);
    assert.match(sysParts, /Jangan pernah mengarang/);
    assert.match(sysParts, /diagnosis/);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('2. Pesan kosong ditolak dengan HTTP 400', async () => {
  const res = await worker.fetch(
    makeJsonRequest('/solaly-chat', { message: '   ' }),
    TEST_ENV,
  );
  assert.equal(res.status, 400);
  const json = (await res.json()) as Record<string, unknown>;
  assert.match(String(json.error), /tidak boleh kosong/i);
});

test('3. Pesan terlalu panjang ditolak dengan HTTP 400', async () => {
  const tooLong = 'a'.repeat(MAX_SOLALY_MESSAGE_CHARS + 1);
  const res = await worker.fetch(
    makeJsonRequest('/solaly-chat', { message: tooLong }),
    TEST_ENV,
  );
  assert.equal(res.status, 400);
  const json = (await res.json()) as Record<string, unknown>;
  assert.match(String(json.error), /melebihi batas maksimal/i);
});

test('4. Riwayat percakapan melebihi batas dipotong ke 10 turn terakhir', async () => {
  const originalFetch = globalThis.fetch;
  let sentContentsCount = 0;

  globalThis.fetch = (async (_input: RequestInfo | URL, init?: RequestInit) => {
    const body = JSON.parse(String(init?.body ?? '{}')) as {
      contents: Array<unknown>;
    };
    sentContentsCount = body.contents.length;
    return new Response(
      JSON.stringify({
        candidates: [{ content: { parts: [{ text: 'Jawaban OK' }] } }],
      }),
      { status: 200 },
    );
  }) as typeof fetch;

  try {
    const longHistory = Array.from({ length: 14 }, (_, i) => ({
      role: i % 2 === 0 ? 'user' : 'assistant',
      text: `Pesan ke-${i + 1}`,
    }));
    const res = await worker.fetch(
      makeJsonRequest('/solaly-chat', {
        message: 'Pertanyaan terbaru',
        history: longHistory,
      }),
      TEST_ENV,
    );

    assert.equal(res.status, 200);
    const json = (await res.json()) as Record<string, unknown>;
    assert.equal(json.processedHistoryCount, MAX_SOLALY_HISTORY_ITEMS);
    assert.equal(json.historyTruncated, true);
    // 10 history turns + 1 current user message = 11 contents
    assert.equal(sentContentsCount, MAX_SOLALY_HISTORY_ITEMS + 1);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('5. Konteks modul kosong tetap diproses dengan jujur', async () => {
  const originalFetch = globalThis.fetch;
  let capturedSystemPrompt = '';

  globalThis.fetch = (async (_input: RequestInfo | URL, init?: RequestInit) => {
    const body = JSON.parse(String(init?.body ?? '{}')) as {
      systemInstruction: { parts: Array<{ text: string }> };
    };
    capturedSystemPrompt = body.systemInstruction.parts[0].text;
    return new Response(
      JSON.stringify({
        candidates: [
          {
            content: {
              parts: [{ text: 'Belum ada data modul yang tercatat.' }],
            },
          },
        ],
      }),
      { status: 200 },
    );
  }) as typeof fetch;

  try {
    const res = await worker.fetch(
      makeJsonRequest('/solaly-chat', {
        message: 'Bagaimana hasil panen saya?',
        moduleContext: {},
      }),
      TEST_ENV,
    );
    assert.equal(res.status, 200);
    const json = (await res.json()) as Record<string, unknown>;
    assert.equal(json.hasModuleContext, false);
    assert.match(capturedSystemPrompt, /Belum ada data modul yang dikirim/);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('6. API key tidak tersedia mengembalikan HTTP 500 tanpa membocorkan rahasia', async () => {
  const res = await worker.fetch(
    makeJsonRequest('/solaly-chat', { message: 'Halo SOLALY' }),
    { ...TEST_ENV, GEMINI_API_KEY: '' },
  );
  assert.equal(res.status, 500);
  const json = (await res.json()) as Record<string, unknown>;
  assert.equal(json.error, 'Konfigurasi server AI belum lengkap.');
});

test('7a. Primary gagal 503 melakukan fallback ke fallbackModel dan berhasil', async () => {
  const originalFetch = globalThis.fetch;
  const calledModels: string[] = [];

  globalThis.fetch = (async (input: RequestInfo | URL) => {
    const url = String(input);
    calledModels.push(url);
    if (url.includes('gemini-3.8-flash')) {
      return new Response(
        JSON.stringify({ error: { code: 503, message: 'Service overloaded' } }),
        { status: 503 },
      );
    }
    return new Response(
      JSON.stringify({
        candidates: [{ content: { parts: [{ text: 'Respons fallback' }] } }],
      }),
      { status: 200 },
    );
  }) as typeof fetch;

  try {
    const res = await worker.fetch(
      makeJsonRequest('/solaly-chat', { message: 'Tips menyiram tomat?' }),
      TEST_ENV,
    );
    assert.equal(res.status, 200);
    const json = (await res.json()) as Record<string, unknown>;
    assert.equal(json.usedFallback, true);
    assert.equal(json.model, 'gemini-3.5-flash-lite');
    assert.equal(calledModels.length, 2);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('7b. Upstream timeout / AbortError mengembalikan HTTP 504 tanpa membocorkan API key', async () => {
  const originalFetch = globalThis.fetch;

  globalThis.fetch = (async () => {
    const err = new Error(
      `Timeout while calling key=${TEST_ENV.GEMINI_API_KEY}`,
    );
    err.name = 'AbortError';
    throw err;
  }) as typeof fetch;

  try {
    const res = await worker.fetch(
      makeJsonRequest('/solaly-chat', { message: 'Tips pemupukan cabai?' }),
      TEST_ENV,
    );
    assert.equal(res.status, 504);
    const raw = await res.text();
    assert.equal(raw.includes(TEST_ENV.GEMINI_API_KEY), false);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('8. Endpoint lama (/health, /analyze, /garden-analyze, /garden-visualize) tetap berjalan normal tanpa regresi', async () => {
  const healthRes = await worker.fetch(
    new Request('https://worker.test/health', { method: 'GET' }),
    TEST_ENV,
  );
  assert.equal(healthRes.status, 200);
  const healthJson = (await healthRes.json()) as Record<string, unknown>;
  assert.equal(healthJson.status, 'ok');
  assert.equal(healthJson.service, 'solacare-worker');
  assert.equal(healthJson.model, 'gemini-3.8-flash');
  assert.equal(healthJson.fallbackModel, 'gemini-3.5-flash-lite');

  const analyzeWrongMethod = await worker.fetch(
    new Request('https://worker.test/analyze', { method: 'GET' }),
    TEST_ENV,
  );
  assert.equal(analyzeWrongMethod.status, 405);

  const gardenAnalyzeWrongMethod = await worker.fetch(
    new Request('https://worker.test/garden-analyze', { method: 'GET' }),
    TEST_ENV,
  );
  assert.equal(gardenAnalyzeWrongMethod.status, 405);

  const gardenVisualizeWrongMethod = await worker.fetch(
    new Request('https://worker.test/garden-visualize', { method: 'GET' }),
    TEST_ENV,
  );
  assert.equal(gardenVisualizeWrongMethod.status, 405);

  const solalyWrongMethod = await worker.fetch(
    new Request('https://worker.test/solaly-chat', { method: 'GET' }),
    TEST_ENV,
  );
  assert.equal(solalyWrongMethod.status, 405);
});
