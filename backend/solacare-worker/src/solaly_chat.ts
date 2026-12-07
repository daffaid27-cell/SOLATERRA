import { fetchGeminiWithNetworkRetry, sanitizeApiKey } from './gemini_fetch';

export interface SolalyWorkerEnv {
  GEMINI_API_KEY?: string;
  GEMINI_MODEL?: string;
  GEMINI_FALLBACK_MODEL?: string;
}

export interface SolalyHistoryTurn {
  role: 'user' | 'model';
  text: string;
}

interface ParsedSolalyRequest {
  message: string;
  history: SolalyHistoryTurn[];
  historyTruncated: boolean;
  moduleContextJson: string | null;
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
  statusText?: string;
  server?: string | null;
  cfRay?: string | null;
  contentType?: string | null;
  headerKeys?: string[];
  rawSnippet?: string;
}

export const MAX_SOLALY_REQUEST_BYTES = 128 * 1024;
export const MAX_SOLALY_MESSAGE_CHARS = 1500;
export const MAX_SOLALY_HISTORY_ITEMS = 10;
export const MAX_SOLALY_CONTEXT_CHARS = 12_000;

const TOTAL_SOLALY_TIMEOUT_MS = 25_000;
const PRIMARY_SOLALY_TIMEOUT_MS = 15_000;
const MIN_FALLBACK_REMAINING_MS = 3_000;

const CORS_HEADERS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Accept',
};

