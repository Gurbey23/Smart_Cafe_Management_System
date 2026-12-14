const SESSION_KEY = "guestSessionId";

export function getGuestSessionId() {
  let guestSessionId = localStorage.getItem(SESSION_KEY);

  if (!guestSessionId) {
    guestSessionId = crypto.randomUUID();
    localStorage.setItem(SESSION_KEY, guestSessionId);
  }

  return guestSessionId;
}
