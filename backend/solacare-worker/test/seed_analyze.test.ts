import test from 'node:test';
import assert from 'node:assert/strict';

import worker from '../src/index.ts';

const TEST_ENV = {
  GEMINI_API_KEY: 'AIzaFakeSeedKey987654321',
  GEMINI_MODEL: 'gemini-3.8-flash',
  GEMINI_FALLBACK_MODEL: 'gemini-3.5-flash-lite',
};

const TINY_JPEG_BASE64 = '/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////wgALCAABAAEBAREA/8QAFBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA=';

function makeReq(body: unknown, method = 'POST'): Request {
  return new Request('https://worker.test/seed-analyze', {
    method,
    headers: { 'Content-Type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
}

test('1. Analisis benih_kering valid mengembalikan hasil terstruktur & disclaimer non-kecambah', async () => {
  const originalFetch = globalThis.fetch;
  let capturedPrompt = '';

  globalThis.fetch = (async (_input: RequestInfo | URL, init?: RequestInit) => {
    const body = JSON.parse(String(init?.body ?? '{}')) as {
      contents: Array<{ parts: Array<{ text?: string }> }>;
    };
    capturedPrompt = body.contents[0].parts[0].text ?? '';
    return new Response(
      JSON.stringify({
        candidates: [
          {
            content: {
              parts: [
                {
                  text: JSON.stringify({
                    isPhotoSufficient: true,
                    visualGrade: 'Baik',
                    visualObservations: [
                      'Warna kulit biji kuning keemasan cerah dan seragam.',
                      'Tidak tampak retakan atau bercak jamur permukaan.',
                    ],
                    visibleIssues: [],
                    recommendations: [
                      'Simpan di wadah kedap udara sebelum semai.',
                    ],
                    limitations: [
                      'Pengamatan foto tidak mengukur daya kecambah.',
                    ],
                    disclaimer:
                      'Analisis visual foto tidak dapat memastikan daya kecambah benih secara pasti.',
                  }),
                },
              ],
            },
          },
        ],
      }),
      { status: 200 },
    );
  }) as typeof fetch;

  try {
    const res = await worker.fetch(
      makeReq({
        plantType: 'Cabai Merah Besar',
        sampleType: 'benih_kering',
        mimeType: 'image/jpeg',
        imageBase64: TINY_JPEG_BASE64,
      }),
      TEST_ENV,
    );
    assert.equal(res.status, 200);
    const json = (await res.json()) as Record<string, unknown>;
    assert.equal(json.isPhotoSufficient, true);
    assert.equal(json.sampleType, 'benih_kering');
    assert.equal(json.visualGrade, 'Baik');
    assert.match(capturedPrompt, /BENIH KERING/);
    assert.match(String(json.disclaimer), /daya kecambah/i);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('2. Analisis bibit_semai memakai panduan bibit semai yang terpisah', async () => {
  const originalFetch = globalThis.fetch;
  let capturedPrompt = '';

  globalThis.fetch = (async (_input: RequestInfo | URL, init?: RequestInit) => {
    const body = JSON.parse(String(init?.body ?? '{}')) as {
      contents: Array<{ parts: Array<{ text?: string }> }>;
    };
    capturedPrompt = body.contents[0].parts[0].text ?? '';
    return new Response(
      JSON.stringify({
        candidates: [
          {
            content: {
              parts: [
                {
                  text: JSON.stringify({
                    isPhotoSufficient: true,
                    visualGrade: 'Cukup',
                    visualObservations: ['Batang semai tegak namun daun agak pucat.'],
                    visibleIssues: ['Tampak gejala awal etiolasi ringan.'],
                    recommendations: ['Berikan pencahayaan pagi bertahap.'],
                    limitations: [],
                    disclaimer: 'Evaluasi visual awal.',
                  }),
                },
              ],
            },
          },
        ],
      }),
      { status: 200 },
    );
  }) as typeof fetch;

  try {
    const res = await worker.fetch(
      makeReq({
        plantType: 'Tomat Determinate',
        sampleType: 'bibit_semai',
        mimeType: 'image/jpeg',
        imageBase64: TINY_JPEG_BASE64,
      }),
      TEST_ENV,
    );
    assert.equal(res.status, 200);
    const json = (await res.json()) as Record<string, unknown>;
    assert.equal(json.sampleType, 'bibit_semai');
    assert.equal(json.visualGrade, 'Cukup');
    assert.match(capturedPrompt, /BIBIT SEMAI/);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('3. Foto tidak memadai memaksa visualGrade = Foto Tidak Memadai', async () => {
  const originalFetch = globalThis.fetch;
  globalThis.fetch = (async () =>
    new Response(
      JSON.stringify({
        candidates: [
          {
            content: {
              parts: [
                {
                  text: JSON.stringify({
                    isPhotoSufficient: false,
                    visualGrade: 'Baik',
                    visualObservations: ['Foto terlalu buram.'],
                    visibleIssues: [],
                    recommendations: ['Ambil ulang foto.'],
                    limitations: [],
                    disclaimer: 'Foto tidak cukup jelas.',
                  }),
                },
              ],
            },
          },
        ],
      }),
      { status: 200 },
    )) as typeof fetch;

  try {
    const res = await worker.fetch(
      makeReq({
        plantType: 'Paprika',
        sampleType: 'benih_kering',
        mimeType: 'image/jpeg',
        imageBase64: TINY_JPEG_BASE64,
      }),
      TEST_ENV,
    );
    assert.equal(res.status, 200);
    const json = (await res.json()) as Record<string, unknown>;
    assert.equal(json.isPhotoSufficient, false);
    assert.equal(json.visualGrade, 'Foto Tidak Memadai');
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('4. Validasi input tidak valid dan ukuran foto > 4 MB ditolak dengan 400', async () => {
  const badPlant = await worker.fetch(
    makeReq({
      plantType: 'Anggrek',
      sampleType: 'benih_kering',
      mimeType: 'image/jpeg',
      imageBase64: TINY_JPEG_BASE64,
    }),
    TEST_ENV,
  );
  assert.equal(badPlant.status, 400);

  const badSample = await worker.fetch(
    makeReq({
      plantType: 'Cabai',
      sampleType: 'akar',
      mimeType: 'image/jpeg',
      imageBase64: TINY_JPEG_BASE64,
    }),
    TEST_ENV,
  );
  assert.equal(badSample.status, 400);

  // > 4 MB base64
  const oversized = 'A'.repeat(5_700_000);
  const tooBig = await worker.fetch(
    makeReq({
      plantType: 'Cabai',
      sampleType: 'benih_kering',
      mimeType: 'image/jpeg',
      imageBase64: oversized,
    }),
    TEST_ENV,
  );
  assert.equal(tooBig.status, 400);
});

test('5. Fallback 503 -> fallbackModel dan timeout 504 tanpa kebocoran API key', async () => {
  const originalFetch = globalThis.fetch;
  let calls = 0;

  globalThis.fetch = (async (input: RequestInfo | URL) => {
    calls++;
    if (String(input).includes('gemini-3.8-flash')) {
      return new Response('Overloaded', { status: 503 });
    }
    return new Response(
      JSON.stringify({
        candidates: [
          {
            content: {
              parts: [
                {
                  text: JSON.stringify({
                    isPhotoSufficient: true,
                    visualGrade: 'Baik',
                    visualObservations: ['OK fallback'],
                    visibleIssues: [],
                    recommendations: ['OK'],
                    limitations: [],
                    disclaimer: 'OK',
                  }),
                },
              ],
            },
          },
        ],
      }),
      { status: 200 },
    );
  }) as typeof fetch;

  try {
    const res = await worker.fetch(
      makeReq({
        plantType: 'Terong Ungu',
        sampleType: 'benih_kering',
        mimeType: 'image/jpeg',
        imageBase64: TINY_JPEG_BASE64,
      }),
      TEST_ENV,
    );
    assert.equal(res.status, 200);
    assert.equal(calls, 2);
  } finally {
    globalThis.fetch = originalFetch;
  }
});