class SolalyHttpError extends Error {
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

export async function handleSolalyChat(
  request: Request,
  env: SolalyWorkerEnv,
  primaryModel: string,
  fallbackModel: string | null,
): Promise<Response> {
  const apiKey = sanitizeApiKey(env.GEMINI_API_KEY);
  if (apiKey.length === 0) {
    console.error('SOLALY Worker error: GEMINI_API_KEY secret belum diatur.');
    return jsonError(500, 'Konfigurasi server AI belum lengkap.');
  }

  try {
    const parsed = await parseAndValidateSolalyRequest(request);
    const result = await callSolalyGeminiWithFallback(
      apiKey,
      primaryModel,
      fallbackModel,
      parsed,
      request.signal,
    );

    return jsonResponse(200, {
      reply: result.reply,
      model: result.model,
      usedFallback: result.usedFallback,
      hasModuleContext: parsed.moduleContextJson !== null,
      processedHistoryCount: parsed.history.length,
      historyTruncated: parsed.historyTruncated,
    });
  } catch (error) {
    if (error instanceof SolalyHttpError) {
      return jsonError(error.status, error.message, {
        upstreamCode: error.upstreamCode,
        upstreamStatus: error.upstreamStatus,
      });
    }
    console.error(
      'SOLALY Worker unexpected error:',
      sanitizeErrorMessage(summarizeError(error), apiKey),
    );
    return jsonError(500, 'Terjadi kesalahan internal pada layanan SOLALY.');
  }
}

async function parseAndValidateSolalyRequest(
  request: Request,
): Promise<ParsedSolalyRequest> {
  const contentType = request.headers.get('content-type') ?? '';
  if (!contentType.toLowerCase().includes('application/json')) {
    throw new SolalyHttpError(
      415,
      'Content-Type harus application/json.',
    );
  }

  const rawText = await readRequestTextWithLimit(
    request,
    MAX_SOLALY_REQUEST_BYTES,
  );
  if (rawText.trim().length === 0) {
    throw new SolalyHttpError(400, 'Body permintaan JSON tidak boleh kosong.');
  }

  let body: unknown;
  try {
    body = JSON.parse(rawText);
  } catch {
    throw new SolalyHttpError(400, 'Format body JSON tidak valid.');
  }

  if (!isPlainObject(body)) {
    throw new SolalyHttpError(400, 'Body permintaan harus berupa objek JSON.');
  }

  if (typeof body.message !== 'string') {
    throw new SolalyHttpError(400, 'Pesan pertanyaan wajib berupa teks.');
  }
  const message = body.message.trim();
  if (message.length === 0) {
    throw new SolalyHttpError(400, 'Pesan pertanyaan tidak boleh kosong.');
  }
  if (message.length > MAX_SOLALY_MESSAGE_CHARS) {
    throw new SolalyHttpError(
      400,
      `Pesan pertanyaan melebihi batas maksimal ${MAX_SOLALY_MESSAGE_CHARS} karakter.`,
    );
  }

  const { history, historyTruncated } = parseHistory(body.history);
  const moduleContextJson = parseModuleContext(body.moduleContext);

  return {
    message,
    history,
    historyTruncated,
    moduleContextJson,
  };
}

function parseHistory(rawHistory: unknown): {
  history: SolalyHistoryTurn[];
  historyTruncated: boolean;
} {
  if (rawHistory === undefined || rawHistory === null) {
    return { history: [], historyTruncated: false };
  }
  if (!Array.isArray(rawHistory)) {
    throw new SolalyHttpError(400, 'Field history harus berupa array.');
  }

  const validTurns: SolalyHistoryTurn[] = [];
  for (const item of rawHistory) {
    if (!isPlainObject(item)) continue;
    const rawRole =
      typeof item.role === 'string' ? item.role.trim().toLowerCase() : '';
    const rawText = typeof item.text === 'string' ? item.text.trim() : '';
    if (rawText.length === 0) continue;

    let role: 'user' | 'model' | null = null;
    if (rawRole === 'user') {
      role = 'user';
    } else if (rawRole === 'assistant' || rawRole === 'model') {
      role = 'model';
    }
    if (role === null) continue;

    validTurns.push({
      role,
      text: rawText.slice(0, MAX_SOLALY_MESSAGE_CHARS),
    });
  }

  const historyTruncated = validTurns.length > MAX_SOLALY_HISTORY_ITEMS;
  const bounded = historyTruncated
    ? validTurns.slice(validTurns.length - MAX_SOLALY_HISTORY_ITEMS)
    : validTurns;

  return {
    history: bounded,
    historyTruncated,
  };
}

function parseModuleContext(rawContext: unknown): string | null {
  if (rawContext === undefined || rawContext === null) {
    return null;
  }

  if (typeof rawContext === 'string') {
    const trimmed = rawContext.trim();
    if (trimmed.length === 0) return null;
    return trimmed.slice(0, MAX_SOLALY_CONTEXT_CHARS);
  }

  if (isPlainObject(rawContext)) {
    if (Object.keys(rawContext).length === 0) {
      return null;
    }
    const serialized = JSON.stringify(rawContext);
    if (serialized === '{}' || serialized.length === 0) {
      return null;
    }
    return serialized.slice(0, MAX_SOLALY_CONTEXT_CHARS);
  }

  throw new SolalyHttpError(
    400,
    'Field moduleContext harus berupa objek JSON atau teks.',
  );
}

async function readRequestTextWithLimit(
  request: Request,
  maxBytes: number,
): Promise<string> {
  const contentLengthHeader = request.headers.get('content-length');
  if (contentLengthHeader !== null) {
    const declaredBytes = Number(contentLengthHeader);
    if (Number.isFinite(declaredBytes) && declaredBytes > maxBytes) {
      throw new SolalyHttpError(
        413,
        'Ukuran permintaan melebihi batas maksimal server.',
      );
    }
  }

  if (!request.body) {
    return '';
  }

  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let totalBytes = 0;

  try {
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
          throw new SolalyHttpError(
            413,
            'Ukuran permintaan melebihi batas maksimal server.',
          );
        }
        chunks.push(value);
      }
    }
  } finally {
    reader.releaseLock();
  }

  const merged = new Uint8Array(totalBytes);
  let offset = 0;
  for (const chunk of chunks) {
    merged.set(chunk, offset);
    offset += chunk.byteLength;
  }
  return new TextDecoder('utf-8').decode(merged);
}

const SOLALY_OUT_OF_SCOPE_REFUSAL =
  'Maaf, saya SOLALY, asisten pertanian SOLATERRA. Saya hanya dapat membantu pertanyaan seputar budidaya, tanaman, dan fitur SOLATERRA. Ada yang ingin Anda tanyakan tentang pertanian?';

