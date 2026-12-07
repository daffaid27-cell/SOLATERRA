import { fetchGeminiWithNetworkRetry, sanitizeApiKey } from './gemini_fetch';

export interface SoilWorkerEnv {
  GEMINI_API_KEY?: string;
  GEMINI_MODEL?: string;
  GEMINI_FALLBACK_MODEL?: string;
}

export type SoilConfidenceLevel = 'tinggi' | 'sedang' | 'rendah';

interface SoilAnalyzeRequestBody {
  mimeType: string;
  imageBase64: string;
}

export interface SoilAnalysisResultPayload {
  isPhotoSufficient: boolean;
  visualCategory: string;
  colorDescription: string;
  estimatedTexture: string;
  structureAndAggregates: string;
  surfaceCondition: string;
  organicMatterIndication: string;
  foreignMaterials: string;
  visualObservations: string[];
  potentialStrengths: string[];
  potentialWeaknesses: string[];
  recommendations: string[];
  confidenceLevel: SoilConfidenceLevel;
  unmeasurableParametersNotice: string;
  limitations: string[];
  disclaimer: string;
}

interface GeminiGenerateContentResponse {
  promptFeedback?: {
    blockReason?: string;
  };
  candidates?: Array<{
    finishReason?: string;
    content?: {
      parts?: Array<{
        text?: string;
      }>;
    };
  }>;
}

interface GeminiErrorInfo {
  code?: number;
  status?: string;
  message?: string;
}

const ALLOWED_MIME_TYPES = new Set<string>([
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
]);

const ALLOWED_CONFIDENCE = new Set<SoilConfidenceLevel>([
  'tinggi',
  'sedang',
  'rendah',
]);

export const MAX_SOIL_IMAGE_BYTES = 4 * 1024 * 1024;
const MAX_BASE64_CHARS = Math.ceil((MAX_SOIL_IMAGE_BYTES * 4) / 3) + 4;
const MAX_REQUEST_BYTES = 6 * 1024 * 1024;

const TOTAL_TIMEOUT_MS = 35_000;
const PRIMARY_WITH_FALLBACK_TIMEOUT_MS = 15_000;
const MIN_FALLBACK_REMAINING_MS = 3_000;

const MANDATORY_UNMEASURABLE_NOTICE =
  'pH tanah, kandungan NPK, salinitas, dan kelembapan aktual: Belum dapat dipastikan melalui foto. Diperlukan alat pengukuran atau pengujian laboratorium.';

const DEFAULT_DISCLAIMER =
  'Analisis visual foto tanah bersifat indikatif awal berdasarkan tampilan permukaan. Parameter kimia dan fisika terukur (pH, NPK, salinitas, kadar air aktual) belum dapat dipastikan melalui foto dan memerlukan alat ukur atau uji laboratorium.';

const CORS_HEADERS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Accept',
};

class SoilHttpError extends Error {
  readonly status: number;
  readonly upstreamCode?: number;
  readonly upstreamStatus?: string;

  constructor(
    status: number,
    message: string,
    options?: { upstreamCode?: number; upstreamStatus?: string },
  ) {
    super(message);
    this.status = status;
    this.upstreamCode = options?.upstreamCode;
    this.upstreamStatus = options?.upstreamStatus;
  }
}

export async function handleSoilAnalyze(
  request: Request,
  env: SoilWorkerEnv,
  primaryModel: string,
  fallbackModel: string | null,
): Promise<Response> {
  const apiKey = sanitizeApiKey(env.GEMINI_API_KEY);
  if (apiKey.length === 0) {
    console.error('SOLASOIL Worker error: GEMINI_API_KEY secret belum diatur.');
    return jsonError(500, 'Konfigurasi server AI belum lengkap.');
  }

  try {
    const payload = await parseAndValidateSoilRequest(request);
    const analysis = await callGeminiWithFallback(
      payload,
      apiKey,
      primaryModel,
      fallbackModel,
      request.signal,
    );
    return jsonResponse(200, analysis);
  } catch (err) {
    if (err instanceof SoilHttpError) {
      return jsonError(err.status, err.message, {
        upstreamCode: err.upstreamCode,
        upstreamStatus: err.upstreamStatus,
      });
    }
    const detail = err instanceof Error ? err.message : 'Unknown error';
    console.error('SOLASOIL Worker unexpected error:', redactSecrets(detail, apiKey));
    return jsonError(500, 'Terjadi kesalahan internal saat menganalisis foto tanah.');
  }
}

