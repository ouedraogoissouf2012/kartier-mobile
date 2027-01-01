import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme/couleurs_mise_en_avant.dart';
import 'core/theme/couleurs_statut.dart';
import 'core/theme/theme_cubit.dart';
import 'core/configuration/configuration_serveur.dart';
import 'core/configuration/demarrage_configuration.dart';
import 'features/auth/presentation/viewmodels/auth_cubit.dart';
import 'features/chat/domain/services/fichiers_vocaux.dart';
import 'injection/injection.dart';
import 'router/app_router.dart';

// ── Palette Warm Community (Light — Direction 1) ──────────────────────────────
class KColors {
  static const primary         = Color(0xFFE07B39); // Terracotta
  static const primaryDark     = Color(0xFFC0622A); // Terracotta foncé
  static const primaryLight    = Color(0xFFF9D5BC); // Terracotta clair
  static const secondary       = Color(0xFFF4A851); // Ambre chaud
  static const secondaryDark   = Color(0xFFD97706); // Ambre foncé
  static const accent          = Color(0xFF7DA87B); // Vert sauge
  static const accentDark      = Color(0xFF5A8A58); // Vert sauge foncé
  static const surface         = Color(0xFFFFFFFF);
  static const background      = Color(0xFFFDF6EC); // Crème
  static const surfaceVar      = Color(0xFFFFF3E0); // Crème légère
  static const border          = Color(0xFFE8D5C0); // Bordure chaleureuse
  static const outlineVariant  = Color(0xFFF1E8DC); // Crème bordure variante
  static const textPrimary     = Color(0xFF1A0A00); // Brun très foncé
  static const textSecondary   = Color(0xFF6B4226); // Brun moyen
  static const textHint        = Color(0xFFB08060); // Brun clair
  static const success         = Color(0xFF059669); // Vert succès
  static const warning         = Color(0xFFF59E0B); // Ambre warning
  static const error           = Color(0xFFEF4444); // Rouge erreur
  static const info            = Color(0xFF3B82F6); // Bleu info
  // Statuts demandes (stables cross-theme)
  static const statutOuverte    = Color(0xFF3B82F6);
  static const statutOuverteBg  = Color(0xFFEFF6FF);
  static const statutEnCours    = Color(0xFFE07B39);
  static const statutEnCoursBg  = Color(0xFFFFF3E0);
  static const statutTerminee   = Color(0xFF059669);
  static const statutTermineeBg = Color(0xFFF0FDF4);
  static const statutAnnulee    = Color(0xFF94A3B8);
  static const statutAnnuleeBg  = Color(0xFFF1F5F9);
}

// ── Palette Glassmorphism Dark (Dark — Direction 3) ───────────────────────────
class KColorsDark {
  static const primary         = Color(0xFF00D4FF); // Cyan électrique
  static const primaryDark     = Color(0xFF00A8CC);
  static const primaryLight    = Color(0xFF003D4D);
  static const secondary       = Color(0xFF9B5CF6); // Violet
  static const secondaryDark   = Color(0xFF7C3AED);
  static const accent          = Color(0xFF7DA87B); // Vert sauge
  static const surface         = Color(0xFF12121A);
  static const background      = Color(0xFF0A0A0F);
  static const surfaceVar      = Color(0xFF1A1A28);
  static const glassOverlay    = Color(0x14FFFFFF);
  static const border          = Color(0x1AFFFFFF);
  static const textPrimary     = Color(0xFFF0F0FF);
  static const textSecondary   = Color(0xFFB0B0CC);
  static const textHint        = Color(0xFF606080);
  static const success         = Color(0xFF10B981);
  static const warning         = Color(0xFFF59E0B);
  static const error           = Color(0xFFEF4444);
  static const info            = Color(0xFF60A5FA);
  static const statutOuverte    = Color(0xFF60A5FA);
  static const statutOuverteBg  = Color(0xFF1A2540);
  static const statutEnCours    = Color(0xFF00D4FF);
  static const statutEnCoursBg  = Color(0xFF0A2030);
  static const statutTerminee   = Color(0xFF10B981);
  static const statutTermineeBg = Color(0xFF0A2018);
  static const statutAnnulee    = Color(0xFF606080);
  static const statutAnnuleeBg  = Color(0xFF18181E);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Adresse du serveur de cette compilation (#22) : invalide, l'application s'arrête sur un écran qui l'explique,
  // sans contacter aucun serveur ni se rabattre sur une autre adresse.
  final configuration =
      configurationAuDemarrage(lire: ConfigurationServeur.deCetteCompilation, afficher: runApp);
  if (configuration == null) return;
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));
  final prefs = await SharedPreferences.getInstance();
  await configureDependencies(configuration);
  getIt.registerSingleton<ThemeCubit>(ThemeCubit(prefs));
  // Messages vocaux (#13) : restes d'une session interrompue (enregistrement abandonné, écoutes
  // téléchargées) effacés du cache privé. Sans attendre : un enregistrement demandé entre-temps attend
  // la fin de la purge, et une purge qui échoue n'empêche rien.
  getIt<FichiersVocaux>().purger().ignore();
  runApp(const KartierApp());
}

