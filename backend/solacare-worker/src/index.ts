import { fetchGeminiWithNetworkRetry, sanitizeApiKey } from './gemini_fetch';
import { handleGardenAnalyze } from './garden_analyze';
import { handleGardenVisualize } from './garden_visualize';
import { handleGrowAnalyze } from './grow_analyze';
import { handleSeedAnalyze } from './seed_analyze';
import { handleSoilAnalyze } from './soil_analyze';
import { handleSolalyChat } from './solaly_chat';

export interface Env {
  GEMINI_API_KEY?: string;
  GEMINI_MODEL?: string;
  GEMINI_FALLBACK_MODEL?: string;
  GEMINI_IMAGE_MODEL?: string;
  GEMINI_IMAGE_FALLBACK_MODEL?: string;
}

type AnalysisMode = 'manual' | 'auto';

interface AnalyzeRequestBody {
  analysisMode: AnalysisMode;
  plantType: string;
  mimeType: string;
  imageBase64: string;
}

type ConfidenceLevel = 'rendah' | 'sedang' | 'tinggi';

interface CareAnalysisResultPayload {
  conditionName: string;
  confidenceLevel: ConfidenceLevel;
  isUncertain: boolean;
  visibleSymptoms: string[];
  treatments: string[];
  preventions: string[];
  disclaimer: string;
  detectedPlantType: string | null;
  plantConfidenceLevel: ConfidenceLevel | null;
  isAutoDetected: boolean;
  isPlantUncertain: boolean;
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

const ALLOWED_PLANTS = new Set<string>([
  'Cabai',
  'Tomat',
  'Terong',
  'Kentang',
  'Paprika',
]);

const AUTO_DETECT_LABEL = 'Deteksi Otomatis';
const UNKNOWN_PLANT_LABEL = 'Tidak Diketahui';
const ALLOWED_DETECTED_PLANTS = new Set<string>([
  ...ALLOWED_PLANTS,
  UNKNOWN_PLANT_LABEL,
]);

const ALLOWED_MIME_TYPES = new Set<string>([
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
]);

const MAX_IMAGE_BYTES = 4 * 1024 * 1024;
const MAX_BASE64_CHARS = Math.ceil((MAX_IMAGE_BYTES * 4) / 3) + 4;
// Batas total body request: 4 MB gambar (~5,33 MB Base64) + overhead JSON/whitespace = 6 MB.
const MAX_REQUEST_BYTES = 6 * 1024 * 1024;
const TOTAL_PROCESS_TIMEOUT_MS = 35_000;
const PRIMARY_WITH_FALLBACK_TIMEOUT_MS = 15_000;
const MIN_FALLBACK_REMAINING_MS = 3_000;
const DEFAULT_GEMINI_MODEL = 'gemini-3.8-flash';
const DEFAULT_FALLBACK_MODEL = 'gemini-3.5-flash-lite';
const DEFAULT_DISCLAIMER =
  'Hasil analisis AI bersifat indikatif awal dan bukan pengganti pemeriksaan langsung oleh ahli agronomi atau petugas lapangan.';

const CORS_HEADERS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Accept',
};

class HttpError extends Error {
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

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);
    const path = normalizePath(url.pathname);
    const primaryModel = resolvePrimaryModelName(env.GEMINI_MODEL);
    const fallbackModel = resolveFallbackModelName(
      env.GEMINI_FALLBACK_MODEL,
      primaryModel,
    );

    if (path === '/health') {
      if (request.method !== 'GET') {
        return jsonError(405, 'Metode tidak diizinkan untuk endpoint /health.');
      }
      return jsonResponse(200, {
        status: 'ok',
        service: 'solacare-worker',
        model: primaryModel,
        fallbackModel,
        hasGeminiKey: Boolean(sanitizeApiKey(env.GEMINI_API_KEY)),
      });
    }

    if (path === '/analyze') {
      if (request.method !== 'POST') {
        return jsonError(405, 'Gunakan metode POST untuk endpoint /analyze.');
      }
      return handleAnalyze(request, env, primaryModel, fallbackModel);
    }

    if (path === '/garden-analyze') {
      if (request.method !== 'POST') {
        return jsonError(
          405,
          'Gunakan metode POST untuk endpoint /garden-analyze.',
        );
      }
      return handleGardenAnalyze(request, env, primaryModel, fallbackModel);
    }

    if (path === '/garden-visualize') {
      if (request.method !== 'POST') {
        return jsonError(
          405,
          'Gunakan metode POST untuk endpoint /garden-visualize.',
        );
      }
      return handleGardenVisualize(request, env);
    }

    if (path === '/solaly-chat') {
      if (request.method !== 'POST') {
        return jsonError(
          405,
          'Gunakan metode POST untuk endpoint /solaly-chat.',
        );
      }
      return handleSolalyChat(request, env, primaryModel, fallbackModel);
    }

    if (path === '/seed-analyze') {
      if (request.method !== 'POST') {
        return jsonError(
          405,
          'Gunakan metode POST untuk endpoint /seed-analyze.',
        );
      }
      return handleSeedAnalyze(request, env, primaryModel, fallbackModel);
    }

    if (path === '/soil-analyze') {
      if (request.method !== 'POST') {
        return jsonError(
          405,
          'Gunakan metode POST untuk endpoint /soil-analyze.',
        );
      }
      return handleSoilAnalyze(request, env, primaryModel, fallbackModel);
    }

    if (path === '/grow-analyze') {
      if (request.method !== 'POST') {
        return jsonError(
          405,
          'Gunakan metode POST untuk endpoint /grow-analyze.',
        );
      }
      return handleGrowAnalyze(request, env, primaryModel, fallbackModel);
    }

    return jsonError(404, 'Endpoint tidak ditemukan.');
  },
};

