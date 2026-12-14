import { fetchGeminiWithNetworkRetry, sanitizeApiKey } from './gemini_fetch';

export interface GrowWorkerEnv {
  GEMINI_API_KEY?: string;
  GEMINI_MODEL?: string;
  GEMINI_FALLBACK_MODEL?: string;
}

export type GrowJournalStatus = 'baik' | 'perlu_perhatian' | 'tidak_dapat_dinilai';
export type GrowConfidenceLevel = 'tinggi' | 'sedang' | 'rendah';

interface GrowAnalyzeRequestBody {
  plantName: string;
  cropType: string;
  ageDays?: number;
  mimeType: string;
  imageBase64: string;
  previousEntrySummary?: string;
}

export interface GrowJournalAnalysisPayload {
  isPhotoSufficient: boolean;
  visualCondition: string;
  growthObservation: string;
  plantPartsObservation: string;
  stressOrIssueIndication: string;
  comparisonWithPrevious: string;
  careRecommendations: string[];
  growthStatus: GrowJournalStatus;
  confidenceLevel: GrowConfidenceLevel;
  limitations: string[];
  disclaimer: string;
}

interface GeminiGenerateContentResponse {
  promptFeedback?: { blockReason?: string };
  candidates?: Array<{
    finishReason?: string;
    content?: { parts?: Array<{ text?: string }> };
  }>;
}

const ALLOWED_MIME_TYPES = new Set<string>([
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
]);

const ALLOWED_STATUS = new Set<GrowJournalStatus>([
  'baik',
  'perlu_perhatian',
  'tidak_dapat_dinilai',
]);

const ALLOWED_CONFIDENCE = new Set<GrowConfidenceLevel>([
  'tinggi',
  'sedang',
  'rendah',
]);

const MAX_IMAGE_BYTES = 4 * 1024 * 1024;
const MAX_BASE64_CHARS = Math.ceil((MAX_IMAGE_BYTES * 4) / 3) + 4;
const MAX_REQUEST_BYTES = 6 * 1024 * 1024;
const TOTAL_TIMEOUT_MS = 35_000;
const PRIMARY_WITH_FALLBACK_TIMEOUT_MS = 16_000;
const MIN_FALLBACK_REMAINING_MS = 3_000;

const DEFAULT_DISCLAIMER =
  'Catatan Smart Photo Journal dihasilkan dari pengamatan visual foto dan bersifat indikatif. Pengukuran tinggi pasti (cm) atau diagnosis laboratorium tetap memerlukan pengukuran langsung.';

const CORS_HEADERS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Accept',
};

