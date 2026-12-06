import { fetchGeminiWithNetworkRetry, sanitizeApiKey } from './gemini_fetch';

export interface GardenWorkerEnv {
  GEMINI_API_KEY?: string;
  GEMINI_MODEL?: string;
  GEMINI_FALLBACK_MODEL?: string;
}

type GardenLocationType =
  | 'indoor'
  | 'balkon'
  | 'halaman'
  | 'rooftop'
  | 'lahan_terbuka';

type DetectedGardenLocationType =
  | 'indoor'
  | 'kamar'
  | 'ruang_kosong'
  | 'balkon'
  | 'teras'
  | 'rooftop'
  | 'halaman'
  | 'area_terbuka_lainnya'
  | 'belum_dapat_dipastikan';

type LocationConfidence = 'rendah' | 'sedang' | 'tinggi';

type GardenLightCondition = 'minim' | 'parsial' | 'penuh' | 'tidak_yakin';

type GardenPowerAvailability =
  | 'tersedia_dekat'
  | 'kabel_tambahan'
  | 'tidak_tersedia'
  | 'belum_diketahui';

type GardenWaterAvailability =
  | 'dekat_keran'
  | 'manual'
  | 'terbatas'
  | 'belum_diketahui';

type DimensionReferenceType =
  | 'none'
  | 'ukuran_ubin'
  | 'lebar_pintu'
  | 'objek_pembanding'
  | 'sisi_manual';

type DimensionConfidence = 'perkiraan_kasar' | 'rendah' | 'sedang' | 'tinggi';

interface DimensionReferencePayload {
  type: DimensionReferenceType;
  label: string;
  knownValueCm: number | null;
  note: string;
}

interface EstimatedDimensionRangePayload {
  minM: number | null;
  maxM: number | null;
  userConfirmedM: number | null;
  unit: string;
}

interface GardenDimensionEstimationPayload {
  lengthRange: EstimatedDimensionRangePayload;
  widthRange: EstimatedDimensionRangePayload;
  heightRange: EstimatedDimensionRangePayload | null;
  confidence: DimensionConfidence;
  isRoughEstimateOnly: boolean;
  isSuitableForFinalInstallation: boolean;
  referenceUsed: DimensionReferencePayload | null;
  limitationReasons: string[];
  assumptions: Array<{ statement: string; impactNote: string }>;
}

interface GardenAnalyzeRequestBody {
  mimeType: string;
  imageBase64: string;
  locationType: GardenLocationType | null;
  estimatedLengthM: number | null;
  estimatedWidthM: number | null;
  estimatedHeightM: number | null;
  dimensionReference: DimensionReferencePayload | null;
  lightCondition: GardenLightCondition | null;
  powerAvailability: GardenPowerAvailability | null;
  waterAvailability: GardenWaterAvailability | null;
  desiredPlants: string[];
}

interface GardenAnalysisResultPayload {
  isPhotoSufficient: boolean;
  photoQualityNotes: string[];
  detectedLocationType: DetectedGardenLocationType;
  detectedLocationConfidence: LocationConfidence;
  isLocationUncertain: boolean;
  detectedLocationReason: string;
  locationSummary: string;
  locationPotentials: string[];
  locationConstraints: string[];
  dimensionEstimation: GardenDimensionEstimationPayload;
  recommendedSystem: {
    name: string;
    category: string;
    suitabilityReason: string;
    difficultyLevel: string;
    spaceUsageNote: string;
  };
  alternativeSystems: Array<{
    name: string;
    reason: string;
    tradeOff: string;
  }>;
  suitablePlants: Array<{
    name: string;
    reason: string;
    careNote: string;
  }>;
  rackAndContainerNeeds: {
    summary: string;
    items: string[];
  };
  growLightNeeds: {
    isRequired: boolean;
    summary: string;
    specifications: string[];
    placementNote: string;
  };
  electricalNeeds: {
    isElectricityRequired: boolean;
    summary: string;
    requirements: string[];
    safetyNotes: string[];
  };
  waterAndPumpNeeds: {
    isPumpRequired: boolean;
    irrigationType: string;
    summary: string;
    items: string[];
  };
  supportingEquipment: string[];
  safetyNotes: string[];
  installationSteps: string[];
  assumptions: string[];
  dimensionDisclaimer: string;
  generalDisclaimer: string;
}

interface GeminiUsageMetadata {
  promptTokenCount?: number;
  candidatesTokenCount?: number;
  thoughtsTokenCount?: number;
  totalTokenCount?: number;
}

interface GeminiGenerateContentResponse {
  promptFeedback?: {
    blockReason?: string;
  };
  usageMetadata?: GeminiUsageMetadata;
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

const ALLOWED_LOCATION_TYPES = new Set<GardenLocationType>([
  'indoor',
  'balkon',
  'halaman',
  'rooftop',
  'lahan_terbuka',
]);

const ALLOWED_DETECTED_LOCATIONS = [
  'indoor',
  'kamar',
  'ruang_kosong',
  'balkon',
  'teras',
  'rooftop',
  'halaman',
  'area_terbuka_lainnya',
  'belum_dapat_dipastikan',
] as const;

const ALLOWED_DETECTED_LOCATION_SET = new Set<DetectedGardenLocationType>(
  ALLOWED_DETECTED_LOCATIONS,
);

const ALLOWED_LOCATION_CONFIDENCES = new Set<LocationConfidence>([
  'rendah',
  'sedang',
  'tinggi',
]);

const ALLOWED_LIGHT_CONDITIONS = new Set<GardenLightCondition>([
  'minim',
  'parsial',
  'penuh',
  'tidak_yakin',
]);

const ALLOWED_POWER_OPTIONS = new Set<GardenPowerAvailability>([
  'tersedia_dekat',
  'kabel_tambahan',
  'tidak_tersedia',
  'belum_diketahui',
]);

const ALLOWED_WATER_OPTIONS = new Set<GardenWaterAvailability>([
  'dekat_keran',
  'manual',
  'terbatas',
  'belum_diketahui',
]);

const ALLOWED_SOLANACEAE_PLANTS = [
  'Cabai Merah Besar',
  'Cabai Rawit',
  'Tomat Determinate',
  'Tomat Indeterminate',
  'Terong Ungu',
  'Kentang Konsumsi',
  'Paprika',
] as const;

type AllowedSolanaceaePlant = (typeof ALLOWED_SOLANACEAE_PLANTS)[number];

const SOLANACEAE_CANONICAL_BY_LOWER = new Map<string, AllowedSolanaceaePlant>(
  ALLOWED_SOLANACEAE_PLANTS.map((name) => [name.toLowerCase(), name]),
);

function normalizeAllowedSolanaceaePlant(
  raw: unknown,
): AllowedSolanaceaePlant | null {
  if (typeof raw !== 'string') return null;
  const normalized = raw.replace(/\s+/g, ' ').trim().toLowerCase();
  if (normalized.length === 0) return null;
  return SOLANACEAE_CANONICAL_BY_LOWER.get(normalized) ?? null;
}

const ALLOWED_MIME_TYPES = new Set<string>([
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
]);

const LOCATION_LABELS: Record<GardenLocationType, string> = {
  indoor: 'Indoor (dalam ruangan)',
  balkon: 'Balkon',
  halaman: 'Halaman rumah',
  rooftop: 'Rooftop / dak atap',
  lahan_terbuka: 'Lahan terbuka',
};

const LIGHT_LABELS: Record<GardenLightCondition, string> = {
  minim: 'Minim (<2 jam sinar matahari langsung)',
  parsial: 'Parsial (2-5 jam sinar matahari langsung)',
  penuh: 'Penuh (>5 jam sinar matahari langsung)',
  tidak_yakin: 'Tidak yakin / belum diamati pasti',
};

const POWER_LABELS: Record<GardenPowerAvailability, string> = {
  tersedia_dekat: 'Tersedia dekat lokasi',
  kabel_tambahan: 'Perlu kabel tambahan',
  tidak_tersedia: 'Tidak tersedia',
  belum_diketahui: 'Belum diketahui',
};

const WATER_LABELS: Record<GardenWaterAvailability, string> = {
  dekat_keran: 'Dekat keran air',
  manual: 'Manual (siram / ember)',
  terbatas: 'Terbatas',
  belum_diketahui: 'Belum diketahui',
};

const MAX_IMAGE_BYTES = 4 * 1024 * 1024;
const MAX_BASE64_CHARS = Math.ceil((MAX_IMAGE_BYTES * 4) / 3) + 4;
const MAX_REQUEST_BYTES = 6 * 1024 * 1024;
const TOTAL_PROCESS_TIMEOUT_MS = 40_000;
const PRIMARY_WITH_FALLBACK_TIMEOUT_MS = 14_000;
const MIN_FALLBACK_REMAINING_MS = 5_000;
const MIN_DIMENSION_M = 0.2;
const MAX_DIMENSION_M = 1000;
const MIN_HEIGHT_M = 0.5;
const MAX_HEIGHT_M = 50;

const MANDATORY_DIMENSION_DISCLAIMER =
  'AI tidak dapat mengukur dimensi ruang secara presisi hanya dari foto. ' +
  'Rekomendasi menggunakan perkiraan ukuran yang Anda masukkan. ' +
  'Ukur ulang dengan meteran sebelum membeli atau memasang peralatan.';

const DEFAULT_GENERAL_DISCLAIMER =
  'Rekomendasi bersifat panduan perencanaan awal berdasarkan foto dan input perkiraan, bukan pengganti pemeriksaan teknis struktur bangunan atau instalasi listrik di lokasi.';

const STRUCTURAL_LOAD_WARNING =
  'Khusus rooftop/balkon: pastikan kapasitas beban struktur lantai bersama pengelola bangunan atau tenaga teknis sebelum memasang rak berat, media basah, atau tandon air.';

const ELECTRICAL_WATER_SAFETY_FALLBACK =
  'Pisahkan instalasi listrik dari jalur air dan cipratan penyiraman, serta gunakan proteksi RCD/ELCB bila memakai peralatan listrik di area kebun.';

const CORS_HEADERS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Accept',
};