function normalizePath(pathname: string): string {
  if (pathname.length > 1 && pathname.endsWith('/')) {
    return pathname.slice(0, -1);
  }
  return pathname;
}

function resolvePrimaryModelName(rawModel?: string): string {
  const trimmed = rawModel?.trim() ?? '';
  return trimmed.length > 0 ? trimmed : DEFAULT_GEMINI_MODEL;
}

function resolveFallbackModelName(
  rawFallback: string | undefined,
  primaryModel: string,
): string | null {
  const candidate =
    rawFallback === undefined ? DEFAULT_FALLBACK_MODEL : rawFallback.trim();
  if (candidate.length === 0 || candidate === primaryModel) {
    return null;
  }
  return candidate;
}

async function handleAnalyze(
  request: Request,
  env: Env,
  primaryModel: string,
  fallbackModel: string | null,
): Promise<Response> {
  const apiKey = sanitizeApiKey(env.GEMINI_API_KEY);
  if (apiKey.length === 0) {
    console.error('SOLACARE Worker error: GEMINI_API_KEY secret belum diatur.');
    return jsonError(500, 'Konfigurasi server AI belum lengkap.');
  }

  try {
    const payload = await parseAndValidateRequest(request);
    const analysis = await callGeminiWithFallback(
      apiKey,
      primaryModel,
      fallbackModel,
      payload,
      request.signal,
    );
    return jsonResponse(200, analysis);
  } catch (error) {
    if (error instanceof HttpError) {
      return jsonError(error.status, error.message, {
        upstreamCode: error.upstreamCode,
        upstreamStatus: error.upstreamStatus,
      });
    }
    console.error(
      'SOLACARE Worker unexpected error:',
      sanitizeErrorMessage(summarizeError(error), apiKey),
    );
    return jsonError(500, 'Terjadi kesalahan internal pada server AI.');
  }
}

async function parseAndValidateRequest(
  request: Request,
): Promise<AnalyzeRequestBody> {
  const contentType = request.headers.get('content-type') ?? '';
  if (
    contentType.length > 0 &&
    !contentType.toLowerCase().includes('application/json')
  ) {
    throw new HttpError(400, 'Content-Type harus application/json.');
  }

  // Pemeriksaan awal Content-Length sebelum membaca request body.
  await validateContentLengthHeader(request);

  const rawBodyText = await readRequestTextWithLimit(
    request,
    MAX_REQUEST_BYTES,
  );

  if (rawBodyText.trim().length === 0) {
    throw new HttpError(400, 'Body request tidak boleh kosong.');
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(rawBodyText);
  } catch {
    throw new HttpError(400, 'Format body request bukan JSON yang valid.');
  }

  if (!isPlainObject(parsed)) {
    throw new HttpError(400, 'Body request harus berupa objek JSON.');
  }

  const rawPlantType = parsed.plantType;
  const plantType =
    typeof rawPlantType === 'string' ? rawPlantType.trim() : '';

  const rawMode = parsed.analysisMode;
  let analysisMode: AnalysisMode;
  if (rawMode === undefined || rawMode === null) {
    analysisMode = plantType === AUTO_DETECT_LABEL ? 'auto' : 'manual';
  } else if (typeof rawMode === 'string') {
    const normalizedMode = rawMode.trim().toLowerCase();
    if (normalizedMode !== 'manual' && normalizedMode !== 'auto') {
      throw new HttpError(
        400,
        'Field analysisMode tidak valid. Gunakan manual atau auto.',
      );
    }
    analysisMode = normalizedMode;
  } else {
    throw new HttpError(400, 'Field analysisMode wajib berupa teks.');
  }

  let effectivePlantType: string;
  if (analysisMode === 'auto') {
    effectivePlantType =
      plantType.length > 0 ? plantType : AUTO_DETECT_LABEL;
  } else {
    if (typeof rawPlantType !== 'string') {
      throw new HttpError(400, 'Field plantType wajib berupa teks.');
    }
    if (!ALLOWED_PLANTS.has(plantType)) {
      throw new HttpError(
        400,
        'Jenis tanaman tidak didukung. Pilih Cabai, Tomat, Terong, Kentang, atau Paprika.',
      );
    }
    effectivePlantType = plantType;
  }

  const rawMimeType = parsed.mimeType;
  if (typeof rawMimeType !== 'string') {
    throw new HttpError(400, 'Field mimeType wajib berupa teks.');
  }
  const mimeType = rawMimeType.trim().toLowerCase();
  if (!ALLOWED_MIME_TYPES.has(mimeType)) {
    throw new HttpError(
      400,
      'Format gambar tidak didukung. Gunakan JPEG, PNG, WEBP, atau HEIC.',
    );
  }

  const rawBase64 = parsed.imageBase64;
  if (typeof rawBase64 !== 'string') {
    throw new HttpError(400, 'Field imageBase64 wajib berupa teks Base64.');
  }

  const cleanBase64 = normalizeAndValidateBase64(rawBase64);
  return {
    analysisMode,
    plantType: effectivePlantType,
    mimeType,
    imageBase64: cleanBase64,
  };
}