class KartierApp extends StatefulWidget {
  const KartierApp({super.key});

  @override
  State<KartierApp> createState() => _KartierAppState();
}

class _KartierAppState extends State<KartierApp> {
  late final AuthCubit _authCubit;
  late final ThemeCubit _themeCubit;
  late final AppRouter _appRouter;

  @override
  void initState() {
    super.initState();
    _authCubit = getIt<AuthCubit>()..restoreSession();
    _themeCubit = getIt<ThemeCubit>();
    _appRouter = AppRouter(_authCubit);
  }

  @override
  void dispose() {
    _authCubit.close();
    _themeCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _authCubit),
        BlocProvider.value(value: _themeCubit),
      ],
      child: BlocBuilder<ThemeCubit, ThemeMode>(
        bloc: _themeCubit,
        builder: (context, themeMode) {
          return MaterialApp.router(
            title: 'Kartier',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(),
            darkTheme: buildDarkTheme(),
            themeMode: themeMode,
            routerConfig: _appRouter.router,
          );
        },
      ),
    );
  }
}

ThemeData buildTheme() {
  const colorScheme = ColorScheme(
    brightness:              Brightness.light,
    primary:                 KColors.primary,
    onPrimary:               Colors.white,
    primaryContainer:        KColors.primaryLight,
    onPrimaryContainer:      KColors.primaryDark,
    secondary:               KColors.secondary,
    onSecondary:             Colors.white,
    secondaryContainer:      Color(0xFFFFF3C7),
    onSecondaryContainer:    Color(0xFF92400E),
    tertiary:                KColors.accent,
    onTertiary:              Colors.white,
    error:                   KColors.error,
    onError:                 Colors.white,
    errorContainer:          Color(0xFFFEE2E2),
    onErrorContainer:        Color(0xFFB91C1C),
    surface:                 KColors.surface,
    onSurface:               KColors.textPrimary,
    surfaceContainerHighest: KColors.surfaceVar,
    outline:                 KColors.border,
    outlineVariant:          KColors.outlineVariant,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    // Succès, attention, danger, mise en avant : couples fond / contenu absents du ColorScheme.
    extensions: const [CouleursStatut.clair, CouleursMiseEnAvant.clair],

    // ── AppBar ────────────────────────────────────────────────────────────────
    appBarTheme: AppBarTheme(
      backgroundColor: KColors.primary,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 2,
      centerTitle: false,
      titleTextStyle: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: Colors.white,
      ),
      iconTheme: const IconThemeData(color: Colors.white),
      actionsIconTheme: const IconThemeData(color: Colors.white),
      systemOverlayStyle: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    ),

    // ── Navigation bar (bottom) ───────────────────────────────────────────────
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: KColors.background,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: KColors.primary, size: 24);
        }
        return const IconThemeData(color: KColors.textHint, size: 24);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: KColors.primary);
        }
        return GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: KColors.textHint);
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
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.2),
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
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),

    // ── Text buttons ──────────────────────────────────────────────────────────
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: KColors.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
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
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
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
      labelStyle: GoogleFonts.inter(color: KColors.textSecondary, fontWeight: FontWeight.w500),
      hintStyle: GoogleFonts.inter(color: KColors.textHint),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),

    // ── Chips ─────────────────────────────────────────────────────────────────
    chipTheme: ChipThemeData(
      backgroundColor: KColors.surfaceVar,
      selectedColor: KColors.primaryLight,
      labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
    ),

    // ── Snack bar ─────────────────────────────────────────────────────────────
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF1E293B),
      contentTextStyle: GoogleFonts.inter(color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
      elevation: 8,
    ),

    // ── Dialog ────────────────────────────────────────────────────────────────
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      elevation: 24,
      titleTextStyle: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: KColors.textPrimary),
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
    textTheme: GoogleFonts.interTextTheme(const TextTheme(
      displayLarge:  TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: KColors.textPrimary),
      displayMedium: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: KColors.textPrimary),
      headlineLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: KColors.textPrimary),
      headlineMedium:TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.1, color: KColors.textPrimary),
      titleLarge:    TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: KColors.textPrimary),
      titleMedium:   TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: KColors.textPrimary),
      titleSmall:    TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: KColors.textPrimary),
      bodyLarge:     TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: KColors.textPrimary),
      bodyMedium:    TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: KColors.textSecondary),
      bodySmall:     TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: KColors.textSecondary),
      labelLarge:    TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: KColors.textPrimary),
      labelMedium:   TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: KColors.textSecondary),
      labelSmall:    TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: KColors.textHint, letterSpacing: 0.2),
    )),

    scaffoldBackgroundColor: KColors.background,
  );
}

