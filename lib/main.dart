import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'features/auth/presentation/viewmodels/auth_cubit.dart';
import 'injection/injection.dart';
import 'router/app_router.dart';

// ── Palette de couleurs Kartier ───────────────────────────────────────────────
class KColors {
  static const primary       = Color(0xFF059669); // emerald-600
  static const primaryDark   = Color(0xFF047857); // emerald-700
  static const primaryLight  = Color(0xFFD1FAE5); // emerald-100
  static const primaryBg     = Color(0xFFECFDF5); // emerald-50
  static const accent        = Color(0xFFF59E0B); // amber-500
  static const accentDark    = Color(0xFFD97706); // amber-600
  static const surface       = Color(0xFFFFFFFF);
  static const background    = Color(0xFFF4FDF9);
  static const surfaceVar    = Color(0xFFF0FDF4);
  static const border        = Color(0xFFE2E8F0);
  static const textPrimary   = Color(0xFF0F172A); // slate-900
  static const textSecondary = Color(0xFF475569); // slate-600
  static const textHint      = Color(0xFF94A3B8); // slate-400
  static const success       = Color(0xFF10B981);
  static const warning       = Color(0xFFF59E0B);
  static const error         = Color(0xFFEF4444);
  static const info          = Color(0xFF3B82F6);
  // Statuts demandes
  static const statutOuverte  = Color(0xFF3B82F6);
  static const statutEnCours  = Color(0xFF059669);
  static const statutTerminee = Color(0xFF7C3AED);
  static const statutAnnulee  = Color(0xFFEF4444);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Style de la barre de statut
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));
  await configureDependencies();
  runApp(const KartierApp());
}

class KartierApp extends StatefulWidget {
  const KartierApp({super.key});

  @override
  State<KartierApp> createState() => _KartierAppState();
}

class _KartierAppState extends State<KartierApp> {
  late final AuthCubit _authCubit;
  late final AppRouter _appRouter;

  @override
  void initState() {
    super.initState();
    _authCubit = getIt<AuthCubit>()..restoreSession();
    _appRouter = AppRouter(_authCubit);
  }

  @override
  void dispose() {
    _authCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _authCubit,
      child: MaterialApp.router(
        title: 'Kartier',
        debugShowCheckedModeBanner: false,
        theme: _buildTheme(),
        routerConfig: _appRouter.router,
      ),
    );
  }
}

