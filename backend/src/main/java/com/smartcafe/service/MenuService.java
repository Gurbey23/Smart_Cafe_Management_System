package com.smartcafe.service;

import com.smartcafe.dto.menu.AllergenDto;
import com.smartcafe.dto.menu.MenuAddOnDto;
import com.smartcafe.dto.menu.MenuAddOnRequest;
import com.smartcafe.dto.menu.MenuItemRequest;
import com.smartcafe.dto.menu.MenuItemResponse;
import com.smartcafe.dto.menu.MenuItemSizeDto;
import com.smartcafe.entity.Allergen;
import com.smartcafe.entity.MenuAddOn;
import com.smartcafe.entity.MenuItem;
import com.smartcafe.entity.MenuItemAllergen;
import com.smartcafe.entity.MenuItemSize;
import com.smartcafe.exception.BadRequestException;
import com.smartcafe.exception.ConflictException;
import com.smartcafe.exception.ResourceNotFoundException;
import com.smartcafe.repository.AllergenRepository;
import com.smartcafe.repository.MenuAddOnRepository;
import com.smartcafe.repository.MenuItemRepository;
import com.smartcafe.repository.OrderItemRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

@Service
@RequiredArgsConstructor
public class MenuService {

    private final MenuItemRepository menuItemRepository;
    private final AllergenRepository allergenRepository;
    private final MenuAddOnRepository menuAddOnRepository;
    private final OrderItemRepository orderItemRepository;
    private final FileStorageService fileStorageService;

    @Transactional(readOnly = true)
    public List<MenuItemResponse> getMenu(String category, List<String> excludeAllergens) {
        List<MenuItem> items = StringUtils.hasText(category)
                ? menuItemRepository.findByCategoryIgnoreCaseOrderByItemIdAsc(category.trim())
                : menuItemRepository.findAllByOrderByCategoryAscItemIdAsc();

        Set<String> excludedCodes = normalizeAllergenCodes(excludeAllergens);
        Set<Integer> excludedItemIds = excludedCodes.isEmpty()
                ? Set.of()
                : menuItemRepository.findItemIdsWithAnyAllergen(excludedCodes);

        return items.stream()
                .filter(item -> !excludedItemIds.contains(item.getItemId()))
                .map(this::toResponse)
                .toList();
    }

    @Transactional(readOnly = true)
    public MenuItemResponse getMenuItem(Integer id) {
        MenuItem item = menuItemRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Menu item not found: " + id));
        return toResponse(item);
    }

    @Transactional(readOnly = true)
    public List<String> getCategories() {
        return menuItemRepository.findDistinctCategories();
    }

