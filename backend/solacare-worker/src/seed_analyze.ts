import { fetchGeminiWithNetworkRetry, sanitizeApiKey } from './gemini_fetch';

export interface SeedWorkerEnv {
  GEMINI_API_KEY?: string;
  GEMINI_MODEL?: string;
  GEMINI_FALLBACK_MODEL?: string;
}

export type SeedSampleType = 'benih_kering' | 'bibit_semai' | 'tidak_pasti';
export type SeedConfidenceLevel = 'tinggi' | 'sedang' | 'rendah';
export type SeedQualityCategory =
  | 'Kondisi Visual Baik'
  | 'Perlu Pemeriksaan Lebih Lanjut'
  | 'Kondisi Visual Kurang Baik'
  | 'Identifikasi Belum Pasti';
export type SeedVisualGrade =
  | 'Kondisi Visual Baik'
  | 'Perlu Pemeriksaan Lebih Lanjut'
  | 'Kondisi Visual Kurang Baik'
  | 'Identifikasi Belum Pasti';

interface SeedAnalyzeRequestBody {
  plantType?: string;
  sampleType?: SeedSampleType;
  mimeType: string;
  imageBase64: string;
}

export interface SeedAnalysisResultPayload {
  isPhotoSufficient: boolean;
  identifiedPlant: string;
  plantType: string;
  isPlantUncertain: boolean;
  detectedSampleType: SeedSampleType;
  sampleType: SeedSampleType;
  visualConditionSummary: string;
  qualityCategory: SeedQualityCategory;
  visualGrade: SeedVisualGrade;
  confidenceLevel: SeedConfidenceLevel;
  visualObservations: string[];
  visibleIssues: string[];
  recommendations: string[];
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

const ALLOWED_PLANTS = new Map<string, string>([
  ['cabai merah besar', 'Cabai Merah Besar'],
  ['cabai rawit', 'Cabai Rawit'],
  ['tomat determinate', 'Tomat Determinate'],
  ['tomat indeterminate', 'Tomat Indeterminate'],
  ['terong ungu', 'Terong Ungu'],
  ['kentang konsumsi', 'Kentang Konsumsi'],
  ['paprika', 'Paprika'],
  ['cabai', 'Cabai'],
  ['tomat', 'Tomat'],
  ['terong', 'Terong'],
  ['kentang', 'Kentang'],
]);

const ALLOWED_MIME_TYPES = new Set<string>([
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
]);

const ALLOWED_GRADES = new Map<string, SeedQualityCategory>([
  ['kondisi visual baik', 'Kondisi Visual Baik'],
  ['baik', 'Kondisi Visual Baik'],
  ['perlu pemeriksaan lebih lanjut', 'Perlu Pemeriksaan Lebih Lanjut'],
  ['cukup', 'Perlu Pemeriksaan Lebih Lanjut'],
  ['kondisi visual kurang baik', 'Kondisi Visual Kurang Baik'],
  ['kurang', 'Kondisi Visual Kurang Baik'],
  ['identifikasi belum pasti', 'Identifikasi Belum Pasti'],
  ['foto tidak memadai', 'Identifikasi Belum Pasti'],
]);

const UNCERTAIN_PLANT_LABEL = 'Jenis tanaman belum dapat dipastikan';

export const MAX_SEED_IMAGE_BYTES = 4 * 1024 * 1024;
const MAX_BASE64_CHARS = Math.ceil((MAX_SEED_IMAGE_BYTES * 4) / 3) + 4;
const MAX_REQUEST_BYTES = 6 * 1024 * 1024;

const TOTAL_TIMEOUT_MS = 35_000;
const PRIMARY_WITH_FALLBACK_TIMEOUT_MS = 15_000;
const MIN_FALLBACK_REMAINING_MS = 3_000;

const DEFAULT_DISCLAIMER =
  'Analisis melalui foto hanya menilai karakteristik fisik visual dan tidak dapat memastikan daya kecambah maupun viabilitas benih secara pasti.';

const CORS_HEADERS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Accept',
};

