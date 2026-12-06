import { fetchGeminiWithNetworkRetry, sanitizeApiKey } from './gemini_fetch';

export interface GardenVisualizeWorkerEnv {
  GEMINI_API_KEY?: string;
  GEMINI_IMAGE_MODEL?: string;
  GEMINI_IMAGE_FALLBACK_MODEL?: string;
}

interface GardenVisualizeRequestBody {
  mimeType: string;
  imageBase64: string;
  locationType: string;
  recommendedSystemName: string;
  recommendedSystemCategory: string;
  suitablePlants: string[];
  rackAndContainerSummary: string;
  growLightRequired: boolean;
  pumpRequired: boolean;
  dimensionSummary: string;
  locationSummary: string;
}

interface GardenVisualizeResponsePayload {
  imageBase64: string;
  mimeType: string;
  changeDescription: string;
  modelUsed: string;
  conceptLabel: string;
}

interface GeminiImageCandidateResponse {
  promptFeedback?: {
    blockReason?: string;
  };
  candidates?: Array<{
    finishReason?: string;
    content?: {
      parts?: Array<{
        text?: string;
        inlineData?: {
          mimeType?: string;
          data?: string;
        };
      }>;
    };
  }>;
}

interface GeminiErrorInfo {
  code?: number;
  status?: string;
  message?: string;
}

const ALLOWED_SOLANACEAE_PLANTS = [
  'Cabai Merah Besar',
  'Cabai Rawit',
  'Tomat Determinate',
  'Tomat Indeterminate',
  'Terong Ungu',
  'Kentang Konsumsi',
  'Paprika',
] as const;

const SOLANACEAE_MAP = new Map<string, string>(
  ALLOWED_SOLANACEAE_PLANTS.map((name) => [name.toLowerCase(), name]),
);

const ALLOWED_MIME_TYPES = new Set<string>([
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
]);

const MAX_IMAGE_BYTES = 4 * 1024 * 1024;
const MAX_BASE64_CHARS = Math.ceil((MAX_IMAGE_BYTES * 4) / 3) + 4;
const MAX_REQUEST_BYTES = 6 * 1024 * 1024;
const TOTAL_PROCESS_TIMEOUT_MS = 50_000;
const PRIMARY_WITH_FALLBACK_TIMEOUT_MS = 26_000;
const MIN_FALLBACK_REMAINING_MS = 6_000;
const DEFAULT_IMAGE_MODEL = 'gemini-3.1-flash-image';
const DEFAULT_IMAGE_FALLBACK_MODEL = 'gemini-2.5-flash-image';
const CONCEPT_LABEL = 'VISUALISASI KONSEP — BUKAN DESAIN TEKNIK FINAL';

const CORS_HEADERS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Accept',
};

class VisualizeHttpError extends Error {
  readonly status: number;
  readonly upstreamCode?: number;
  readonly upstreamStatus?: string;
  readonly retryableWithFallback: boolean;

  constructor(
    status: number,
    message: string,
    options?: {
      upstreamCode?: number;
      upstreamStatus?: string;
      retryableWithFallback?: boolean;
    },
  ) {
    super(message);
    this.status = status;
    this.upstreamCode = options?.upstreamCode;
    this.upstreamStatus = options?.upstreamStatus;
    this.retryableWithFallback = options?.retryableWithFallback === true;
  }
}

export async function handleGardenVisualize(
  request: Request,
  env: GardenVisualizeWorkerEnv,
): Promise<Response> {
  const apiKey = sanitizeApiKey(env.GEMINI_API_KEY);
  if (apiKey.length === 0) {
    console.error(
      'SOLASPACE Visualize Worker error: GEMINI_API_KEY secret belum diatur.',
    );
    return jsonError(500, 'Konfigurasi server AI belum lengkap.');
  }

  const primaryModel = resolvePrimaryImageModel(env.GEMINI_IMAGE_MODEL);
  const fallbackModel = resolveFallbackImageModel(
    env.GEMINI_IMAGE_FALLBACK_MODEL,
    primaryModel,
  );

  try {
    const payload = await parseAndValidateVisualizeRequest(request);
    const visualization = await callGeminiImageEditWithFallback(
      apiKey,
      primaryModel,
      fallbackModel,
      payload,
      request.signal,
    );
    return jsonResponse(200, visualization);
  } catch (error) {
    if (error instanceof VisualizeHttpError) {
      return jsonError(error.status, error.message, {
        upstreamCode: error.upstreamCode,
        upstreamStatus: error.upstreamStatus,
      });
    }
    console.error(
      'SOLASPACE Visualize Worker unexpected error:',
      sanitizeErrorMessage(summarizeError(error), apiKey),
    );
    return jsonError(
      500,
      'Terjadi kesalahan internal saat membuat visualisasi kebun.',
    );
  }
}