class GrowHttpError extends Error {
  readonly status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

export async function handleGrowAnalyze(
  request: Request,
  env: GrowWorkerEnv,
  primaryModel: string,
  fallbackModel: string | null,
): Promise<Response> {
  const apiKey = sanitizeApiKey(env.GEMINI_API_KEY);
  if (!apiKey) {
    return jsonError(500, 'Konfigurasi server AI belum lengkap.');
  }

  try {
    const payload = await parseRequest(request);
    const analysis = await callGeminiWithFallback(
      payload,
      apiKey,
      primaryModel,
      fallbackModel,
      request.signal,
    );
    return jsonResponse(200, analysis);
  } catch (err) {
    if (err instanceof GrowHttpError) {
      return jsonError(err.status, err.message);
    }
    return jsonError(
      500,
      'Terjadi kesalahan internal saat menganalisis foto jurnal tanaman.',
    );
  }
}

async function parseRequest(request: Request): Promise<GrowAnalyzeRequestBody> {
  const ct = request.headers.get('content-type')?.toLowerCase() ?? '';
  if (ct.length > 0 && !ct.includes('application/json')) {
    throw new GrowHttpError(415, 'Content-Type harus application/json.');
  }

  const rawText = await request.text();
  if (new TextEncoder().encode(rawText).byteLength > MAX_REQUEST_BYTES) {
    throw new GrowHttpError(413, 'Ukuran foto terlalu besar (maksimal 4 MB).');
  }
  if (!rawText.trim()) {
    throw new GrowHttpError(400, 'Body permintaan tidak boleh kosong.');
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(rawText);
  } catch {
    throw new GrowHttpError(400, 'Format JSON tidak valid.');
  }
  if (typeof parsed !== 'object' || parsed === null || Array.isArray(parsed)) {
    throw new GrowHttpError(400, 'Body permintaan harus berupa objek JSON.');
  }

  const obj = parsed as Record<string, unknown>;
  const mimeType =
    typeof obj.mimeType === 'string' ? obj.mimeType.trim().toLowerCase() : '';
  if (!ALLOWED_MIME_TYPES.has(mimeType)) {
    throw new GrowHttpError(400, 'Format foto tidak didukung.');
  }

  const imageBase64 =
    typeof obj.imageBase64 === 'string'
      ? obj.imageBase64.replace(/\s+/g, '')
      : '';
  if (!imageBase64 || imageBase64.length > MAX_BASE64_CHARS) {
    throw new GrowHttpError(400, 'Data foto tidak valid atau melebihi batas 4 MB.');
  }

  const plantName =
    typeof obj.plantName === 'string' && obj.plantName.trim().length > 0
      ? obj.plantName.trim().slice(0, 80)
      : 'Tanaman';
  const cropType =
    typeof obj.cropType === 'string' && obj.cropType.trim().length > 0
      ? obj.cropType.trim().slice(0, 80)
      : plantName;
  const ageDays =
    typeof obj.ageDays === 'number' && Number.isFinite(obj.ageDays) && obj.ageDays >= 0
      ? Math.round(obj.ageDays)
      : undefined;
  const previousEntrySummary =
    typeof obj.previousEntrySummary === 'string' &&
    obj.previousEntrySummary.trim().length > 0
      ? obj.previousEntrySummary.trim().slice(0, 500)
      : undefined;

  return {
    plantName,
    cropType,
    ageDays,
    mimeType,
    imageBase64,
    previousEntrySummary,
  };
}

function buildGrowPrompt(payload: GrowAnalyzeRequestBody): string {
  const ageInfo =
    payload.ageDays !== undefined ? `Umur tercatat: ${payload.ageDays} HST.` : '';
  const prevInfo = payload.previousEntrySummary
    ? `Ringkasan dokumentasi sebelumnya: "${payload.previousEntrySummary}".`
    : 'Belum ada dokumentasi foto sebelumnya.';

  return [
    'Anda adalah asisten agronomi Smart Photo Journal SOLATERRA.',
    `Analisis foto harian untuk tanaman "${payload.plantName}" (komoditas: ${payload.cropType}). ${ageInfo}`,
    prevInfo,
    '',
    'ATURAN KEJUJURAN KETAT:',
    '1. Laporkan HANYA apa yang benar-benar terlihat di foto.',
    '2. JANGAN mengarang ukuran tinggi dalam cm, persentase pasti, atau diagnosis penyakit yang tidak terbukti dari foto.',
    '3. Jika foto buram, terlalu gelap, terlalu jauh, atau bukan tanaman, set isPhotoSufficient=false, growthStatus="tidak_dapat_dinilai", dan jelaskan keterbatasannya dengan jujur.',
    '4. Gunakan Bahasa Indonesia yang ringkas, jelas, dan praktis untuk petani.',
    '',
    'Keluarkan HANYA objek JSON valid dengan struktur persis berikut:',
    '{',
    '  "isPhotoSufficient": boolean,',
    '  "visualCondition": "ringkasan kondisi visual tanaman secara keseluruhan",',
    '  "growthObservation": "pengamatan ukuran, kerimbunan, atau fase pertumbuhan yang terlihat tanpa mengarang angka",',
    '  "plantPartsObservation": "kondisi daun, batang, bunga, atau buah yang terlihat di foto",',
    '  "stressOrIssueIndication": "indikasi gangguan/stres jika terlihat, atau nyatakan tidak ada gejala jelas terlihat",',
    '  "comparisonWithPrevious": "perbandingan jujur dengan dokumentasi sebelumnya jika ada, atau nyatakan ini dokumentasi awal",',
    '  "careRecommendations": ["rekomendasi perawatan berikutnya 1", "rekomendasi 2"],',
    '  "growthStatus": "baik" | "perlu_perhatian" | "tidak_dapat_dinilai",',
    '  "confidenceLevel": "tinggi" | "sedang" | "rendah",',
    '  "limitations": ["keterbatasan pengamatan dari foto"],',
    '  "disclaimer": "catatan keterbatasan analisis visual"',
    '}',
  ].join('\n');
}

async function callGeminiWithFallback(
  payload: GrowAnalyzeRequestBody,
  apiKey: string,
  primaryModel: string,
  fallbackModel: string | null,
  clientSignal: AbortSignal,
): Promise<GrowJournalAnalysisPayload> {
  const deadline = Date.now() + TOTAL_TIMEOUT_MS;
  const hasFallback = fallbackModel !== null && fallbackModel !== primaryModel;
  const primaryBudget = hasFallback
    ? Math.min(PRIMARY_WITH_FALLBACK_TIMEOUT_MS, deadline - Date.now())
    : Math.max(1_000, deadline - Date.now());

  try {
    return await callSingleModel(payload, apiKey, primaryModel, primaryBudget, clientSignal);
  } catch (err) {
    const remaining = deadline - Date.now();
    if (
      hasFallback &&
      fallbackModel &&
      err instanceof GrowHttpError &&
      (err.status === 404 || err.status === 429 || err.status >= 500) &&
      remaining >= MIN_FALLBACK_REMAINING_MS
    ) {
      return await callSingleModel(payload, apiKey, fallbackModel, remaining, clientSignal);
    }
    throw err;
  }
}

async function callSingleModel(
  payload: GrowAnalyzeRequestBody,
  apiKey: string,
  model: string,
  timeoutMs: number,
  clientSignal: AbortSignal,
): Promise<GrowJournalAnalysisPayload> {
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
    model,
  )}:generateContent`;

  const controller = new AbortController();
  let timedOut = false;
  const timer = setTimeout(() => {
    timedOut = true;
    controller.abort();
  }, Math.max(1_000, timeoutMs));

  const onAbort = () => controller.abort();
  if (clientSignal.aborted) {
    clearTimeout(timer);
    throw new GrowHttpError(499, 'Analisis foto jurnal dibatalkan.');
  }
  clientSignal.addEventListener('abort', onAbort, { once: true });

  const body = {
    contents: [
      {
        role: 'user',
        parts: [
          { text: buildGrowPrompt(payload) },
          {
            inlineData: {
              mimeType: payload.mimeType,
              data: payload.imageBase64,
            },
          },
        ],
      },
    ],
    generationConfig: {
      temperature: 0.2,
      maxOutputTokens: 2048,
      responseMimeType: 'application/json',
    },
  };

  let response: Response;
  let rawText: string;
  try {
    response = await fetchGeminiWithNetworkRetry(
      endpoint,
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey,
        },
        body: JSON.stringify(body),
        signal: controller.signal,
      },
      { clientSignal, isTimedOut: () => timedOut },
    );
    rawText = await response.text();
  } catch {
    if (timedOut) {
      throw new GrowHttpError(504, 'Waktu analisis foto jurnal habis. Coba lagi.');
    }
    throw new GrowHttpError(503, 'Layanan AI sedang tidak dapat dihubungi.');
  } finally {
    clearTimeout(timer);
    clientSignal.removeEventListener('abort', onAbort);
  }

  if (!response.ok) {
    const mapped =
      response.status === 429
        ? 429
        : response.status >= 500
        ? 503
        : 502;
    throw new GrowHttpError(mapped, 'Layanan AI sedang sibuk. Silakan coba lagi.');
  }

  const envelope = JSON.parse(rawText) as GeminiGenerateContentResponse;
  const text = envelope.candidates?.[0]?.content?.parts
    ?.map((p) => p.text ?? '')
    .join('')
    .trim();
  if (!text) {
    throw new GrowHttpError(502, 'Respon AI kosong.');
  }

  return normalizePayload(extractJsonObject(text));
}

function extractJsonObject(text: string): Record<string, unknown> {
  const cleaned = text
    .replace(/^```json\s*/i, '')
    .replace(/^```\s*/i, '')
    .replace(/```\s*$/i, '')
    .trim();
  const parsed = JSON.parse(cleaned);
  if (typeof parsed !== 'object' || parsed === null || Array.isArray(parsed)) {
    throw new GrowHttpError(502, 'Format hasil AI tidak valid.');
  }
  return parsed as Record<string, unknown>;
}

