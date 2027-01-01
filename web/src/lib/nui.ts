export const isFiveM = typeof window !== 'undefined' && typeof window.GetParentResourceName === 'function';

function getResourceName(): string {
  if (isFiveM && window.GetParentResourceName) {
    return window.GetParentResourceName();
  }
  return 'pulse-hud';
}

export async function fetchNui<T = unknown>(
  eventName: string,
  data?: Record<string, unknown>
): Promise<T | null> {
  if (!isFiveM) {
    return null;
  }

  try {
    const response = await fetch(`https://${getResourceName()}/${eventName}`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify(data ?? {}),
    });
    if (!response.ok) return null;
    return (await response.json()) as T;
  } catch {
    return null;
  }
}

export function dispatchMockMessage(action: string, data: Record<string, unknown>): void {
  window.dispatchEvent(new MessageEvent('message', { data: { action, data } }));
}
