package com.smartcafe.repository;

import com.smartcafe.entity.Order;
import com.smartcafe.enums.OrderStatus;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

public interface OrderRepository extends JpaRepository<Order, Integer> {

    boolean existsByTableTableIdAndStatusIn(Integer tableId, Collection<OrderStatus> statuses);

    int countByTableTableIdAndStatusIn(Integer tableId, Collection<OrderStatus> statuses);

    @Query("select o.table.tableId, count(o) from Order o where o.status in :statuses group by o.table.tableId")
    List<Object[]> countActiveOrdersGroupedByTable(@Param("statuses") Collection<OrderStatus> statuses);

    boolean existsByGuestSessionIdAndStatus(String guestSessionId, OrderStatus status);

    boolean existsByOrderCode(String orderCode);

    /** Row-level lock (SELECT ... FOR UPDATE) – serialises pay / cancel / expire / status changes. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select o from Order o where o.orderId = :id")
    Optional<Order> findByIdForUpdate(@Param("id") Integer id);

    @EntityGraph(attributePaths = {"table", "handledBy"})
    @Query("select o from Order o where o.status in :statuses order by o.createdAt asc, o.orderId asc")
    List<Order> findByStatusInOrderByCreatedAtAsc(@Param("statuses") Collection<OrderStatus> statuses);

    @EntityGraph(attributePaths = {"table", "handledBy"})
    @Query("select o from Order o where o.status = :status order by o.table.tableNumber asc, o.readyAt asc, o.orderId asc")
    List<Order> findByStatusOrderByTableNumber(@Param("status") OrderStatus status);

    @EntityGraph(attributePaths = {"table"})
    List<Order> findByGuestSessionIdOrderByCreatedAtDesc(String guestSessionId);

    @EntityGraph(attributePaths = {"table"})
    List<Order> findByGuestSessionIdAndTableTableIdOrderByCreatedAtDesc(String guestSessionId, Integer tableId);

    @Query("select o.orderId from Order o where o.status = :status and o.expiresAt < :now order by o.orderId")
    List<Integer> findIdsByStatusAndExpiresAtBefore(@Param("status") OrderStatus status, @Param("now") Instant now);

    @Query("select count(o) from Order o where o.status in :statuses and o.paidAt >= :from and o.paidAt < :to")
    long countPaidBetween(@Param("statuses") Collection<OrderStatus> statuses,
                          @Param("from") Instant from, @Param("to") Instant to);

    @Query("select coalesce(sum(o.totalAmount), 0) from Order o where o.status in :statuses and o.paidAt >= :from and o.paidAt < :to")
    BigDecimal sumRevenueBetween(@Param("statuses") Collection<OrderStatus> statuses,
                                 @Param("from") Instant from, @Param("to") Instant to);

    @Query("select o.status, count(o) from Order o where o.status in :statuses and o.paidAt >= :from and o.paidAt < :to group by o.status")
    List<Object[]> countByStatusPaidBetween(@Param("statuses") Collection<OrderStatus> statuses,
                                            @Param("from") Instant from, @Param("to") Instant to);
}
