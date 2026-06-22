import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/reset_password_screen.dart';
import 'providers/providers.dart';
import 'theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Catch Flutter UI errors and show them on screen in debug mode
  if (kDebugMode) {
    ErrorWidget.builder = (FlutterErrorDetails details) {
      return Material(
        child: Container(
          color: Colors.red.shade100,
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Text(
              '${details.exceptionAsString()}\n\n${details.stack}',
              style: const TextStyle(color: Colors.red, fontSize: 14),
              textDirection: TextDirection.ltr,
            ),
          ),
        ),
      );
    };
  }

  await dotenv.load(fileName: ".env");
  final prefs = await SharedPreferences.getInstance();

  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL'] ?? '',
    publishableKey: dotenv.env['SUPABASE_ANON_KEY'] ?? '',
  );

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
  );

  // Restore session
  try {
    final repo = container.read(libraryRepositoryProvider);
    final user = await repo.retrieveSession();
    if (user != null) {
      container.read(authProvider.notifier).initializeWithUser(user);
    }
  } catch (e) {
    debugPrint('Session restore error: $e');
  }

  // Load config
  try {
    await container.read(libraryConfigProvider.notifier).loadConfig();
  } catch (e) {
    debugPrint('Config load error: $e');
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const LibraryApp(),
    ),
  );
}

class LibraryApp extends ConsumerWidget {
  const LibraryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider);
    final config = ref.watch(libraryConfigProvider);

    return MaterialApp(
      title: config.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: user == null 
          ? const LoginScreen() 
          : (user.requiresPasswordReset ? const ResetPasswordScreen() : const HomeScreen()),
    );
  }
}