async function validateContentLengthHeader(request: Request): Promise<void> {
  const rawHeader = request.headers.get('content-length');
  if (rawHeader === null) return;

  const trimmed = rawHeader.trim();
  if (!/^\d+$/.test(trimmed)) {
    throw new HttpError(400, 'Header Content-Length tidak valid.');
  }

  const declaredBytes = Number(trimmed);
  if (!Number.isSafeInteger(declaredBytes) || declaredBytes > MAX_REQUEST_BYTES) {
    await cancelReadableStreamSafely(request.body);
    throw new HttpError(
      413,
      'Ukuran request melebihi batas maksimal 6 MB.',
    );
  }
}

async function readRequestTextWithLimit(
  request: Request,
  maxBytes: number,
): Promise<string> {
  if (request.body === null) {
    return '';
  }

  const reader = request.body.getReader();
  const decoder = new TextDecoder('utf-8');
  let totalBytes = 0;
  let result = '';

  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      if (!value) continue;

      totalBytes += value.byteLength;
      if (totalBytes > maxBytes) {
        await reader.cancel();
        throw new HttpError(
          413,
          'Ukuran request melebihi batas maksimal 6 MB.',
        );
      }

      result += decoder.decode(value, { stream: true });
    }

    result += decoder.decode();
    return result;
  } catch (error) {
    if (error instanceof HttpError) {
      throw error;
    }
    throw new HttpError(400, 'Gagal membaca body request.');
  } finally {
    try {
      reader.releaseLock();
    } catch {
      // Abaikan jika lock sudah dilepas.
    }
  }
}

async function cancelReadableStreamSafely(
  stream: ReadableStream<Uint8Array> | null,
): Promise<void> {
  if (stream === null) return;
  try {
    await stream.cancel();
  } catch {
    // Abaikan kegagalan pembatalan stream.
  }
}

function normalizeAndValidateBase64(rawBase64: string): string {
  const clean = rawBase64.replace(/\s+/g, '');
  if (clean.length === 0) {
    throw new HttpError(400, 'Data foto (imageBase64) tidak boleh kosong.');
  }
  if (clean.length > MAX_BASE64_CHARS) {
    throw new HttpError(
      400,
      'Ukuran foto melebihi batas maksimal 4 MB setelah decoding.',
    );
  }
  if (clean.length % 4 !== 0 || !/^[A-Za-z0-9+/]+={0,2}$/.test(clean)) {
    throw new HttpError(400, 'Format Base64 foto tidak valid.');
  }

  const padding = clean.endsWith('==') ? 2 : clean.endsWith('=') ? 1 : 0;
  const decodedBytes = (clean.length * 3) / 4 - padding;
  if (decodedBytes <= 0) {
    throw new HttpError(400, 'Ukuran foto hasil decoding tidak valid.');
  }
  if (decodedBytes > MAX_IMAGE_BYTES) {
    throw new HttpError(
      400,
      'Ukuran foto melebihi batas maksimal 4 MB setelah decoding.',
    );
  }

  return clean;
}

async function callGeminiWithFallback(
  apiKey: string,
  primaryModel: string,
  fallbackModel: string | null,
  payload: AnalyzeRequestBody,
  clientSignal: AbortSignal,
): Promise<CareAnalysisResultPayload> {
  const totalDeadlineMs = Date.now() + TOTAL_PROCESS_TIMEOUT_MS;
  const primaryDeadlineMs =
    fallbackModel !== null
      ? Math.min(
          totalDeadlineMs,
          Date.now() + PRIMARY_WITH_FALLBACK_TIMEOUT_MS,
        )
      : totalDeadlineMs;

  try {
    return await callGeminiVisionOnce(
      apiKey,
      primaryModel,
      payload,
      primaryDeadlineMs,
      clientSignal,
    );
  } catch (error) {
    const isFallbackEligibleStatus =
      error instanceof HttpError &&
      (error.status === 404 ||
        error.status === 429 ||
        error.status === 502 ||
        error.status === 503 ||
        error.status === 504);
    const remainingMs = totalDeadlineMs - Date.now();

    const shouldTryFallback =
      isFallbackEligibleStatus &&
      fallbackModel !== null &&
      remainingMs >= MIN_FALLBACK_REMAINING_MS;

    if (!shouldTryFallback) {
      throw error;
    }

    console.warn(
      `Gemini model ${primaryModel} gagal dengan HTTP ${error.status}. Mencoba fallback ke ${fallbackModel} (sisa waktu ${remainingMs} ms).`,
    );

    return callGeminiVisionOnce(
      apiKey,
      fallbackModel,
      payload,
      totalDeadlineMs,
      clientSignal,
    );
  }
}