    @Transactional(readOnly = true)
    public List<AllergenDto> getAllAllergens() {
        return allergenRepository.findAllByOrderByAllergenIdAsc().stream()
                .map(AllergenDto::from)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<MenuAddOnDto> getAllAddOns() {
        return menuAddOnRepository.findAllByOrderByAddonIdAsc().stream()
                .map(MenuAddOnDto::from)
                .toList();
    }

    @Transactional
    public MenuAddOnDto createAddOn(MenuAddOnRequest request) {
        MenuAddOn addOn = new MenuAddOn();
        addOn.setName(request.name().trim());
        addOn.setAddonGroup(request.addonGroup().trim());
        addOn.setExtraPrice(request.extraPrice());
        addOn.setAvailable(request.availableOrDefault());
        return MenuAddOnDto.from(menuAddOnRepository.saveAndFlush(addOn));
    }

    @Transactional
    public MenuItemResponse createMenuItem(MenuItemRequest request) {
        String cleanName = request.name().trim();
        if (menuItemRepository.existsByNameIgnoreCase(cleanName)) {
            throw new ConflictException("A menu item with this name already exists: " + cleanName);
        }

        MenuItem item = new MenuItem();
        applyScalarFields(item, request, true);
        item = menuItemRepository.saveAndFlush(item);

        if (request.sizes() != null) {
            applySizes(item, request.sizes());
        }
        if (request.addOnIds() != null) {
            applyAddOns(item, request.addOnIds());
        }
        if (request.allergens() != null) {
            applyAllergens(item, request.allergens());
        }

        item = menuItemRepository.saveAndFlush(item);
        return toResponse(item);
    }

    @Transactional
    public MenuItemResponse updateMenuItem(Integer id, MenuItemRequest request) {
        MenuItem item = menuItemRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Menu item not found: " + id));

        String cleanName = request.name().trim();
        if (menuItemRepository.existsByNameIgnoreCaseAndItemIdNot(cleanName, id)) {
            throw new ConflictException("Another menu item with this name already exists: " + cleanName);
        }

        applyScalarFields(item, request, false);

        boolean needsFlushBeforeReinsert = false;
        if (request.sizes() != null) {
            item.getSizes().clear();
            needsFlushBeforeReinsert = true;
        }
        if (request.allergens() != null) {
            item.getAllergens().clear();
            needsFlushBeforeReinsert = true;
        }
        if (needsFlushBeforeReinsert) {
            menuItemRepository.flush();
        }

        if (request.sizes() != null) {
            applySizes(item, request.sizes());
        }
        if (request.addOnIds() != null) {
            item.getAddOns().clear();
            applyAddOns(item, request.addOnIds());
        }
        if (request.allergens() != null) {
            applyAllergens(item, request.allergens());
        }

        item = menuItemRepository.saveAndFlush(item);
        return toResponse(item);
    }

    @Transactional
    public MenuItemResponse updateAvailability(Integer id, boolean available) {
        MenuItem item = menuItemRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Menu item not found: " + id));
        item.setAvailable(available);
        return toResponse(menuItemRepository.save(item));
    }

    @Transactional
    public void deleteMenuItem(Integer id) {
        MenuItem item = menuItemRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Menu item not found: " + id));

        if (orderItemRepository.existsByMenuItemItemId(id)) {
            throw new ConflictException("Cannot delete a menu item referenced by existing orders; disable its availability instead.");
        }

        String oldImage = item.getImageUrl();
        menuItemRepository.delete(item);
        menuItemRepository.flush();
        fileStorageService.deleteIfExists(oldImage);
    }

    @Transactional
    public MenuItemResponse uploadImage(Integer id, MultipartFile file) {
        MenuItem item = menuItemRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Menu item not found: " + id));

        String newImageUrl = fileStorageService.storeMenuImage(file);
        String oldImageUrl = item.getImageUrl();
        item.setImageUrl(newImageUrl);
        MenuItem saved = menuItemRepository.save(item);

        if (StringUtils.hasText(oldImageUrl) && !oldImageUrl.equals(newImageUrl)) {
            fileStorageService.deleteIfExists(oldImageUrl);
        }
        return toResponse(saved);
    }

    private void applyScalarFields(MenuItem item, MenuItemRequest req, boolean creating) {
        item.setName(req.name().trim());
        item.setCategory(req.category().trim());
        item.setPrice(req.price());
        if (req.description() != null || creating) {
            item.setDescription(req.description() == null ? "" : req.description().trim());
        }
        if (req.calories() != null) {
            item.setCalories(req.calories());
        } else if (creating) {
            item.setCalories(0);
        }
        item.setIngredients(req.ingredients().trim());
        if (req.removableIngredients() != null) {
            item.setRemovableIngredients(new ArrayList<>(req.removableIngredients().stream()
                    .map(String::trim)
                    .filter(StringUtils::hasText)
                    .toList()));
        } else if (creating) {
            item.setRemovableIngredients(new ArrayList<>());
        }
        if (req.stockQuantity() != null) {
            item.setStockQuantity(req.stockQuantity());
        } else if (creating) {
            item.setStockQuantity(20);
        }
        if (req.lowStockThreshold() != null) {
            item.setLowStockThreshold(req.lowStockThreshold());
        } else if (creating) {
            item.setLowStockThreshold(5);
        }
        if (req.isAvailable() != null) {
            item.setAvailable(req.isAvailable());
        } else if (creating) {
            item.setAvailable(true);
        }
    }

    private void applySizes(MenuItem item, List<MenuItemSizeDto> sizeDtos) {
        Set<String> seenCodes = new LinkedHashSet<>();
        for (MenuItemSizeDto dto : sizeDtos) {
            String code = dto.sizeCode().trim().toUpperCase(Locale.ROOT);
            if (!seenCodes.add(code)) {
                throw new BadRequestException("Duplicate size code is not allowed: " + code);
            }
            MenuItemSize size = new MenuItemSize();
            size.setMenuItem(item);
            size.setSizeCode(code);
            size.setSizeLabel(dto.sizeLabel().trim());
            size.setPriceDelta(dto.priceDelta() == null ? BigDecimal.ZERO : dto.priceDelta());
            size.setDefaultSize(Boolean.TRUE.equals(dto.isDefault()));
            item.getSizes().add(size);
        }
    }

    private void applyAddOns(MenuItem item, List<Integer> addOnIds) {
        for (Integer addOnId : new LinkedHashSet<>(addOnIds)) {
            MenuAddOn addOn = menuAddOnRepository.findById(addOnId)
                    .orElseThrow(() -> new ResourceNotFoundException("Menu add-on not found: " + addOnId));
            item.getAddOns().add(addOn);
        }
    }

    private void applyAllergens(MenuItem item, List<AllergenDto> allergenDtos) {
        Set<Integer> seenIds = new LinkedHashSet<>();
        for (AllergenDto dto : allergenDtos) {
            Allergen allergen;
            if (dto.allergenId() != null) {
                allergen = allergenRepository.findById(dto.allergenId())
                        .orElseThrow(() -> new ResourceNotFoundException("Allergen not found: " + dto.allergenId()));
            } else if (StringUtils.hasText(dto.badgeCode())) {
                allergen = allergenRepository.findByBadgeCodeIgnoreCase(dto.badgeCode().trim())
                        .orElseThrow(() -> new ResourceNotFoundException("Allergen not found: " + dto.badgeCode()));
            } else {
                throw new BadRequestException("Each allergen must specify either allergenId or badgeCode.");
            }
            if (seenIds.add(allergen.getAllergenId())) {
                item.getAllergens().add(new MenuItemAllergen(
                        item, allergen, Boolean.TRUE.equals(dto.containsTrace())));
            }
        }
    }

    private Set<String> normalizeAllergenCodes(List<String> raw) {
        if (raw == null || raw.isEmpty()) {
            return Set.of();
        }
        Set<String> tokens = new LinkedHashSet<>();
        for (String entry : raw) {
            if (!StringUtils.hasText(entry)) {
                continue;
            }
            for (String part : entry.split(",")) {
                if (StringUtils.hasText(part)) {
                    tokens.add(part.trim().toUpperCase(Locale.ROOT).replace(' ', '_').replace('-', '_'));
                }
            }
        }
        return tokens;
    }

    public MenuItemResponse toResponse(MenuItem item) {
        List<MenuItemSizeDto> sizes = item.getSizes().stream()
                .sorted(Comparator.comparing(MenuItemSize::getPriceDelta))
                .map(MenuItemSizeDto::from)
                .toList();
        List<MenuAddOnDto> addOns = item.getAddOns().stream()
                .sorted(Comparator.comparing(MenuAddOn::getAddonId))
                .map(MenuAddOnDto::from)
                .toList();
        List<AllergenDto> allergens = item.getAllergens().stream()
                .sorted(Comparator.comparing(mia -> mia.getAllergen().getAllergenId()))
                .map(AllergenDto::from)
                .toList();
        return new MenuItemResponse(
                item.getItemId(),
                item.getName(),
                item.getCategory(),
                item.getPrice(),
                item.getDescription(),
                item.getCalories(),
                item.getIngredients(),
                List.copyOf(item.getRemovableIngredients()),
                item.getStockQuantity(),
                item.getLowStockThreshold(),
                item.isLowStock(),
                item.isAvailable(),
                item.getImageUrl(),
                sizes,
                addOns,
                allergens);
    }
    @Transactional
public void deleteAddOn(Integer id) {
    MenuAddOn addOn = menuAddOnRepository.findById(id)
            .orElseThrow(() ->
                    new ResourceNotFoundException(
                            "Add-on not found: " + id));

    menuAddOnRepository.delete(addOn);
    menuAddOnRepository.flush();
}
}