function resolvePrimaryImageModel(rawModel?: string): string {
  const trimmed = rawModel?.trim() ?? '';
  return trimmed.length > 0 ? trimmed : DEFAULT_IMAGE_MODEL;
}

function resolveFallbackImageModel(
  rawFallback: string | undefined,
  primaryModel: string,
): string | null {
  const candidate =
    rawFallback === undefined ? DEFAULT_IMAGE_FALLBACK_MODEL : rawFallback.trim();
  if (candidate.length === 0 || candidate === primaryModel) {
    return null;
  }
  return candidate;
}

async function parseAndValidateVisualizeRequest(
  request: Request,
): Promise<GardenVisualizeRequestBody> {
  const contentType = request.headers.get('content-type') ?? '';
  if (
    contentType.length > 0 &&
    !contentType.toLowerCase().includes('application/json')
  ) {
    throw new VisualizeHttpError(400, 'Content-Type harus application/json.');
  }

  await validateContentLengthHeader(request);
  const rawBodyText = await readRequestTextWithLimit(
    request,
    MAX_REQUEST_BYTES,
  );
  if (rawBodyText.trim().length === 0) {
    throw new VisualizeHttpError(400, 'Body request tidak boleh kosong.');
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(rawBodyText);
  } catch {
    throw new VisualizeHttpError(400, 'Format body request bukan JSON valid.');
  }

  if (!isPlainObject(parsed)) {
    throw new VisualizeHttpError(400, 'Body request harus berupa objek JSON.');
  }

  const rawMime = parsed.mimeType;
  if (typeof rawMime !== 'string') {
    throw new VisualizeHttpError(400, 'Field mimeType wajib berupa teks.');
  }
  const mimeType = rawMime.trim().toLowerCase();
  if (!ALLOWED_MIME_TYPES.has(mimeType)) {
    throw new VisualizeHttpError(
      400,
      'Format foto tidak didukung. Gunakan JPEG, PNG, WEBP, atau HEIC.',
    );
  }

  const rawBase64 = parsed.imageBase64;
  if (typeof rawBase64 !== 'string') {
    throw new VisualizeHttpError(
      400,
      'Field imageBase64 wajib berupa teks Base64.',
    );
  }
  const imageBase64 = normalizeAndValidateBase64(rawBase64);

  const recommendedSystemName = optionalString(
    parsed.recommendedSystemName,
  ).slice(0, 120);
  if (recommendedSystemName.length === 0) {
    throw new VisualizeHttpError(
      400,
      'Field recommendedSystemName wajib diisi.',
    );
  }

  const locationType =
    optionalString(parsed.locationType).slice(0, 60) || 'area lokasi pada foto';
  const recommendedSystemCategory =
    optionalString(parsed.recommendedSystemCategory).slice(0, 40) || 'rak_pot';
  const suitablePlants = sanitizeStringArray(parsed.suitablePlants)
    .map((p) => SOLANACEAE_MAP.get(p.replace(/\s+/g, ' ').trim().toLowerCase()))
    .filter((p): p is string => typeof p === 'string')
    .filter((p, idx, arr) => arr.indexOf(p) === idx)
    .slice(0, 7);
  const rackAndContainerSummary = optionalString(
    parsed.rackAndContainerSummary,
  ).slice(0, 260);
  const dimensionSummary = optionalString(parsed.dimensionSummary).slice(
    0,
    120,
  );
  const locationSummary = optionalString(parsed.locationSummary).slice(0, 300);

  return {
    mimeType,
    imageBase64,
    locationType,
    recommendedSystemName,
    recommendedSystemCategory,
    suitablePlants,
    rackAndContainerSummary,
    growLightRequired: parsed.growLightRequired === true,
    pumpRequired: parsed.pumpRequired === true,
    dimensionSummary,
    locationSummary,
  };
}