async function callGeminiVisionOnce(
  apiKey: string,
  model: string,
  payload: AnalyzeRequestBody,
  deadlineMs: number,
  clientSignal: AbortSignal,
): Promise<CareAnalysisResultPayload> {
  if (clientSignal.aborted) {
    throw new HttpError(499, 'Permintaan analisis dibatalkan oleh klien.');
  }

  const remainingMs = deadlineMs - Date.now();
  if (remainingMs <= 0) {
    throw new HttpError(
      504,
      'Waktu tunggu ke layanan Gemini Vision habis.',
    );
  }

  const startedAt = Date.now();
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;

  const controller = new AbortController();
  let timedOut = false;

  const onClientAbort = () => {
    controller.abort();
  };
  clientSignal.addEventListener('abort', onClientAbort, { once: true });

  const timeoutId = setTimeout(() => {
    timedOut = true;
    controller.abort();
  }, remainingMs);

  let geminiResponse: Response | null = null;
  try {
    try {
      geminiResponse = await fetchGeminiWithNetworkRetry(
        endpoint,
        {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: JSON.stringify(buildGeminiRequestBody(model, payload)),
          signal: controller.signal,
        },
        {
          clientSignal,
          isTimedOut: () => timedOut,
        },
      );
    } catch (error) {
      if (clientSignal.aborted) {
        throw new HttpError(499, 'Permintaan analisis dibatalkan oleh klien.');
      }
      if (timedOut || (error instanceof Error && error.name === 'AbortError')) {
        console.warn(
          `Gemini timeout (${model}) setelah ${Date.now() - startedAt} ms.`,
        );
        throw new HttpError(
          504,
          'Waktu tunggu ke layanan Gemini Vision habis. Silakan coba lagi.',
        );
      }
      console.error(
        `Gemini fetch failed (${model}) [category=network_failure, beforeHttpResponse=true]:`,
        sanitizeErrorMessage(summarizeError(error), apiKey),
      );
      throw new HttpError(
        502,
        'Gagal menghubungi layanan Gemini Vision (network_failure).',
      );
    }

    if (!geminiResponse.ok) {
      const errorInfo = await readGeminiErrorInfo(
        geminiResponse,
        apiKey,
        timedOut,
        clientSignal,
      );
      logGeminiHttpError(
        model,
        geminiResponse.status,
        Date.now() - startedAt,
        errorInfo,
      );
      throw mapGeminiHttpError(geminiResponse.status, errorInfo);
    }

    const rawResponseText = (
      await readResponseTextSafe(geminiResponse, timedOut, clientSignal)
    ).trim();

    if (rawResponseText.length === 0) {
      throw new HttpError(
        502,
        'Layanan Gemini Vision mengembalikan respons kosong.',
      );
    }

    let parsedEnvelope: unknown;
    try {
      parsedEnvelope = JSON.parse(rawResponseText);
    } catch {
      throw new HttpError(
        502,
        'Respons dari layanan Gemini Vision bukan JSON yang valid.',
      );
    }

    const modelText = extractModelJsonText(parsedEnvelope);
    const parsedResult = parseModelJsonText(modelText);
    const validated = validateAndNormalizeResult(parsedResult, payload);

    console.info(
      `Gemini success (${model}) dalam ${Date.now() - startedAt} ms.`,
    );
    return validated;
  } catch (error) {
    if (geminiResponse !== null && !geminiResponse.bodyUsed) {
      await cancelBodySafely(geminiResponse);
    }
    throw error;
  } finally {
    clearTimeout(timeoutId);
    clientSignal.removeEventListener('abort', onClientAbort);
  }
}

async function cancelBodySafely(response: Response): Promise<void> {
  try {
    await response.body?.cancel();
  } catch {
    // Abaikan error pembatalan stream.
  }
}

async function readResponseTextSafe(
  response: Response,
  timedOutFlag: boolean,
  clientSignal: AbortSignal,
): Promise<string> {
  try {
    return await response.text();
  } catch (error) {
    if (clientSignal.aborted) {
      throw new HttpError(499, 'Permintaan analisis dibatalkan oleh klien.');
    }
    if (
      timedOutFlag ||
      (error instanceof Error && error.name === 'AbortError')
    ) {
      throw new HttpError(
        504,
        'Waktu tunggu membaca respons Gemini Vision habis.',
      );
    }
    throw new HttpError(
      502,
      'Gagal membaca respons dari layanan Gemini Vision.',
    );
  }
}