class GardenHttpError extends Error {
  readonly status: number;
  readonly upstreamCode?: number;
  readonly upstreamStatus?: string;
  readonly retryableWithFallback: boolean;
  readonly preferRelaxedFallback: boolean;

  constructor(
    status: number,
    message: string,
    options?: {
      upstreamCode?: number;
      upstreamStatus?: string;
      retryableWithFallback?: boolean;
      preferRelaxedFallback?: boolean;
    },
  ) {
    super(message);
    this.status = status;
    this.upstreamCode = options?.upstreamCode;
    this.upstreamStatus = options?.upstreamStatus;
    this.retryableWithFallback = options?.retryableWithFallback === true;
    this.preferRelaxedFallback = options?.preferRelaxedFallback === true;
  }
}

export async function handleGardenAnalyze(
  request: Request,
  env: GardenWorkerEnv,
  primaryModel: string,
  fallbackModel: string | null,
): Promise<Response> {
  const apiKey = sanitizeApiKey(env.GEMINI_API_KEY);
  if (apiKey.length === 0) {
    console.error(
      'SOLASPACE Garden Worker error: GEMINI_API_KEY secret belum diatur.',
    );
    return jsonError(500, 'Konfigurasi server AI belum lengkap.');
  }

  const requestStartedAt = Date.now();
  const totalDeadlineMs = requestStartedAt + TOTAL_PROCESS_TIMEOUT_MS;
  let parseDurationMs: number | null = null;

  console.info('SOLASPACE /garden-analyze request diterima.', {
    primaryModel,
    fallbackModel,
    totalBudgetMs: TOTAL_PROCESS_TIMEOUT_MS,
  });

  try {
    const parseStartedAt = Date.now();
    const payload = await parseAndValidateGardenRequest(
      request,
      totalDeadlineMs,
    );
    parseDurationMs = Date.now() - parseStartedAt;
    console.info('SOLASPACE /garden-analyze parsing foto & validasi selesai:', {
      parseDurationMs,
      mimeType: payload.mimeType,
      base64Chars: payload.imageBase64.length,
      remainingMs: Math.max(0, totalDeadlineMs - Date.now()),
    });

    const analysis = await callGardenGeminiWithFallback(
      apiKey,
      primaryModel,
      fallbackModel,
      payload,
      request.signal,
      totalDeadlineMs,
    );
    console.info('SOLASPACE /garden-analyze selesai sukses:', {
      httpStatus: 200,
      parseDurationMs,
      totalDurationMs: Date.now() - requestStartedAt,
    });
    return jsonResponse(200, analysis);
  } catch (error) {
    const totalDurationMs = Date.now() - requestStartedAt;
    if (error instanceof GardenHttpError) {
      console.error('SOLASPACE Garden Worker HTTP error:', {
        status: error.status,
        parseDurationMs,
        totalDurationMs,
        upstreamCode: error.upstreamCode ?? null,
        upstreamStatus: error.upstreamStatus ?? null,
        message: error.message,
      });
      return jsonError(error.status, error.message, {
        upstreamCode: error.upstreamCode,
        upstreamStatus: error.upstreamStatus,
      });
    }
    console.error('SOLASPACE Garden Worker unexpected error:', {
      parseDurationMs,
      totalDurationMs,
      error: sanitizeErrorMessage(summarizeError(error), apiKey),
    });
    return jsonError(500, 'Terjadi kesalahan internal pada server AI.');
  }
}

async function parseAndValidateGardenRequest(
  request: Request,
  totalDeadlineMs: number,
): Promise<GardenAnalyzeRequestBody> {
  const contentType = request.headers.get('content-type') ?? '';
  if (
    contentType.length > 0 &&
    !contentType.toLowerCase().includes('application/json')
  ) {
    throw new GardenHttpError(400, 'Content-Type harus application/json.');
  }

  await validateContentLengthHeader(request);
  const rawBodyText = await readRequestTextWithLimit(
    request,
    MAX_REQUEST_BYTES,
    totalDeadlineMs,
  );

  if (rawBodyText.trim().length === 0) {
    throw new GardenHttpError(400, 'Body request tidak boleh kosong.');
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(rawBodyText);
  } catch {
    throw new GardenHttpError(400, 'Format body request bukan JSON yang valid.');
  }

  if (!isPlainObject(parsed)) {
    throw new GardenHttpError(400, 'Body request harus berupa objek JSON.');
  }

  const rawMimeType = parsed.mimeType;
  if (typeof rawMimeType !== 'string') {
    throw new GardenHttpError(400, 'Field mimeType wajib berupa teks.');
  }
  const mimeType = rawMimeType.trim().toLowerCase();
  if (!ALLOWED_MIME_TYPES.has(mimeType)) {
    throw new GardenHttpError(
      400,
      'Format gambar tidak didukung. Gunakan JPEG, PNG, WEBP, atau HEIC.',
    );
  }

  const rawBase64 = parsed.imageBase64;
  if (typeof rawBase64 !== 'string') {
    throw new GardenHttpError(
      400,
      'Field imageBase64 wajib berupa teks Base64.',
    );
  }
  const imageBase64 = normalizeAndValidateBase64(rawBase64);

  const locationType = parseOptionalAllowedEnum<GardenLocationType>(
    parsed.locationType,
    ALLOWED_LOCATION_TYPES,
    'locationType',
    'Jenis lokasi tidak valid. Pilih indoor, balkon, halaman, rooftop, atau lahan_terbuka.',
  );

  let estimatedLengthM: number | null = null;
  if (
    parsed.estimatedLengthM !== undefined &&
    parsed.estimatedLengthM !== null &&
    parsed.estimatedLengthM !== ''
  ) {
    estimatedLengthM = parseBoundedNumber(
      parsed.estimatedLengthM,
      'estimatedLengthM',
      MIN_DIMENSION_M,
      MAX_DIMENSION_M,
      `Perkiraan panjang harus antara ${MIN_DIMENSION_M} m hingga ${MAX_DIMENSION_M} m.`,
    );
  }

  let estimatedWidthM: number | null = null;
  if (
    parsed.estimatedWidthM !== undefined &&
    parsed.estimatedWidthM !== null &&
    parsed.estimatedWidthM !== ''
  ) {
    estimatedWidthM = parseBoundedNumber(
      parsed.estimatedWidthM,
      'estimatedWidthM',
      MIN_DIMENSION_M,
      MAX_DIMENSION_M,
      `Perkiraan lebar harus antara ${MIN_DIMENSION_M} m hingga ${MAX_DIMENSION_M} m.`,
    );
  }

  let estimatedHeightM: number | null = null;
  if (
    parsed.estimatedHeightM !== undefined &&
    parsed.estimatedHeightM !== null &&
    parsed.estimatedHeightM !== ''
  ) {
    estimatedHeightM = parseBoundedNumber(
      parsed.estimatedHeightM,
      'estimatedHeightM',
      MIN_HEIGHT_M,
      MAX_HEIGHT_M,
      `Perkiraan tinggi opsional harus antara ${MIN_HEIGHT_M} m hingga ${MAX_HEIGHT_M} m.`,
    );
  }

  const dimensionReference = parseDimensionReference(parsed.dimensionReference);

  const lightCondition = parseOptionalAllowedEnum<GardenLightCondition>(
    parsed.lightCondition,
    ALLOWED_LIGHT_CONDITIONS,
    'lightCondition',
    'Kondisi pencahayaan tidak valid.',
  );

  const powerAvailability = parseOptionalAllowedEnum<GardenPowerAvailability>(
    parsed.powerAvailability,
    ALLOWED_POWER_OPTIONS,
    'powerAvailability',
    'Ketersediaan listrik tidak valid.',
  );

  const waterAvailability = parseOptionalAllowedEnum<GardenWaterAvailability>(
    parsed.waterAvailability,
    ALLOWED_WATER_OPTIONS,
    'waterAvailability',
    'Ketersediaan sumber air tidak valid.',
  );

  const desiredPlants = parseDesiredPlants(parsed.desiredPlants);

  return {
    mimeType,
    imageBase64,
    locationType,
    estimatedLengthM,
    estimatedWidthM,
    estimatedHeightM,
    dimensionReference,
    lightCondition,
    powerAvailability,
    waterAvailability,
    desiredPlants,
  };
}

const ALLOWED_DIM_REF_TYPES = new Set<DimensionReferenceType>([
  'none',
  'ukuran_ubin',
  'lebar_pintu',
  'objek_pembanding',
  'sisi_manual',
]);

function parseDimensionReference(raw: unknown): DimensionReferencePayload | null {
  if (raw === undefined || raw === null) return null;
  if (!isPlainObject(raw)) {
    throw new GardenHttpError(
      400,
      'Field dimensionReference harus berupa objek JSON.',
    );
  }
  const type = parseAllowedEnum<DimensionReferenceType>(
    raw.type ?? 'none',
    ALLOWED_DIM_REF_TYPES,
    'dimensionReference.type',
    'Jenis referensi skala tidak valid.',
  );
  if (type === 'none') return null;

  const knownValueCm = parseBoundedNumber(
    raw.knownValueCm,
    'dimensionReference.knownValueCm',
    5,
    5000,
    'Ukuran referensi skala harus antara 5 cm hingga 5000 cm.',
  );
  const label = optionalString(raw.label).slice(0, 60);
  const note = optionalString(raw.note).slice(0, 120);
  return { type, label, knownValueCm, note };
}

function parseOptionalAllowedEnum<T extends string>(
  raw: unknown,
  allowed: Set<T>,
  fieldName: string,
  errorMessage: string,
): T | null {
  if (raw === undefined || raw === null) return null;
  if (typeof raw !== 'string') {
    throw new GardenHttpError(400, `Field ${fieldName} wajib berupa teks.`);
  }
  const trimmed = raw.trim().toLowerCase();
  if (trimmed.length === 0) return null;
  if (!allowed.has(trimmed as T)) {
    throw new GardenHttpError(400, errorMessage);
  }
  return trimmed as T;
}

