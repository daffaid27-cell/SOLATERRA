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

/**
 * Helper outbound fetch ke Gemini API dengan 1x retry otomatis pada
 * kegagalan koneksi jaringan transien (mis. `Error: Network connection lost.`
 * pada Cloudflare Workers Edge) sebelum HTTP response diterima.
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

    await new Promise((resolve) => setTimeout(resolve, retryDelayMs));
    if (options.clientSignal.aborted || options.isTimedOut()) {
      throw firstError;
    }
    return await fetch(endpoint, init);
  }
}
