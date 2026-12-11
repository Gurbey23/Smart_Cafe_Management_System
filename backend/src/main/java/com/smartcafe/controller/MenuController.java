package com.smartcafe.controller;

import com.smartcafe.dto.menu.AllergenDto;
import com.smartcafe.dto.menu.MenuAddOnDto;
import com.smartcafe.dto.menu.MenuItemResponse;
import com.smartcafe.service.MenuService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/menu")
@RequiredArgsConstructor
@Tag(name = "Menu (Guest)", description = "Public menu browsing with allergen filtering")
public class MenuController {

    private final MenuService menuService;

    @GetMapping
    @Operation(summary = "Menüyü kategori ve alerjen hariç tutma filtreleriyle getir")
    public ResponseEntity<List<MenuItemResponse>> getMenu(
            @RequestParam(required = false) String category,
            @RequestParam(required = false) List<String> excludeAllergens) {
        return ResponseEntity.ok(menuService.getMenu(category, excludeAllergens));
    }

    @GetMapping("/{id}")
    @Operation(summary = "Tek ürün detayı")
    public ResponseEntity<MenuItemResponse> getMenuItem(@PathVariable Integer id) {
        return ResponseEntity.ok(menuService.getMenuItem(id));
    }

    @GetMapping("/categories")
    @Operation(summary = "Menü kategorilerini listele")
    public ResponseEntity<List<String>> getCategories() {
        return ResponseEntity.ok(menuService.getCategories());
    }

    @GetMapping("/allergens")
    @Operation(summary = "Tanımlı alerjenleri listele")
    public ResponseEntity<List<AllergenDto>> getAllergens() {
        return ResponseEntity.ok(menuService.getAllAllergens());
    }

    @GetMapping("/add-ons")
    @Operation(summary = "Ekstra seçenekleri listele")
    public ResponseEntity<List<MenuAddOnDto>> getAddOns() {
        return ResponseEntity.ok(menuService.getAllAddOns());
    }
}
