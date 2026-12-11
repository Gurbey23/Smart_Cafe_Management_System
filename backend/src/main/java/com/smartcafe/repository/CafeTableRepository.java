package com.smartcafe.repository;

import com.smartcafe.entity.CafeTable;
import com.smartcafe.enums.TableStatus;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

public interface CafeTableRepository extends JpaRepository<CafeTable, Integer> {

    Optional<CafeTable> findByQrToken(String qrToken);

    Optional<CafeTable> findByFallbackCode(String fallbackCode);

    boolean existsByFallbackCode(String fallbackCode);

    boolean existsByQrToken(String qrToken);

    List<CafeTable> findAllByOrderByTableNumberAsc();

    List<CafeTable> findByActiveTrueOrderByTableNumberAsc();

    long countByStatus(TableStatus status);

    /** Row-level lock (SELECT ... FOR UPDATE) used for every session state transition. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select t from CafeTable t where t.tableId = :id")
    Optional<CafeTable> findByIdForUpdate(@Param("id") Integer id);

    List<CafeTable> findByStatusAndWaiterAlertSentTrueOrderByTableNumberAsc(TableStatus status);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("""
            select t from CafeTable t
             where t.status = :status
               and t.sessionExpiresAt is not null
               and t.sessionExpiresAt < :now
               and t.waiterAlertSent = false
            """)
    List<CafeTable> findExpiredSessionsWithoutAlertForUpdate(@Param("status") TableStatus status,
                                                             @Param("now") Instant now);
}