function parseAllowedEnum<T extends string>(
  raw: unknown,
  allowed: Set<T>,
  fieldName: string,
  errorMessage: string,
): T {
  if (typeof raw !== 'string') {
    throw new GardenHttpError(400, `Field ${fieldName} wajib berupa teks.`);
  }
  const normalized = raw.trim().toLowerCase() as T;
  if (!allowed.has(normalized)) {
    throw new GardenHttpError(400, errorMessage);
  }
  return normalized;
}

function parseBoundedNumber(
  raw: unknown,
  fieldName: string,
  min: number,
  max: number,
  rangeError: string,
): number {
  const num =
    typeof raw === 'number'
      ? raw
      : typeof raw === 'string'
        ? Number(raw.trim().replace(',', '.'))
        : Number.NaN;

  if (!Number.isFinite(num)) {
    throw new GardenHttpError(400, `Field ${fieldName} harus berupa angka valid.`);
  }
  if (num < min || num > max) {
    throw new GardenHttpError(400, rangeError);
  }
  return Math.round(num * 100) / 100;
}

function parseDesiredPlants(raw: unknown): string[] {
  if (raw === undefined || raw === null) return [];
  const rawList: string[] =
    typeof raw === 'string'
      ? [raw]
      : Array.isArray(raw)
        ? raw.filter((item): item is string => typeof item === 'string')
        : (() => {
            throw new GardenHttpError(
              400,
              'Field desiredPlants harus berupa daftar teks opsional.',
            );
          })();

  const unique = new Set<AllowedSolanaceaePlant>();
  const result: AllowedSolanaceaePlant[] = [];
  for (const item of rawList) {
    const trimmed = item.replace(/\s+/g, ' ').trim();
    if (trimmed.length === 0) continue;
    const canonical = normalizeAllowedSolanaceaePlant(trimmed);
    if (canonical === null) {
      throw new GardenHttpError(
        400,
        `Tanaman "${trimmed}" tidak termasuk daftar komoditas Solanaceae SOLATERRA. Pilih dari: ${ALLOWED_SOLANACEAE_PLANTS.join(', ')}.`,
      );
    }
    if (!unique.has(canonical)) {
      unique.add(canonical);
      result.push(canonical);
    }
  }
  return result;
}

async function validateContentLengthHeader(request: Request): Promise<void> {
  const rawHeader = request.headers.get('content-length');
  if (rawHeader === null) return;

  const trimmed = rawHeader.trim();
  if (!/^\d+$/.test(trimmed)) {
    throw new GardenHttpError(400, 'Header Content-Length tidak valid.');
  }

  const declaredBytes = Number(trimmed);
  if (!Number.isSafeInteger(declaredBytes) || declaredBytes > MAX_REQUEST_BYTES) {
    await cancelReadableStreamSafely(request.body);
    throw new GardenHttpError(
      413,
      'Ukuran request melebihi batas maksimal 6 MB.',
    );
  }
}

async function readRequestTextWithLimit(
  request: Request,
  maxBytes: number,
  totalDeadlineMs: number,
): Promise<string> {
  if (request.body === null) {
    return '';
  }
  if (request.signal.aborted) {
    throw new GardenHttpError(499, 'Permintaan analisis dibatalkan oleh klien.');
  }
  if (totalDeadlineMs - Date.now() <= 0) {
    void cancelReadableStreamSafely(request.body);
    throw new GardenHttpError(
      504,
      'Waktu tunggu membaca data permintaan analisis habis.',
    );
  }

  const reader = request.body.getReader();
  const decoder = new TextDecoder('utf-8');
  let totalBytes = 0;
  let result = '';
  let timedOutReading = false;

  const remainingMs = Math.max(1, totalDeadlineMs - Date.now());
  let cancelBodyReadTimer: () => void = () => {};
  const readTimeoutPromise = new Promise<never>((_, reject) => {
    const id = setTimeout(() => {
      timedOutReading = true;
      void reader.cancel().catch(() => {});
      reject(
        new GardenHttpError(
          504,
          'Waktu tunggu membaca data permintaan analisis habis.',
        ),
      );
    }, remainingMs);
    const cleanup = () => clearTimeout(id);
    request.signal.addEventListener('abort', cleanup, { once: true });
    // Bersihkan timer di finally via callback ref jika selesai lebih cepat.
    cancelBodyReadTimer = cleanup;
  });

  const readAllChunks = async (): Promise<string> => {
    while (true) {
      if (request.signal.aborted) {
        throw new GardenHttpError(
          499,
          'Permintaan analisis dibatalkan oleh klien.',
        );
      }
      const { done, value } = await reader.read();
      if (done) break;
      if (!value) continue;

      totalBytes += value.byteLength;
      if (totalBytes > maxBytes) {
        void reader.cancel().catch(() => {});
        throw new GardenHttpError(
          413,
          'Ukuran request melebihi batas maksimal 6 MB.',
        );
      }

      result += decoder.decode(value, { stream: true });
    }

    result += decoder.decode();
    return result;
  };

  try {
    return await Promise.race([readAllChunks(), readTimeoutPromise]);
  } catch (error) {
    if (error instanceof GardenHttpError) {
      throw error;
    }
    if (timedOutReading) {
      throw new GardenHttpError(
        504,
        'Waktu tunggu membaca data permintaan analisis habis.',
      );
    }
    if (request.signal.aborted) {
      throw new GardenHttpError(
        499,
        'Permintaan analisis dibatalkan oleh klien.',
      );
    }
    throw new GardenHttpError(400, 'Gagal membaca body request.');
  } finally {
    cancelBodyReadTimer();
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
    throw new GardenHttpError(400, 'Data foto (imageBase64) tidak boleh kosong.');
  }
  if (clean.length > MAX_BASE64_CHARS) {
    throw new GardenHttpError(
      400,
      'Ukuran foto melebihi batas maksimal 4 MB setelah decoding.',
    );
  }
  if (clean.length % 4 !== 0 || !/^[A-Za-z0-9+/]+={0,2}$/.test(clean)) {
    throw new GardenHttpError(400, 'Format Base64 foto tidak valid.');
  }

  const padding = clean.endsWith('==') ? 2 : clean.endsWith('=') ? 1 : 0;
  const decodedBytes = (clean.length * 3) / 4 - padding;
  if (decodedBytes <= 0) {
    throw new GardenHttpError(400, 'Ukuran foto hasil decoding tidak valid.');
  }
  if (decodedBytes > MAX_IMAGE_BYTES) {
    throw new GardenHttpError(
      400,
      'Ukuran foto melebihi batas maksimal 4 MB setelah decoding.',
    );
  }

  return clean;
}

interface GeminiAttemptOptions {
  useStrictSchema: boolean;
  thinkingLevel: 'MINIMAL' | 'LOW';
}

async function callGardenGeminiWithFallback(
  apiKey: string,
  primaryModel: string,
  fallbackModel: string | null,
  payload: GardenAnalyzeRequestBody,
  clientSignal: AbortSignal,
  totalDeadlineMs: number,
): Promise<GardenAnalysisResultPayload> {
  const remainingTotalMs = totalDeadlineMs - Date.now();
  if (remainingTotalMs <= 0) {
    throw new GardenHttpError(
      504,
      'Waktu tunggu proses analisis kebun habis sebelum menghubungi Gemini Vision.',
    );
  }

  const primaryDeadlineMs =
    fallbackModel !== null
      ? Math.min(
          totalDeadlineMs,
          Date.now() + PRIMARY_WITH_FALLBACK_TIMEOUT_MS,
        )
      : totalDeadlineMs;
  const primaryStartedAt = Date.now();

  try {
    return await callGardenGeminiOnce(
      apiKey,
      primaryModel,
      payload,
      primaryDeadlineMs,
      clientSignal,
      {
        useStrictSchema: true,
        thinkingLevel: 'MINIMAL',
      },
    );
  } catch (error) {
    const primaryDurationMs = Date.now() - primaryStartedAt;
    const isFallbackEligible =
      error instanceof GardenHttpError &&
      (error.retryableWithFallback ||
        error.status === 404 ||
        error.status === 429 ||
        error.status === 502 ||
        error.status === 503 ||
        error.status === 504);
    const remainingMs = totalDeadlineMs - Date.now();

    const shouldTryFallback =
      !clientSignal.aborted &&
      isFallbackEligible &&
      fallbackModel !== null &&
      remainingMs >= MIN_FALLBACK_REMAINING_MS;

    if (!shouldTryFallback) {
      console.warn('SOLASPACE fallback tidak dijalankan:', {
        primaryModel,
        primaryDurationMs,
        remainingMs,
        status: error instanceof GardenHttpError ? error.status : 500,
        clientAborted: clientSignal.aborted,
      });
      throw error;
    }

    const useRelaxedFallback = error.preferRelaxedFallback;
    console.warn(
      `Garden Gemini model ${primaryModel} gagal dengan HTTP ${error.status} dalam ${primaryDurationMs} ms (${error.message}). Mencoba fallback ke ${fallbackModel} (mode=${useRelaxedFallback ? 'relaxed-json' : 'strict-schema'}, sisa waktu ${remainingMs} ms).`,
    );

    const fallbackStartedAt = Date.now();
    try {
      return await callGardenGeminiOnce(
        apiKey,
        fallbackModel,
        payload,
        totalDeadlineMs,
        clientSignal,
        {
          useStrictSchema: !useRelaxedFallback,
          thinkingLevel: 'LOW',
        },
      );
    } finally {
      console.info('SOLASPACE fallback selesai:', {
        fallbackModel,
        fallbackDurationMs: Date.now() - fallbackStartedAt,
        remainingAfterFallbackMs: totalDeadlineMs - Date.now(),
      });
    }
  }
}