async function callGeminiImageEditWithFallback(
  apiKey: string,
  primaryModel: string,
  fallbackModel: string | null,
  payload: GardenVisualizeRequestBody,
  clientSignal: AbortSignal,
): Promise<GardenVisualizeResponsePayload> {
  const totalDeadlineMs = Date.now() + TOTAL_PROCESS_TIMEOUT_MS;
  const primaryDeadlineMs =
    fallbackModel !== null
      ? Math.min(totalDeadlineMs, Date.now() + PRIMARY_WITH_FALLBACK_TIMEOUT_MS)
      : totalDeadlineMs;

  try {
    return await callGeminiImageEditOnce(
      apiKey,
      primaryModel,
      payload,
      primaryDeadlineMs,
      clientSignal,
    );
  } catch (error) {
    // Fallback diizinkan pada 404 (model belum aktif), 429 (kuota model primary habis),
    // 503/504 (beban tinggi / timeout), maupun 502 ketika model utama gagal menghasilkan
    // inlineData gambar atau mengembalikan respons kosong/tidak valid.
    const isFallbackEligible =
      error instanceof VisualizeHttpError &&
      (error.retryableWithFallback ||
        error.status === 404 ||
        error.status === 429 ||
        error.status === 502 ||
        error.status === 503 ||
        error.status === 504);
    const remainingMs = totalDeadlineMs - Date.now();

    if (
      !isFallbackEligible ||
      fallbackModel === null ||
      remainingMs < MIN_FALLBACK_REMAINING_MS
    ) {
      throw error;
    }

    console.warn(
      `Garden image model ${primaryModel} gagal dengan HTTP ${error.status} (${error.message}). Mencoba fallback ke ${fallbackModel} (sisa ${remainingMs} ms).`,
    );

    return callGeminiImageEditOnce(
      apiKey,
      fallbackModel,
      payload,
      totalDeadlineMs,
      clientSignal,
    );
  }
}

async function callGeminiImageEditOnce(
  apiKey: string,
  model: string,
  payload: GardenVisualizeRequestBody,
  deadlineMs: number,
  clientSignal: AbortSignal,
): Promise<GardenVisualizeResponsePayload> {
  if (clientSignal.aborted) {
    throw new VisualizeHttpError(
      499,
      'Permintaan visualisasi dibatalkan oleh klien.',
    );
  }

  const remainingMs = deadlineMs - Date.now();
  if (remainingMs <= 0) {
    throw new VisualizeHttpError(
      504,
      'Waktu tunggu layanan visualisasi AI habis.',
    );
  }

  const startedAt = Date.now();
  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;

  const controller = new AbortController();
  let timedOut = false;

  const onClientAbort = () => controller.abort();
  clientSignal.addEventListener('abort', onClientAbort, { once: true });

  const timeoutId = setTimeout(() => {
    timedOut = true;
    controller.abort();
  }, remainingMs);

  let response: Response | null = null;
  try {
    try {
      response = await fetchGeminiWithNetworkRetry(
        endpoint,
        {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: JSON.stringify(buildImageEditRequestBody(payload)),
          signal: controller.signal,
        },
        {
          clientSignal,
          isTimedOut: () => timedOut,
        },
      );
    } catch (error) {
      if (clientSignal.aborted) {
        throw new VisualizeHttpError(
          499,
          'Permintaan visualisasi dibatalkan oleh klien.',
        );
      }
      if (timedOut || (error instanceof Error && error.name === 'AbortError')) {
        console.warn(
          `Garden visualize timeout (${model}) setelah ${Date.now() - startedAt} ms.`,
        );
        throw new VisualizeHttpError(
          504,
          'Waktu tunggu pembuatan visualisasi AI habis. Silakan coba lagi.',
        );
      }
      console.error(
        `Garden visualize fetch failed (${model}):`,
        sanitizeErrorMessage(summarizeError(error), apiKey),
      );
      throw new VisualizeHttpError(
        502,
        'Gagal menghubungi layanan image generation Gemini.',
      );
    }

    if (!response.ok) {
      const errorInfo = await readGeminiErrorInfo(
        response,
        apiKey,
        timedOut,
        clientSignal,
      );
      console.error('Garden visualize HTTP error:', {
        model,
        httpStatus: response.status,
        durationMs: Date.now() - startedAt,
        upstreamCode: errorInfo.code ?? null,
        upstreamStatus: errorInfo.status ?? null,
        upstreamMessage: errorInfo.message ?? null,
      });
      throw mapGeminiImageError(response.status, model, errorInfo);
    }

    const rawText = (
      await readResponseTextSafe(response, timedOut, clientSignal)
    ).trim();
    if (rawText.length === 0) {
      throw new VisualizeHttpError(
        502,
        'Layanan image generation mengembalikan respons kosong.',
        { retryableWithFallback: true },
      );
    }

    let envelope: unknown;
    try {
      envelope = JSON.parse(rawText);
    } catch {
      throw new VisualizeHttpError(
        502,
        'Respons layanan image generation bukan JSON valid.',
        { retryableWithFallback: true },
      );
    }

    const extracted = extractEditedImageResult(envelope, model, payload);
    console.info(
      `Garden visualize success (${model}) dalam ${Date.now() - startedAt} ms.`,
    );
    return extracted;
  } catch (error) {
    if (response !== null && !response.bodyUsed) {
      await cancelBodySafely(response);
    }
    throw error;
  } finally {
    clearTimeout(timeoutId);
    clientSignal.removeEventListener('abort', onClientAbort);
  }
}