async function readGeminiErrorInfo(
  response: Response,
  apiKey: string,
  timedOutFlag: boolean,
  clientSignal: AbortSignal,
): Promise<GeminiErrorInfo> {
  let rawText = '';
  try {
    rawText = (
      await readResponseTextSafe(response, timedOutFlag, clientSignal)
    ).trim();
  } catch {
    return {};
  }

  if (rawText.length === 0) {
    return {};
  }

  try {
    const parsed: unknown = JSON.parse(rawText);
    if (!isPlainObject(parsed) || !isPlainObject(parsed.error)) {
      return {
        message: sanitizeErrorMessage(rawText, apiKey),
      };
    }

    const errObj = parsed.error;
    return {
      code: typeof errObj.code === 'number' ? errObj.code : undefined,
      status:
        typeof errObj.status === 'string'
          ? sanitizeErrorMessage(errObj.status, apiKey)
          : undefined,
      message:
        typeof errObj.message === 'string'
          ? sanitizeErrorMessage(errObj.message, apiKey)
          : undefined,
    };
  } catch {
    return {
      message: sanitizeErrorMessage(rawText, apiKey),
    };
  }
}

function logGeminiHttpError(
  model: string,
  httpStatus: number,
  durationMs: number,
  info: GeminiErrorInfo,
): void {
  console.error('Gemini API HTTP error:', {
    model,
    httpStatus,
    durationMs,
    upstreamCode: info.code ?? null,
    upstreamStatus: info.status ?? null,
    upstreamMessage: info.message ?? null,
  });
}

function mapGeminiHttpError(
  httpStatus: number,
  info: GeminiErrorInfo,
): HttpError {
  const details = {
    upstreamCode: info.code ?? httpStatus,
    upstreamStatus: info.status,
  };

  if (httpStatus === 400) {
    return new HttpError(
      400,
      info.message
        ? `Permintaan tidak valid untuk layanan Gemini Vision: ${info.message}`
        : 'Permintaan tidak valid untuk layanan Gemini Vision.',
      details,
    );
  }

  if (httpStatus === 401 || httpStatus === 403) {
    return new HttpError(
      httpStatus,
      'Akses ke layanan Gemini Vision ditolak. Periksa konfigurasi API key di server.',
      details,
    );
  }

  if (httpStatus === 429) {
    return new HttpError(
      429,
      'Batas permintaan Gemini API sementara tercapai. Silakan coba lagi nanti.',
      details,
    );
  }

  if (httpStatus === 503) {
    return new HttpError(
      503,
      info.message
        ? `Layanan Gemini Vision sedang sibuk (503): ${info.message}`
        : 'Layanan Gemini Vision sedang mengalami beban tinggi (503). Silakan coba lagi sebentar.',
      details,
    );
  }

  if (httpStatus === 504) {
    return new HttpError(
      504,
      'Layanan Gemini Vision melewati batas waktu proses (504). Silakan coba lagi.',
      details,
    );
  }

  return new HttpError(
    502,
    info.message
      ? `Layanan Gemini Vision mengembalikan error (${httpStatus}): ${info.message}`
      : `Layanan Gemini Vision mengembalikan error (kode ${httpStatus}).`,
    details,
  );
}

function sanitizeErrorMessage(rawMessage: string, apiKey: string): string {
  let sanitized = rawMessage;

  if (apiKey.length > 0) {
    sanitized = sanitized.split(apiKey).join('[REDACTED]');
  }

  sanitized = sanitized
    .replace(/AIza[0-9A-Za-z_-]{10,}/g, '[REDACTED_KEY]')
    .replace(/([?&]key=)[^&\s]+/gi, '$1[REDACTED]')
    .replace(
      /data:image\/[a-zA-Z0-9.+-]+;base64,[A-Za-z0-9+/=]+/gi,
      '[REDACTED_IMAGE]',
    )
    .replace(/[A-Za-z0-9+/]{64,}={0,2}/g, '[REDACTED_DATA]')
    .replace(/\s+/g, ' ')
    .trim();

  if (sanitized.length > 220) {
    return `${sanitized.slice(0, 217)}...`;
  }
  return sanitized;
}

function supportsThinkingLevel(model: string): boolean {
  const lower = model.trim().toLowerCase();
  return lower.startsWith('gemini-3') || lower.startsWith('gemini-4');
}