async function parseAndValidateSoilRequest(
  request: Request,
): Promise<SoilAnalyzeRequestBody> {
  const contentType = request.headers.get('content-type')?.toLowerCase() ?? '';
  if (contentType.length > 0 && !contentType.includes('application/json')) {
    throw new SoilHttpError(
      415,
      'Content-Type harus application/json untuk endpoint /soil-analyze.',
    );
  }

  const contentLengthHeader = request.headers.get('content-length');
  if (contentLengthHeader) {
    const declaredLength = Number(contentLengthHeader);
    if (Number.isFinite(declaredLength) && declaredLength > MAX_REQUEST_BYTES) {
      throw new SoilHttpError(
        413,
        'Ukuran permintaan terlalu besar. Gunakan foto tanah maksimal 4 MB.',
      );
    }
  }

  const rawText = await readRequestTextWithLimit(request, MAX_REQUEST_BYTES);
  if (rawText.trim().length === 0) {
    throw new SoilHttpError(400, 'Body permintaan tidak boleh kosong.');
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(rawText);
  } catch {
    throw new SoilHttpError(400, 'Format JSON permintaan tidak valid.');
  }

  if (!isPlainObject(parsed)) {
    throw new SoilHttpError(400, 'Body permintaan harus berupa objek JSON.');
  }

  const rawMime = typeof parsed.mimeType === 'string' ? parsed.mimeType.trim().toLowerCase() : '';
  if (!ALLOWED_MIME_TYPES.has(rawMime)) {
    throw new SoilHttpError(
      400,
      'Format gambar tidak didukung. Gunakan JPG, PNG, WEBP, atau HEIC.',
    );
  }

  const rawBase64 = typeof parsed.imageBase64 === 'string' ? parsed.imageBase64.trim() : '';
  if (rawBase64.length === 0) {
    throw new SoilHttpError(400, 'Field imageBase64 wajib diisi.');
  }

  const cleanedBase64 = stripBase64DataUrlPrefix(rawBase64).replace(/\s+/g, '');
  if (cleanedBase64.length === 0 || cleanedBase64.length > MAX_BASE64_CHARS) {
    throw new SoilHttpError(
      400,
      'Ukuran foto tanah terlalu besar atau kosong. Maksimal 4 MB.',
    );
  }

  if (!/^[A-Za-z0-9+/]+={0,2}$/.test(cleanedBase64) || cleanedBase64.length % 4 !== 0) {
    throw new SoilHttpError(400, 'Format base64 gambar tidak valid.');
  }

  const decodedBytes = estimateBase64ByteLength(cleanedBase64);
  if (decodedBytes <= 0 || decodedBytes > MAX_SOIL_IMAGE_BYTES) {
    throw new SoilHttpError(
      400,
      'Ukuran foto tanah melebihi batas 4 MB.',
    );
  }

  return {
    mimeType: rawMime,
    imageBase64: cleanedBase64,
  };
}

