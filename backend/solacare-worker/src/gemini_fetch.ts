/**
 * Membersihkan GEMINI_API_KEY dari spasi, baris baru, maupun tanda kutip
 * berlebih yang dapat menyebabkan HTTP 400 dari gateway/upstream.
 */
export function sanitizeApiKey(raw?: string): string {
  let value = (raw ?? '').replace(/[\r\n]/g, '').trim();
  if (
    (value.startsWith('"') && value.endsWith('"')) ||
    (value.startsWith("'") && value.endsWith("'"))
  ) {
    if (value.length >= 2) {
      value = value.slice(1, -1).trim();
    }
  }
  return value;
}

const TEXT_VISION_BACKUP_MODELS = [
  'gemini-flash-lite-latest',
  'gemini-3.5-flash-lite',
  'gemini-3.6-flash',
  'gemini-3.5-flash',
] as const;

const IMAGE_BACKUP_MODELS = [
  'gemini-3.1-flash-image',
  'gemini-3.1-flash-lite-image',
  'gemini-2.5-flash-image',
] as const;

const MODEL_PATH_RE = /(\/v1beta\/models\/)([^/:?]+)(:generateContent)/;

async function fetchOnceWithNetworkRetry(
  endpoint: string,
  init: RequestInit,
  options: {
    clientSignal: AbortSignal;
    isTimedOut: () => boolean;
    retryDelayMs: number;
  },
): Promise<Response> {
  try {
    return await fetch(endpoint, init);
  } catch (firstError) {
    const isAbort =
      options.clientSignal.aborted ||
      options.isTimedOut() ||
      (firstError instanceof Error && firstError.name === 'AbortError');
    if (isAbort) {
      throw firstError;
    }

    await new Promise((resolve) => setTimeout(resolve, options.retryDelayMs));
    if (options.clientSignal.aborted || options.isTimedOut()) {
      throw firstError;
    }
    return await fetch(endpoint, init);
  }
}

/**
 * Helper outbound fetch ke Gemini API dengan:
 * 1. Retry otomatis pada kegagalan koneksi jaringan transien.
 * 2. Failover otomatis ke model cadangan sehat bila Gemini mengembalikan
 *    HTTP 503 (high demand / UNAVAILABLE), 429, atau 404.
 */
export async function fetchGeminiWithNetworkRetry(
  endpoint: string,
  init: RequestInit,
  options: {
    clientSignal: AbortSignal;
    isTimedOut: () => boolean;
    retryDelayMs?: number;
  },
): Promise<Response> {
  const retryDelayMs = options.retryDelayMs ?? 250;
  let response = await fetchOnceWithNetworkRetry(endpoint, init, {
    clientSignal: options.clientSignal,
    isTimedOut: options.isTimedOut,
    retryDelayMs,
  });

  if (response.status !== 503 && response.status !== 429 && response.status !== 404) {
    return response;
  }

  const match = endpoint.match(MODEL_PATH_RE);
  if (!match) {
    return response;
  }

  const requestedModel = decodeURIComponent(match[2]);
  const isImageModel = requestedModel.toLowerCase().includes('-image');
  const backupCandidates = (
    isImageModel ? IMAGE_BACKUP_MODELS : TEXT_VISION_BACKUP_MODELS
  ).filter((candidate) => candidate !== requestedModel);

  let attemptsLeft = 2;
  for (const backupModel of backupCandidates) {
    if (attemptsLeft <= 0 || options.clientSignal.aborted || options.isTimedOut()) {
      break;
    }
    attemptsLeft -= 1;

    const backupEndpoint = endpoint.replace(
      MODEL_PATH_RE,
      `$1${encodeURIComponent(backupModel)}$3`,
    );
    console.warn(
      `Gemini model ${requestedModel} returned HTTP ${response.status}. Auto-failover to ${backupModel}.`,
    );

    try {
      const nextResponse = await fetchOnceWithNetworkRetry(backupEndpoint, init, {
        clientSignal: options.clientSignal,
        isTimedOut: options.isTimedOut,
        retryDelayMs,
      });
      response = nextResponse;
      if (
        response.status !== 503 &&
        response.status !== 429 &&
        response.status !== 404
      ) {
        return response;
      }
    } catch {
      if (options.clientSignal.aborted || options.isTimedOut()) {
        return response;
      }
    }
  }

  return response;
}