function buildGeminiRequestBody(
  model: string,
  payload: AnalyzeRequestBody,
): Record<string, unknown> {
  const isAuto = payload.analysisMode === 'auto';

  const systemPrompt = isAuto
    ? [
        'Anda adalah asisten agronomi spesialis tanaman Solanaceae target: Cabai, Tomat, Terong, Kentang, dan Paprika untuk fitur SOLACARE pada aplikasi SOLATERRA.',
        'Pengguna memilih mode Deteksi Otomatis. Lakukan dua tahap penilaian secara objektif dan terpisah hanya berdasarkan bukti visual pada foto:',
        'TAHAP 1 - IDENTIFIKASI TANAMAN:',
        'Tentukan apakah foto benar-benar menampilkan daun, batang, atau buah dari salah satu komoditas target: Cabai, Tomat, Terong, Kentang, atau Paprika.',
        'Isi detectedPlantType, plantConfidenceLevel ("rendah", "sedang", atau "tinggi"), dan isPlantUncertain.',
        'TAHAP 2 - ANALISIS KONDISI:',
        'Jika tanaman target teridentifikasi, analisis kemungkinan hama, penyakit, gangguan fisiologis, atau kondisi sehat pada foto yang sama.',
        'Isi conditionName, confidenceLevel ("rendah", "sedang", atau "tinggi"), isUncertain, visibleSymptoms, treatments, preventions, dan disclaimer.',
        'Seluruh jawaban wajib berbahasa Indonesia yang jelas, ringkas, dan praktis.',
        'ATURAN KEJUJURAN WAJIB:',
        '1. Jangan pernah menyamakan plantConfidenceLevel dengan confidenceLevel diagnosis kondisi. Nilai keduanya secara independen (misalnya jenis tanaman sangat jelas "tinggi", namun gejala gangguan masih awal sehingga confidenceLevel kondisi "sedang" atau "rendah").',
        '2. Jika foto buram, terlalu gelap/terang, terlalu jauh, terhalang, bukan bagian tanaman, atau bukan salah satu dari 5 komoditas target, WAJIB set detectedPlantType = "Tidak Diketahui", plantConfidenceLevel = "rendah", isPlantUncertain = true, isUncertain = true, confidenceLevel = "rendah", dan conditionName = "Tanaman tidak dapat diidentifikasi dengan yakin". Jelaskan kendala foto di visibleSymptoms dan saran foto ulang di treatments. Jangan memaksakan diagnosis.',
        '3. Jika jenis tanaman cukup jelas namun gejala gangguan meragukan, pertahankan identifikasi tanaman dengan jujur dan set isUncertain = true serta confidenceLevel = "rendah".',
        '4. Kembalikan hanya JSON sesuai schema tanpa teks di luar JSON.',
      ].join('\n')
    : [
        'Anda adalah asisten agronomi spesialis tanaman Solanaceae (Cabai, Tomat, Terong, Kentang, dan Paprika) untuk fitur SOLACARE pada aplikasi SOLATERRA.',
        'Analisis foto daun, batang, atau buah tanaman yang dikirim pengguna secara objektif hanya berdasarkan gejala visual yang tampak pada foto.',
        'Seluruh jawaban wajib menggunakan Bahasa Indonesia yang jelas, ringkas, dan praktis bagi petani/mahasiswa.',
        'ATURAN KEJUJURAN WAJIB:',
        '1. Jika foto buram, terlalu gelap/terang, terlalu jauh, terhalang, bukan bagian tanaman, atau jelas tidak sesuai dengan tanaman target yang dipilih, WAJIB tetapkan isUncertain = true dan confidenceLevel = "rendah". Jangan mengarang nama hama atau penyakit.',
        '2. Saat isUncertain = true, isi conditionName dengan keterangan bahwa foto tidak dapat diidentifikasi dengan yakin, jelaskan kendala visual foto pada visibleSymptoms, dan berikan saran pengambilan foto ulang yang jelas pada treatments.',
        '3. Jika tanaman terlihat sehat tanpa gejala gangguan berarti, nyatakan kondisi sehat secara wajar dengan langkah perawatan preventif.',
        '4. Kembalikan hanya JSON sesuai schema tanpa teks di luar JSON.',
      ].join('\n');

  const userPrompt = isAuto
    ? [
        'Mode: Deteksi Otomatis Jenis Tanaman.',
        'Identifikasi terlebih dahulu apakah foto ini adalah tanaman Cabai, Tomat, Terong, Kentang, atau Paprika beserta tingkat keyakinan identifikasinya.',
        'Kemudian analisis kondisi/hama/penyakit tanaman beserta gejala yang terlihat, rekomendasi penanganan awal, langkah pencegahan, dan disclaimer singkat.',
      ].join(' ')
    : [
        `Jenis tanaman target yang dipilih pengguna: ${payload.plantType}.`,
        'Periksa foto tanaman ini dan identifikasi kemungkinan hama, penyakit, gangguan fisiologis, atau kondisi sehat.',
        'Sertakan gejala yang terlihat, rekomendasi penanganan awal, langkah pencegahan, serta disclaimer singkat.',
      ].join(' ');

  const schemaProperties: Record<string, unknown> = {
    conditionName: {
      type: 'STRING',
      description:
        'Nama hama, penyakit, kondisi sehat, atau keterangan tidak dapat diidentifikasi.',
    },
    confidenceLevel: {
      type: 'STRING',
      enum: ['rendah', 'sedang', 'tinggi'],
      description:
        'Tingkat keyakinan analisis kondisi tanaman: rendah, sedang, atau tinggi.',
    },
    isUncertain: {
      type: 'BOOLEAN',
      description:
        'True jika foto buram, bukan tanaman target, atau gejala kondisi tidak dapat dipastikan.',
    },
    visibleSymptoms: {
      type: 'ARRAY',
      items: { type: 'STRING' },
      description:
        'Daftar gejala visual yang terlihat pada foto atau kendala kualitas foto.',
    },
    treatments: {
      type: 'ARRAY',
      items: { type: 'STRING' },
      description:
        'Rekomendasi penanganan awal atau saran pengambilan foto ulang bila tidak yakin.',
    },
    preventions: {
      type: 'ARRAY',
      items: { type: 'STRING' },
      description: 'Langkah pencegahan budidaya yang relevan.',
    },
    disclaimer: {
      type: 'STRING',
      description: 'Disclaimer singkat bahwa hasil AI bersifat indikatif.',
    },
  };

  const requiredFields = [
    'conditionName',
    'confidenceLevel',
    'isUncertain',
    'visibleSymptoms',
    'treatments',
    'preventions',
    'disclaimer',
  ];

  if (isAuto) {
    schemaProperties.detectedPlantType = {
      type: 'STRING',
      enum: ['Cabai', 'Tomat', 'Terong', 'Kentang', 'Paprika', 'Tidak Diketahui'],
      description:
        'Jenis tanaman target yang terdeteksi dari foto, atau Tidak Diketahui jika tidak yakin/bukan tanaman target.',
    };
    schemaProperties.plantConfidenceLevel = {
      type: 'STRING',
      enum: ['rendah', 'sedang', 'tinggi'],
      description:
        'Tingkat keyakinan identifikasi jenis tanaman (terpisah dari keyakinan kondisi): rendah, sedang, atau tinggi.',
    };
    schemaProperties.isPlantUncertain = {
      type: 'BOOLEAN',
      description:
        'True jika jenis tanaman tidak dapat dipastikan sebagai Cabai, Tomat, Terong, Kentang, atau Paprika.',
    };
    requiredFields.push(
      'detectedPlantType',
      'plantConfidenceLevel',
      'isPlantUncertain',
    );
  }

  const generationConfig: Record<string, unknown> = {
    temperature: 0.2,
    maxOutputTokens: 1024,
    responseMimeType: 'application/json',
    responseSchema: {
      type: 'OBJECT',
      properties: schemaProperties,
      required: requiredFields,
    },
  };

  if (supportsThinkingLevel(model)) {
    generationConfig.thinkingConfig = {
      thinkingLevel: 'LOW',
    };
  }

  return {
    systemInstruction: {
      parts: [{ text: systemPrompt }],
    },
    contents: [
      {
        role: 'user',
        parts: [
          { text: userPrompt },
          {
            inlineData: {
              mimeType: payload.mimeType,
              data: payload.imageBase64,
            },
          },
        ],
      },
    ],
    generationConfig,
  };
}

