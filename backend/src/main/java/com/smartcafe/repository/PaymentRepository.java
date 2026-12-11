package com.smartcafe.repository;

import com.smartcafe.entity.Payment;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface PaymentRepository extends JpaRepository<Payment, Integer> {

    List<Payment> findByOrderOrderIdOrderByPaymentIdAsc(Integer orderId);

    boolean existsByOrderOrderIdAndTxStatus(Integer orderId, String txStatus);
}
