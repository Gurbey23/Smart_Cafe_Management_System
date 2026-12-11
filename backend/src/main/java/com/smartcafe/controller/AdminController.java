package com.smartcafe.controller;

import com.smartcafe.dto.admin.DailySummaryResponse;
import com.smartcafe.dto.menu.AvailabilityRequest;
import com.smartcafe.dto.menu.MenuItemRequest;
import com.smartcafe.dto.menu.MenuItemResponse;
import com.smartcafe.dto.table.TableResponse;
import com.smartcafe.service.AdminSummaryService;
import com.smartcafe.service.MenuService;
import com.smartcafe.service.TableTrackingService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;

@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
@Tag(name = "Admin (Manager)", description = "Menu management, image uploads, QR rotation, daily summary")
public class AdminController {

    private final MenuService menuService;
    private final TableTrackingService tableTrackingService;
    private final AdminSummaryService adminSummaryService;

    @GetMapping("/tables")
    @Operation(summary = "Tüm masaları QR token ve kodlarıyla listele")
    public ResponseEntity<List<TableResponse>> getAllTables() {
        return ResponseEntity.ok(tableTrackingService.getAdminTables());
    }

    @PostMapping("/tables/{tableId}/rotate-qr")
    @Operation(summary = "Masa için yeni QR token ve 4 haneli fallback kodu üret")
    public ResponseEntity<TableResponse> rotateQr(@PathVariable Integer tableId) {
        return ResponseEntity.ok(tableTrackingService.rotateQr(tableId));
    }

    @PostMapping("/menu")
    @Operation(summary = "Yeni menü ürünü oluştur")
    public ResponseEntity<MenuItemResponse> createMenuItem(@Valid @RequestBody MenuItemRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED).body(menuService.createMenuItem(request));
    }

    @PutMapping("/menu/{id}")
    @Operation(summary = "Menü ürününü güncelle")
    public ResponseEntity<MenuItemResponse> updateMenuItem(
            @PathVariable Integer id,
            @Valid @RequestBody MenuItemRequest request) {
        return ResponseEntity.ok(menuService.updateMenuItem(id, request));
    }

    @PatchMapping("/menu/{id}/availability")
    @Operation(summary = "Menü ürününün satış durumunu (isAvailable) aç/kapat")
    public ResponseEntity<MenuItemResponse> updateAvailability(
            @PathVariable Integer id,
            @Valid @RequestBody AvailabilityRequest request) {
        return ResponseEntity.ok(menuService.updateAvailability(id, request.isAvailable()));
    }

    @DeleteMapping("/menu/{id}")
    @Operation(summary = "Menü ürününü sil")
    public ResponseEntity<Void> deleteMenuItem(@PathVariable Integer id) {
        menuService.deleteMenuItem(id);
        return ResponseEntity.noContent().build();
    }

    @PostMapping(value = "/menu/{id}/image", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @Operation(summary = "Menü ürünü görseli yükle (JPEG/PNG/WebP, maks 5 MB)")
    public ResponseEntity<MenuItemResponse> uploadImage(
            @PathVariable Integer id,
            @RequestParam("file") MultipartFile file) {
        return ResponseEntity.ok(menuService.uploadImage(id, file));
    }

    @GetMapping("/summary/daily")
    @Operation(summary = "Günlük sipariş, ciro, masa doluluk ve düşük stok özeti")
    public ResponseEntity<DailySummaryResponse> getDailySummary() {
        return ResponseEntity.ok(adminSummaryService.getDailySummary());
    }
}