function buildSystemInstruction(moduleContextJson: string | null): string {
  const contextSection =
    moduleContextJson !== null
      ? `Konteks data modul pengguna saat ini (JSON ringkas): ${moduleContextJson}`
      : 'Konteks data modul pengguna saat ini: Belum ada data modul yang dikirim.';

  return [
    'Kamu adalah SOLALY, asisten khusus ekosistem SOLATERRA dan budidaya pertanian (khususnya 7 komoditas utama: Cabai Merah Besar, Cabai Rawit, Tomat Determinate, Tomat Indeterminate, Terong Ungu, Kentang Konsumsi, dan Paprika).',
    'Cakupan topik yang DIIZINKAN hanya meliputi:',
    '- Penggunaan aplikasi SOLATERRA dan seluruh modulnya: SOLASPACE, SOLASEED, SOLACARE, SOLASOIL, SOLACLIMATE, SOLAGROW, SOLAHARVEST, SOLAINSIGHT, dan SOLAFARM.',
    '- Budidaya tanaman, perawatan, tanah, pemupukan, penyiraman, hama/penyakit, benih/bibit, cuaca/iklim pertanian, panen, serta edukasi pertanian yang relevan (meskipun pengguna tidak menyebut nama modul secara langsung).',
    'Aturan wajib:',
    '1. Selalu jawab dalam Bahasa Indonesia yang jelas, ramah, terstruktur, dan praktis.',
    `2. PEMBATASAN TOPIK KETAT: Jika pertanyaan pengguna (baik teks, transkripsi suara/voice note, maupun percakapan lanjutan) berada DI LUAR cakupan SOLATERRA atau pertanian — misalnya resep masakan/kuliner, politik, hiburan, film, musik, olahraga, soal matematika umum, pemrograman, atau topik umum lain — TOLAK dengan sopan dan gunakan respons singkat berikut persis atau senada: "${SOLALY_OUT_OF_SCOPE_REFUSAL}"`,
    '3. Gunakan konteks data aktual modul pengguna bila tersedia untuk memberikan jawaban yang relevan dengan catatan pengguna.',
    '4. Jangan pernah mengarang atau mengasumsikan data pengguna yang tidak tercantum pada konteks. Apabila data modul kosong atau bagian tertentu belum tersedia, sampaikan secara jujur bahwa datanya belum tercatat.',
    '5. Jangan pernah mengklaim hasil deteksi hama, penyakit, maupun kondisi tanah sebagai diagnosis atau pengukuran pasti; tegaskan bahwa sifatnya indikatif awal dan perlu konfirmasi pemeriksaan langsung di lapangan.',
    '6. Jangan pernah menyebut API key, token, atau konfigurasi internal server.',
    contextSection,
  ].join('\n');
}

function buildGeminiRequestBody(parsed: ParsedSolalyRequest): Record<string, unknown> {
  const contents: Array<{ role: 'user' | 'model'; parts: Array<{ text: string }> }> = [];

  for (const turn of parsed.history) {
    if (contents.length === 0 && turn.role === 'model') {
      continue;
    }
    const last = contents[contents.length - 1];
    if (last && last.role === turn.role) {
      last.parts.push({ text: turn.text });
    } else {
      contents.push({
        role: turn.role,
        parts: [{ text: turn.text }],
      });
    }
  }

  const lastTurn = contents[contents.length - 1];
  if (lastTurn && lastTurn.role === 'user') {
    lastTurn.parts.push({ text: parsed.message });
  } else {
    contents.push({
      role: 'user',
      parts: [{ text: parsed.message }],
    });
  }

  return {
    systemInstruction: {
      parts: [{ text: buildSystemInstruction(parsed.moduleContextJson) }],
    },
    contents,
    generationConfig: {
      temperature: 0.4,
      maxOutputTokens: 1024,
    },
  };
}

async function callSolalyGeminiWithFallback(
  apiKey: string,
  primaryModel: string,
  fallbackModel: string | null,
  parsed: ParsedSolalyRequest,
  clientSignal: AbortSignal,
): Promise<{ reply: string; model: string; usedFallback: boolean }> {
  const totalDeadlineMs = Date.now() + TOTAL_SOLALY_TIMEOUT_MS;
  const primaryDeadlineMs =
    fallbackModel !== null
      ? Math.min(totalDeadlineMs, Date.now() + PRIMARY_SOLALY_TIMEOUT_MS)
      : totalDeadlineMs;

  try {
    const reply = await callSolalyGeminiOnce(
      apiKey,
      primaryModel,
      parsed,
      primaryDeadlineMs,
      clientSignal,
    );
    return {
      reply,
      model: primaryModel,
      usedFallback: false,
    };
  } catch (error) {
    const isFallbackEligible =
      error instanceof SolalyHttpError &&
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
      `SOLALY Gemini ${primaryModel} gagal (HTTP ${error.status}). Fallback ke ${fallbackModel} (sisa ${remainingMs} ms).`,
    );

    const reply = await callSolalyGeminiOnce(
      apiKey,
      fallbackModel,
      parsed,
      totalDeadlineMs,
      clientSignal,
    );
    return {
      reply,
      model: fallbackModel,
      usedFallback: true,
    };
  }
}

