package com.smartcafe.repository;

import com.smartcafe.entity.MenuItem;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Set;

public interface MenuItemRepository extends JpaRepository<MenuItem, Integer> {

    List<MenuItem> findAllByOrderByCategoryAscItemIdAsc();

    List<MenuItem> findByCategoryIgnoreCaseOrderByItemIdAsc(String category);

    boolean existsByNameIgnoreCase(String name);

    boolean existsByNameIgnoreCaseAndItemIdNot(String name, Integer itemId);

    @Query("select distinct m.category from MenuItem m order by m.category")
    List<String> findDistinctCategories();

    @Query("select m from MenuItem m where m.stockQuantity <= m.lowStockThreshold order by m.stockQuantity asc, m.itemId asc")
    List<MenuItem> findLowStockItems();

    /**
     * Atomic, race-free stock reservation. Returns 0 when the item is unavailable or the stock is insufficient.
     */
    @Modifying(flushAutomatically = true)
    @Query(value = """
            UPDATE menu_item
               SET stock_quantity = stock_quantity - :qty
             WHERE item_id = :id
               AND is_available = TRUE
               AND stock_quantity >= :qty
            """, nativeQuery = true)
    int decrementStock(@Param("id") Integer itemId, @Param("qty") int quantity);

    /** Atomic stock give-back for cancelled / expired orders. */
    @Modifying(flushAutomatically = true)
    @Query(value = "UPDATE menu_item SET stock_quantity = stock_quantity + :qty WHERE item_id = :id", nativeQuery = true)
    int incrementStock(@Param("id") Integer itemId, @Param("qty") int quantity);

    /**
     * Item ids that contain (contains_trace = FALSE) or may contain traces of (contains_trace = TRUE)
     * any of the given allergens. Codes must be upper-case badge codes.
     */
    @Query(value = """
            SELECT DISTINCT mia.item_id
              FROM menu_item_allergen mia
              JOIN allergen a ON a.allergen_id = mia.allergen_id
             WHERE UPPER(a.badge_code) IN (:codes)
            """, nativeQuery = true)
    Set<Integer> findItemIdsWithAnyAllergen(@Param("codes") Collection<String> badgeCodes);

    /** Deterministic safety query used by the AI assistant (available, in stock, allergen-free). */
    @Query(value = """
            SELECT m.*
              FROM menu_item m
             WHERE m.is_available = TRUE
               AND m.stock_quantity > 0
               AND NOT EXISTS (
                     SELECT 1
                       FROM menu_item_allergen mia
                       JOIN allergen a ON a.allergen_id = mia.allergen_id
                      WHERE mia.item_id = m.item_id
                        AND UPPER(a.badge_code) IN (:codes))
             ORDER BY m.item_id
            """, nativeQuery = true)
    List<MenuItem> findOrderableItemsExcludingAllergens(@Param("codes") Collection<String> badgeCodes);

    @Query(value = """
            SELECT m.*
              FROM menu_item m
             WHERE m.is_available = TRUE
               AND m.stock_quantity > 0
             ORDER BY m.item_id
            """, nativeQuery = true)
    List<MenuItem> findOrderableItems();
}