function buildImageEditRequestBody(
  payload: GardenVisualizeRequestBody,
): Record<string, unknown> {
  const plantsText =
    payload.suitablePlants.length > 0
      ? payload.suitablePlants.join(', ')
      : 'tanaman komoditas Solanaceae target SOLATERRA (Cabai Rawit atau Tomat Determinate)';

  const lightInstruction = payload.growLightRequired
    ? 'Pasang lampu LED grow light ramping yang rapi di atas rak/tajuk tanaman dengan cahaya lembut alami.'
    : 'Jangan menambahkan lampu grow light buatan; manfaatkan pencahayaan alami yang sudah ada pada foto.';

  const waterInstruction = payload.pumpRequired
    ? 'Tampilkan wadah reservoir bertutup rapi di bagian bawah rak serta selang irigasi kecil yang teratur dan bersih.'
    : 'Jangan menambahkan pompa listrik atau pipa rumit; gunakan tatakan drainase rapi di bawah pot/planter bag.';

  const editPrompt = [
    'Edit foto lokasi asli ini menjadi visualisasi fotorealistis "SESUDAH" pemasangan kebun urban khusus tanaman Solanaceae sesuai rekomendasi desain berikut.',
    'ATURAN KETAT PEMPERTAHANAN FOTO ASLI (WAJIB):',
    '1. Pertahankan 100% bentuk ruangan, sudut dan perspektif kamera, warna dan tekstur dinding, lantai, pagar/railing, pintu, jendela, plafon, arah bayangan, serta seluruh objek permanen dari foto asli.',
    '2. UBAH HANYA area tanam yang sesuai pada ruang kosong yang terlihat, dengan skala realistis yang proporsional terhadap lantai/dinding dan tetap menyisakan jalur gerak.',
    '3. Jangan mengganti latar belakang ruangan, jangan memindahkan pintu/jendela, jangan menambahkan teks/watermark/label angka di atas gambar.',
    '4. HANYA tampilkan tanaman famili Solanaceae yang ditentukan di bawah. DILARANG menambahkan tanaman hias (seperti sirih gading, lidah mertua, monstera), mint, atau sayuran non-Solanaceae.',
    'DETAIL DESAIN KEBUN YANG DITAMBAHKAN:',
    `- Jenis lokasi: ${payload.locationType}`,
    `- Sistem kebun utama: ${payload.recommendedSystemName} (kategori: ${payload.recommendedSystemCategory})`,
    `- Tanaman Solanaceae yang ditanam: ${plantsText}`,
    payload.rackAndContainerSummary
      ? `- Rak dan wadah: ${payload.rackAndContainerSummary}`
      : '- Rak dan wadah: rak rapi tahan karat dengan wadah tanam proporsional.',
    payload.dimensionSummary
      ? `- Perkiraan skala area: ${payload.dimensionSummary}`
      : '',
    `- Pencahayaan: ${lightInstruction}`,
    `- Sistem air: ${waterInstruction}`,
    'Hasilkan 1 gambar fotorealistis berkualitas tinggi dan berikan juga ringkasan singkat (2-3 kalimat Bahasa Indonesia) mengenai perubahan visual yang ditambahkan pada ruang tersebut.',
  ]
    .filter((line) => line.length > 0)
    .join('\n');

  return {
    contents: [
      {
        role: 'user',
        parts: [
          { text: editPrompt },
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
      responseModalities: ['TEXT', 'IMAGE'],
    },
  };
}

function extractEditedImageResult(
  envelope: unknown,
  model: string,
  payload: GardenVisualizeRequestBody,
): GardenVisualizeResponsePayload {
  if (!isPlainObject(envelope)) {
    throw new VisualizeHttpError(
      502,
      'Struktur respons layanan image generation tidak valid.',
      { retryableWithFallback: true },
    );
  }

  const typed = envelope as GeminiImageCandidateResponse;
  if (typed.promptFeedback?.blockReason) {
    throw new VisualizeHttpError(
      502,
      'Permintaan visualisasi ditolak oleh filter keamanan layanan AI.',
    );
  }

  const candidate = typed.candidates?.[0];
  if (!candidate) {
    throw new VisualizeHttpError(
      502,
      'Layanan image generation tidak mengembalikan kandidat hasil.',
      { retryableWithFallback: true },
    );
  }

  if (candidate.finishReason === 'SAFETY') {
    throw new VisualizeHttpError(
      502,
      'Visualisasi diblokir oleh kebijakan keamanan layanan AI.',
    );
  }

  const parts = candidate.content?.parts ?? [];
  let outputImageBase64 = '';
  let outputMimeType = 'image/png';
  const textParts: string[] = [];

  for (const part of parts) {
    if (
      part.inlineData &&
      typeof part.inlineData.data === 'string' &&
      part.inlineData.data.trim().length > 0 &&
      outputImageBase64.length === 0
    ) {
      outputImageBase64 = part.inlineData.data.replace(/\s+/g, '');
      if (
        typeof part.inlineData.mimeType === 'string' &&
        part.inlineData.mimeType.trim().length > 0
      ) {
        outputMimeType = part.inlineData.mimeType.trim().toLowerCase();
      }
    } else if (typeof part.text === 'string' && part.text.trim().length > 0) {
      textParts.push(part.text.trim());
    }
  }

  if (outputImageBase64.length === 0) {
    throw new VisualizeHttpError(
      502,
      `Model ${model} tidak mengembalikan gambar hasil edit. Pastikan model image generation Gemini aktif pada API key Anda.`,
      { retryableWithFallback: true },
    );
  }

  const changeDescription =
    textParts.join(' ').trim() ||
    `Visualisasi konsep menambahkan ${payload.recommendedSystemName} dengan tanaman ${payload.suitablePlants.join(', ') || 'pilihan'} pada area tanam sambil mempertahankan struktur ruang asli.`;

  return {
    imageBase64: outputImageBase64,
    mimeType: outputMimeType,
    changeDescription,
    modelUsed: model,
    conceptLabel: CONCEPT_LABEL,
  };
}

function mapGeminiImageError(
  httpStatus: number,
  model: string,
  info: GeminiErrorInfo,
): VisualizeHttpError {
  const details = {
    upstreamCode: info.code ?? httpStatus,
    upstreamStatus: info.status,
  };

  if (httpStatus === 404) {
    return new VisualizeHttpError(
      404,
      `Model image generation "${model}" tidak tersedia pada endpoint Gemini API saat ini. Periksa konfigurasi GEMINI_IMAGE_MODEL di Worker.`,
      details,
    );
  }
  if (httpStatus === 400) {
    return new VisualizeHttpError(
      400,
      info.message
        ? `Permintaan visualisasi tidak valid untuk Gemini Image API: ${info.message}`
        : 'Permintaan visualisasi tidak valid untuk layanan Gemini Image API.',
      details,
    );
  }
  if (httpStatus === 401 || httpStatus === 403) {
    return new VisualizeHttpError(
      httpStatus,
      'Akses ke layanan Gemini Image Generation ditolak. Periksa API key atau izin/billing model gambar di server.',
      details,
    );
  }
  if (httpStatus === 429) {
    return new VisualizeHttpError(
      429,
      'Batas kuota Gemini Image Generation sementara tercapai (429). Silakan coba lagi nanti atau periksa kuota akun Gemini.',
      details,
    );
  }
  if (httpStatus === 503) {
    return new VisualizeHttpError(
      503,
      'Layanan Gemini Image Generation sedang mengalami beban tinggi (503). Silakan coba lagi sebentar.',
      details,
    );
  }
  if (httpStatus === 504) {
    return new VisualizeHttpError(
      504,
      'Layanan Gemini Image Generation melewati batas waktu proses (504). Silakan coba lagi.',
      details,
    );
  }

  return new VisualizeHttpError(
    502,
    info.message
      ? `Layanan Gemini Image Generation mengembalikan error (${httpStatus}): ${info.message}`
      : `Layanan Gemini Image Generation mengembalikan error (kode ${httpStatus}).`,
    details,
  );
}

async function validateContentLengthHeader(request: Request): Promise<void> {
  const rawHeader = request.headers.get('content-length');
  if (rawHeader === null) return;

  const trimmed = rawHeader.trim();
  if (!/^\d+$/.test(trimmed)) {
    throw new VisualizeHttpError(400, 'Header Content-Length tidak valid.');
  }

  const declaredBytes = Number(trimmed);
  if (!Number.isSafeInteger(declaredBytes) || declaredBytes > MAX_REQUEST_BYTES) {
    await cancelReadableStreamSafely(request.body);
    throw new VisualizeHttpError(
      413,
      'Ukuran request melebihi batas maksimal 6 MB.',
    );
  }
}

async function readRequestTextWithLimit(
  request: Request,
  maxBytes: number,
): Promise<string> {
  if (request.body === null) return '';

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
        throw new VisualizeHttpError(
          413,
          'Ukuran request melebihi batas maksimal 6 MB.',
        );
      }

      result += decoder.decode(value, { stream: true });
    }
    result += decoder.decode();
    return result;
  } catch (error) {
    if (error instanceof VisualizeHttpError) throw error;
    throw new VisualizeHttpError(400, 'Gagal membaca body request.');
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
    // Abaikan error pembatalan stream.
  }
}