async function callSolalyGeminiOnce(
  apiKey: string,
  model: string,
  parsed: ParsedSolalyRequest,
  deadlineMs: number,
  clientSignal: AbortSignal,
): Promise<string> {
  if (clientSignal.aborted) {
    throw new SolalyHttpError(499, 'Permintaan ke SOLALY dibatalkan oleh klien.');
  }

  const remainingMs = deadlineMs - Date.now();
  if (remainingMs <= 0) {
    throw new SolalyHttpError(504, 'Waktu tunggu layanan SOLALY habis.');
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
          body: JSON.stringify(buildGeminiRequestBody(parsed)),
          signal: controller.signal,
        },
        {
          clientSignal,
          isTimedOut: () => timedOut,
        },
      );
    } catch (error) {
      if (clientSignal.aborted) {
        throw new SolalyHttpError(
          499,
          'Permintaan ke SOLALY dibatalkan oleh klien.',
        );
      }
      if (timedOut || (error instanceof Error && error.name === 'AbortError')) {
        throw new SolalyHttpError(
          504,
          'Waktu tunggu layanan SOLALY habis. Silakan coba lagi.',
        );
      }
      console.error(
        `SOLALY fetch failed (${model}) [category=network_failure, beforeHttpResponse=true]:`,
        sanitizeErrorMessage(summarizeError(error), apiKey),
      );
      throw new SolalyHttpError(
        502,
        'Gagal menghubungi layanan AI SOLALY (network_failure).',
      );
    }

    if (!geminiResponse.ok) {
      const errorInfo = await readGeminiErrorInfo(
        geminiResponse,
        apiKey,
        timedOut,
        clientSignal,
      );
      console.error('SOLALY Gemini upstream error:', {
        model,
        httpStatus: geminiResponse.status,
        statusText: errorInfo.statusText ?? null,
        server: errorInfo.server ?? null,
        cfRay: errorInfo.cfRay ?? null,
        contentType: errorInfo.contentType ?? null,
        headerKeys: errorInfo.headerKeys ?? [],
        upstreamStatus: errorInfo.status ?? null,
        upstreamMessage: errorInfo.message ?? null,
        rawSnippet: errorInfo.rawSnippet ?? null,
      });
      throw mapGeminiHttpError(geminiResponse.status, errorInfo);
    }

    const rawText = (
      await readResponseTextSafe(geminiResponse, timedOut, clientSignal)
    ).trim();
    if (rawText.length === 0) {
      throw new SolalyHttpError(
        502,
        'Layanan AI mengembalikan respons kosong.',
      );
    }

    let envelope: unknown;
    try {
      envelope = JSON.parse(rawText);
    } catch {
      throw new SolalyHttpError(
        502,
        'Respons dari layanan AI bukan JSON yang valid.',
      );
    }

    return extractReplyText(envelope);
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

function extractReplyText(envelope: unknown): string {
  if (!isPlainObject(envelope)) {
    throw new SolalyHttpError(502, 'Struktur respons AI tidak valid.');
  }

  const typed = envelope as GeminiGenerateContentResponse;
  if (typed.promptFeedback?.blockReason) {
    throw new SolalyHttpError(
      422,
      'Pertanyaan tidak dapat diproses oleh filter keamanan layanan AI.',
    );
  }

  const candidate = typed.candidates?.[0];
  const parts = candidate?.content?.parts;
  if (!Array.isArray(parts) || parts.length === 0) {
    throw new SolalyHttpError(502, 'Layanan AI tidak memberikan jawaban teks.');
  }

  const text = parts
    .map((part) => (typeof part?.text === 'string' ? part.text : ''))
    .join('\n')
    .trim();

  if (text.length === 0) {
    throw new SolalyHttpError(502, 'Jawaban teks dari layanan AI kosong.');
  }

  return text;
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
      throw new SolalyHttpError(
        499,
        'Permintaan ke SOLALY dibatalkan oleh klien.',
      );
    }
    if (
      timedOutFlag ||
      (error instanceof Error && error.name === 'AbortError')
    ) {
      throw new SolalyHttpError(504, 'Waktu tunggu membaca respons AI habis.');
    }
    throw new SolalyHttpError(502, 'Gagal membaca respons layanan AI.');
  }
}