async function callGeminiWithFallback(
  payload: SoilAnalyzeRequestBody,
  apiKey: string,
  primaryModel: string,
  fallbackModel: string | null,
  clientSignal: AbortSignal,
): Promise<SoilAnalysisResultPayload> {
  const deadline = Date.now() + TOTAL_TIMEOUT_MS;
  const hasFallback = fallbackModel !== null && fallbackModel !== primaryModel;

  const primaryBudget = hasFallback
    ? Math.min(PRIMARY_WITH_FALLBACK_TIMEOUT_MS, deadline - Date.now())
    : Math.max(1_000, deadline - Date.now());

  try {
    return await callSingleGeminiModel(
      payload,
      apiKey,
      primaryModel,
      primaryBudget,
      clientSignal,
    );
  } catch (primaryErr) {
    const remainingMs = deadline - Date.now();
    const shouldFallback =
      hasFallback &&
      primaryErr instanceof SoilHttpError &&
      (primaryErr.status === 404 ||
        primaryErr.status === 429 ||
        primaryErr.status === 502 ||
        primaryErr.status === 503 ||
        primaryErr.status === 504) &&
      remainingMs >= MIN_FALLBACK_REMAINING_MS;

    if (!shouldFallback || !fallbackModel) {
      throw primaryErr;
    }

    console.warn(
      `SOLASOIL Gemini ${primaryModel} gagal (HTTP ${primaryErr.status}). Fallback ke ${fallbackModel} (sisa ${remainingMs} ms).`,
    );

    return await callSingleGeminiModel(
      payload,
      apiKey,
      fallbackModel,
      remainingMs,
      clientSignal,
    );
  }
}