class SeedHttpError extends Error {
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

export async function handleSeedAnalyze(
  request: Request,
  env: SeedWorkerEnv,
  primaryModel: string,
  fallbackModel: string | null,
): Promise<Response> {
  const apiKey = sanitizeApiKey(env.GEMINI_API_KEY);
  if (apiKey.length === 0) {
    console.error('SOLASEED Worker error: GEMINI_API_KEY secret belum diatur.');
    return jsonError(500, 'Konfigurasi server AI belum lengkap.');
  }

  try {
    const payload = await parseAndValidateSeedRequest(request);
    const analysis = await callGeminiWithFallback(
      apiKey,
      primaryModel,
      fallbackModel,
      payload,
      request.signal,
    );
    return jsonResponse(200, analysis);
  } catch (error) {
    if (error instanceof SeedHttpError) {
      return jsonError(error.status, error.message, {
        upstreamCode: error.upstreamCode,
        upstreamStatus: error.upstreamStatus,
      });
    }
    console.error(
      'SOLASEED Worker unexpected error:',
      sanitizeErrorMessage(summarizeError(error), apiKey),
    );
    return jsonError(500, 'Terjadi kesalahan internal pada layanan SOLASEED.');
  }
}

async function parseAndValidateSeedRequest(
  request: Request,
): Promise<SeedAnalyzeRequestBody> {
  const contentType = request.headers.get('content-type') ?? '';
  if (!contentType.toLowerCase().includes('application/json')) {
    throw new SeedHttpError(415, 'Content-Type harus application/json.');
  }

  const rawText = await readRequestTextWithLimit(request, MAX_REQUEST_BYTES);
  if (rawText.trim().length === 0) {
    throw new SeedHttpError(400, 'Body permintaan JSON tidak boleh kosong.');
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(rawText);
  } catch {
    throw new SeedHttpError(400, 'Format body JSON tidak valid.');
  }

  if (!isPlainObject(parsed)) {
    throw new SeedHttpError(400, 'Body permintaan harus berupa objek JSON.');
  }

  // plantType dan sampleType kini OPSIONAL karena SOLASEED melakukan identifikasi otomatis dari foto.
  const rawPlant =
    typeof parsed.plantType === 'string' ? parsed.plantType.trim() : '';
  const canonicalPlant =
    rawPlant.length > 0 && rawPlant.toLowerCase() !== 'auto'
      ? ALLOWED_PLANTS.get(rawPlant.toLowerCase())
      : undefined;

  const rawSampleType =
    typeof parsed.sampleType === 'string'
      ? parsed.sampleType.trim().toLowerCase()
      : '';
  const optionalSampleType: SeedSampleType | undefined =
    rawSampleType === 'benih_kering' || rawSampleType === 'bibit_semai'
      ? rawSampleType
      : undefined;

  const mimeType =
    typeof parsed.mimeType === 'string'
      ? parsed.mimeType.trim().toLowerCase()
      : '';
  if (!ALLOWED_MIME_TYPES.has(mimeType)) {
    throw new SeedHttpError(
      400,
      'Format mimeType foto tidak didukung (gunakan JPEG, PNG, WEBP, atau HEIC).',
    );
  }

  const rawImage =
    typeof parsed.imageBase64 === 'string' ? parsed.imageBase64 : '';
  const imageBase64 = validateAndCleanBase64(rawImage);

  return {
    plantType: canonicalPlant,
    sampleType: optionalSampleType,
    mimeType,
    imageBase64,
  };
}

function validateAndCleanBase64(rawBase64: string): string {
  const trimmed = rawBase64.trim();
  if (trimmed.length === 0) {
    throw new SeedHttpError(400, 'Data foto Base64 tidak boleh kosong.');
  }
  const withoutPrefix = trimmed.replace(/^data:[^;]+;base64,/i, '');
  const clean = withoutPrefix.replace(/\s+/g, '');

  if (clean.length === 0 || clean.length % 4 !== 0) {
    throw new SeedHttpError(400, 'Format Base64 foto tidak valid.');
  }
  if (!/^[A-Za-z0-9+/]+={0,2}$/.test(clean)) {
    throw new SeedHttpError(400, 'Data Base64 foto mengandung karakter tidak valid.');
  }
  if (clean.length > MAX_BASE64_CHARS) {
    throw new SeedHttpError(
      400,
      'Ukuran foto melebihi batas maksimal 4 MB.',
    );
  }

  const padding = clean.endsWith('==') ? 2 : clean.endsWith('=') ? 1 : 0;
  const decodedBytes = (clean.length * 3) / 4 - padding;
  if (decodedBytes <= 0 || decodedBytes > MAX_SEED_IMAGE_BYTES) {
    throw new SeedHttpError(
      400,
      'Ukuran foto melebihi batas maksimal 4 MB setelah decoding.',
    );
  }

  return clean;
}

function buildSeedPrompt(payload: SeedAnalyzeRequestBody): string {
  const hints: string[] = [];
  if (payload.plantType && payload.plantType.trim().length > 0) {
    hints.push(`- Dugaan jenis tanaman dari pengguna (verifikasi tetap dari foto): ${payload.plantType.trim()}`);
  }
  if (payload.sampleType && payload.sampleType.trim().length > 0) {
    hints.push(`- Dugaan jenis sampel dari pengguna (verifikasi tetap dari foto): ${payload.sampleType.trim()}`);
  }
  const hintBlock = hints.length > 0 ? `\nKonteks opsional pengguna:\n${hints.join('\n')}` : '';

  return [
    'Kamu adalah sistem identifikasi & evaluasi visual otomatis SOLASEED pada aplikasi SOLATERRA.',
    'Tugasmu menganalisis foto benih atau bibit secara OTOMATIS tanpa input manual pengguna:',
    '1. Periksa apakah foto benar-benar memperlihatkan benih kering atau bibit semai secara cukup jelas (tidak buram parah, gelap, terlalu jauh, atau objek lain yang bukan benih/bibit). Jika tidak memadai atau bukan benih/bibit, set "isPhotoSufficient": false, "identifiedPlant": "Jenis tanaman belum dapat dipastikan", "isPlantUncertain": true, "detectedSampleType": "tidak_pasti", "qualityCategory": "Identifikasi Belum Pasti", "confidenceLevel": "rendah".',
    '2. Identifikasi jenis tanaman secara jujur jika bukti visual cukup:',
    '   - Prioritaskan 7 komoditas utama SOLATERRA bila cocok secara visual: Cabai Merah Besar, Cabai Rawit, Tomat Determinate, Tomat Indeterminate, Terong Ungu, Kentang Konsumsi, Paprika (jika varietas tomat tidak bisa dibedakan antara determinate/indeterminate, boleh tulis "Tomat").',
    '   - Jika terdeteksi tanaman lain di luar 7 komoditas utama secara jelas, sebutkan nama tanamannya secara jujur.',
    '   - JANGAN PERNAH memaksakan identifikasi ke salah satu dari 7 komoditas jika bukti visual tidak cukup! Jika jenis benih/bibit tidak bisa dibedakan akurat (misalnya biji kecil yang sangat mirip antar varietas), set "identifiedPlant": "Jenis tanaman belum dapat dipastikan" dan "isPlantUncertain": true, lalu minta foto yang lebih jelas.',
    '3. Kenali jenis sampel secara otomatis:',
    '   - "benih_kering": evaluasi bentuk & keutuhan, keseragaman ukuran, warna visual, kerusakan fisik (pecah/keriput), kebersihan, dan indikasi jamur/kerusakan permukaan.',
    '   - "bibit_semai": evaluasi kondisi batang, kondisi daun, warna daun, kekokohan bibit, gejala kerusakan visual, serta indikasi hama atau penyakit.',
    '   - "tidak_pasti": jika objek tidak jelas sebagai benih kering maupun bibit semai.',
    '4. BATASAN AKURASI WAJIB:',
    '   - DILARANG menyebutkan persentase daya kecambah yang seolah terukur dari foto.',
    '   - DILARANG menyatakan benih pasti hidup atau pasti mati hanya dari penampilan visual.',
    '   - Gunakan Bahasa Indonesia yang jelas, objektif, dan ringkas.',
    '5. Kembalikan HANYA objek JSON valid tanpa markdown dengan struktur persis:',
    '{',
    '  "isPhotoSufficient": boolean,',
    '  "identifiedPlant": "string (nama tanaman atau Jenis tanaman belum dapat dipastikan)",',
    '  "isPlantUncertain": boolean,',
    '  "detectedSampleType": "benih_kering" | "bibit_semai" | "tidak_pasti",',
    '  "visualConditionSummary": "string",',
    '  "qualityCategory": "Kondisi Visual Baik" | "Perlu Pemeriksaan Lebih Lanjut" | "Kondisi Visual Kurang Baik" | "Identifikasi Belum Pasti",',
    '  "confidenceLevel": "tinggi" | "sedang" | "rendah",',
    '  "visualObservations": string[],',
    '  "visibleIssues": string[],',
    '  "recommendations": string[],',
    '  "limitations": string[],',
    '  "disclaimer": string',
    '}',
    ...(hintBlock ? [hintBlock] : []),
  ].join('\n');
}

function buildGeminiRequestBody(payload: SeedAnalyzeRequestBody): Record<string, unknown> {
  return {
    contents: [
      {
        role: 'user',
        parts: [
          { text: buildSeedPrompt(payload) },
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
      responseMimeType: 'application/json',
    },
  };
}

async function callGeminiWithFallback(
  apiKey: string,
  primaryModel: string,
  fallbackModel: string | null,
  payload: SeedAnalyzeRequestBody,
  clientSignal: AbortSignal,
): Promise<SeedAnalysisResultPayload> {
  const totalDeadlineMs = Date.now() + TOTAL_TIMEOUT_MS;
  const primaryDeadlineMs =
    fallbackModel !== null
      ? Math.min(totalDeadlineMs, Date.now() + PRIMARY_WITH_FALLBACK_TIMEOUT_MS)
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
    const isFallbackEligible =
      error instanceof SeedHttpError &&
      (error.status === 404 ||
        error.status === 429 ||
        error.status === 502 ||
        error.status === 503 ||
        error.status === 504);
    const remainingMs = totalDeadlineMs - Date.now();
    const shouldTryFallback =
      isFallbackEligible &&
      fallbackModel !== null &&
      remainingMs >= MIN_FALLBACK_REMAINING_MS;

    if (!shouldTryFallback) {
      throw error;
    }

    console.warn(
      `SOLASEED Gemini ${primaryModel} gagal (HTTP ${error.status}). Fallback ke ${fallbackModel}.`,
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
  payload: SeedAnalyzeRequestBody,
  deadlineMs: number,
  clientSignal: AbortSignal,
): Promise<SeedAnalysisResultPayload> {
  if (clientSignal.aborted) {
    throw new SeedHttpError(499, 'Permintaan analisis benih dibatalkan oleh klien.');
  }

  const remainingMs = deadlineMs - Date.now();
  if (remainingMs <= 0) {
    throw new SeedHttpError(504, 'Waktu tunggu layanan SOLASEED habis.');
  }

  const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
  const controller = new AbortController();
  let timedOut = false;

  const onClientAbort = () => controller.abort();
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
          body: JSON.stringify(buildGeminiRequestBody(payload)),
          signal: controller.signal,
        },
        {
          clientSignal,
          isTimedOut: () => timedOut,
        },
      );
    } catch (error) {
      if (clientSignal.aborted) {
        throw new SeedHttpError(
          499,
          'Permintaan analisis benih dibatalkan oleh klien.',
        );
      }
      if (timedOut || (error instanceof Error && error.name === 'AbortError')) {
        throw new SeedHttpError(
          504,
          'Waktu tunggu ke layanan Gemini Vision habis. Silakan coba lagi.',
        );
      }
      console.error(
        `SOLASEED fetch failed (${model}) [category=network_failure, beforeHttpResponse=true]:`,
        sanitizeErrorMessage(summarizeError(error), apiKey),
      );
      throw new SeedHttpError(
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
      throw mapGeminiHttpError(geminiResponse.status, errorInfo);
    }

    const rawText = (
      await readResponseTextSafe(geminiResponse, timedOut, clientSignal)
    ).trim();
    if (rawText.length === 0) {
      throw new SeedHttpError(
        502,
        'Layanan Gemini Vision mengembalikan respons kosong.',
      );
    }

    let envelope: unknown;
    try {
      envelope = JSON.parse(rawText);
    } catch {
      throw new SeedHttpError(
        502,
        'Respons dari layanan Gemini Vision bukan JSON yang valid.',
      );
    }

    const modelText = extractModelJsonText(envelope);
    const parsedResult = parseModelJsonText(modelText);
    return normalizeSeedResult(parsedResult, payload);
  } catch (error) {
    if (geminiResponse !== null && !geminiResponse.bodyUsed) {
      try {
        await geminiResponse.body?.cancel();
      } catch {
        // Abaikan error pembatalan stream.
      }
    }
    throw error;
  } finally {
    clearTimeout(timeoutId);
    clientSignal.removeEventListener('abort', onClientAbort);
  }
}

function extractModelJsonText(envelope: unknown): string {
  if (!isPlainObject(envelope)) {
    throw new SeedHttpError(502, 'Struktur respons AI tidak valid.');
  }
  const typed = envelope as GeminiGenerateContentResponse;
  if (typed.promptFeedback?.blockReason) {
    throw new SeedHttpError(
      422,
      'Foto tidak dapat diproses oleh filter keamanan layanan AI.',
    );
  }
  const parts = typed.candidates?.[0]?.content?.parts;
  if (!Array.isArray(parts) || parts.length === 0) {
    throw new SeedHttpError(502, 'Layanan AI tidak mengembalikan hasil analisis.');
  }
  const text = parts
    .map((p) => (typeof p?.text === 'string' ? p.text : ''))
    .join('\n')
    .trim();
  if (text.length === 0) {
    throw new SeedHttpError(502, 'Jawaban JSON dari layanan AI kosong.');
  }
  return text;
}

function parseModelJsonText(rawText: string): Record<string, unknown> {
  const cleaned = rawText
    .replace(/^```json\s*/i, '')
    .replace(/^```\s*/i, '')
    .replace(/```$/i, '')
    .trim();
  try {
    const parsed: unknown = JSON.parse(cleaned);
    if (!isPlainObject(parsed)) {
      throw new Error('Not plain object');
    }
    return parsed;
  } catch {
    throw new SeedHttpError(
      502,
      'Format JSON hasil analisis benih dari AI tidak valid.',
    );
  }
}

function normalizeSeedResult(
  raw: Record<string, unknown>,
  payload: SeedAnalyzeRequestBody,
): SeedAnalysisResultPayload {
  const isPhotoSufficient = raw.isPhotoSufficient !== false;

  const rawSample =
    typeof raw.detectedSampleType === 'string'
      ? raw.detectedSampleType.trim().toLowerCase()
      : typeof raw.sampleType === 'string'
      ? raw.sampleType.trim().toLowerCase()
      : '';
  let detectedSampleType: SeedSampleType =
    rawSample === 'benih_kering' || rawSample === 'bibit_semai'
      ? rawSample
      : payload.sampleType ?? 'tidak_pasti';

  const rawPlant =
    typeof raw.identifiedPlant === 'string' && raw.identifiedPlant.trim().length > 0
      ? raw.identifiedPlant.trim()
      : typeof raw.plantType === 'string' && raw.plantType.trim().length > 0
      ? raw.plantType.trim()
      : payload.plantType ?? UNCERTAIN_PLANT_LABEL;

  let isPlantUncertain =
    raw.isPlantUncertain === true ||
    rawPlant.toLowerCase().includes('belum dapat dipastikan') ||
    rawPlant.toLowerCase().includes('tidak diketahui') ||
    !isPhotoSufficient;

  let identifiedPlant = isPlantUncertain ? UNCERTAIN_PLANT_LABEL : rawPlant;

  const rawGrade =
    typeof raw.qualityCategory === 'string'
      ? raw.qualityCategory.trim().toLowerCase()
      : typeof raw.visualGrade === 'string'
      ? raw.visualGrade.trim().toLowerCase()
      : '';

  let qualityCategory: SeedQualityCategory =
    ALLOWED_GRADES.get(rawGrade) ??
    (isPhotoSufficient
      ? 'Perlu Pemeriksaan Lebih Lanjut'
      : 'Identifikasi Belum Pasti');

  const rawConf =
    typeof raw.confidenceLevel === 'string'
      ? raw.confidenceLevel.trim().toLowerCase()
      : '';
  let confidenceLevel: SeedConfidenceLevel =
    rawConf === 'tinggi' || rawConf === 'sedang' || rawConf === 'rendah'
      ? rawConf
      : isPlantUncertain
      ? 'rendah'
      : 'sedang';

  if (!isPhotoSufficient) {
    detectedSampleType = 'tidak_pasti';
    identifiedPlant = UNCERTAIN_PLANT_LABEL;
    isPlantUncertain = true;
    qualityCategory = 'Identifikasi Belum Pasti';
    confidenceLevel = 'rendah';
  }

  const visualConditionSummary =
    typeof raw.visualConditionSummary === 'string' &&
    raw.visualConditionSummary.trim().length > 0
      ? raw.visualConditionSummary.trim()
      : isPhotoSufficient
      ? 'Evaluasi visual awal dilakukan berdasarkan tampilan benih/bibit pada foto.'
      : 'Foto kurang jelas atau objek bukan benih/bibit sehingga belum dapat dievaluasi.';

  const visualObservations = normalizeStringList(raw.visualObservations);
  const visibleIssues = normalizeStringList(raw.visibleIssues);
  const recommendations = normalizeStringList(raw.recommendations);
  const limitations = normalizeStringList(raw.limitations);

  if (!isPhotoSufficient && limitations.length === 0) {
    limitations.push(
      'Foto kurang jelas, pencahayaan kurang merata, atau objek benih/bibit tidak terlihat fokus.',
    );
  }
  if (!limitations.some((l) => l.toLowerCase().includes('kecambah'))) {
    limitations.push(
      'Analisis visual foto tidak dapat mengukur persentase daya kecambah maupun memastikan benih hidup atau mati secara pasti.',
    );
  }

  const rawDisclaimer =
    typeof raw.disclaimer === 'string' ? raw.disclaimer.trim() : '';
  const disclaimer = rawDisclaimer.length > 0 ? rawDisclaimer : DEFAULT_DISCLAIMER;

  return {
    isPhotoSufficient,
    identifiedPlant,
    plantType: identifiedPlant,
    isPlantUncertain,
    detectedSampleType,
    sampleType: detectedSampleType,
    visualConditionSummary,
    qualityCategory,
    visualGrade: qualityCategory,
    confidenceLevel,
    visualObservations:
      visualObservations.length > 0
        ? visualObservations
        : [
            isPhotoSufficient
              ? 'Evaluasi visual awal dilakukan berdasarkan tampilan foto.'
              : 'Objek benih/bibit belum dapat diamati dengan cukup jelas pada foto.',
          ],
    visibleIssues,
    recommendations:
      recommendations.length > 0
        ? recommendations
        : [
            isPhotoSufficient
              ? 'Lakukan uji perkecambahan sederhana pada media lembap sebelum penanaman skala luas.'
              : 'Ambil ulang foto dari jarak dekat dengan pencahayaan terang dan latar polos.',
          ],
    limitations,
    disclaimer,
  };
}

function normalizeStringList(raw: unknown): string[] {
  if (!Array.isArray(raw)) return [];
  return raw
    .filter((item): item is string => typeof item === 'string')
    .map((item) => item.trim())
    .filter((item) => item.length > 0);
}

async function readRequestTextWithLimit(
  request: Request,
  maxBytes: number,
): Promise<string> {
  const contentLengthHeader = request.headers.get('content-length');
  if (contentLengthHeader !== null) {
    const declaredBytes = Number(contentLengthHeader);
    if (Number.isFinite(declaredBytes) && declaredBytes > maxBytes) {
      throw new SeedHttpError(
        413,
        'Ukuran permintaan melebihi batas maksimal 6 MB.',
      );
    }
  }
  if (!request.body) return '';

  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let totalBytes = 0;

  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    if (value) {
      totalBytes += value.byteLength;
      if (totalBytes > maxBytes) {
        try {
          await reader.cancel();
        } catch {
          // Abaikan error pembatalan stream.
        }
        throw new SeedHttpError(
          413,
          'Ukuran permintaan melebihi batas maksimal 6 MB.',
        );
      }
      chunks.push(value);
    }
  }

  const merged = new Uint8Array(totalBytes);
  let offset = 0;
  for (const chunk of chunks) {
    merged.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return new TextDecoder('utf-8').decode(merged);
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
      throw new SeedHttpError(
        499,
        'Permintaan analisis benih dibatalkan oleh klien.',
      );
    }
    if (
      timedOutFlag ||
      (error instanceof Error && error.name === 'AbortError')
    ) {
      throw new SeedHttpError(504, 'Waktu tunggu membaca respons AI habis.');
    }
    throw new SeedHttpError(502, 'Gagal membaca respons layanan AI.');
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

function mapGeminiHttpError(
  httpStatus: number,
  info: GeminiErrorInfo,
): SeedHttpError {
  const details = {
    upstreamCode: info.code ?? httpStatus,
    upstreamStatus: info.status,
  };
  if (httpStatus === 400) {
    return new SeedHttpError(
      400,
      'Permintaan analisis benih tidak dapat diproses oleh layanan AI.',
      details,
    );
  }
  if (httpStatus === 401 || httpStatus === 403) {
    return new SeedHttpError(
      502,
      'Autentikasi server ke layanan AI gagal.',
      details,
    );
  }
  if (httpStatus === 429) {
    return new SeedHttpError(
      429,
      'Batas kuota layanan AI sedang penuh. Coba lagi sebentar.',
      details,
    );
  }
  if (httpStatus === 503 || httpStatus === 500 || httpStatus === 502) {
    return new SeedHttpError(
      503,
      'Layanan AI sedang sibuk atau mengalami gangguan sementara.',
      details,
    );
  }
  if (httpStatus === 504) {
    return new SeedHttpError(504, 'Waktu tunggu layanan AI habis.', details);
  }
  return new SeedHttpError(
    502,
    'Layanan AI mengalami kegagalan memproses foto benih.',
    details,
  );
}

function sanitizeErrorMessage(message: string, apiKey: string): string {
  let sanitized = message;
  if (apiKey.length > 0) {
    sanitized = sanitized.split(apiKey).join('[REDACTED]');
  }
  return sanitized.replace(/AIza[0-9A-Za-z_-]{10,}/g, '[REDACTED]');
}

function summarizeError(error: unknown): string {
  if (error instanceof Error) {
    return `${error.name}: ${error.message}`;
  }
  return 'Unknown error';
}

function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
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