async function callGardenGeminiOnce(
  apiKey: string,
  model: string,
  payload: GardenAnalyzeRequestBody,
  deadlineMs: number,
  clientSignal: AbortSignal,
  options: GeminiAttemptOptions,
): Promise<GardenAnalysisResultPayload> {
  if (clientSignal.aborted) {
    throw new GardenHttpError(499, 'Permintaan analisis dibatalkan oleh klien.');
  }

  const remainingMs = deadlineMs - Date.now();
  if (remainingMs <= 0) {
    throw new GardenHttpError(
      504,
      'Waktu tunggu ke layanan Gemini Vision habis.',
    );
  }

  const startedAt = Date.now();
  const modeLabel = options.useStrictSchema ? 'strict-schema' : 'relaxed-json';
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
          body: JSON.stringify(
            buildGardenGeminiRequestBody(model, payload, options),
          ),
          signal: controller.signal,
        },
        {
          clientSignal,
          isTimedOut: () => timedOut,
        },
      );
    } catch (error) {
      if (clientSignal.aborted) {
        throw new GardenHttpError(
          499,
          'Permintaan analisis dibatalkan oleh klien.',
        );
      }
      if (timedOut || (error instanceof Error && error.name === 'AbortError')) {
        console.warn(
          `Garden Gemini timeout (${model}, ${modeLabel}) setelah ${Date.now() - startedAt} ms.`,
        );
        throw new GardenHttpError(
          504,
          'Waktu tunggu ke layanan Gemini Vision habis. Silakan coba lagi.',
        );
      }
      console.error(
        `Garden Gemini fetch failed (${model}, ${modeLabel}) [category=network_failure, beforeHttpResponse=true]:`,
        sanitizeErrorMessage(summarizeError(error), apiKey),
      );
      throw new GardenHttpError(
        502,
        'Gagal menghubungi layanan Gemini Vision (network_failure).',
      );
    }

    if (!geminiResponse.ok) {
      const errorInfo = await readGeminiErrorInfo(
        geminiResponse,
        apiKey,
        controller.signal,
        () => timedOut,
        clientSignal,
      );
      if (clientSignal.aborted) {
        throw new GardenHttpError(499, 'Permintaan analisis dibatalkan oleh klien.');
      }
      if (timedOut) {
        console.warn(
          `Garden Gemini timeout saat membaca error (${model}, ${modeLabel}) setelah ${Date.now() - startedAt} ms.`,
        );
        throw new GardenHttpError(
          504,
          'Waktu tunggu ke layanan Gemini Vision habis. Silakan coba lagi.',
        );
      }
      console.error('Garden Gemini API HTTP error:', {
        model,
        mode: modeLabel,
        httpStatus: geminiResponse.status,
        durationMs: Date.now() - startedAt,
        upstreamCode: errorInfo.code ?? null,
        upstreamStatus: errorInfo.status ?? null,
        upstreamMessage: errorInfo.message ?? null,
      });
      throw mapGeminiHttpError(geminiResponse.status, errorInfo);
    }

    const rawResponseText = (
      await readResponseTextSafe(
        geminiResponse,
        controller.signal,
        () => timedOut,
        clientSignal,
      )
    ).trim();

    if (rawResponseText.length === 0) {
      throw new GardenHttpError(
        502,
        'Layanan Gemini Vision mengembalikan respons kosong.',
        { retryableWithFallback: true, preferRelaxedFallback: true },
      );
    }

    let parsedEnvelope: unknown;
    try {
      parsedEnvelope = JSON.parse(rawResponseText);
    } catch {
      console.warn('Garden Gemini invalid envelope JSON:', {
        model,
        mode: modeLabel,
        durationMs: Date.now() - startedAt,
        responseChars: rawResponseText.length,
      });
      throw new GardenHttpError(
        502,
        'Respons dari layanan Gemini Vision bukan JSON yang valid.',
        { retryableWithFallback: true, preferRelaxedFallback: true },
      );
    }

    const extracted = extractModelJsonResult(parsedEnvelope);
    logGeminiDiagnostics({
      model,
      mode: modeLabel,
      durationMs: Date.now() - startedAt,
      finishReason: extracted.finishReason,
      responseChars: rawResponseText.length,
      modelTextChars: extracted.combinedText.length,
      usage: extracted.usage,
    });

    if (extracted.finishReason === 'MAX_TOKENS') {
      if (extracted.combinedText.length > 0) {
        try {
          const recoveredResult = parseModelJsonText(extracted.combinedText);
          const validatedRecovered = validateAndNormalizeGardenResult(
            recoveredResult,
            payload,
          );
          console.info(
            `Garden Gemini MAX_TOKENS tetapi JSON lengkap & valid (${model}, ${modeLabel}) dalam ${Date.now() - startedAt} ms.`,
          );
          return validatedRecovered;
        } catch (recoveryError) {
          console.warn('Garden Gemini MAX_TOKENS JSON terpotong/tidak lengkap:', {
            model,
            mode: modeLabel,
            modelTextChars: extracted.combinedText.length,
            usage: extracted.usage ?? null,
            reason:
              recoveryError instanceof Error
                ? recoveryError.message
                : 'Unknown parse error',
          });
        }
      }
      throw new GardenHttpError(
        502,
        'Respons AI terpotong karena batas panjang keluaran. Silakan coba lagi.',
        { retryableWithFallback: true, preferRelaxedFallback: true },
      );
    }

    const parsedResult = parseModelJsonText(extracted.combinedText);
    const validated = validateAndNormalizeGardenResult(parsedResult, payload);

    console.info(
      `Garden Gemini success (${model}, ${modeLabel}) dalam ${Date.now() - startedAt} ms.`,
    );
    return validated;
  } catch (error) {
    if (geminiResponse !== null && !geminiResponse.bodyUsed) {
      if (timedOut || clientSignal.aborted) {
        // Jangan menunggu pembatalan stream upstream agar respons timeout cepat kembali.
        void cancelBodySafely(geminiResponse);
      } else {
        await cancelBodySafely(geminiResponse);
      }
    }
    throw error;
  } finally {
    clearTimeout(timeoutId);
    clientSignal.removeEventListener('abort', onClientAbort);
  }
}

function logGeminiDiagnostics(info: {
  model: string;
  mode: string;
  durationMs: number;
  finishReason: string | null;
  responseChars: number;
  modelTextChars: number;
  usage?: GeminiUsageMetadata;
}): void {
  console.info('Garden Gemini response diagnostics:', {
    model: info.model,
    mode: info.mode,
    durationMs: info.durationMs,
    finishReason: info.finishReason,
    responseChars: info.responseChars,
    modelTextChars: info.modelTextChars,
    promptTokenCount: info.usage?.promptTokenCount ?? null,
    candidatesTokenCount: info.usage?.candidatesTokenCount ?? null,
    thoughtsTokenCount: info.usage?.thoughtsTokenCount ?? null,
    totalTokenCount: info.usage?.totalTokenCount ?? null,
  });
}

function supportsThinkingLevel(model: string): boolean {
  const lower = model.trim().toLowerCase();
  return lower.startsWith('gemini-3') || lower.startsWith('gemini-4');
}