function extractModelJsonText(envelope: unknown): string {
  if (!isPlainObject(envelope)) {
    throw new HttpError(502, 'Struktur respons Gemini Vision tidak valid.');
  }

  const typed = envelope as GeminiGenerateContentResponse;
  if (typed.promptFeedback?.blockReason) {
    throw new HttpError(
      502,
      'Permintaan analisis ditolak oleh filter keamanan layanan AI.',
    );
  }

  const candidate = typed.candidates?.[0];
  if (!candidate) {
    throw new HttpError(
      502,
      'Layanan Gemini Vision tidak mengembalikan kandidat hasil analisis.',
    );
  }

  if (candidate.finishReason === 'SAFETY') {
    throw new HttpError(
      502,
      'Hasil analisis diblokir oleh kebijakan keamanan layanan AI.',
    );
  }

  const parts = candidate.content?.parts ?? [];
  const combinedText = parts
    .map((part) => (typeof part.text === 'string' ? part.text : ''))
    .join('')
    .trim();

  if (combinedText.length === 0) {
    throw new HttpError(
      502,
      'Layanan Gemini Vision tidak menghasilkan teks hasil analisis.',
    );
  }

  return combinedText;
}

function parseModelJsonText(rawText: string): Record<string, unknown> {
  const cleaned = stripMarkdownCodeFence(rawText);
  let decoded: unknown;
  try {
    decoded = JSON.parse(cleaned);
  } catch {
    throw new HttpError(502, 'Keluaran model AI bukan JSON yang valid.');
  }

  if (!isPlainObject(decoded)) {
    throw new HttpError(
      502,
      'Struktur keluaran model AI harus berupa objek JSON.',
    );
  }

  return decoded;
}

function stripMarkdownCodeFence(text: string): string {
  const trimmed = text.trim();
  const match = /^```(?:json)?\s*([\s\S]*?)\s*```$/i.exec(trimmed);
  return match ? match[1].trim() : trimmed;
}