ThemeData buildDarkTheme() {
  const colorScheme = ColorScheme(
    brightness:              Brightness.dark,
    primary:                 KColorsDark.primary,
    onPrimary:               KColorsDark.background,
    primaryContainer:        KColorsDark.primaryLight,
    onPrimaryContainer:      KColorsDark.primary,
    secondary:               KColorsDark.secondary,
    onSecondary:             Colors.white,
    secondaryContainer:      Color(0xFF2D1B69),
    onSecondaryContainer:    KColorsDark.secondary,
    tertiary:                KColorsDark.accent,
    onTertiary:              Colors.white,
    error:                   KColorsDark.error,
    onError:                 Colors.white,
    errorContainer:          Color(0xFF400000),
    onErrorContainer:        KColorsDark.error,
    surface:                 KColorsDark.surface,
    onSurface:               KColorsDark.textPrimary,
    surfaceContainerHighest: KColorsDark.surfaceVar,
    outline:                 KColorsDark.border,
    outlineVariant:          KColorsDark.glassOverlay,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    extensions: const [CouleursStatut.sombre, CouleursMiseEnAvant.sombre],
    scaffoldBackgroundColor: KColorsDark.background,

    textTheme: GoogleFonts.interTextTheme(const TextTheme(
      displayLarge:  TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: KColorsDark.textPrimary),
      displayMedium: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.3, color: KColorsDark.textPrimary),
      headlineLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: KColorsDark.textPrimary),
      headlineMedium:TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.1, color: KColorsDark.textPrimary),
      titleLarge:    TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: KColorsDark.textPrimary),
      titleMedium:   TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: KColorsDark.textPrimary),
      titleSmall:    TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: KColorsDark.textPrimary),
      bodyLarge:     TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: KColorsDark.textPrimary),
      bodyMedium:    TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: KColorsDark.textSecondary),
      bodySmall:     TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: KColorsDark.textSecondary),
      labelLarge:    TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: KColorsDark.textPrimary),
      labelMedium:   TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: KColorsDark.textSecondary),
      labelSmall:    TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: KColorsDark.textHint, letterSpacing: 0.2),
    )),

    appBarTheme: AppBarTheme(
      backgroundColor: KColorsDark.surface,
      foregroundColor: KColorsDark.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 2,
      centerTitle: false,
      titleTextStyle: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: KColorsDark.textPrimary,
      ),
      iconTheme: const IconThemeData(color: KColorsDark.textPrimary),
      actionsIconTheme: const IconThemeData(color: KColorsDark.textPrimary),
    ),

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: KColorsDark.surface,
      indicatorColor: KColorsDark.primaryLight,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: KColorsDark.primary, size: 24);
        }
        return const IconThemeData(color: KColorsDark.textHint, size: 24);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: KColorsDark.primary);
        }
        return GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500, color: KColorsDark.textHint);
      }),
      elevation: 8,
      shadowColor: Colors.black45,
      surfaceTintColor: Colors.transparent,
    ),

    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: KColorsDark.border, width: 1),
      ),
      color: KColorsDark.surface,
      margin: EdgeInsets.zero,
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: KColorsDark.primary,
        foregroundColor: KColorsDark.background,
        minimumSize: const Size(88, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        elevation: 0,
      ).copyWith(
        overlayColor: WidgetStateProperty.all(Colors.white12),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: KColorsDark.primary,
        side: const BorderSide(color: KColorsDark.primary, width: 1.5),
        minimumSize: const Size(88, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KColorsDark.surfaceVar,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KColorsDark.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KColorsDark.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KColorsDark.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KColorsDark.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KColorsDark.error, width: 2),
      ),
      labelStyle: GoogleFonts.inter(color: KColorsDark.textSecondary, fontWeight: FontWeight.w500),
      hintStyle: GoogleFonts.inter(color: KColorsDark.textHint),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),

    snackBarTheme: SnackBarThemeData(
      backgroundColor: KColorsDark.surfaceVar,
      contentTextStyle: GoogleFonts.inter(color: KColorsDark.textPrimary, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
      elevation: 8,
    ),

    chipTheme: ChipThemeData(
      backgroundColor: KColorsDark.surfaceVar,
      selectedColor: KColorsDark.primaryLight,
      labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: KColorsDark.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: KColorsDark.primary,
        foregroundColor: KColorsDark.background,
        minimumSize: const Size(88, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
        textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),

    dividerTheme: const DividerThemeData(color: KColorsDark.border, thickness: 1, space: 0),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: KColorsDark.primary),

    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: KColorsDark.primary,
      foregroundColor: KColorsDark.background,
      elevation: 4,
      shape: StadiumBorder(),
    ),
  );
}