function buildGardenGeminiRequestBody(
  model: string,
  payload: GardenAnalyzeRequestBody,
  options: GeminiAttemptOptions,
): Record<string, unknown> {
  const systemPrompt = [
    'Anda adalah perencana kebun urban & spesialis agronomi famili Solanaceae untuk fitur AI Smart Garden Planner (SOLASPACE) pada aplikasi SOLATERRA.',
    'TAHAP 1 — IDENTIFIKASI JENIS LOKASI DARI FOTO (WAJIB):',
    'Analisis foto lokasi secara objektif untuk mengenali apakah ruang tersebut merupakan salah satu dari: indoor (ruangan dalam rumah), kamar, ruang_kosong, balkon, teras, rooftop, halaman, area_terbuka_lainnya, atau belum_dapat_dipastikan.',
    'Isi detectedLocationType, detectedLocationConfidence ("rendah", "sedang", atau "tinggi"), isLocationUncertain, dan detectedLocationReason.',
    'Jika jenis lokasi tidak dapat dikenali dengan yakin dari foto (terlalu dekat, buram, gelap, atau ambigu), WAJIB set detectedLocationType="belum_dapat_dipastikan", isLocationUncertain=true, dan detectedLocationConfidence="rendah". JANGAN pernah mengasumsikan lokasi sebagai balkon jika foto tidak menunjukkannya!',
    'BATASAN TANAMAN MUTLAK (WAJIB DIPATUHI):',
    `SOLATERRA hanya fokus pada 7 komoditas Solanaceae berikut: ${ALLOWED_SOLANACEAE_PLANTS.join(', ')}.`,
    'DILARANG KERAS merekomendasikan atau menyebut tanaman di luar 7 daftar tersebut sebagai tanaman pilihan, termasuk Sirih Gading, Lidah Mertua, Mint, selada, kangkung, bayam, herbal, tanaman hias, atau sayuran non-Solanaceae lainnya.',
    'Jika lokasi berupa ruangan indoor/kamar atau sangat minim cahaya, JANGAN beralih ke tanaman hias/daun non-Solanaceae. Tetap analisis kelayakan lokasi secara jujur untuk 7 komoditas Solanaceae (misalnya menjelaskan kebutuhan grow light full-spectrum, ventilasi, dan ruang/wadah minimum, memilih Solanaceae yang paling adaptif seperti Cabai Rawit atau Tomat Determinate bila layak dengan penyesuaian, atau kosongkan suitablePlants bila lokasi benar-benar belum layak tanpa modifikasi besar).',
    'PRINSIP ANALISIS KONDISI LOKASI & KESELAMATAN KONTEKSTUAL WAJIB:',
    '1. Analisis objektif berdasarkan bukti visual pada foto dan informasi opsional pengguna: intensitas & durasi cahaya alami, luas & dimensi perkiraan lokasi, sirkulasi udara, kelembapan & drainase, akses listrik, sumber air, kebutuhan ruang gerak, serta kesesuaian biologis 7 komoditas Solanaceae.',
    '2. Bandingkan sistem yang relevan untuk Solanaceae: rak pot (rak_pot), hidroponik vertikal (hidroponik_vertikal), NFT (nft), wick system (wick_system), bedengan (bedengan), atau kombinasi (kombinasi). JANGAN otomatis merekomendasikan hidroponik.',
    '3. Grow light: rekomendasikan isRequired=true hanya jika cahaya alami tidak mencukupi bagi tanaman Solanaceae. Berikan perkiraan spesifikasi dan penempatan tanpa mengklaim angka intensitas cahaya dalam lux/PPFD tanpa sensor.',
    '4. Air: bedakan penyiraman manual dan sistem pompa. Set isPumpRequired=false jika pompa tidak diperlukan.',
    '5. Listrik: jangan menganggap stop kontak aman hanya dari foto dan jangan mengarang keberadaan stopkontak atau sumber air yang tidak terlihat di foto. Sertakan saran proteksi RCD/ELCB dan pemisahan listrik dari air bila ada komponen listrik. Jangan pernah memberi instruksi instalasi listrik berbahaya.',
    '6. PERINGATAN KESELAMATAN HARUS KONTEKSTUAL:',
    '   - Jika foto terdeteksi sebagai indoor, kamar, ruang_kosong, halaman, atau area_terbuka_lainnya: JANGAN menampilkan peringatan kapasitas beban struktur balkon atau rooftop! Fokuskan keselamatan pada perlindungan lantai dari air/lembap, ventilasi ruangan, dan keamanan listrik-air bila memakai grow light/pompa.',
    '   - Jika foto terdeteksi sebagai balkon atau rooftop: WAJIB berikan peringatan pemeriksaan kapasitas beban struktur balkon/rooftop tanpa pernah menyatakan struktur bangunan mampu menahan beban.',
    'ATURAN KEJUJURAN FOTO WAJIB:',
    '- JANGAN mengklaim dapat mengukur dimensi ruangan secara presisi hanya dari foto.',
    '- JANGAN mengarang kapasitas beban struktur, posisi stopkontak atau sumber air yang tidak terlihat, atau intensitas cahaya dalam satuan lux tanpa sensor.',
    '- Jika foto buram, gelap, terlalu dekat/terpotong, atau bukan area tanam, WAJIB set isPhotoSufficient=false, jelaskan keterbatasan di photoQualityNotes, dan tetap jujur terhadap keterbatasan visual.',
    'GAYA JAWABAN & BATAS PANJANG WAJIB: singkat, padat, praktis (maksimal 1-2 kalimat per poin, maksimal 3-5 butir per daftar). JANGAN mengulang kalimat, angka, atau spasi, dan tutup objek JSON dengan bersih.',
  ].join('\n');

  const locationInputText =
    payload.locationType !== null
      ? `${LOCATION_LABELS[payload.locationType]} (dipilih pengguna sebagai informasi tambahan — tetap verifikasi terhadap foto)`
      : 'Tidak diisi pengguna — DETEKSI langsung dari foto secara objektif (jangan asumsikan balkon!)';
  const lightInputText =
    payload.lightCondition !== null
      ? LIGHT_LABELS[payload.lightCondition]
      : 'Tidak diisi pengguna — evaluasi secara indikatif dari foto; tandai belum diketahui jika arah/durasi cahaya tidak tampak jelas dan jangan mengklaim satuan lux';
  const powerInputText =
    payload.powerAvailability !== null
      ? POWER_LABELS[payload.powerAvailability]
      : 'Tidak diisi pengguna — tandai sebagai belum diketahui jika stopkontak/instalasi listrik tidak terlihat jelas di foto; jangan mengarang';
  const waterInputText =
    payload.waterAvailability !== null
      ? WATER_LABELS[payload.waterAvailability]
      : 'Tidak diisi pengguna — tandai sebagai belum diketahui jika keran/sumber air tidak terlihat jelas di foto; jangan mengarang';

  const hasManualLength = payload.estimatedLengthM !== null;
  const hasManualWidth = payload.estimatedWidthM !== null;
  const dimText =
    hasManualLength && hasManualWidth
      ? `panjang ${payload.estimatedLengthM} m x lebar ${payload.estimatedWidthM} m (perkiraan luas ${(payload.estimatedLengthM! * payload.estimatedWidthM!).toFixed(2)} m²)`
      : hasManualLength
        ? `panjang ${payload.estimatedLengthM} m, lebar belum diisi (perkirakan rentang lebar dari foto)`
        : hasManualWidth
          ? `panjang belum diisi (perkirakan rentang panjang dari foto), lebar ${payload.estimatedWidthM} m`
          : 'Belum diisi pengguna — perkirakan rentang panjang, lebar, dan (bila tampak) tinggi dari foto secara hati-hati dalam bentuk rentang';
  const heightText =
    payload.estimatedHeightM !== null
      ? `${payload.estimatedHeightM} m (dikonfirmasi pengguna)`
      : 'Tidak diisi (perkirakan rentang tinggi hanya jika plafon/dinding tampak jelas; jika tidak tampak jelas, isi minM: 0 dan maxM: 0 atau lewati field heightRange)';
  const refText =
    payload.dimensionReference !== null
      ? `${payload.dimensionReference.type} (${payload.dimensionReference.label || payload.dimensionReference.type}, ${payload.dimensionReference.knownValueCm} cm)${payload.dimensionReference.note ? ` — ${payload.dimensionReference.note}` : ''}`
      : 'Tidak ada referensi skala (estimasi dari foto tunggal WAJIB berstatus perkiraan_kasar dan bukan ukuran final instalasi)';
  const plantsText =
    payload.desiredPlants.length > 0
      ? payload.desiredPlants.join(', ')
      : `Bebas rekomendasi AI khusus dari 7 komoditas Solanaceae (${ALLOWED_SOLANACEAE_PLANTS.join(', ')})`;

  const userPromptLines = [
    'Informasi tambahan opsional dari pengguna (boleh kosong — utamakan analisis langsung dari foto):',
    `- Jenis lokasi: ${locationInputText}`,
    `- Dimensi area: ${dimText}`,
    `- Tinggi ruang: ${heightText}`,
    `- Referensi skala opsional: ${refText}`,
    `- Kondisi pencahayaan: ${lightInputText}`,
    `- Ketersediaan listrik: ${powerInputText}`,
    `- Sumber air: ${waterInputText}`,
    `- Preferensi tanaman Solanaceae: ${plantsText}`,
    `Langkah Anda: (1) Deteksi jenis lokasi secara objektif dari foto pada field detectedLocationType, (2) Perkirakan rentang dimensi secara jujur pada dimensionEstimation, (3) Susun rekomendasi sistem kebun & keselamatan kontekstual sesuai jenis lokasi terdeteksi, HANYA untuk 7 komoditas Solanaceae (${ALLOWED_SOLANACEAE_PLANTS.join(', ')}).`,
  ];

  if (!options.useStrictSchema) {
    userPromptLines.push(
      'Kembalikan TEPAT 1 objek JSON valid (tanpa markdown/teks tambahan) dengan key: ' +
        'isPhotoSufficient (bool), photoQualityNotes (string[]), detectedLocationType, detectedLocationConfidence, isLocationUncertain (bool), detectedLocationReason, ' +
        'locationSummary, locationPotentials (string[]), locationConstraints (string[]), ' +
        'dimensionEstimation ({lengthRange:{minM,maxM}, widthRange:{minM,maxM}, heightRange?:{minM,maxM}, confidence, limitationReasons, assumptions:[{statement,impactNote}]}), ' +
        'recommendedSystem ({name, category, suitabilityReason, difficultyLevel, spaceUsageNote}), ' +
        'alternativeSystems ([{name,reason,tradeOff}]), suitablePlants ([{name,reason,careNote}]), ' +
        'rackAndContainerNeeds ({summary,items}), growLightNeeds ({isRequired,summary,specifications,placementNote}), ' +
        'electricalNeeds ({isElectricityRequired,summary,requirements,safetyNotes}), waterAndPumpNeeds ({isPumpRequired,irrigationType,summary,items}), ' +
        'supportingEquipment (string[]), safetyNotes (string[]), installationSteps (string[]), assumptions (string[]).',
    );
  }

  const userPrompt = userPromptLines.join('\n');

  const rangeSchema = {
    type: 'OBJECT',
    properties: {
      minM: { type: 'NUMBER' },
      maxM: { type: 'NUMBER' },
    },
    required: ['minM', 'maxM'],
  };

  // Skema dibuat ringkas tanpa `nullable: true` maupun enum bertingkat serta
  // dibatasi `maxItems` agar Gemini API tidak melakukan loop array/token.
  const responseSchema: Record<string, unknown> = {
    type: 'OBJECT',
    properties: {
      isPhotoSufficient: { type: 'BOOLEAN' },
      photoQualityNotes: {
        type: 'ARRAY',
        maxItems: 4,
        items: { type: 'STRING' },
      },
      detectedLocationType: {
        type: 'STRING',
        description: `Salah satu dari: ${ALLOWED_DETECTED_LOCATIONS.join(', ')}.`,
      },
      detectedLocationConfidence: {
        type: 'STRING',
        enum: ['rendah', 'sedang', 'tinggi'],
      },
      isLocationUncertain: { type: 'BOOLEAN' },
      detectedLocationReason: { type: 'STRING' },
      locationSummary: { type: 'STRING' },
      locationPotentials: {
        type: 'ARRAY',
        maxItems: 4,
        items: { type: 'STRING' },
      },
      locationConstraints: {
        type: 'ARRAY',
        maxItems: 4,
        items: { type: 'STRING' },
      },
      dimensionEstimation: {
        type: 'OBJECT',
        properties: {
          lengthRange: rangeSchema,
          widthRange: rangeSchema,
          heightRange: rangeSchema,
          confidence: {
            type: 'STRING',
            description: 'Salah satu dari: perkiraan_kasar, rendah, sedang, tinggi.',
          },
          limitationReasons: {
            type: 'ARRAY',
            maxItems: 4,
            items: { type: 'STRING' },
          },
          assumptions: {
            type: 'ARRAY',
            maxItems: 3,
            items: {
              type: 'OBJECT',
              properties: {
                statement: { type: 'STRING' },
                impactNote: { type: 'STRING' },
              },
            },
          },
        },
        required: ['lengthRange', 'widthRange', 'confidence'],
      },
      recommendedSystem: {
        type: 'OBJECT',
        properties: {
          name: { type: 'STRING' },
          category: {
            type: 'STRING',
            description:
              'Salah satu dari: rak_pot, hidroponik_vertikal, nft, wick_system, bedengan, kombinasi.',
          },
          suitabilityReason: { type: 'STRING' },
          difficultyLevel: {
            type: 'STRING',
            description: 'Salah satu dari: pemula, menengah, lanjut.',
          },
          spaceUsageNote: { type: 'STRING' },
        },
        required: ['name', 'category', 'suitabilityReason'],
      },
      alternativeSystems: {
        type: 'ARRAY',
        maxItems: 2,
        items: {
          type: 'OBJECT',
          properties: {
            name: { type: 'STRING' },
            reason: { type: 'STRING' },
            tradeOff: { type: 'STRING' },
          },
        },
      },
      suitablePlants: {
        type: 'ARRAY',
        maxItems: 5,
        items: {
          type: 'OBJECT',
          properties: {
            name: {
              type: 'STRING',
              description: `Hanya pilih dari: ${ALLOWED_SOLANACEAE_PLANTS.join(', ')}.`,
            },
            reason: { type: 'STRING' },
            careNote: { type: 'STRING' },
          },
        },
      },
      rackAndContainerNeeds: {
        type: 'OBJECT',
        properties: {
          summary: { type: 'STRING' },
          items: { type: 'ARRAY', maxItems: 5, items: { type: 'STRING' } },
        },
      },
      growLightNeeds: {
        type: 'OBJECT',
        properties: {
          isRequired: { type: 'BOOLEAN' },
          summary: { type: 'STRING' },
          specifications: { type: 'ARRAY', maxItems: 4, items: { type: 'STRING' } },
          placementNote: { type: 'STRING' },
        },
      },
      electricalNeeds: {
        type: 'OBJECT',
        properties: {
          isElectricityRequired: { type: 'BOOLEAN' },
          summary: { type: 'STRING' },
          requirements: { type: 'ARRAY', maxItems: 4, items: { type: 'STRING' } },
          safetyNotes: { type: 'ARRAY', maxItems: 4, items: { type: 'STRING' } },
        },
      },
      waterAndPumpNeeds: {
        type: 'OBJECT',
        properties: {
          isPumpRequired: { type: 'BOOLEAN' },
          irrigationType: { type: 'STRING' },
          summary: { type: 'STRING' },
          items: { type: 'ARRAY', maxItems: 4, items: { type: 'STRING' } },
        },
      },
      supportingEquipment: {
        type: 'ARRAY',
        maxItems: 5,
        items: { type: 'STRING' },
      },
      safetyNotes: {
        type: 'ARRAY',
        maxItems: 5,
        items: { type: 'STRING' },
      },
      installationSteps: {
        type: 'ARRAY',
        maxItems: 6,
        items: { type: 'STRING' },
      },
      assumptions: {
        type: 'ARRAY',
        maxItems: 4,
        items: { type: 'STRING' },
      },
    },
    required: [
      'isPhotoSufficient',
      'detectedLocationType',
      'detectedLocationConfidence',
      'isLocationUncertain',
      'detectedLocationReason',
      'locationSummary',
      'dimensionEstimation',
      'recommendedSystem',
      'suitablePlants',
      'rackAndContainerNeeds',
      'growLightNeeds',
      'electricalNeeds',
      'waterAndPumpNeeds',
      'safetyNotes',
      'installationSteps',
    ],
  };

  const generationConfig: Record<string, unknown> = {
    temperature: 0.25,
    maxOutputTokens: 16384,
    responseMimeType: 'application/json',
  };

  if (options.useStrictSchema) {
    generationConfig.responseSchema = responseSchema;
  }

  if (supportsThinkingLevel(model)) {
    generationConfig.thinkingConfig = {
      thinkingLevel: options.thinkingLevel,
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

function extractModelJsonResult(envelope: unknown): {
  combinedText: string;
  finishReason: string | null;
  usage?: GeminiUsageMetadata;
} {
  if (!isPlainObject(envelope)) {
    throw new GardenHttpError(502, 'Struktur respons Gemini Vision tidak valid.', {
      retryableWithFallback: true,
      preferRelaxedFallback: true,
    });
  }

  const typed = envelope as GeminiGenerateContentResponse;
  if (typed.promptFeedback?.blockReason) {
    throw new GardenHttpError(
      502,
      'Permintaan analisis ditolak oleh filter keamanan layanan AI.',
    );
  }

  const candidate = typed.candidates?.[0];
  if (!candidate) {
    throw new GardenHttpError(
      502,
      'Layanan Gemini Vision tidak mengembalikan kandidat hasil analisis.',
      { retryableWithFallback: true, preferRelaxedFallback: true },
    );
  }

  if (candidate.finishReason === 'SAFETY') {
    throw new GardenHttpError(
      502,
      'Hasil analisis diblokir oleh kebijakan keamanan layanan AI.',
    );
  }

  const parts = candidate.content?.parts ?? [];
  const combinedText = parts
    .map((part) => (typeof part.text === 'string' ? part.text : ''))
    .join('')
    .trim();

  const finishReason =
    typeof candidate.finishReason === 'string' ? candidate.finishReason : null;

  if (combinedText.length === 0 && finishReason !== 'MAX_TOKENS') {
    throw new GardenHttpError(
      502,
      'Layanan Gemini Vision tidak menghasilkan teks hasil analisis.',
      { retryableWithFallback: true, preferRelaxedFallback: true },
    );
  }

  return {
    combinedText,
    finishReason,
    usage: typed.usageMetadata,
  };
}

function parseModelJsonText(rawText: string): Record<string, unknown> {
  const trimmed = rawText.trim();
  const match = /^```(?:json)?\s*([\s\S]*?)\s*```$/i.exec(trimmed);
  const cleaned = match ? match[1].trim() : trimmed;

  let decoded: unknown;
  try {
    decoded = JSON.parse(cleaned);
  } catch {
    throw new GardenHttpError(502, 'Keluaran model AI bukan JSON yang valid.', {
      retryableWithFallback: true,
      preferRelaxedFallback: true,
    });
  }

  if (!isPlainObject(decoded)) {
    throw new GardenHttpError(
      502,
      'Struktur keluaran model AI harus berupa objek JSON.',
      { retryableWithFallback: true, preferRelaxedFallback: true },
    );
  }

  return decoded;
}

function validateAndNormalizeGardenResult(
  raw: Record<string, unknown>,
  payload: GardenAnalyzeRequestBody,
): GardenAnalysisResultPayload {
  const isPhotoSufficient = raw.isPhotoSufficient !== false;
  const photoQualityNotes = sanitizeStringArray(raw.photoQualityNotes);

  const rawDetectedLoc =
    typeof raw.detectedLocationType === 'string'
      ? raw.detectedLocationType.trim().toLowerCase()
      : '';
  let detectedLocationType: DetectedGardenLocationType =
    ALLOWED_DETECTED_LOCATION_SET.has(
      rawDetectedLoc as DetectedGardenLocationType,
    )
      ? (rawDetectedLoc as DetectedGardenLocationType)
      : 'belum_dapat_dipastikan';

  const rawLocConf =
    typeof raw.detectedLocationConfidence === 'string'
      ? raw.detectedLocationConfidence.trim().toLowerCase()
      : '';
  let detectedLocationConfidence: LocationConfidence =
    ALLOWED_LOCATION_CONFIDENCES.has(rawLocConf as LocationConfidence)
      ? (rawLocConf as LocationConfidence)
      : 'rendah';

  let isLocationUncertain =
    raw.isLocationUncertain === true ||
    detectedLocationType === 'belum_dapat_dipastikan' ||
    !isPhotoSufficient;

  if (!isPhotoSufficient && detectedLocationConfidence === 'tinggi') {
    detectedLocationConfidence = 'rendah';
  }
  if (isLocationUncertain) {
    detectedLocationConfidence = 'rendah';
    if (detectedLocationType !== 'belum_dapat_dipastikan' && !isPhotoSufficient) {
      detectedLocationType = 'belum_dapat_dipastikan';
    }
  }

  const rawLocReason = optionalString(raw.detectedLocationReason);
  const detectedLocationReason =
    rawLocReason.length > 0
      ? rawLocReason
      : isLocationUncertain
        ? 'Jenis lokasi belum dapat dipastikan secara yakin dari foto ini.'
        : `Terdeteksi sebagai ${detectedLocationType} berdasarkan elemen visual pada foto.`;

  const locationSummary = requireNonEmptyString(
    raw.locationSummary,
    'locationSummary',
  );

  const locationPotentials = sanitizeStringArray(raw.locationPotentials);
  const locationConstraints = sanitizeStringArray(raw.locationConstraints);

  if (!isPlainObject(raw.recommendedSystem)) {
    throw new GardenHttpError(
      502,
      'Hasil AI tidak menyertakan recommendedSystem yang valid.',
      { retryableWithFallback: true, preferRelaxedFallback: true },
    );
  }
  const recSys = raw.recommendedSystem;
  const recommendedCategory = normalizeCategory(recSys.category);
  const recommendedName = requireNonEmptyString(
    recSys.name,
    'recommendedSystem.name',
  );
  const rawSuitabilityReason = optionalString(recSys.suitabilityReason);
  const recommendedSystem = {
    name: recommendedName,
    category: recommendedCategory,
    suitabilityReason:
      rawSuitabilityReason.length > 0
        ? rawSuitabilityReason
        : `Sistem ${recommendedName} dipilih sesuai kondisi ruang dan pencahayaan pada foto lokasi.`,
    difficultyLevel: normalizeDifficulty(recSys.difficultyLevel),
    spaceUsageNote: optionalString(recSys.spaceUsageNote),
  };

  const alternativeSystems = Array.isArray(raw.alternativeSystems)
    ? raw.alternativeSystems
        .filter(isPlainObject)
        .map((item) => ({
          name: optionalString(item.name),
          reason: optionalString(item.reason),
          tradeOff: optionalString(item.tradeOff),
        }))
        .filter((item) => item.name.length > 0)
    : [];

  const seenPlants = new Set<AllowedSolanaceaePlant>();
  const removedNonSolanaceae: string[] = [];
  const suitablePlants: Array<{
    name: string;
    reason: string;
    careNote: string;
  }> = [];

  if (Array.isArray(raw.suitablePlants)) {
    for (const item of raw.suitablePlants) {
      if (!isPlainObject(item)) continue;
      const rawName = optionalString(item.name);
      if (rawName.length === 0) continue;
      const canonical = normalizeAllowedSolanaceaePlant(rawName);
      if (canonical === null) {
        removedNonSolanaceae.push(rawName);
        continue;
      }
      if (!seenPlants.has(canonical)) {
        seenPlants.add(canonical);
        suitablePlants.push({
          name: canonical,
          reason: optionalString(item.reason),
          careNote: optionalString(item.careNote),
        });
      }
    }
  }

  const rawRack = isPlainObject(raw.rackAndContainerNeeds)
    ? raw.rackAndContainerNeeds
    : {};
  const rackItems = sanitizeStringArray(rawRack.items);
  const rackSummary = optionalString(rawRack.summary);
  const rackAndContainerNeeds = {
    summary:
      rackSummary.length > 0
        ? rackSummary
        : 'Gunakan rak atau wadah tanam (pot/planter bag) berdrainase baik yang proporsional dengan area tanam.',
    items:
      rackItems.length > 0
        ? rackItems
        : ['Planter bag atau pot berdrainase', 'Tatakan penampung air'],
  };

  const rawGrowLight = isPlainObject(raw.growLightNeeds)
    ? raw.growLightNeeds
    : {};
  const inferredIndoorMinimal =
    payload.lightCondition === 'minim' ||
    detectedLocationType === 'indoor' ||
    detectedLocationType === 'kamar' ||
    detectedLocationType === 'ruang_kosong';
  const isGrowLightRequired =
    typeof rawGrowLight.isRequired === 'boolean'
      ? rawGrowLight.isRequired
      : inferredIndoorMinimal;
  const growLightSummary = optionalString(rawGrowLight.summary);
  const growLightNeeds = {
    isRequired: isGrowLightRequired,
    summary:
      growLightSummary.length > 0
        ? growLightSummary
        : isGrowLightRequired
          ? 'Diperlukan lampu grow light full-spectrum karena cahaya matahari langsung pada lokasi terbatas.'
          : 'Pencahayaan alami dinilai mencukupi atau grow light hanya bersifat opsional.',
    specifications: sanitizeStringArray(rawGrowLight.specifications),
    placementNote: optionalString(rawGrowLight.placementNote),
  };

  const rawElectrical = isPlainObject(raw.electricalNeeds)
    ? raw.electricalNeeds
    : {};
  const electricalSafetyNotes = sanitizeStringArray(rawElectrical.safetyNotes);
  const isElectricityRequired =
    typeof rawElectrical.isElectricityRequired === 'boolean'
      ? rawElectrical.isElectricityRequired
      : isGrowLightRequired;
  if (
    isElectricityRequired &&
    !electricalSafetyNotes.some((note) => /rcd|elcb/i.test(note))
  ) {
    electricalSafetyNotes.push(ELECTRICAL_WATER_SAFETY_FALLBACK);
  }
  const electricalSummary = optionalString(rawElectrical.summary);
  const electricalNeeds = {
    isElectricityRequired,
    summary:
      electricalSummary.length > 0
        ? electricalSummary
        : isElectricityRequired
          ? 'Memerlukan titik listrik aman dengan proteksi RCD/ELCB untuk perangkat pendukung.'
          : 'Tidak memerlukan instalasi listrik khusus untuk sistem penyiraman manual.',
    requirements: sanitizeStringArray(rawElectrical.requirements),
    safetyNotes: electricalSafetyNotes,
  };

  const rawWater = isPlainObject(raw.waterAndPumpNeeds)
    ? raw.waterAndPumpNeeds
    : {};
  const isPumpRequired = rawWater.isPumpRequired === true;
  const waterSummary = optionalString(rawWater.summary);
  const waterAndPumpNeeds = {
    isPumpRequired,
    irrigationType:
      optionalString(rawWater.irrigationType) ||
      (isPumpRequired ? 'Sirkulasi Pompa' : 'Manual'),
    summary:
      waterSummary.length > 0
        ? waterSummary
        : isPumpRequired
          ? 'Sistem menggunakan pompa sirkulasi dan reservoir tertutup.'
          : 'Penyiraman dilakukan secara manual dengan pengawasan kelembapan media dan drainase.',
    items: sanitizeStringArray(rawWater.items),
  };

  const supportingEquipment = sanitizeStringArray(raw.supportingEquipment);
  let safetyNotes = sanitizeStringArray(raw.safetyNotes);
  const installationSteps = sanitizeStringArray(raw.installationSteps);
  const assumptions = sanitizeStringArray(raw.assumptions);

  if (removedNonSolanaceae.length > 0) {
    assumptions.push(
      `Validasi ruang lingkup SOLATERRA mengeluarkan ${removedNonSolanaceae.length} usulan tanaman di luar famili Solanaceae target sehingga rekomendasi tetap dibatasi pada 7 komoditas Solanaceae.`,
    );
  }
  if (suitablePlants.length === 0) {
    locationConstraints.push(
      'Kondisi lokasi saat ini belum ideal secara langsung untuk 7 komoditas Solanaceae target tanpa penyesuaian (seperti penambahan pencahayaan/grow light memadai, sirkulasi udara, atau wadah bervolume cukup).',
    );
  }

  // Peringatan keselamatan harus kontekstual terhadap jenis lokasi terdeteksi.
  const isElevatedStructure =
    detectedLocationType === 'rooftop' ||
    detectedLocationType === 'balkon' ||
    (detectedLocationType === 'belum_dapat_dipastikan' &&
      (payload.locationType === 'rooftop' || payload.locationType === 'balkon'));

  const isIndoorOrGround =
    detectedLocationType === 'indoor' ||
    detectedLocationType === 'kamar' ||
    detectedLocationType === 'ruang_kosong' ||
    detectedLocationType === 'halaman' ||
    detectedLocationType === 'area_terbuka_lainnya';

  if (isIndoorOrGround) {
    // Jangan menampilkan peringatan kapasitas struktur balkon/rooftop untuk ruangan indoor/halaman.
    safetyNotes = safetyNotes.filter(
      (n) => !/(balkon|rooftop)/i.test(n) || !/(beban|struktur)/i.test(n),
    );
  } else if (
    isElevatedStructure &&
    !safetyNotes.some((n) => /beban|struktur/i.test(n))
  ) {
    safetyNotes.unshift(STRUCTURAL_LOAD_WARNING);
  }

  if (
    (isElectricityRequired ||
      growLightNeeds.isRequired ||
      waterAndPumpNeeds.isPumpRequired) &&
    !safetyNotes.some((n) => /rcd|elcb|listrik/i.test(n))
  ) {
    safetyNotes.push(ELECTRICAL_WATER_SAFETY_FALLBACK);
  }

  if (safetyNotes.length === 0) {
    safetyNotes.push(
      isIndoorOrGround
        ? 'Gunakan tatakan drainase kedap air agar lantai ruangan tetap kering dan tidak licin, serta jaga sirkulasi udara ruangan.'
        : ELECTRICAL_WATER_SAFETY_FALLBACK,
    );
  }

  const dimensionEstimation = normalizeDimensionEstimation(
    raw.dimensionEstimation,
    payload,
  );

  const rawGeneralDisclaimer = optionalString(raw.generalDisclaimer);

  return {
    isPhotoSufficient,
    photoQualityNotes:
      !isPhotoSufficient && photoQualityNotes.length === 0
        ? [
            'Foto lokasi kurang jelas atau belum menampilkan ruang secara menyeluruh. Ambil ulang foto dengan pencahayaan cukup dan sudut lebih lebar.',
          ]
        : photoQualityNotes,
    detectedLocationType,
    detectedLocationConfidence,
    isLocationUncertain,
    detectedLocationReason,
    locationSummary,
    locationPotentials,
    locationConstraints,
    dimensionEstimation,
    recommendedSystem,
    alternativeSystems,
    suitablePlants,
    rackAndContainerNeeds,
    growLightNeeds,
    electricalNeeds,
    waterAndPumpNeeds,
    supportingEquipment,
    safetyNotes,
    installationSteps,
    assumptions,
    // Wajib selalu konsisten agar tidak pernah hilang atau mengklaim ukuran presisi.
    dimensionDisclaimer: MANDATORY_DIMENSION_DISCLAIMER,
    generalDisclaimer:
      rawGeneralDisclaimer.length > 0
        ? rawGeneralDisclaimer
        : DEFAULT_GENERAL_DISCLAIMER,
  };
}

function normalizeRange(
  raw: unknown,
  confirmedM: number | null,
): EstimatedDimensionRangePayload {
  let minM: number | null = null;
  let maxM: number | null = null;
  if (isPlainObject(raw)) {
    const rMin = typeof raw.minM === 'number' && Number.isFinite(raw.minM) && raw.minM > 0 ? raw.minM : null;
    const rMax = typeof raw.maxM === 'number' && Number.isFinite(raw.maxM) && raw.maxM > 0 ? raw.maxM : null;
    if (rMin !== null && rMax !== null) {
      minM = Math.round(Math.min(rMin, rMax) * 100) / 100;
      maxM = Math.round(Math.max(rMin, rMax) * 100) / 100;
    } else if (rMin !== null) {
      minM = Math.round(rMin * 100) / 100;
      maxM = minM;
    } else if (rMax !== null) {
      minM = Math.round(rMax * 100) / 100;
      maxM = minM;
    }
  }
  if (confirmedM !== null && (minM === null || maxM === null)) {
    minM = confirmedM;
    maxM = confirmedM;
  }
  return {
    minM,
    maxM,
    userConfirmedM: confirmedM,
    unit: 'm',
  };
}

function normalizeDimensionEstimation(
  raw: unknown,
  payload: GardenAnalyzeRequestBody,
): GardenDimensionEstimationPayload {
  const obj = isPlainObject(raw) ? raw : {};
  const lengthRange = normalizeRange(obj.lengthRange, payload.estimatedLengthM);
  const widthRange = normalizeRange(obj.widthRange, payload.estimatedWidthM);
  const rawHeight =
    obj.heightRange !== undefined && obj.heightRange !== null
      ? normalizeRange(obj.heightRange, payload.estimatedHeightM)
      : payload.estimatedHeightM !== null
        ? normalizeRange(null, payload.estimatedHeightM)
        : null;
  const heightRange =
    rawHeight !== null &&
    (rawHeight.minM !== null ||
      rawHeight.maxM !== null ||
      rawHeight.userConfirmedM !== null)
      ? rawHeight
      : null;

  const userProvidedBoth =
    payload.estimatedLengthM !== null && payload.estimatedWidthM !== null;
  const hasScaleRef = payload.dimensionReference !== null;

  const rawConfidence =
    typeof obj.confidence === 'string'
      ? obj.confidence.trim().toLowerCase()
      : '';
  const allowedConfidence = new Set<DimensionConfidence>([
    'perkiraan_kasar',
    'rendah',
    'sedang',
    'tinggi',
  ]);
  const modelConfidence: DimensionConfidence = allowedConfidence.has(
    rawConfidence as DimensionConfidence,
  )
    ? (rawConfidence as DimensionConfidence)
    : 'perkiraan_kasar';

  // Aturan wajib: tanpa referensi skala & tanpa ukuran manual lengkap ->
  // WAJIB perkiraan_kasar dan TIDAK BOLEH dipakai sebagai ukuran final instalasi.
  const confidence: DimensionConfidence = userProvidedBoth
    ? 'tinggi'
    : !hasScaleRef
      ? 'perkiraan_kasar'
      : modelConfidence === 'tinggi'
        ? 'sedang'
        : modelConfidence;

  const isRoughEstimateOnly = !userProvidedBoth && !hasScaleRef;
  const isSuitableForFinalInstallation = userProvidedBoth;

  const limitationReasons = sanitizeStringArray(obj.limitationReasons);
  if (isRoughEstimateOnly) {
    limitationReasons.unshift(
      'Foto tunggal tanpa referensi skala terkalibrasi hanya menghasilkan perkiraan kasar dan tidak boleh digunakan sebagai ukuran final instalasi.',
    );
  } else if (!userProvidedBoth && hasScaleRef) {
    limitationReasons.unshift(
      'Estimasi dibantu referensi skala visual sehingga masih terpengaruh sudut kamera dan distorsi lensa; tetap ukur ulang dengan meteran.',
    );
  }

  const assumptions = Array.isArray(obj.assumptions)
    ? obj.assumptions
        .filter(isPlainObject)
        .map((item) => ({
          statement: optionalString(item.statement),
          impactNote: optionalString(item.impactNote),
        }))
        .filter((item) => item.statement.length > 0)
    : [];

  return {
    lengthRange,
    widthRange,
    heightRange,
    confidence,
    isRoughEstimateOnly,
    isSuitableForFinalInstallation,
    referenceUsed: payload.dimensionReference,
    limitationReasons,
    assumptions,
  };
}

function normalizeCategory(raw: unknown): string {
  const allowed = new Set([
    'rak_pot',
    'hidroponik_vertikal',
    'nft',
    'wick_system',
    'bedengan',
    'kombinasi',
  ]);
  const normalized = typeof raw === 'string' ? raw.trim().toLowerCase() : '';
  return allowed.has(normalized) ? normalized : 'kombinasi';
}

function normalizeDifficulty(raw: unknown): string {
  const allowed = new Set(['pemula', 'menengah', 'lanjut']);
  const normalized = typeof raw === 'string' ? raw.trim().toLowerCase() : '';
  return allowed.has(normalized) ? normalized : 'pemula';
}

function requireNonEmptyString(value: unknown, fieldName: string): string {
  const trimmed = typeof value === 'string' ? value.trim() : '';
  if (trimmed.length === 0) {
    throw new GardenHttpError(
      502,
      `Hasil AI tidak menyertakan ${fieldName} yang valid.`,
      { retryableWithFallback: true, preferRelaxedFallback: true },
    );
  }
  return trimmed;
}

function optionalString(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

function sanitizeStringArray(value: unknown, maxItems = 6): string[] {
  if (!Array.isArray(value)) return [];
  return value
    .filter((item): item is string => typeof item === 'string')
    .map((item) => item.trim())
    .filter((item) => item.length > 0)
    .slice(0, maxItems);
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
  abortSignal: AbortSignal,
  isTimedOut: () => boolean,
  clientSignal: AbortSignal,
): Promise<string> {
  if (clientSignal.aborted) {
    void cancelBodySafely(response);
    throw new GardenHttpError(499, 'Permintaan analisis dibatalkan oleh klien.');
  }
  if (isTimedOut() || abortSignal.aborted) {
    void cancelBodySafely(response);
    throw new GardenHttpError(
      504,
      'Waktu tunggu membaca respons Gemini Vision habis.',
    );
  }

  let detachAbortListener = () => {};
  const abortRacePromise = new Promise<never>((_, reject) => {
    const onAbort = () => {
      void cancelBodySafely(response);
      if (clientSignal.aborted) {
        reject(
          new GardenHttpError(
            499,
            'Permintaan analisis dibatalkan oleh klien.',
          ),
        );
        return;
      }
      reject(
        new GardenHttpError(
          504,
          'Waktu tunggu membaca respons Gemini Vision habis.',
        ),
      );
    };
    abortSignal.addEventListener('abort', onAbort, { once: true });
    detachAbortListener = () => abortSignal.removeEventListener('abort', onAbort);
  });

  try {
    return await Promise.race([response.text(), abortRacePromise]);
  } catch (error) {
    if (error instanceof GardenHttpError) {
      throw error;
    }
    if (clientSignal.aborted) {
      throw new GardenHttpError(
        499,
        'Permintaan analisis dibatalkan oleh klien.',
      );
    }
    if (
      isTimedOut() ||
      (error instanceof Error && error.name === 'AbortError')
    ) {
      throw new GardenHttpError(
        504,
        'Waktu tunggu membaca respons Gemini Vision habis.',
      );
    }
    throw new GardenHttpError(
      502,
      'Gagal membaca respons dari layanan Gemini Vision.',
    );
  } finally {
    detachAbortListener();
  }
}

async function readGeminiErrorInfo(
  response: Response,
  apiKey: string,
  abortSignal: AbortSignal,
  isTimedOut: () => boolean,
  clientSignal: AbortSignal,
): Promise<GeminiErrorInfo> {
  let rawText = '';
  try {
    rawText = (
      await readResponseTextSafe(response, abortSignal, isTimedOut, clientSignal)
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

function mapGeminiHttpError(
  httpStatus: number,
  info: GeminiErrorInfo,
): GardenHttpError {
  const details = {
    upstreamCode: info.code ?? httpStatus,
    upstreamStatus: info.status,
  };

  if (httpStatus === 404) {
    return new GardenHttpError(
      404,
      info.message
        ? `Model Gemini Vision tidak ditemukan (404): ${info.message}`
        : 'Model Gemini Vision tidak tersedia pada endpoint saat ini.',
      { ...details, retryableWithFallback: true },
    );
  }

  if (httpStatus === 400) {
    const msgLower = (info.message ?? '').toLowerCase();
    const isSchemaOrConfigCompatibilityError =
      msgLower.includes('schema') ||
      msgLower.includes('maxitems') ||
      msgLower.includes('thinking') ||
      msgLower.includes('states');
    return new GardenHttpError(
      400,
      info.message
        ? `Permintaan tidak valid untuk layanan Gemini Vision: ${info.message}`
        : 'Permintaan tidak valid untuk layanan Gemini Vision.',
      {
        ...details,
        retryableWithFallback: isSchemaOrConfigCompatibilityError,
        preferRelaxedFallback: isSchemaOrConfigCompatibilityError,
      },
    );
  }

  if (httpStatus === 401 || httpStatus === 403) {
    return new GardenHttpError(
      httpStatus,
      'Akses ke layanan Gemini Vision ditolak. Periksa konfigurasi API key di server.',
      details,
    );
  }

  if (httpStatus === 429) {
    return new GardenHttpError(
      429,
      'Batas permintaan Gemini API sementara tercapai. Silakan coba lagi nanti.',
      { ...details, retryableWithFallback: true },
    );
  }

  if (httpStatus === 503) {
    return new GardenHttpError(
      503,
      info.message
        ? `Layanan Gemini Vision sedang sibuk (503): ${info.message}`
        : 'Layanan Gemini Vision sedang mengalami beban tinggi (503). Silakan coba lagi sebentar.',
      { ...details, retryableWithFallback: true },
    );
  }

  if (httpStatus === 504) {
    return new GardenHttpError(
      504,
      'Layanan Gemini Vision melewati batas waktu proses (504). Silakan coba lagi.',
      { ...details, retryableWithFallback: true },
    );
  }

  return new GardenHttpError(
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
