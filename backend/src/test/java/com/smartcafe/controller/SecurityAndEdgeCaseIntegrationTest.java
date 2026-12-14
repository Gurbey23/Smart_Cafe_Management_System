package com.smartcafe.controller;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class SecurityAndEdgeCaseIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private JdbcTemplate jdbc;

    @BeforeEach
    void resetState() {
        jdbc.execute("TRUNCATE TABLE ai_chat_log, payment, order_item, orders RESTART IDENTITY CASCADE");
        jdbc.update("""
                UPDATE cafe_table
                   SET status = 'VACANT'::table_status,
                       session_expires_at = NULL,
                       session_extended = FALSE,
                       waiter_alert_sent = FALSE,
                       is_active = TRUE
                """);
    }

    @Test
    void crossGuestCannotCancelOrPayAnotherGuestsOrder() throws Exception {
        MvcResult enterRes = mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"QR_T01_4821\"}"))
                .andExpect(status().isOk())
                .andReturn();

        JsonNode tableJson = objectMapper.readTree(enterRes.getResponse().getContentAsString());
        int tableId = tableJson.get("tableId").asInt();
        String ownerGuest = tableJson.get("guestSessionId").asText();

        Integer espressoId = jdbc.queryForObject(
                "SELECT item_id FROM menu_item WHERE name = 'Espresso'", Integer.class);

        MvcResult orderRes = mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"%s","items":[{"itemId":%d,"quantity":1,"sizeCode":"S"}]}
                                """.formatted(tableId, ownerGuest, espressoId)))
                .andExpect(status().isCreated())
                .andReturn();

        int orderId = objectMapper.readTree(orderRes.getResponse().getContentAsString()).get("orderId").asInt();

        mockMvc.perform(post("/api/orders/" + orderId + "/cancel")
                        .param("guestSessionId", "attacker-guest-session"))
                .andExpect(status().is4xxClientError());

        mockMvc.perform(post("/api/payments/simulate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"orderId":%d,"guestSessionId":"attacker-guest-session","cardHolderName":"Attacker","cardNumber":"4242424242424242","expiry":"12/29","cvv":"123"}
                                """.formatted(orderId)))
                .andExpect(status().is4xxClientError());
    }

    @Test
    void inactiveTableRejectsBothEntryAndOrderCreation() throws Exception {
        Integer t10Id = jdbc.queryForObject(
                "SELECT table_id FROM cafe_table WHERE table_number = 'T10'", Integer.class);
        Integer espressoId = jdbc.queryForObject(
                "SELECT item_id FROM menu_item WHERE name = 'Espresso'", Integer.class);
        String qrT10 = jdbc.queryForObject(
                "SELECT qr_token FROM cafe_table WHERE table_id = ?", String.class, t10Id);

        jdbc.update("UPDATE cafe_table SET is_active = FALSE WHERE table_id = ?", t10Id);

        mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"" + qrT10 + "\"}"))
                .andExpect(status().is4xxClientError());

        mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"unseated-guest","items":[{"itemId":%d,"quantity":1,"sizeCode":"S"}]}
                                """.formatted(t10Id, espressoId)))
                .andExpect(status().is4xxClientError());
    }

    @Test
    void nonExistentEntitiesReturnNotFoundAndEmptyAiQueryIsValidated() throws Exception {
        mockMvc.perform(get("/api/orders/999999")
                        .param("guestSessionId", "any-guest"))
                .andExpect(status().isNotFound());

        MvcResult loginRes = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"Gcem@smartcafe.com\",\"password\":\"manager123\"}"))
                .andExpect(status().isOk())
                .andReturn();
        String managerToken = objectMapper.readTree(loginRes.getResponse().getContentAsString())
                .get("accessToken").asText();

        mockMvc.perform(delete("/api/admin/menu/999999")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken))
                .andExpect(status().isNotFound());

        mockMvc.perform(put("/api/admin/menu/999999")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "name": "Ghost Item",
                                  "category": "Hot Coffee",
                                  "price": 100.00,
                                  "description": "Non-existent item update test",
                                  "calories": 50,
                                  "ingredients": "Coffee, water",
                                  "removableIngredients": [],
                                  "stockQuantity": 5,
                                  "lowStockThreshold": 2,
                                  "isAvailable": true
                                }
                                """))
                .andExpect(status().isNotFound());

        Integer t01Id = jdbc.queryForObject(
                "SELECT table_id FROM cafe_table WHERE table_number = 'T01'", Integer.class);
        mockMvc.perform(post("/api/ai/recommend")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"ai-empty-test","query":"   ","selectedAllergens":[]}
                                """.formatted(t01Id)))
                .andExpect(status().isBadRequest());
    }
}