async function callSingleGeminiModel(
  payload: SoilAnalyzeRequestBody,
  apiKey: string,
  model: string,
  timeoutMs: number,
  clientSignal: AbortSignal,
): Promise<SoilAnalysisResultPayload> {
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
    model,
  )}:generateContent`;

  const controller = new AbortController();
  let timedOut = false;
  const timer = setTimeout(() => {
    timedOut = true;
    controller.abort();
  }, Math.max(1_000, timeoutMs));

  const onClientAbort = () => controller.abort();
  if (clientSignal.aborted) {
    clearTimeout(timer);
    throw new SoilHttpError(499, 'Permintaan analisis tanah dibatalkan.');
  }
  clientSignal.addEventListener('abort', onClientAbort, { once: true });

  const requestBody: Record<string, unknown> = {
    contents: [
      {
        role: 'user',
        parts: [
          { text: buildSoilPrompt() },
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
      maxOutputTokens: 1200,
      responseMimeType: 'application/json',
    },
  };

  let response: Response;
  let rawBody: string;
  try {
    response = await fetchGeminiWithNetworkRetry(
      endpoint,
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey,
        },
        body: JSON.stringify(requestBody),
        signal: controller.signal,
      },
      {
        clientSignal,
        isTimedOut: () => timedOut,
      },
    );
    rawBody = await response.text();
  } catch (err) {
    if (clientSignal.aborted) {
      throw new SoilHttpError(499, 'Permintaan analisis tanah dibatalkan.');
    }
    if (timedOut) {
      throw new SoilHttpError(
        504,
        'Waktu analisis foto tanah habis. Silakan coba lagi.',
      );
    }
    const detail = err instanceof Error ? err.message : 'Network error';
    console.error('SOLASOIL Gemini network error:', redactSecrets(detail, apiKey));
    throw new SoilHttpError(
      503,
      'Layanan AI sementara tidak dapat dihubungi. Coba beberapa saat lagi.',
    );
  } finally {
    clearTimeout(timer);
    clientSignal.removeEventListener('abort', onClientAbort);
  }

  if (!response.ok) {
    const info = extractGeminiErrorInfo(rawBody);
    const mappedStatus =
      response.status === 429
        ? 429
        : response.status === 400
        ? 400
        : response.status >= 500
        ? 503
        : 502;
    const message =
      response.status === 429
        ? 'Permintaan analisis tanah terlalu sering. Coba lagi sebentar.'
        : 'Layanan AI sementara mengalami gangguan. Silakan coba lagi.';
    throw new SoilHttpError(mappedStatus, message, {
      upstreamCode: info.code ?? response.status,
      upstreamStatus: info.status,
    });
  }

  let parsedEnvelope: GeminiGenerateContentResponse;
  try {
    parsedEnvelope = JSON.parse(rawBody) as GeminiGenerateContentResponse;
  } catch {
    throw new SoilHttpError(502, 'Respons layanan AI tidak valid.');
  }

  if (parsedEnvelope.promptFeedback?.blockReason) {
    throw new SoilHttpError(
      422,
      'Foto tidak dapat dianalisis oleh filter keamanan AI. Gunakan foto permukaan tanah yang jelas.',
    );
  }

  const candidate = parsedEnvelope.candidates?.[0];
  const textPart = candidate?.content?.parts
    ?.map((p) => p.text ?? '')
    .join('')
    .trim();

  if (!textPart) {
    throw new SoilHttpError(502, 'Layanan AI tidak mengembalikan hasil analisis tanah.');
  }

  const rawJson = extractJsonObjectText(textPart);
  let modelOutput: unknown;
  try {
    modelOutput = JSON.parse(rawJson);
  } catch {
    throw new SoilHttpError(502, 'Format JSON hasil analisis tanah tidak valid.');
  }

  return normalizeSoilResult(modelOutput);
}

function buildSoilPrompt(): string {
  return [
    'Kamu adalah asisten agronomi SOLASOIL pada aplikasi SOLATERRA yang menganalisis foto permukaan tanah secara visual.',
    'Tugasmu:',
    '1. Pertama, periksa apakah foto benar-benar memperlihatkan tanah/media tanam secara cukup jelas (tidak buram parah, tidak gelap total, dan bukan objek lain seperti wajah, dinding, kertas, atau daun semata).',
    '2. Jika foto tidak jelas atau bukan tanah, tetapkan "isPhotoSufficient": false, "visualCategory": "Foto Tidak Memadai", "confidenceLevel": "rendah", jelaskan alasannya, dan sarankan cara mengambil ulang foto tanah yang jelas.',
    '3. Jika foto memadai, evaluasi karakteristik VISUAL tanah secara objektif dan umum (tanpa bergantung pada satu komoditas tertentu):',
    '   - Warna tanah (mis. cokelat gelap, hitam keabu-abuan, cokelat kemerahan, kekuningan, pucat).',
    '   - Perkiraan tekstur visual (mis. tampak gembur/lempung, berpasir, bergumpal/liat, remah organik).',
    '   - Struktur dan agregat tanah yang terlihat.',
    '   - Kondisi permukaan tanah (tampak kering/retak, agak lembap, basah/becek, atau memadat).',
    '   - Keberadaan bahan organik yang terlihat (humus, serasah daun, kompos, potongan akar).',
    '   - Kerikil, pasir, batu kecil, plastik, atau material lain yang terlihat.',
    '   - Potensi kelebihan dan kekurangan secara visual serta rekomendasi perbaikan tanah yang praktis.',
    'BATASAN AKURASI WAJIB:',
    '- JANGAN pernah mengklaim atau menuliskan angka pH, NPK, salinitas, kelembapan aktual (%), atau skor kesuburan numerik dari foto.',
    '- Untuk field "unmeasurableParametersNotice", selalu tuliskan secara jujur bahwa pH tanah, NPK, salinitas, dan kelembapan aktual: "Belum dapat dipastikan melalui foto. Diperlukan alat pengukuran atau pengujian laboratorium."',
    '- Gunakan Bahasa Indonesia yang jelas, objektif, dan ringkas.',
    'Kembalikan HANYA objek JSON valid dengan struktur persis berikut:',
    '{',
    '  "isPhotoSufficient": true,',
    '  "visualCategory": "string (contoh: Tanah Gelap Gembur / Tanah Kering Berpasir / Tanah Liat Padat / Foto Tidak Memadai)",',
    '  "colorDescription": "string",',
    '  "estimatedTexture": "string",',
    '  "structureAndAggregates": "string",',
    '  "surfaceCondition": "string",',
    '  "organicMatterIndication": "string",',
    '  "foreignMaterials": "string",',
    '  "visualObservations": ["string"],',
    '  "potentialStrengths": ["string"],',
    '  "potentialWeaknesses": ["string"],',
    '  "recommendations": ["string"],',
    '  "confidenceLevel": "tinggi | sedang | rendah",',
    '  "unmeasurableParametersNotice": "pH tanah, kandungan NPK, salinitas, dan kelembapan aktual: Belum dapat dipastikan melalui foto. Diperlukan alat pengukuran atau pengujian laboratorium.",',
    '  "limitations": ["string"],',
    '  "disclaimer": "string"',
    '}',
  ].join('\n');
}

function normalizeSoilResult(raw: unknown): SoilAnalysisResultPayload {
  if (!isPlainObject(raw)) {
    throw new SoilHttpError(502, 'Struktur hasil analisis tanah tidak sesuai.');
  }

  const isPhotoSufficient = raw.isPhotoSufficient === true;
  const rawConfidence =
    typeof raw.confidenceLevel === 'string'
      ? raw.confidenceLevel.trim().toLowerCase()
      : 'rendah';
  const confidenceLevel: SoilConfidenceLevel = !isPhotoSufficient
    ? 'rendah'
    : ALLOWED_CONFIDENCE.has(rawConfidence as SoilConfidenceLevel)
    ? (rawConfidence as SoilConfidenceLevel)
    : 'sedang';

  const visualObservations = normalizeStringList(raw.visualObservations);
  const potentialStrengths = normalizeStringList(raw.potentialStrengths);
  const potentialWeaknesses = normalizeStringList(raw.potentialWeaknesses);
  const recommendations = normalizeStringList(raw.recommendations);
  const limitations = normalizeStringList(raw.limitations);

  if (
    !limitations.some((l) =>
      l.toLowerCase().includes('belum dapat dipastikan melalui foto'),
    )
  ) {
    limitations.unshift(MANDATORY_UNMEASURABLE_NOTICE);
  }

  if (!isPhotoSufficient) {
    if (recommendations.length === 0) {
      recommendations.push(
        'Ambil ulang foto permukaan tanah dari jarak 20–30 cm dengan pencahayaan alami merata dan fokus tajam.',
      );
    }
    return {
      isPhotoSufficient: false,
      visualCategory: 'Foto Tidak Memadai',
      colorDescription:
        cleanString(raw.colorDescription) ||
        'Warna tanah belum dapat diamati dengan jelas.',
      estimatedTexture:
        cleanString(raw.estimatedTexture) ||
        'Tekstur visual belum dapat diperkirakan dari foto ini.',
      structureAndAggregates:
        cleanString(raw.structureAndAggregates) ||
        'Struktur agregat tanah belum terlihat jelas.',
      surfaceCondition:
        cleanString(raw.surfaceCondition) ||
        'Kondisi permukaan tanah belum dapat dipastikan.',
      organicMatterIndication:
        cleanString(raw.organicMatterIndication) ||
        'Bahan organik belum dapat diamati dari foto ini.',
      foreignMaterials:
        cleanString(raw.foreignMaterials) ||
        'Material lain belum dapat diamati dari foto ini.',
      visualObservations:
        visualObservations.length > 0
          ? visualObservations
          : [
              'Foto tampak kurang jelas, gelap, atau tidak memperlihatkan permukaan tanah secara langsung.',
            ],
      potentialStrengths: [],
      potentialWeaknesses:
        potentialWeaknesses.length > 0
          ? potentialWeaknesses
          : ['Objek tanah tidak terlihat cukup jelas untuk dievaluasi.'],
      recommendations,
      confidenceLevel: 'rendah',
      unmeasurableParametersNotice: MANDATORY_UNMEASURABLE_NOTICE,
      limitations,
      disclaimer: cleanString(raw.disclaimer) || DEFAULT_DISCLAIMER,
    };
  }

  return {
    isPhotoSufficient: true,
    visualCategory:
      cleanString(raw.visualCategory) || 'Karakteristik Visual Tanah Umum',
    colorDescription:
      cleanString(raw.colorDescription) || 'Warna tanah teramati secara visual.',
    estimatedTexture:
      cleanString(raw.estimatedTexture) || 'Tekstur visual bersifat indikatif.',
    structureAndAggregates:
      cleanString(raw.structureAndAggregates) ||
      'Struktur agregat teramati pada permukaan.',
    surfaceCondition:
      cleanString(raw.surfaceCondition) || 'Kondisi permukaan teramati secara visual.',
    organicMatterIndication:
      cleanString(raw.organicMatterIndication) ||
      'Tidak terlihat indikasi bahan organik yang menonjol.',
    foreignMaterials:
      cleanString(raw.foreignMaterials) ||
      'Tidak terlihat material asing yang dominan.',
    visualObservations:
      visualObservations.length > 0
        ? visualObservations
        : ['Permukaan tanah terlihat pada foto untuk pengamatan visual awal.'],
    potentialStrengths,
    potentialWeaknesses,
    recommendations:
      recommendations.length > 0
        ? recommendations
        : [
            'Lakukan uji pH dan tekstur fisik sederhana (uji remas/jar test) di lapangan untuk konfirmasi.',
          ],
    confidenceLevel,
    unmeasurableParametersNotice: MANDATORY_UNMEASURABLE_NOTICE,
    limitations,
    disclaimer: cleanString(raw.disclaimer) || DEFAULT_DISCLAIMER,
  };
}

function cleanString(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

function normalizeStringList(value: unknown): string[] {
  if (!Array.isArray(value)) return [];
  return value
    .map((item) => (typeof item === 'string' ? item.trim() : ''))
    .filter((item) => item.length > 0)
    .slice(0, 8);
}

function stripBase64DataUrlPrefix(raw: string): string {
  const idx = raw.indexOf('base64,');
  return idx >= 0 ? raw.slice(idx + 'base64,'.length) : raw;
}

function estimateBase64ByteLength(base64: string): number {
  let padding = 0;
  if (base64.endsWith('==')) padding = 2;
  else if (base64.endsWith('=')) padding = 1;
  return Math.floor((base64.length * 3) / 4) - padding;
}

function extractJsonObjectText(text: string): string {
  const trimmed = text.trim();
  if (trimmed.startsWith('{') && trimmed.endsWith('}')) return trimmed;
  const start = trimmed.indexOf('{');
  const end = trimmed.lastIndexOf('}');
  if (start >= 0 && end > start) {
    return trimmed.slice(start, end + 1);
  }
  return trimmed;
}

function extractGeminiErrorInfo(rawBody: string): GeminiErrorInfo {
  try {
    const parsed = JSON.parse(rawBody) as { error?: GeminiErrorInfo };
    return parsed.error ?? {};
  } catch {
    return {};
  }
}

async function readRequestTextWithLimit(
  request: Request,
  maxBytes: number,
): Promise<string> {
  if (!request.body) return '';
  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      if (value) {
        total += value.byteLength;
        if (total > maxBytes) {
          throw new SoilHttpError(
            413,
            'Ukuran permintaan melebihi batas 6 MB. Kompres foto tanah terlebih dahulu.',
          );
        }
        chunks.push(value);
      }
    }
  } finally {
    reader.releaseLock();
  }
  const merged = new Uint8Array(total);
  let offset = 0;
  for (const chunk of chunks) {
    merged.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return new TextDecoder('utf-8').decode(merged);
}

function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function redactSecrets(text: string, apiKey: string): string {
  if (!apiKey) return text;
  return text.split(apiKey).join('[REDACTED]');
}

function jsonResponse(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      ...CORS_HEADERS,
    },
  });
}

function jsonError(
  status: number,
  message: string,
  extra?: { upstreamCode?: number; upstreamStatus?: string },
): Response {
  return jsonResponse(status, {
    error: message,
    ...(extra?.upstreamCode !== undefined
      ? { upstreamCode: extra.upstreamCode }
      : {}),
    ...(extra?.upstreamStatus ? { upstreamStatus: extra.upstreamStatus } : {}),
  });
}
