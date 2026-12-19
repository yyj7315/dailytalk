// Carries text shared into the app (for example from Douyin's system share
// sheet) from EntryAbility to the page. If the page is not listening yet the
// latest share is kept until it subscribes.

export interface SharedEvent {
  text: string;
  at: number;
}

let listener: ((event: SharedEvent) => void) | null = null;
let pending: SharedEvent | null = null;

export function publishSharedText(text: string): void {
  const value = text.trim();
  if (!value) return;
  const event: SharedEvent = { text: value, at: Date.now() };
  if (listener) {
    listener(event);
    return;
  }
  pending = event;
}

export function subscribeSharedText(callback: (event: SharedEvent) => void): void {
  listener = callback;
  if (pending) {
    const event = pending;
    pending = null;
    callback(event);
  }
}