function normalizeAndValidateBase64(rawBase64: string): string {
  const clean = rawBase64.replace(/\s+/g, '');
  if (clean.length === 0) {
    throw new VisualizeHttpError(400, 'Data foto (imageBase64) tidak boleh kosong.');
  }
  if (clean.length > MAX_BASE64_CHARS) {
    throw new VisualizeHttpError(
      400,
      'Ukuran foto melebihi batas maksimal 4 MB setelah decoding.',
    );
  }
  if (clean.length % 4 !== 0 || !/^[A-Za-z0-9+/]+={0,2}$/.test(clean)) {
    throw new VisualizeHttpError(400, 'Format Base64 foto tidak valid.');
  }

  const padding = clean.endsWith('==') ? 2 : clean.endsWith('=') ? 1 : 0;
  const decodedBytes = (clean.length * 3) / 4 - padding;
  if (decodedBytes <= 0 || decodedBytes > MAX_IMAGE_BYTES) {
    throw new VisualizeHttpError(
      400,
      'Ukuran foto melebihi batas maksimal 4 MB setelah decoding.',
    );
  }
  return clean;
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
      throw new VisualizeHttpError(
        499,
        'Permintaan visualisasi dibatalkan oleh klien.',
      );
    }
    if (
      timedOutFlag ||
      (error instanceof Error && error.name === 'AbortError')
    ) {
      throw new VisualizeHttpError(
        504,
        'Waktu tunggu membaca respons image generation habis.',
      );
    }
    throw new VisualizeHttpError(
      502,
      'Gagal membaca respons dari layanan image generation.',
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
  if (rawText.length === 0) return {};

  try {
    const parsed: unknown = JSON.parse(rawText);
    if (!isPlainObject(parsed) || !isPlainObject(parsed.error)) {
      return { message: sanitizeErrorMessage(rawText, apiKey) };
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
    return { message: sanitizeErrorMessage(rawText, apiKey) };
  }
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

function optionalString(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

function sanitizeStringArray(value: unknown): string[] {
  if (!Array.isArray(value)) return [];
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