function strOr(val: unknown, fallback: string): string {
  return typeof val === 'string' && val.trim().length > 0 ? val.trim() : fallback;
}

function strList(val: unknown, fallback: string[]): string[] {
  if (!Array.isArray(val)) return fallback;
  const items = val
    .filter((e): e is string => typeof e === 'string')
    .map((e) => e.trim())
    .filter((e) => e.length > 0);
  return items.length > 0 ? items : fallback;
}

function normalizePayload(raw: Record<string, unknown>): GrowJournalAnalysisPayload {
  const isPhotoSufficient = raw.isPhotoSufficient !== false;
  const rawStatus = strOr(raw.growthStatus, 'baik').toLowerCase() as GrowJournalStatus;
  const growthStatus: GrowJournalStatus = !isPhotoSufficient
    ? 'tidak_dapat_dinilai'
    : ALLOWED_STATUS.has(rawStatus)
    ? rawStatus
    : 'baik';
  const rawConf = strOr(raw.confidenceLevel, 'sedang').toLowerCase() as GrowConfidenceLevel;
  const confidenceLevel: GrowConfidenceLevel = ALLOWED_CONFIDENCE.has(rawConf)
    ? rawConf
    : 'sedang';

  return {
    isPhotoSufficient,
    visualCondition: strOr(
      raw.visualCondition,
      isPhotoSufficient
        ? 'Kondisi visual tanaman tampak teramati pada foto.'
        : 'Foto kurang jelas untuk menilai kondisi tanaman.',
    ),
    growthObservation: strOr(
      raw.growthObservation,
      'Perkembangan ukuran hanya dinilai secara visual dari foto tanpa angka pengukuran pasti.',
    ),
    plantPartsObservation: strOr(
      raw.plantPartsObservation,
      'Bagian daun dan batang teramati secara umum pada foto.',
    ),
    stressOrIssueIndication: strOr(
      raw.stressOrIssueIndication,
      'Tidak ada gejala stres berat yang terlihat jelas dari foto.',
    ),
    comparisonWithPrevious: strOr(
      raw.comparisonWithPrevious,
      'Belum ada perbandingan dengan foto sebelumnya.',
    ),
    careRecommendations: strList(raw.careRecommendations, [
      'Lanjutkan penyiraman teratur sesuai kebutuhan media tanam.',
      'Ambil foto ulang di pencahayaan terang pada dokumentasi berikutnya.',
    ]),
    growthStatus,
    confidenceLevel,
    limitations: strList(raw.limitations, [
      'Analisis berbasis foto tidak menggantikan pengukuran tinggi langsung maupun uji laboratorium.',
    ]),
    disclaimer: strOr(raw.disclaimer, DEFAULT_DISCLAIMER),
  };
}

function jsonResponse(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8', ...CORS_HEADERS },
  });
}

function jsonError(status: number, message: string): Response {
  return jsonResponse(status, { error: message });
}