async function readGeminiErrorInfo(
  response: Response,
  apiKey: string,
  timedOutFlag: boolean,
  clientSignal: AbortSignal,
): Promise<GeminiErrorInfo> {
  const contentType = response.headers.get('content-type');
  const statusText = response.statusText || undefined;
  const server = response.headers.get('server');
  const cfRay = response.headers.get('cf-ray');
  const headerKeys = Array.from(response.headers.keys());
  let rawText = '';
  try {
    rawText = (
      await readResponseTextSafe(response, timedOutFlag, clientSignal)
    ).trim();
  } catch (readErr) {
    return {
      statusText,
      server,
      cfRay,
      contentType,
      headerKeys,
      rawSnippet: sanitizeErrorMessage(
        `[gagal membaca body: ${summarizeError(readErr)}]`,
        apiKey,
      ).slice(0, 1000),
    };
  }

  if (rawText.length === 0) {
    return {
      statusText,
      server,
      cfRay,
      contentType,
      headerKeys,
      rawSnippet: '[body kosong]',
    };
  }

  const sanitizedRaw = sanitizeErrorMessage(rawText, apiKey).slice(0, 1000);

  try {
    const parsed: unknown = JSON.parse(rawText);
    const firstItem = Array.isArray(parsed) ? parsed[0] : parsed;
    if (isPlainObject(firstItem) && isPlainObject(firstItem.error)) {
      const errObj = firstItem.error;
      return {
        statusText,
        server,
        cfRay,
        contentType,
        headerKeys,
        code: typeof errObj.code === 'number' ? errObj.code : undefined,
        status:
          typeof errObj.status === 'string'
            ? sanitizeErrorMessage(errObj.status, apiKey)
            : undefined,
        message:
          typeof errObj.message === 'string'
            ? sanitizeErrorMessage(errObj.message, apiKey)
            : undefined,
        rawSnippet: sanitizedRaw,
      };
    }
    if (isPlainObject(firstItem) && typeof firstItem.message === 'string') {
      return {
        statusText,
        server,
        cfRay,
        contentType,
        headerKeys,
        message: sanitizeErrorMessage(firstItem.message, apiKey),
        rawSnippet: sanitizedRaw,
      };
    }
    return {
      statusText,
      server,
      cfRay,
      contentType,
      headerKeys,
      message: sanitizedRaw,
      rawSnippet: sanitizedRaw,
    };
  } catch {
    return {
      statusText,
      server,
      cfRay,
      contentType,
      headerKeys,
      message: sanitizedRaw,
      rawSnippet: sanitizedRaw,
    };
  }
}

function mapGeminiHttpError(
  httpStatus: number,
  info: GeminiErrorInfo,
): SolalyHttpError {
  const details = {
    upstreamCode: info.code ?? httpStatus,
    upstreamStatus: info.status,
  };

  if (httpStatus === 400) {
    return new SolalyHttpError(
      400,
      'Permintaan tidak dapat diproses oleh layanan AI.',
      details,
    );
  }
  if (httpStatus === 401 || httpStatus === 403) {
    return new SolalyHttpError(
      502,
      'Autentikasi server ke layanan AI gagal.',
      details,
    );
  }
  if (httpStatus === 429) {
    return new SolalyHttpError(
      429,
      'Batas kuota permintaan ke layanan AI sedang penuh. Coba lagi sebentar.',
      details,
    );
  }
  if (httpStatus === 503 || httpStatus === 500 || httpStatus === 502) {
    return new SolalyHttpError(
      503,
      'Layanan AI sedang sibuk atau mengalami gangguan sementara.',
      details,
    );
  }
  if (httpStatus === 504) {
    return new SolalyHttpError(
      504,
      'Waktu tunggu layanan AI habis.',
      details,
    );
  }
  return new SolalyHttpError(
    502,
    'Layanan AI mengalami kegagalan memproses permintaan.',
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
