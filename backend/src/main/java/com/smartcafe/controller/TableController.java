package com.smartcafe.controller;

import com.smartcafe.dto.table.TableEnterRequest;
import com.smartcafe.dto.table.TableResponse;
import com.smartcafe.service.TableTrackingService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/tables")
@RequiredArgsConstructor
@Tag(name = "Tables (Guest)", description = "QR / fallback code table check-in, session extend, live map")
public class TableController {

    private final TableTrackingService tableTrackingService;

    @PostMapping("/enter")
    @Operation(summary = "Enter a table by QR token or 4-digit fallback code, or join its active session")
    public ResponseEntity<TableResponse> enterTable(@Valid @RequestBody TableEnterRequest request) {
        return ResponseEntity.ok(tableTrackingService.enterTable(request));
    }

    @PostMapping("/{tableId}/extend")
    @Operation(summary = "Extend active table session once by +3 minutes")
    public ResponseEntity<TableResponse> extendSession(@PathVariable Integer tableId) {
        return ResponseEntity.ok(tableTrackingService.extendSession(tableId));
    }

    @GetMapping("/map")
    @Operation(summary = "Live status map of all active tables")
    public ResponseEntity<List<TableResponse>> getTableMap() {
        return ResponseEntity.ok(tableTrackingService.getPublicTableMap());
    }

    @GetMapping("/{tableId}")
    @Operation(summary = "Get single table status")
    public ResponseEntity<TableResponse> getTable(@PathVariable Integer tableId) {
        return ResponseEntity.ok(tableTrackingService.getTableById(tableId));
    }
}
