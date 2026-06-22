import '../models/user_profile.dart';
import '../models/seat.dart';
import '../models/check_in_log.dart';
import '../models/library_config.dart';
import '../models/subscription_plan.dart';
import '../models/fee_payment.dart';
import '../models/payment_request.dart';

abstract class LibraryRepository {
  Future<UserProfile?> login(String email, String password);
  Future<UserProfile?> register({
    required String name,
    required String phone,
    required String email,
    required String password,
    String? libraryId,
    bool isAdmin = false,
  });
  Future<void> logout();
  UserProfile? get currentUser;
  
  Future<UserProfile?> retrieveSession();
  Stream<UserProfile?> watchCurrentUser(String uid);
  
  Future<LibraryConfig> getLibraryConfig();
  Future<void> saveLibraryConfig(LibraryConfig config);
  
  Stream<List<Seat>> watchSeats();
  Future<void> rebuildSeatsForFloors(List<FloorPlan> floors);

  // ── Permanent Seat Assignment (Admin only) ──
  Future<void> assignSeat({
    required String seatId,
    required String studentId,
    required String studentName,
    required String studentPhone,
    required String adminUserId,
  });
  Future<void> unassignSeat({
    required String seatId,
    required String adminUserId,
  });
  Future<void> swapSeats({
    required String seatId1,
    required String seatId2,
    required String adminUserId,
  });

  // ── Daily Check-in / Check-out (Student or Admin) ──
  Future<void> checkIn({
    required String seatId,
    required String studentId,
    required String studentName,
    required String studentPhone,
    required String shift,
    required String checkedInByUserId,
  });
  Future<void> checkOut({
    required String seatId,
    required String checkedOutByUserId,
  });
  Future<void> checkoutAll(String adminUserId);

  Future<void> toggleFeesStatus(String studentId, String adminUserId);
  Future<void> collectFee(String studentId, String adminUserId, double amountPaid, double monthlyFee, {String? newPlanId, String? newPlanName, DateTime? requestedAt});
  Future<void> toggleSeatBlocked(String seatId, String adminUserId);
  Future<void> sendNotification(String studentId, String message);
  Future<void> sendNotificationToAdmins(String libraryId, String message);
  Future<void> clearNotifications(String studentId);
  Future<void> approveStudent(String studentId, {double feeAmount = 0, bool markPaid = true, String? seatId, String? subscriptionPlanId, String? subscriptionPlanName});
  Future<void> rejectStudent(String studentId);
  Future<Map<String, String>> addOfflineStudent({required String name, required String phone, required String adminLibraryId, required DateTime dob, required String libraryName, String? address, String? subscriptionPlanId, String? subscriptionPlanName, String? seatId, double? feeAmountPaid});
  Future<String> regeneratePassword(String studentId, String studentName);
  Future<void> deleteStudent(String studentId);
  
  Stream<List<SubscriptionPlan>> watchSubscriptionPlans();
  Future<void> saveSubscriptionPlan(SubscriptionPlan plan);
  Future<void> deleteSubscriptionPlan(String planId);
  
  Stream<List<CheckInLog>> watchActivityLogs();
  Stream<List<UserProfile>> watchUsers();
  Stream<LibraryConfig> watchLibraryConfig();
  Stream<List<FeePayment>> watchFeePayments(String studentId);

  // ── Payment Requests ──
  Future<void> submitPaymentRequest(String studentId, String studentName, String? planId, String? planName, double amount, dynamic imageFile, String fileName);
  Stream<List<PaymentRequest>> watchPaymentRequests();
  Future<void> approvePaymentRequest(PaymentRequest req, String adminUserId, double baseMonthlyPrice);
  Future<void> rejectPaymentRequest(PaymentRequest req);

  Future<void> updateStudentProfile({
    required String studentId,
    required String name,
    required String phone,
    String? address,
    String? collegiateId,
  });
}