function validateAndNormalizeResult(
  raw: Record<string, unknown>,
  payload: AnalyzeRequestBody,
): CareAnalysisResultPayload {
  const conditionName =
    typeof raw.conditionName === 'string' ? raw.conditionName.trim() : '';
  if (conditionName.length === 0) {
    throw new HttpError(
      502,
      'Hasil AI tidak menyertakan conditionName yang valid.',
    );
  }

  if (typeof raw.isUncertain !== 'boolean') {
    throw new HttpError(
      502,
      'Hasil AI tidak menyertakan status isUncertain yang valid.',
    );
  }

  const rawConfidence = parseConfidenceLevel(
    raw.confidenceLevel,
    'confidenceLevel',
  );

  const visibleSymptoms = validateStringArray(
    raw.visibleSymptoms,
    'visibleSymptoms',
  );
  const treatments = validateStringArray(raw.treatments, 'treatments');
  const preventions = validateStringArray(raw.preventions, 'preventions');

  const rawDisclaimer =
    typeof raw.disclaimer === 'string' ? raw.disclaimer.trim() : '';
  const disclaimer =
    rawDisclaimer.length > 0 ? rawDisclaimer : DEFAULT_DISCLAIMER;

  if (payload.analysisMode !== 'auto') {
    const isUncertain = raw.isUncertain;
    return {
      conditionName,
      confidenceLevel: isUncertain ? 'rendah' : rawConfidence,
      isUncertain,
      visibleSymptoms,
      treatments,
      preventions,
      disclaimer,
      detectedPlantType: payload.plantType,
      plantConfidenceLevel: null,
      isAutoDetected: false,
      isPlantUncertain: false,
    };
  }

  const rawDetectedPlant =
    typeof raw.detectedPlantType === 'string'
      ? raw.detectedPlantType.trim()
      : '';
  const detectedPlantType = normalizeDetectedPlantName(rawDetectedPlant);
  if (detectedPlantType === null) {
    throw new HttpError(
      502,
      'Hasil AI tidak menyertakan detectedPlantType yang valid.',
    );
  }

  if (typeof raw.isPlantUncertain !== 'boolean') {
    throw new HttpError(
      502,
      'Hasil AI tidak menyertakan status isPlantUncertain yang valid.',
    );
  }

  const rawPlantConfidence = parseConfidenceLevel(
    raw.plantConfidenceLevel,
    'plantConfidenceLevel',
  );

  const isPlantUncertain =
    raw.isPlantUncertain || detectedPlantType === UNKNOWN_PLANT_LABEL;
  const plantConfidenceLevel: ConfidenceLevel = isPlantUncertain
    ? 'rendah'
    : rawPlantConfidence;

  const isUncertain = raw.isUncertain || isPlantUncertain;
  const confidenceLevel: ConfidenceLevel = isUncertain
    ? 'rendah'
    : rawConfidence;

  return {
    conditionName,
    confidenceLevel,
    isUncertain,
    visibleSymptoms,
    treatments,
    preventions,
    disclaimer,
    detectedPlantType: isPlantUncertain
      ? UNKNOWN_PLANT_LABEL
      : detectedPlantType,
    plantConfidenceLevel,
    isAutoDetected: true,
    isPlantUncertain,
  };
}

function parseConfidenceLevel(
  value: unknown,
  fieldName: string,
): ConfidenceLevel {
  const normalized =
    typeof value === 'string' ? value.trim().toLowerCase() : '';
  if (
    normalized !== 'rendah' &&
    normalized !== 'sedang' &&
    normalized !== 'tinggi'
  ) {
    throw new HttpError(
      502,
      `Hasil AI tidak menyertakan ${fieldName} yang valid.`,
    );
  }
  return normalized;
}

function normalizeDetectedPlantName(rawName: string): string | null {
  if (rawName.length === 0) return null;
  const lower = rawName.toLowerCase();
  for (const allowed of ALLOWED_DETECTED_PLANTS) {
    if (allowed.toLowerCase() === lower) {
      return allowed;
    }
  }
  return null;
}

function validateStringArray(value: unknown, fieldName: string): string[] {
  if (!Array.isArray(value)) {
    throw new HttpError(
      502,
      `Hasil AI memiliki format tidak valid pada field ${fieldName}.`,
    );
  }

  return value
    .filter((item): item is string => typeof item === 'string')
    .map((item) => item.trim())
    .filter((item) => item.length > 0);
}

function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function summarizeError(error: unknown): string {
  if (error instanceof Error) {
    return `${error.name}: ${error.message}`;
  }
  return 'Unknown error';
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
  meta?: { upstreamCode?: number; upstreamStatus?: string },
): Response {
  const body: Record<string, unknown> = { error: message };
  if (meta?.upstreamCode !== undefined) {
    body.upstreamCode = meta.upstreamCode;
  }
  if (meta?.upstreamStatus !== undefined) {
    body.upstreamStatus = meta.upstreamStatus;
  }
  return jsonResponse(status, body);
}
