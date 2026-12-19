const SESSION_KEY = "guestSessionId";

export function getGuestSessionId() {
  let guestSessionId = sessionStorage.getItem(SESSION_KEY);

  if (!guestSessionId) {
    guestSessionId = crypto.randomUUID();

    sessionStorage.setItem(SESSION_KEY, guestSessionId);
  }

  return guestSessionId;
}
