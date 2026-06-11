import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';
import '../models/seat.dart';
import '../models/check_in_log.dart';
import '../models/library_config.dart';
import '../repositories/library_repository.dart';
import '../repositories/supabase_library_repository.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(); // Initialized in main.dart
});

// 1. Repository Provider (Singleton)
final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return SupabaseLibraryRepository();
});

// 2. Auth State Notifier (using modern Notifier)
class AuthNotifier extends Notifier<UserProfile?> {
  StreamSubscription<UserProfile?>? _subscription;

  @override
  UserProfile? build() {
    ref.onDispose(() {
      _subscription?.cancel();
    });
    return ref.watch(libraryRepositoryProvider).currentUser;
  }

  void initializeWithUser(UserProfile user) {
    state = user;
    _startListening(user.id);
  }

  void _startListening(String uid) {
    _subscription?.cancel();
    _subscription = ref.read(libraryRepositoryProvider).watchCurrentUser(uid).listen((user) {
      if (user != null) {
        state = user;
      }
    });
  }

  Future<void> login(String email, String password) async {
    final user = await ref.read(libraryRepositoryProvider).login(email, password);
    state = user;
    if (user != null) {
      _startListening(user.id);
      await ref.read(libraryConfigProvider.notifier).loadConfig();
    }
  }

  Future<void> register({
    required String name,
    required String phone,
    required String email,
    required String password,
    String? libraryId,
    bool isAdmin = false,
  }) async {
    final user = await ref.read(libraryRepositoryProvider).register(
      name: name,
      phone: phone,
      email: email,
      password: password,
      libraryId: libraryId,
      isAdmin: isAdmin,
    );
    state = user;
    if (user != null) {
      _startListening(user.id);
      await ref.read(libraryConfigProvider.notifier).loadConfig();
    }
  }

  Future<void> logout() async {
    await _subscription?.cancel();
    _subscription = null;
    await ref.read(libraryRepositoryProvider).logout();
    state = null;
    ref.read(libraryConfigProvider.notifier).resetConfig();
  }
}

final authProvider = NotifierProvider<AuthNotifier, UserProfile?>(() {
  return AuthNotifier();
});

// 3. Seats Stream Provider
final seatsStreamProvider = StreamProvider<List<Seat>>((ref) {
  ref.watch(authProvider); // Rebuild when user changes
  final repo = ref.watch(libraryRepositoryProvider);
  return repo.watchSeats();
});

// 4. Logs Stream Provider
final logsStreamProvider = StreamProvider<List<CheckInLog>>((ref) {
  ref.watch(authProvider); // Rebuild when user changes
  final repo = ref.watch(libraryRepositoryProvider);
  return repo.watchActivityLogs();
});

// 4.1. Users Stream Provider
final usersStreamProvider = StreamProvider<List<UserProfile>>((ref) {
  ref.watch(authProvider); // Rebuild when user changes
  final repo = ref.watch(libraryRepositoryProvider);
  return repo.watchUsers();
});

// 5. Admin View Toggle (using modern Notifier for backward compatibility)
class AdminFeesViewToggle extends Notifier<bool> {
  @override
  bool build() => false;

  @override
  set state(bool value) => super.state = value;
}

final adminFeesViewToggleProvider = NotifierProvider<AdminFeesViewToggle, bool>(() {
  return AdminFeesViewToggle();
});

// 6. Library Config Provider (will be loaded from QR invite link / Supabase)
class LibraryConfigNotifier extends Notifier<LibraryConfig> {
  @override
  LibraryConfig build() => LibraryConfig.defaultConfig;

  Future<void> loadConfig() async {
    final config = await ref.read(libraryRepositoryProvider).getLibraryConfig();
    state = config;
  }

  void loadFromQR(String libId, String name, Color brandColor) {
    state = state.copyWith(id: libId, name: name, brandColor: brandColor);
  }

  void resetConfig() {
    state = LibraryConfig.defaultConfig;
  }

  Future<void> updateConfig(LibraryConfig config) async {
    state = config;
    await ref.read(libraryRepositoryProvider).saveLibraryConfig(config);
    await ref.read(libraryRepositoryProvider).rebuildSeatsForFloors(config.floors);
  }
}

// 7. Library Config Stream Provider (to keep the map instantly synced for students)
final libraryConfigStreamProvider = StreamProvider<LibraryConfig>((ref) {
  ref.watch(authProvider); // Rebuild when user changes
  final repo = ref.watch(libraryRepositoryProvider);
  return repo.watchLibraryConfig();
});

final libraryConfigProvider = NotifierProvider<LibraryConfigNotifier, LibraryConfig>(() {
  return LibraryConfigNotifier();
});