ThemeData _buildTheme() {
  const colorScheme = ColorScheme(
    brightness:      Brightness.light,
    primary:         KColors.primary,
    onPrimary:       Colors.white,
    primaryContainer: KColors.primaryLight,
    onPrimaryContainer: KColors.primaryDark,
    secondary:       KColors.accent,
    onSecondary:     Colors.white,
    secondaryContainer: Color(0xFFFEF3C7),
    onSecondaryContainer: Color(0xFF92400E),
    tertiary:        Color(0xFF3B82F6),
    onTertiary:      Colors.white,
    error:           KColors.error,
    onError:         Colors.white,
    errorContainer:  Color(0xFFFEE2E2),
    onErrorContainer: Color(0xFFB91C1C),
    surface:         KColors.surface,
    onSurface:       KColors.textPrimary,
    surfaceContainerHighest: KColors.surfaceVar,
    outline:         KColors.border,
    outlineVariant:  Color(0xFFF1F5F9),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    fontFamily: 'Inter',

    // ── AppBar ────────────────────────────────────────────────────────────────
    appBarTheme: const AppBarTheme(
      backgroundColor: KColors.primary,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 2,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: Colors.white,
      ),
      iconTheme: IconThemeData(color: Colors.white),
      actionsIconTheme: IconThemeData(color: Colors.white),
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    ),

    // ── Navigation bar (bottom) ───────────────────────────────────────────────
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: KColors.primaryBg,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: KColors.primary, size: 24);
        }
        return const IconThemeData(color: KColors.textHint, size: 24);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        const base = TextStyle(fontFamily: 'Inter', fontSize: 12);
        if (states.contains(WidgetState.selected)) {
          return base.copyWith(fontWeight: FontWeight.w700, color: KColors.primary);
        }
        return base.copyWith(fontWeight: FontWeight.w500, color: KColors.textHint);
      }),
      elevation: 8,
      shadowColor: Colors.black12,
      surfaceTintColor: Colors.transparent,
    ),

    // ── Cards ─────────────────────────────────────────────────────────────────
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
      ),
      color: Colors.white,
      margin: EdgeInsets.zero,
    ),

    // ── Filled buttons ────────────────────────────────────────────────────────
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: KColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(88, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.2),
        elevation: 0,
      ).copyWith(
        overlayColor: WidgetStateProperty.all(Colors.white24),
      ),
    ),

    // ── Outlined buttons ──────────────────────────────────────────────────────
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: KColors.primary,
        side: const BorderSide(color: KColors.primary, width: 1.5),
        minimumSize: const Size(88, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),

    // ── Text buttons ──────────────────────────────────────────────────────────
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: KColors.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),

    // ── Elevated buttons ──────────────────────────────────────────────────────
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: KColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(88, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),

    // ── FAB ───────────────────────────────────────────────────────────────────
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: KColors.primary,
      foregroundColor: Colors.white,
      elevation: 4,
      shape: StadiumBorder(),
    ),

    // ── Input / TextField ─────────────────────────────────────────────────────
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KColors.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KColors.error, width: 2),
      ),
      labelStyle: const TextStyle(fontFamily: 'Inter', color: KColors.textSecondary, fontWeight: FontWeight.w500),
      hintStyle: const TextStyle(fontFamily: 'Inter', color: KColors.textHint),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),

    // ── Chips ─────────────────────────────────────────────────────────────────
    chipTheme: ChipThemeData(
      backgroundColor: KColors.surfaceVar,
      selectedColor: KColors.primaryLight,
      labelStyle: const TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
    ),

    // ── Snack bar ─────────────────────────────────────────────────────────────
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF1E293B),
      contentTextStyle: const TextStyle(fontFamily: 'Inter', color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
      elevation: 8,
    ),

    // ── Dialog ────────────────────────────────────────────────────────────────
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      elevation: 24,
      titleTextStyle: const TextStyle(
        fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: KColors.textPrimary,
      ),
    ),

    // ── Divider ───────────────────────────────────────────────────────────────
    dividerTheme: const DividerThemeData(color: KColors.border, thickness: 1, space: 0),

    // ── ListTile ──────────────────────────────────────────────────────────────
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    ),

    // ── Progress indicator ────────────────────────────────────────────────────
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: KColors.primary,
    ),

    // ── Text ──────────────────────────────────────────────────────────────────
    textTheme: const TextTheme(
      displayLarge:  TextStyle(fontFamily: 'Inter', fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: KColors.textPrimary),
      displayMedium: TextStyle(fontFamily: 'Inter', fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: KColors.textPrimary),
      headlineLarge: TextStyle(fontFamily: 'Inter', fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: KColors.textPrimary),
      headlineMedium:TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.1, color: KColors.textPrimary),
      titleLarge:    TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700, color: KColors.textPrimary),
      titleMedium:   TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600, color: KColors.textPrimary),
      titleSmall:    TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w600, color: KColors.textPrimary),
      bodyLarge:     TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w400, color: KColors.textPrimary),
      bodyMedium:    TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w400, color: KColors.textSecondary),
      bodySmall:     TextStyle(fontFamily: 'Inter', fontSize: 13, fontWeight: FontWeight.w400, color: KColors.textSecondary),
      labelLarge:    TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, color: KColors.textPrimary),
      labelMedium:   TextStyle(fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w500, color: KColors.textSecondary),
      labelSmall:    TextStyle(fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w500, color: KColors.textHint, letterSpacing: 0.2),
    ),

    scaffoldBackgroundColor: KColors.background,
  );
}
