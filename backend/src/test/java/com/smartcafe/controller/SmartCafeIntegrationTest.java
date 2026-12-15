package com.smartcafe.controller;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.smartcafe.entity.MenuItem;
import com.smartcafe.scheduler.OrderExpirationScheduler;
import com.smartcafe.scheduler.TableSessionAlertScheduler;
import com.smartcafe.service.AllergenSafetyFilter;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.endsWith;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class SmartCafeIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private OrderExpirationScheduler orderExpirationScheduler;

    @Autowired
    private TableSessionAlertScheduler tableSessionAlertScheduler;

    @Autowired
    private AllergenSafetyFilter allergenSafetyFilter;

    @BeforeEach
    void resetDatabase() {
        jdbc.execute("TRUNCATE TABLE ai_chat_log, payment, order_item, orders RESTART IDENTITY CASCADE");
        jdbc.update("""
                UPDATE cafe_table
                   SET status = 'VACANT'::table_status,
                       session_expires_at = NULL,
                       session_extended = FALSE,
                       waiter_alert_sent = FALSE,
                       is_active = TRUE
                """);
        jdbc.update("UPDATE cafe_table SET qr_token = 'QR_T12_8472', fallback_code = '8472' WHERE table_number = 'T12'");
        jdbc.update("DELETE FROM menu_item WHERE item_id > 19");
        jdbc.update("UPDATE menu_item SET image_url = NULL WHERE item_id <= 19");
        jdbc.update("UPDATE menu_item SET stock_quantity = 40, is_available = TRUE WHERE name = 'Espresso'");
        jdbc.update("UPDATE menu_item SET stock_quantity = 28, is_available = TRUE WHERE name = 'Classic Latte'");
        jdbc.update("UPDATE menu_item SET stock_quantity = 24, is_available = TRUE WHERE name = 'Cappuccino'");
        jdbc.update("UPDATE menu_item SET stock_quantity = 35, is_available = TRUE WHERE name = 'Americano'");
        jdbc.update("UPDATE menu_item SET stock_quantity = 20, is_available = TRUE WHERE name = 'Lemonade & Mint'");
        jdbc.update("UPDATE menu_item SET stock_quantity = 3,  is_available = TRUE WHERE name = 'San Sebastian Cheesecake'");
        jdbc.update("UPDATE menu_item SET stock_quantity = 4,  is_available = TRUE WHERE name = 'Cinnamon Roll'");
        jdbc.update("UPDATE menu_item SET stock_quantity = 0,  is_available = FALSE WHERE name = 'Almond Croissant'");
        jdbc.update("DELETE FROM menu_item_allergen WHERE item_id = (SELECT item_id FROM menu_item WHERE name = 'Espresso')");
        jdbc.update("UPDATE menu_item_allergen SET contains_trace = FALSE");
    }

    // Scenarios 1-4: Initial seed data and schema consistency
    @Test
    void seedDataAndSchemaMatchSpecification() throws Exception {
        MvcResult tablesRes = mockMvc.perform(get("/api/tables/map"))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode tables = objectMapper.readTree(tablesRes.getResponse().getContentAsString());
        assertThat(tables).hasSize(12);

        int cap2 = 0;
        int cap4 = 0;
        int totalCap = 0;
        for (JsonNode t : tables) {
            assertThat(t.get("status").asText()).isEqualTo("VACANT");
            int cap = t.get("capacity").asInt();
            totalCap += cap;
            if (cap == 2) cap2++;
            if (cap == 4) cap4++;
        }
        assertThat(cap2).isEqualTo(4);
        assertThat(cap4).isEqualTo(8);
        assertThat(totalCap).isEqualTo(40);

        List<String> staffEmails = jdbc.queryForList("SELECT email FROM staff_user ORDER BY user_id", String.class);
        assertThat(staffEmails).containsExactlyInAnyOrder(
                "Gcem@smartcafe.com",
                "Maksu@smartcafe.com",
                "Satasalan@smartcafe.com",
                "Mefe@smartcafe.com",
                "Yduzgun@smartcafe.com");

        MvcResult menuRes = mockMvc.perform(get("/api/menu"))
                .andExpect(status().isOk())
                .andReturn();
        JsonNode menu = objectMapper.readTree(menuRes.getResponse().getContentAsString());
        assertThat(menu).hasSize(19);

        Map<String, JsonNode> byName = new java.util.HashMap<>();
        for (JsonNode item : menu) {
            byName.put(item.get("name").asText(), item);
        }

        assertThat(byName.get("Almond Croissant").get("stockQuantity").asInt()).isZero();
        assertThat(byName.get("Almond Croissant").get("isAvailable").asBoolean()).isFalse();
        assertThat(byName.get("San Sebastian Cheesecake").get("stockQuantity").asInt()).isEqualTo(3);
        assertThat(byName.get("Cinnamon Roll").get("stockQuantity").asInt()).isEqualTo(4);

        for (String coffee : List.of("Classic Latte", "Cappuccino", "Americano", "Iced Oat Latte",
                "Iced Caramel Macchiato", "Matcha Latte", "Iced Soy Latte")) {
            JsonNode sizes = byName.get(coffee).get("sizes");
            assertThat(sizes).hasSize(3);
            assertThat(sizes.get(0).get("sizeCode").asText()).isEqualTo("S");
            assertThat(sizes.get(0).get("priceDelta").decimalValue()).isEqualByComparingTo("0.00");
            assertThat(sizes.get(1).get("sizeCode").asText()).isEqualTo("M");
            assertThat(sizes.get(1).get("priceDelta").decimalValue()).isEqualByComparingTo("20.00");
            assertThat(sizes.get(2).get("sizeCode").asText()).isEqualTo("L");
            assertThat(sizes.get(2).get("priceDelta").decimalValue()).isEqualByComparingTo("40.00");
        }

        JsonNode espressoSizes = byName.get("Espresso").get("sizes");
        assertThat(espressoSizes).hasSize(2);
        assertThat(espressoSizes.get(0).get("sizeLabel").asText()).isEqualTo("Single");
        assertThat(espressoSizes.get(0).get("priceDelta").decimalValue()).isEqualByComparingTo("0.00");
        assertThat(espressoSizes.get(1).get("sizeLabel").asText()).isEqualTo("Double");
        assertThat(espressoSizes.get(1).get("priceDelta").decimalValue()).isEqualByComparingTo("35.00");
    }

    // Scenarios 5-9: Auth, JWT, and RBAC
    @Test
    void allFiveStaffAccountsLoginAndRbacIsEnforced() throws Exception {
        String managerToken = login("Gcem@smartcafe.com", "manager123", "MANAGER");
        String baristaToken = login("Maksu@smartcafe.com", "barista123", "BARISTA");
        String waiter1Token = login("Satasalan@smartcafe.com", "waiter123", "WAITER");
        login("Mefe@smartcafe.com", "waiter123", "WAITER");
        login("Yduzgun@smartcafe.com", "waiter123", "WAITER");

        // Wrong password -> 401
        mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"Gcem@smartcafe.com\",\"password\":\"wrongpass\"}"))
                .andExpect(status().isUnauthorized());

        // Unauthenticated -> 401
        mockMvc.perform(get("/api/admin/summary/daily")).andExpect(status().isUnauthorized());
        mockMvc.perform(get("/api/barista/orders")).andExpect(status().isUnauthorized());
        mockMvc.perform(get("/api/waiter/alerts")).andExpect(status().isUnauthorized());

        // Cross-role restrictions -> 403
        mockMvc.perform(get("/api/admin/summary/daily")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiter1Token))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/barista/orders")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiter1Token))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/admin/summary/daily")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + baristaToken))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/waiter/alerts")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + baristaToken))
                .andExpect(status().isForbidden());

        // Manager can access admin, barista, and waiter routes
        mockMvc.perform(get("/api/admin/summary/daily")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalTables").value(12));
        mockMvc.perform(get("/api/barista/orders")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken))
                .andExpect(status().isOk());
        mockMvc.perform(get("/api/waiter/alerts")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken))
                .andExpect(status().isOk());
    }

    // Scenarios 10-13: Allergen separation (PEANUTS vs TREE_NUTS), contains_trace, CRUD, and image upload
    @Test
    void menuAllergenSeparationTraceAndImageUpload() throws Exception {
        String managerToken = login("Gcem@smartcafe.com", "manager123", "MANAGER");

        // PEANUTS excludes peanut items but keeps TREE_NUTS items
        mockMvc.perform(get("/api/menu").param("excludeAllergens", "PEANUTS"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[*].name", not(hasItem("Peanut Butter Cookie"))))
                .andExpect(jsonPath("$[*].name", not(hasItem("Peanut Butter Oat Bar"))))
                .andExpect(jsonPath("$[*].name", hasItem("Hazelnut Brownie")))
                .andExpect(jsonPath("$[*].name", hasItem("Basil Mozzarella Sandwich")));

        // TREE_NUTS excludes tree-nut items but keeps PEANUTS items
        mockMvc.perform(get("/api/menu").param("excludeAllergens", "TREE_NUTS"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[*].name", not(hasItem("Almond Croissant"))))
                .andExpect(jsonPath("$[*].name", not(hasItem("Hazelnut Brownie"))))
                .andExpect(jsonPath("$[*].name", not(hasItem("Basil Mozzarella Sandwich"))))
                .andExpect(jsonPath("$[*].name", hasItem("Peanut Butter Cookie")))
                .andExpect(jsonPath("$[*].name", hasItem("Peanut Butter Oat Bar")));

        // Mark Espresso as contains_trace=TRUE for DAIRY -> both /api/menu and AllergenSafetyFilter must exclude it
        jdbc.update("""
                INSERT INTO menu_item_allergen (item_id, allergen_id, contains_trace)
                SELECT m.item_id, a.allergen_id, TRUE
                  FROM menu_item m, allergen a
                 WHERE m.name = 'Espresso' AND a.badge_code = 'DAIRY'
                ON CONFLICT (item_id, allergen_id) DO UPDATE SET contains_trace = TRUE
                """);

        mockMvc.perform(get("/api/menu")
                        .param("category", "Hot Coffee")
                        .param("excludeAllergens", "DAIRY"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[*].name", hasItem("Americano")))
                .andExpect(jsonPath("$[*].name", not(hasItem("Classic Latte"))))
                .andExpect(jsonPath("$[*].name", not(hasItem("Espresso"))));

        List<MenuItem> aiSafe = allergenSafetyFilter.filterSafeOrderableItems(List.of("DAIRY"));
        assertThat(aiSafe).extracting(MenuItem::getName).doesNotContain("Espresso", "Classic Latte");

        // Manager create & update menu item
        String createBody = """
                {
                  "name": "Cold Brew Tonic",
                  "category": "Iced Drinks",
                  "price": 190.00,
                  "description": "Chilled cold brew over tonic water.",
                  "calories": 60,
                  "ingredients": "Cold brew coffee, tonic water, ice",
                  "removableIngredients": ["Ice"],
                  "stockQuantity": 15,
                  "lowStockThreshold": 5,
                  "isAvailable": true
                }
                """;
        MvcResult created = mockMvc.perform(post("/api/admin/menu")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(createBody))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.name").value("Cold Brew Tonic"))
                .andReturn();
        int createdId = objectMapper.readTree(created.getResponse().getContentAsString()).get("itemId").asInt();

        String updateBody = """
                {
                  "name": "Cold Brew Tonic",
                  "category": "Iced Drinks",
                  "price": 195.00,
                  "description": "Updated description",
                  "calories": 65,
                  "ingredients": "Cold brew coffee, tonic water, lime, ice",
                  "removableIngredients": ["Ice", "Lime"],
                  "stockQuantity": 18,
                  "lowStockThreshold": 5,
                  "isAvailable": true
                }
                """;
        mockMvc.perform(put("/api/admin/menu/" + createdId)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(updateBody))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.price").value(195.0));

        mockMvc.perform(patch("/api/admin/menu/" + createdId + "/availability")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"isAvailable\":false}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.isAvailable").value(false));

        // Unsupported extension/MIME (.txt) -> 400
        MockMultipartFile txtFile = new MockMultipartFile(
                "file", "malware.txt", "text/plain", "not an image".getBytes(StandardCharsets.UTF_8));
        mockMvc.perform(multipart("/api/admin/menu/" + createdId + "/image")
                        .file(txtFile)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken))
                .andExpect(status().isBadRequest());

        // Spoofed MIME with fake magic bytes -> 400
        MockMultipartFile fakePng = new MockMultipartFile(
                "file", "fake.png", "image/png", "MZ_FAKE_EXE_BYTES".getBytes(StandardCharsets.UTF_8));
        mockMvc.perform(multipart("/api/admin/menu/" + createdId + "/image")
                        .file(fakePng)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken))
                .andExpect(status().isBadRequest());

        // Valid PNG -> 200 & GET /uploads/menu/... -> 200
        byte[] pngBytes = new byte[]{(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00};
        MockMultipartFile pngFile = new MockMultipartFile("file", "drink.png", "image/png", pngBytes);
        MvcResult pngRes = mockMvc.perform(multipart("/api/admin/menu/" + createdId + "/image")
                        .file(pngFile)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andReturn();
        String pngUrl = objectMapper.readTree(pngRes.getResponse().getContentAsString()).get("imageUrl").asText();
        assertThat(pngUrl).startsWith("/uploads/menu/").endsWith(".png");
        mockMvc.perform(get(pngUrl)).andExpect(status().isOk());

        // Valid JPEG -> 200 & GET /uploads/menu/... -> 200
        byte[] jpgBytes = new byte[]{(byte) 0xFF, (byte) 0xD8, (byte) 0xFF, (byte) 0xE0, 0x00, 0x10};
        MockMultipartFile jpgFile = new MockMultipartFile("file", "drink.jpg", "image/jpeg", jpgBytes);
        MvcResult jpgRes = mockMvc.perform(multipart("/api/admin/menu/" + createdId + "/image")
                        .file(jpgFile)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andReturn();
        String jpgUrl = objectMapper.readTree(jpgRes.getResponse().getContentAsString()).get("imageUrl").asText();
        assertThat(jpgUrl).startsWith("/uploads/menu/").endsWith(".jpg");
        mockMvc.perform(get(jpgUrl)).andExpect(status().isOk());

        mockMvc.perform(delete("/api/admin/menu/" + createdId)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken))
                .andExpect(status().isNoContent());
    }

    // Scenarios 14-18 & 20: Table session, 5+3 min timer, multi-guest non-reset, waiter alerts, QR rotation
    @Test
    void tableSessionMultiGuestExtendAlertsAndQrRotation() throws Exception {
        String waiterToken = login("Satasalan@smartcafe.com", "waiter123", "WAITER");
        String baristaToken = login("Maksu@smartcafe.com", "barista123", "BARISTA");
        String managerToken = login("Gcem@smartcafe.com", "manager123", "MANAGER");

        // Scenario 14: Enter T01 via 4-digit fallbackCode "4821"
        Instant beforeEnter = Instant.now();
        MvcResult r1 = mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"fallbackCode\":\"4821\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.tableNumber").value("T01"))
                .andExpect(jsonPath("$.status").value("OCCUPIED"))
                .andExpect(jsonPath("$.sessionExtended").value(false))
                .andExpect(jsonPath("$.waiterAlertSent").value(false))
                .andExpect(jsonPath("$.sessionExpiresAt", endsWith("Z")))
                .andReturn();

        JsonNode t1 = objectMapper.readTree(r1.getResponse().getContentAsString());
        int t01Id = t1.get("tableId").asInt();
        Instant firstExpiresAt = Instant.parse(t1.get("sessionExpiresAt").asText());
        String guest1 = t1.get("guestSessionId").asText();
        assertThat(firstExpiresAt).isBetween(
                beforeEnter.plus(4, ChronoUnit.MINUTES),
                Instant.now().plus(6, ChronoUnit.MINUTES));

        // Scenarios 15 & 18: Backdate timer & set waiterAlertSent=true; 2nd guest scanning QR does NOT reset either
        Instant adjustedExpiry = firstExpiresAt.minus(2, ChronoUnit.MINUTES);
        jdbc.update("UPDATE cafe_table SET session_expires_at = ?, waiter_alert_sent = TRUE WHERE table_id = ?",
                java.sql.Timestamp.from(adjustedExpiry), t01Id);

        MvcResult r2 = mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"QR_T01_4821\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("OCCUPIED"))
                .andExpect(jsonPath("$.waiterAlertSent").value(true))
                .andReturn();
        JsonNode t2 = objectMapper.readTree(r2.getResponse().getContentAsString());
        assertThat(t2.get("guestSessionId").asText()).isNotEqualTo(guest1);
        assertThat(Instant.parse(t2.get("sessionExpiresAt").asText())).isEqualTo(adjustedExpiry.truncatedTo(ChronoUnit.SECONDS));

        // Scenario 16: First extend +3 min -> 200, second -> 409
        MvcResult ext1 = mockMvc.perform(post("/api/tables/" + t01Id + "/extend"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.sessionExtended").value(true))
                .andReturn();
        Instant extendedExpiresAt = Instant.parse(
                objectMapper.readTree(ext1.getResponse().getContentAsString()).get("sessionExpiresAt").asText());
        assertThat(extendedExpiresAt).isEqualTo(adjustedExpiry.plus(3, ChronoUnit.MINUTES).truncatedTo(ChronoUnit.SECONDS));

        mockMvc.perform(post("/api/tables/" + t01Id + "/extend"))
                .andExpect(status().isConflict());

        // Scenario 17: TableSessionAlertScheduler alerts Waiter (/api/waiter/alerts) and NOT Barista (/api/barista/orders)
        MvcResult enterT03 = mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"QR_T03_2615\"}"))
                .andExpect(status().isOk())
                .andReturn();
        int t03Id = objectMapper.readTree(enterT03.getResponse().getContentAsString()).get("tableId").asInt();
        jdbc.update("UPDATE cafe_table SET session_expires_at = ? WHERE table_id = ?",
                java.sql.Timestamp.from(Instant.now().minus(1, ChronoUnit.MINUTES)), t03Id);

        assertThat(tableSessionAlertScheduler.flagExpiredTableSessions()).isEqualTo(1);

        mockMvc.perform(get("/api/waiter/alerts")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[*].tableId", hasItem(t03Id)));
        mockMvc.perform(get("/api/barista/orders")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + baristaToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(0));

        // Scenario 20: Rotate QR on T12; old QR token and old fallback code both return 404
        Integer t12Id = jdbc.queryForObject("SELECT table_id FROM cafe_table WHERE table_number = 'T12'", Integer.class);
        MvcResult rotRes = mockMvc.perform(post("/api/admin/tables/" + t12Id + "/rotate-qr")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.fallbackCode").value(not("8472")))
                .andExpect(jsonPath("$.qrToken").value(not("QR_T12_8472")))
                .andExpect(jsonPath("$.qrRotatedAt", endsWith("Z")))
                .andReturn();
        String newQr = objectMapper.readTree(rotRes.getResponse().getContentAsString()).get("qrToken").asText();

        mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"QR_T12_8472\"}"))
                .andExpect(status().isNotFound());
        mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"fallbackCode\":\"8472\"}"))
                .andExpect(status().isNotFound());
        mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"" + newQr + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.tableNumber").value("T12"));
    }

    // Scenarios 21-27 & 29: Server pricing, validation, atomic rollback, multi-guest, cancel, payment retry
    @Test
    void serverPricingAtomicRollbackMultiGuestAndPaymentRetry() throws Exception {
        MvcResult enter1 = mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"fallbackCode\":\"7394\"}"))
                .andExpect(status().isOk())
                .andReturn();
        int tableId = objectMapper.readTree(enter1.getResponse().getContentAsString()).get("tableId").asInt();
        String guest1 = objectMapper.readTree(enter1.getResponse().getContentAsString()).get("guestSessionId").asText();

        MvcResult enter2 = mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"QR_T02_7394\"}"))
                .andExpect(status().isOk())
                .andReturn();
        String guest2 = objectMapper.readTree(enter2.getResponse().getContentAsString()).get("guestSessionId").asText();
        assertThat(guest2).isNotEqualTo(guest1);

        Integer latteId = jdbc.queryForObject("SELECT item_id FROM menu_item WHERE name = 'Classic Latte'", Integer.class);
        Integer espressoId = jdbc.queryForObject("SELECT item_id FROM menu_item WHERE name = 'Espresso'", Integer.class);
        Integer cheesecakeId = jdbc.queryForObject("SELECT item_id FROM menu_item WHERE name = 'San Sebastian Cheesecake'", Integer.class);
        Integer almondCroissantId = jdbc.queryForObject("SELECT item_id FROM menu_item WHERE name = 'Almond Croissant'", Integer.class);
        Integer oatMilkId = jdbc.queryForObject("SELECT addon_id FROM menu_add_on WHERE name = 'Oat Milk'", Integer.class);
        Integer extraShotId = jdbc.queryForObject("SELECT addon_id FROM menu_add_on WHERE name = 'Extra Espresso Shot'", Integer.class);

        // Scenario 22: customerNote > 200 chars -> 400
        mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"%s","customerNote":"%s","items":[{"itemId":%d,"quantity":1}]}
                                """.formatted(tableId, guest1, "a".repeat(201), espressoId)))
                .andExpect(status().isBadRequest());

        // Scenario 23a: Out-of-stock item -> 409
        mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"%s","items":[{"itemId":%d,"quantity":1}]}
                                """.formatted(tableId, guest1, almondCroissantId)))
                .andExpect(status().isConflict());

        // Scenario 23b: Partial insufficient stock (Espresso ok, Cheesecake stock 3 < 4) -> 409 AND Espresso stock rolls back!
        mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "tableId": %d,
                                  "guestSessionId": "%s",
                                  "items": [
                                    {"itemId": %d, "quantity": 2, "sizeCode": "S"},
                                    {"itemId": %d, "quantity": 4}
                                  ]
                                }
                                """.formatted(tableId, guest1, espressoId, cheesecakeId)))
                .andExpect(status().isConflict());
        assertThat(jdbc.queryForObject("SELECT stock_quantity FROM menu_item WHERE item_id = ?", Integer.class, espressoId))
                .isEqualTo(40);

        // Scenario 21: Exact server-side calculation:
        // Classic Latte (180) + Large (+40) + Oat Milk (+45) + Extra Shot (+50) = 315 * 2 = 630.00
        // Espresso (120) + Double M (+35) = 155.00 -> Total = 785.00
        MvcResult order1Res = mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "tableId": %d,
                                  "guestSessionId": "%s",
                                  "guestLabel": "Misafir-1",
                                  "customerNote": "Az süt köpüğü",
                                  "items": [
                                    {"itemId": %d, "quantity": 2, "sizeCode": "L", "addOnIds": [%d, %d], "removedIngredients": ["Milk Foam"]},
                                    {"itemId": %d, "quantity": 1, "sizeCode": "M"}
                                  ]
                                }
                                """.formatted(tableId, guest1, latteId, oatMilkId, extraShotId, espressoId)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("UNDER_REVIEW"))
                .andExpect(jsonPath("$.totalAmount").value(785.0))
                .andExpect(jsonPath("$.items[0].lineTotal").value(630.0))
                .andExpect(jsonPath("$.items[0].sizeLabel").value("Large"))
                .andExpect(jsonPath("$.items[1].lineTotal").value(155.0))
                .andExpect(jsonPath("$.items[1].sizeLabel").value("Double"))
                .andExpect(jsonPath("$.remainingSeconds").value(org.hamcrest.Matchers.greaterThan(0)))
                .andExpect(jsonPath("$.createdAt", endsWith("Z")))
                .andExpect(jsonPath("$.expiresAt", endsWith("Z")))
                .andReturn();
        int order1Id = objectMapper.readTree(order1Res.getResponse().getContentAsString()).get("orderId").asInt();

        // Scenario 24: Second UNDER_REVIEW cart for same guest1 -> 409
        mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"%s","items":[{"itemId":%d,"quantity":1}]}
                                """.formatted(tableId, guest1, espressoId)))
                .andExpect(status().isConflict());

        // Scenario 25: Different guest2 on the same table places & pays own order independently
        MvcResult order2Res = mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"%s","guestLabel":"Misafir-2","items":[{"itemId":%d,"quantity":1,"sizeCode":"S"}]}
                                """.formatted(tableId, guest2, espressoId)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.totalAmount").value(120.0))
                .andReturn();
        int order2Id = objectMapper.readTree(order2Res.getResponse().getContentAsString()).get("orderId").asInt();

        // Scenario 29: Invalid Luhn, expired MM/YY, invalid CVV, and 0000 decline card -> all 402 & keep UNDER_REVIEW
        mockMvc.perform(post("/api/payments/simulate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"orderId":%d,"guestSessionId":"%s","cardHolderName":"Test","cardNumber":"4242424242424243","expiry":"12/29","cvv":"123"}
                                """.formatted(order1Id, guest1)))
                .andExpect(status().isPaymentRequired());
        mockMvc.perform(post("/api/payments/simulate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"orderId":%d,"guestSessionId":"%s","cardHolderName":"Test","cardNumber":"4242424242424242","expiry":"01/20","cvv":"123"}
                                """.formatted(order1Id, guest1)))
                .andExpect(status().isPaymentRequired());
        mockMvc.perform(post("/api/payments/simulate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"orderId":%d,"guestSessionId":"%s","cardHolderName":"Test","cardNumber":"4242424242424242","expiry":"12/29","cvv":"12"}
                                """.formatted(order1Id, guest1)))
                .andExpect(status().isPaymentRequired());
        mockMvc.perform(post("/api/payments/simulate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"orderId":%d,"guestSessionId":"%s","cardHolderName":"Test","cardNumber":"%s","expiry":"12/29","cvv":"123"}
                                """.formatted(order1Id, guest1, validLuhnEndingIn0000())))
                .andExpect(status().isPaymentRequired())
                .andExpect(jsonPath("$.details.txStatus").value("DECLINED"));

        Integer declinedCount = jdbc.queryForObject(
                "SELECT count(*) FROM payment WHERE order_id = ? AND tx_status = 'DECLINED'", Integer.class, order1Id);
        assertThat(declinedCount).isEqualTo(4);

        // Retry with valid Luhn card -> 200 APPROVED, PAID, sessionExpiresAt = null
        mockMvc.perform(post("/api/payments/simulate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"orderId":%d,"guestSessionId":"%s","cardHolderName":"Test","cardNumber":"4242 4242 4242 4242","expiry":"12/29","cvv":"123"}
                                """.formatted(order1Id, guest1)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.txStatus").value("APPROVED"))
                .andExpect(jsonPath("$.orderStatus").value("PAID"))
                .andExpect(jsonPath("$.paidAt", endsWith("Z")));

        mockMvc.perform(get("/api/tables/" + tableId))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.sessionExpiresAt").doesNotExist());

        // Paying already PAID order1Id again -> 409 Conflict
        mockMvc.perform(post("/api/payments/simulate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"orderId":%d,"guestSessionId":"%s","cardHolderName":"Test","cardNumber":"4242424242424242","expiry":"12/29","cvv":"123"}
                                """.formatted(order1Id, guest1)))
                .andExpect(status().isConflict());

        // Guest2 also pays independently
        mockMvc.perform(post("/api/payments/simulate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"orderId":%d,"guestSessionId":"%s","cardHolderName":"Guest2","cardNumber":"4242424242424242","expiry":"12/29","cvv":"999"}
                                """.formatted(order2Id, guest2)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.orderStatus").value("PAID"));

        // Scenarios 26 & 27: Guest1 places an additional order while first is PAID, then cancels and stock is restored
        int espressoBeforeExtra = jdbc.queryForObject(
                "SELECT stock_quantity FROM menu_item WHERE item_id = ?", Integer.class, espressoId);
        MvcResult extraRes = mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"%s","items":[{"itemId":%d,"quantity":3,"sizeCode":"S"}]}
                                """.formatted(tableId, guest1, espressoId)))
                .andExpect(status().isCreated())
                .andReturn();
        int extraOrderId = objectMapper.readTree(extraRes.getResponse().getContentAsString()).get("orderId").asInt();
        assertThat(jdbc.queryForObject("SELECT stock_quantity FROM menu_item WHERE item_id = ?", Integer.class, espressoId))
                .isEqualTo(espressoBeforeExtra - 3);

        mockMvc.perform(post("/api/orders/" + extraOrderId + "/cancel")
                        .param("guestSessionId", guest1))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CANCELLED"));
        assertThat(jdbc.queryForObject("SELECT stock_quantity FROM menu_item WHERE item_id = ?", Integer.class, espressoId))
                .isEqualTo(espressoBeforeExtra);
    }

    // Scenarios 19, 28, 30, 32: Waiter VACANT lock across all statuses, Barista->Waiter workflow, expiration, summary
    @Test
    void waiterVacantLockAcrossAllStatusesAndOrderWorkflow() throws Exception {
        String managerToken = login("Gcem@smartcafe.com", "manager123", "MANAGER");
        String baristaToken = login("Maksu@smartcafe.com", "barista123", "BARISTA");
        String waiterToken = login("Satasalan@smartcafe.com", "waiter123", "WAITER");

        // Keep T05 occupied so daily summary shows occupiedTables >= 1
        mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"QR_T05_3149\"}"))
                .andExpect(status().isOk());

        // Enter T04
        MvcResult enterT04 = mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"QR_T04_8503\"}"))
                .andExpect(status().isOk())
                .andReturn();
        int t04Id = objectMapper.readTree(enterT04.getResponse().getContentAsString()).get("tableId").asInt();
        String guestT04 = objectMapper.readTree(enterT04.getResponse().getContentAsString()).get("guestSessionId").asText();

        Integer espressoId = jdbc.queryForObject("SELECT item_id FROM menu_item WHERE name = 'Espresso'", Integer.class);
        MvcResult orderRes = mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"%s","items":[{"itemId":%d,"quantity":2,"sizeCode":"M"}]}
                                """.formatted(t04Id, guestT04, espressoId)))
                .andExpect(status().isCreated())
                .andReturn();
        int orderId = objectMapper.readTree(orderRes.getResponse().getContentAsString()).get("orderId").asInt();

        // 1) UNDER_REVIEW -> vacant 409, barista UNDER_REVIEW -> READY 409
        mockMvc.perform(patch("/api/waiter/tables/" + t04Id + "/vacant")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isConflict());
        mockMvc.perform(patch("/api/barista/orders/" + orderId + "/status")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + baristaToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"READY\"}"))
                .andExpect(status().isConflict());

        // Pay order -> PAID (2 * 155 = 310.00)
        mockMvc.perform(post("/api/payments/simulate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"orderId":%d,"guestSessionId":"%s","cardHolderName":"A","cardNumber":"4242424242424242","expiry":"12/29","cvv":"123"}
                                """.formatted(orderId, guestT04)))
                .andExpect(status().isOk());

        // 2) PAID -> vacant 409, invalid PAID -> SERVED (waiter) 409, invalid PAID -> READY (barista) 409
        mockMvc.perform(patch("/api/waiter/tables/" + t04Id + "/vacant")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isConflict());
        mockMvc.perform(patch("/api/waiter/orders/" + orderId + "/serve")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isConflict());
        mockMvc.perform(patch("/api/barista/orders/" + orderId + "/status")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + baristaToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"READY\"}"))
                .andExpect(status().isConflict());

        // 3) PREPARING -> vacant 409
        mockMvc.perform(patch("/api/barista/orders/" + orderId + "/status")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + baristaToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"PREPARING\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("PREPARING"));
        mockMvc.perform(patch("/api/waiter/tables/" + t04Id + "/vacant")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isConflict());

        // 4) READY -> vacant 409
        mockMvc.perform(patch("/api/barista/orders/" + orderId + "/status")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + baristaToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"READY\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("READY"));
        mockMvc.perform(patch("/api/waiter/tables/" + t04Id + "/vacant")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isConflict());

        // 5) SERVED -> vacant 200
        mockMvc.perform(patch("/api/waiter/orders/" + orderId + "/serve")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("SERVED"));
        mockMvc.perform(patch("/api/waiter/tables/" + t04Id + "/vacant")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("VACANT"))
                .andExpect(jsonPath("$.sessionExtended").value(false))
                .andExpect(jsonPath("$.waiterAlertSent").value(false))
                .andExpect(jsonPath("$.sessionExpiresAt").doesNotExist());

        // Scenario 28 & vacant allowed when only EXPIRED or CANCELLED orders exist
        MvcResult enterT06 = mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"QR_T06_6927\"}"))
                .andExpect(status().isOk())
                .andReturn();
        int t06Id = objectMapper.readTree(enterT06.getResponse().getContentAsString()).get("tableId").asInt();
        String guestT06 = objectMapper.readTree(enterT06.getResponse().getContentAsString()).get("guestSessionId").asText();

        MvcResult expOrderRes = mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"%s","items":[{"itemId":%d,"quantity":4,"sizeCode":"S"}]}
                                """.formatted(t06Id, guestT06, espressoId)))
                .andExpect(status().isCreated())
                .andReturn();
        int expOrderId = objectMapper.readTree(expOrderRes.getResponse().getContentAsString()).get("orderId").asInt();
        jdbc.update("UPDATE orders SET expires_at = ? WHERE order_id = ?",
                java.sql.Timestamp.from(Instant.now().minus(1, ChronoUnit.MINUTES)), expOrderId);

        assertThat(orderExpirationScheduler.expireOverdueOrders()).isEqualTo(1);
        assertThat(jdbc.queryForObject("SELECT stock_quantity FROM menu_item WHERE item_id = ?", Integer.class, espressoId))
                .isEqualTo(38); // 40 - 2 (served orderId)
        mockMvc.perform(get("/api/orders/" + expOrderId)
                        .param("guestSessionId", guestT06))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("EXPIRED"))
                .andExpect(jsonPath("$.remainingSeconds").value(0));
        mockMvc.perform(patch("/api/waiter/tables/" + t06Id + "/vacant")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("VACANT"));

        // CANCELLED order also permits vacant
        MvcResult enterT07 = mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"QR_T07_5482\"}"))
                .andExpect(status().isOk())
                .andReturn();
        int t07Id = objectMapper.readTree(enterT07.getResponse().getContentAsString()).get("tableId").asInt();
        String guestT07 = objectMapper.readTree(enterT07.getResponse().getContentAsString()).get("guestSessionId").asText();
        MvcResult cancelRes = mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"%s","items":[{"itemId":%d,"quantity":1,"sizeCode":"S"}]}
                                """.formatted(t07Id, guestT07, espressoId)))
                .andExpect(status().isCreated())
                .andReturn();
        int cancelOrderId = objectMapper.readTree(cancelRes.getResponse().getContentAsString()).get("orderId").asInt();
        mockMvc.perform(post("/api/orders/" + cancelOrderId + "/cancel")
                        .param("guestSessionId", guestT07))
                .andExpect(status().isOk());
        mockMvc.perform(patch("/api/waiter/tables/" + t07Id + "/vacant")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("VACANT"));

        // Scenario 32: Daily summary
        mockMvc.perform(get("/api/admin/summary/daily")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalOrders").value(1))
                .andExpect(jsonPath("$.totalRevenue").value(310.0))
                .andExpect(jsonPath("$.occupiedTables").value(1))
                .andExpect(jsonPath("$.lowStockItems[*].name", hasItem("San Sebastian Cheesecake")))
                .andExpect(jsonPath("$.lowStockItems[*].name", hasItem("Cinnamon Roll")));
    }

    // Scenario 31: AI allergen safety, stock-0 exclusion, and per-guest history isolation
    @Test
    void aiAssistantAllergenSafetyStockFilterAndGuestHistoryIsolation() throws Exception {
        Integer t01Id = jdbc.queryForObject("SELECT table_id FROM cafe_table WHERE table_number = 'T01'", Integer.class);

        mockMvc.perform(post("/api/ai/recommend")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "tableId": %d,
                                  "guestSessionId": "ai-guest-A",
                                  "query": "Soğuk kahve veya tatlı önerir misin?",
                                  "selectedAllergens": ["DAIRY", "PEANUTS"]
                                }
                                """.formatted(t01Id)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.allergenChecked").value(true))
                .andExpect(jsonPath("$.recommendedItems[*].name", not(hasItem("Classic Latte"))))
                .andExpect(jsonPath("$.recommendedItems[*].name", not(hasItem("Peanut Butter Cookie"))))
                .andExpect(jsonPath("$.recommendedItems[*].name", not(hasItem("Almond Croissant"))));

        mockMvc.perform(post("/api/ai/recommend")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "tableId": %d,
                                  "guestSessionId": "ai-guest-B",
                                  "query": "croissant or brownie",
                                  "selectedAllergens": ["TREE_NUTS"]
                                }
                                """.formatted(t01Id)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.allergenChecked").value(true))
                .andExpect(jsonPath("$.recommendedItems[*].name", not(hasItem("Almond Croissant"))))
                .andExpect(jsonPath("$.recommendedItems[*].name", not(hasItem("Hazelnut Brownie"))));

        // Isolated history per guestSessionId
        mockMvc.perform(get("/api/ai/history")
                        .param("tableId", String.valueOf(t01Id))
                        .param("guestSessionId", "ai-guest-A"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].guestSessionId").value("ai-guest-A"))
                .andExpect(jsonPath("$[0].allergenChecked").value(true))
                .andExpect(jsonPath("$[0].createdAt", endsWith("Z")));

        mockMvc.perform(get("/api/ai/history")
                        .param("tableId", String.valueOf(t01Id))
                        .param("guestSessionId", "ai-guest-B"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].guestSessionId").value("ai-guest-B"))
                .andExpect(jsonPath("$[0].allergenChecked").value(true));

        List<Map<String, Object>> logs = jdbc.queryForList("SELECT guest_session_id, allergen_checked FROM ai_chat_log");
        assertThat(logs).hasSize(2);
        assertThat(logs.stream().map(r -> (String) r.get("guest_session_id")).collect(Collectors.toSet()))
                .containsExactlyInAnyOrder("ai-guest-A", "ai-guest-B");
        assertThat(logs).allMatch(r -> Boolean.TRUE.equals(r.get("allergen_checked")));
    }

    @Test
    void mobileFeedbackFixesAreAllEnforced() throws Exception {
        String waiterToken = login("Satasalan@smartcafe.com", "waiter123", "WAITER");
        String baristaToken = login("Maksu@smartcafe.com", "barista123", "BARISTA");

        // Enter T08 and T09 with the same guestSessionId to test tableId filter & activeOrderCount
        String sharedGuest = "mobile-guest-xyz";
        MvcResult enterT08 = mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"QR_T08_9036\",\"guestSessionId\":\"" + sharedGuest + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.hasActiveOrder").value(false))
                .andExpect(jsonPath("$.activeOrderCount").value(0))
                .andReturn();
        int t08Id = objectMapper.readTree(enterT08.getResponse().getContentAsString()).get("tableId").asInt();

        MvcResult enterT09 = mockMvc.perform(post("/api/tables/enter")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qrToken\":\"QR_T09_1764\",\"guestSessionId\":\"" + sharedGuest + "\"}"))
                .andExpect(status().isOk())
                .andReturn();
        int t09Id = objectMapper.readTree(enterT09.getResponse().getContentAsString()).get("tableId").asInt();

        Integer latteId = jdbc.queryForObject("SELECT item_id FROM menu_item WHERE name = 'Classic Latte'", Integer.class);
        Integer espressoId = jdbc.queryForObject("SELECT item_id FROM menu_item WHERE name = 'Espresso'", Integer.class);
        Integer cheesecakeId = jdbc.queryForObject("SELECT item_id FROM menu_item WHERE name = 'San Sebastian Cheesecake'", Integer.class);

        // Order on T08 (Espresso M -> sizeLabel="Double", Cheesecake -> sizeLabel=null)
        MvcResult ordT08 = mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "tableId": %d,
                                  "guestSessionId": "%s",
                                  "items": [
                                    {"itemId": %d, "quantity": 1, "sizeCode": "M"},
                                    {"itemId": %d, "quantity": 1}
                                  ]
                                }
                                """.formatted(t08Id, sharedGuest, espressoId, cheesecakeId)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.remainingSeconds").value(org.hamcrest.Matchers.greaterThan(0)))
                .andExpect(jsonPath("$.items[0].sizeLabel").value("Double"))
                .andExpect(jsonPath("$.items[1].sizeLabel").value(org.hamcrest.Matchers.nullValue()))
                .andReturn();
        int ordT08Id = objectMapper.readTree(ordT08.getResponse().getContentAsString()).get("orderId").asInt();

        // Fix 1 (IDOR): GET /api/orders/{id} without guestSessionId -> 400, wrong guestSessionId -> 403, matching -> 200, Staff JWT -> 200
        MvcResult missingRes = mockMvc.perform(get("/api/orders/" + ordT08Id))
                .andExpect(status().isBadRequest())
                .andReturn();
        assertNoTurkishChars(missingRes.getResponse().getContentAsString());

        MvcResult wrongRes = mockMvc.perform(get("/api/orders/" + ordT08Id)
                        .param("guestSessionId", "other-guest"))
                .andExpect(status().isForbidden())
                .andReturn();
        assertNoTurkishChars(wrongRes.getResponse().getContentAsString());

        mockMvc.perform(get("/api/orders/" + ordT08Id)
                        .param("guestSessionId", sharedGuest))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.orderId").value(ordT08Id))
                .andExpect(jsonPath("$.items[0].sizeLabel").value("Double"));

        mockMvc.perform(get("/api/orders/" + ordT08Id)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.orderId").value(ordT08Id));

        // Fix 2: activeOrderCount=1 on T08, and 2 after second guest orders on T08
        mockMvc.perform(get("/api/tables/" + t08Id))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.hasActiveOrder").value(true))
                .andExpect(jsonPath("$.activeOrderCount").value(1));

        MvcResult secondGuestOrd = mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"other-guest-on-t08","items":[{"itemId":%d,"quantity":1,"sizeCode":"M"}]}
                                """.formatted(t08Id, latteId)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.items[0].sizeLabel").value("Medium"))
                .andReturn();
        int secondGuestOrdId = objectMapper.readTree(secondGuestOrd.getResponse().getContentAsString()).get("orderId").asInt();

        mockMvc.perform(get("/api/tables/map"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.tableId == " + t08Id + ")].hasActiveOrder", hasItem(true)))
                .andExpect(jsonPath("$[?(@.tableId == " + t08Id + ")].activeOrderCount", hasItem(2)));

        // Fix 3: Table with waiterAlertSent = true appears in /api/waiter/alerts, then clears immediately on payment approval
        jdbc.update("UPDATE cafe_table SET waiter_alert_sent = TRUE WHERE table_id = ?", t08Id);
        mockMvc.perform(get("/api/waiter/alerts")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.tableId == " + t08Id + ")].activeOrderCount", hasItem(2)));

        mockMvc.perform(post("/api/payments/simulate")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"orderId":%d,"guestSessionId":"%s","cardHolderName":"Guest","cardNumber":"4242424242424242","expiry":"12/29","cvv":"123"}
                                """.formatted(ordT08Id, sharedGuest)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.orderStatus").value("PAID"))
                .andExpect(jsonPath("$.items[0].sizeLabel").value("Double"));

        mockMvc.perform(get("/api/tables/" + t08Id))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.waiterAlertSent").value(false))
                .andExpect(jsonPath("$.sessionExpiresAt").doesNotExist());
        mockMvc.perform(get("/api/waiter/alerts")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[*].tableId", not(hasItem(t08Id))));

        // Fix 5: Paid order has remainingSeconds == 0
        mockMvc.perform(get("/api/orders/" + ordT08Id)
                        .param("guestSessionId", sharedGuest))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.remainingSeconds").value(0));

        // Fix 6: Same guest places order on T09; GET /api/orders?guestSessionId=...&tableId=... isolates by tableId
        MvcResult ordT09 = mockMvc.perform(post("/api/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tableId":%d,"guestSessionId":"%s","items":[{"itemId":%d,"quantity":1,"sizeCode":"S"}]}
                                """.formatted(t09Id, sharedGuest, espressoId)))
                .andExpect(status().isCreated())
                .andReturn();
        int ordT09Id = objectMapper.readTree(ordT09.getResponse().getContentAsString()).get("orderId").asInt();

        mockMvc.perform(get("/api/orders").param("guestSessionId", sharedGuest))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(2));
        mockMvc.perform(get("/api/orders")
                        .param("guestSessionId", sharedGuest)
                        .param("tableId", String.valueOf(t08Id)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].orderId").value(ordT08Id));
        mockMvc.perform(get("/api/orders")
                        .param("guestSessionId", sharedGuest)
                        .param("tableId", String.valueOf(t09Id)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].orderId").value(ordT09Id));

        // Finish both T08 orders -> activeOrderCount becomes 0 and vacant succeeds
        mockMvc.perform(post("/api/orders/" + secondGuestOrdId + "/cancel")
                        .param("guestSessionId", "other-guest-on-t08"))
                .andExpect(status().isOk());
        mockMvc.perform(patch("/api/barista/orders/" + ordT08Id + "/status")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + baristaToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"PREPARING\"}"))
                .andExpect(status().isOk());
        mockMvc.perform(patch("/api/barista/orders/" + ordT08Id + "/status")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + baristaToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"READY\"}"))
                .andExpect(status().isOk());
        mockMvc.perform(patch("/api/waiter/orders/" + ordT08Id + "/serve")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isOk());
        mockMvc.perform(patch("/api/waiter/tables/" + t08Id + "/vacant")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.hasActiveOrder").value(false))
                .andExpect(jsonPath("$.activeOrderCount").value(0));

        // Fix 7: Verify English error messages across 401/402/404/409
        MvcResult unauth = mockMvc.perform(get("/api/admin/summary/daily")).andExpect(status().isUnauthorized()).andReturn();
        MvcResult notFound = mockMvc.perform(post("/api/tables/enter")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"qrToken\":\"QR_UNKNOWN\"}")).andExpect(status().isNotFound()).andReturn();
        MvcResult declined = mockMvc.perform(post("/api/payments/simulate")
                .contentType(MediaType.APPLICATION_JSON)
                .content("""
                        {"orderId":%d,"guestSessionId":"%s","cardHolderName":"T","cardNumber":"%s","expiry":"12/29","cvv":"123"}
                        """.formatted(ordT09Id, sharedGuest, validLuhnEndingIn0000())))
                .andExpect(status().isPaymentRequired()).andReturn();
        MvcResult conflict = mockMvc.perform(patch("/api/waiter/tables/" + t09Id + "/vacant")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + waiterToken))
                .andExpect(status().isConflict()).andReturn();

        assertNoTurkishChars(unauth.getResponse().getContentAsString());
        assertNoTurkishChars(notFound.getResponse().getContentAsString());
        assertNoTurkishChars(declined.getResponse().getContentAsString());
        assertNoTurkishChars(conflict.getResponse().getContentAsString());
    }

    private static void assertNoTurkishChars(String text) {
        assertThat(text).doesNotMatch(".*[çğıöşüÇĞİÖŞÜ].*");
    }

    private String login(String email, String password, String expectedRole) throws Exception {
        MvcResult res = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"" + email + "\",\"password\":\"" + password + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.role").value(expectedRole))
                .andExpect(jsonPath("$.accessToken").isNotEmpty())
                .andExpect(jsonPath("$.expiresAt", endsWith("Z")))
                .andReturn();
        return objectMapper.readTree(res.getResponse().getContentAsString()).get("accessToken").asText();
    }

    private static String validLuhnEndingIn0000() {
        for (int d = 0; d <= 9; d++) {
            String candidate = "41111111111" + d + "0000";
            if (com.smartcafe.service.PaymentService.isValidLuhn(candidate)) {
                return candidate;
            }
        }
        throw new IllegalStateException();
    }
}
