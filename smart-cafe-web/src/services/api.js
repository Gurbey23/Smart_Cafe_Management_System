const BASE_URL = import.meta.env.VITE_API_URL || "http://localhost:8080";

// Common API request

export async function apiRequest(endpoint, options = {}) {
  const { headers, ...requestOptions } = options;

  const response = await fetch(`${BASE_URL}${endpoint}`, {
    ...requestOptions,
    headers: {
      ...(options.body instanceof FormData
        ? {}
        : { "Content-Type": "application/json" }),
      ...headers,
    },
  });

  if (!response.ok) {
    const error = await response.json().catch(() => ({}));

    throw Object.assign(new Error(error.message || "Request failed."), {
      status: response.status,
    });
  }

  const text = await response.text();

  if (!text) return null;

  return JSON.parse(text);
}

// Menu API

export function getMenu(excludeAllergens = []) {
  const params = new URLSearchParams();

  excludeAllergens.forEach((allergen) => {
    params.append("excludeAllergens", allergen);
  });

  const query = params.toString();

  return apiRequest(`/api/menu${query ? `?${query}` : ""}`);
}

export function getMenuItem(id) {
  return apiRequest(`/api/menu/${id}`);
}

export function getCategories() {
  return apiRequest("/api/menu/categories");
}

export function getAllergens() {
  return apiRequest("/api/menu/allergens");
}

export function getAddOns() {
  return apiRequest("/api/menu/add-ons");
}

// Table API

export function getTables() {
  return apiRequest("/api/tables/map");
}

export function getTable(id) {
  return apiRequest(`/api/tables/${id}`);
}

export function enterTable(data) {
  return apiRequest("/api/tables/enter", {
    method: "POST",
    body: JSON.stringify(data),
  });
}

export function extendTable(tableId) {
  return apiRequest(`/api/tables/${tableId}/extend`, {
    method: "POST",
  });
}

// Order API

export function createOrder(data) {
  return apiRequest("/api/orders", {
    method: "POST",
    body: JSON.stringify(data),
  });
}

export function getOrders(guestSessionId, tableId) {
  const params = new URLSearchParams({
    guestSessionId,
  });

  if (tableId != null) {
    params.set("tableId", tableId);
  }

  return apiRequest(`/api/orders?${params}`);
}

export function getOrder(orderId, guestSessionId) {
  const params = new URLSearchParams({
    guestSessionId,
  });

  return apiRequest(`/api/orders/${orderId}?${params}`);
}

export function cancelOrder(orderId, guestSessionId) {
  const params = new URLSearchParams({
    guestSessionId,
  });

  return apiRequest(`/api/orders/${orderId}/cancel?${params}`, {
    method: "POST",
  });
}

// Payment API

export function simulatePayment(data) {
  return apiRequest("/api/payments/simulate", {
    method: "POST",
    body: JSON.stringify(data),
  });
}

// AI Assistant API

export function recommendMenu(data) {
  return apiRequest("/api/ai/recommend", {
    method: "POST",
    body: JSON.stringify(data),
  });
}

export function getAiHistory(tableId, guestSessionId) {
  const params = new URLSearchParams({
    tableId,
    guestSessionId,
  });

  return apiRequest(`/api/ai/history?${params}`);
}

// Staff authentication API

export function staffLogin(email, password) {
  return apiRequest("/api/auth/login", {
    method: "POST",
    body: JSON.stringify({
      email,
      password,
    }),
  });
}

// Barista API

export function getBaristaOrders(token) {
  return apiRequest("/api/barista/orders", {
    headers: {
      Authorization: `Bearer ${token}`,
    },
  });
}

export function updateBaristaOrder(id, status, token) {
  return apiRequest(`/api/barista/orders/${id}/status`, {
    method: "PATCH",
    headers: {
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify({ status }),
  });
}

// Admin authorization

function adminHeaders(token) {
  return {
    Authorization: `Bearer ${token}`,
  };
}

// Admin dashboard API

export function getDailySummary(token) {
  return apiRequest("/api/admin/summary/daily", {
    headers: adminHeaders(token),
  });
}

// Admin menu management API

export function createMenuItem(data, token) {
  return apiRequest("/api/admin/menu", {
    method: "POST",
    headers: adminHeaders(token),
    body: JSON.stringify(data),
  });
}

export function updateMenuItem(id, data, token) {
  return apiRequest(`/api/admin/menu/${id}`, {
    method: "PUT",
    headers: adminHeaders(token),
    body: JSON.stringify(data),
  });
}

export function deleteMenuItem(id, token) {
  return apiRequest(`/api/admin/menu/${id}`, {
    method: "DELETE",
    headers: adminHeaders(token),
  });
}

export function updateAvailability(id, isAvailable, token) {
  return apiRequest(`/api/admin/menu/${id}/availability`, {
    method: "PATCH",
    headers: adminHeaders(token),
    body: JSON.stringify({ isAvailable }),
  });
}

export function uploadMenuImage(id, file, token) {
  const formData = new FormData();

  formData.append("file", file);

  return apiRequest(`/api/admin/menu/${id}/image`, {
    method: "POST",
    headers: adminHeaders(token),
    body: formData,
  });
}

// Admin table and QR management API

export function getAdminTables(token) {
  return apiRequest("/api/admin/tables", {
    headers: adminHeaders(token),
  });
}

export function rotateTableQr(id, token) {
  return apiRequest(`/api/admin/tables/${id}/rotate-qr`, {
    method: "POST",
    headers: adminHeaders(token),
  });
}

export function markTableVacant(tableId, token) {
  return apiRequest(`/api/waiter/tables/${tableId}/vacant`, {
    method: "PATCH",
    headers: adminHeaders(token),
  });
}
export function updateTableStatus(tableId, status, token, force = false) {
  return apiRequest(`/api/admin/tables/${tableId}/status`, {
    method: "PATCH",
    headers: adminHeaders(token),
    body: JSON.stringify({
      status,
      ...(force ? { force: true } : {}),
    }),
  });
}
export function createAddOn(data, token) {
  return apiRequest("/api/admin/add-ons", {
    method: "POST",
    headers: adminHeaders(token),
    body: JSON.stringify(data),
  });
}
export function deleteAddOn(id, token) {
  return apiRequest(`/api/admin/add-ons/${id}`, {
    method: "DELETE",
    headers: adminHeaders(token),
  });
}
