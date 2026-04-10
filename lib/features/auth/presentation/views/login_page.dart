import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../viewmodels/auth_cubit.dart';
import '../../../../core/constants/app_constants.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthCubit>().login(
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0D0D1A);
    const navyCard = Color(0xFF15152A);
    const brand = Color(0xFFE07B39);
    const amber = Color(0xFFF4A851);
    const fd = 'SpaceGrotesk';

    return Scaffold(
      backgroundColor: navy,
      body: BlocListener<AuthCubit, AuthState>(
        listener: (context, state) {
          if (state is AuthAuthenticated) context.go(AppConstants.homeRoute);
          if (state is AuthError) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(state.message),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              backgroundColor: const Color(0xFF1E293B),
            ));
          }
        },
        child: Stack(
          children: [
            // ── Arrière-plan avec glows ──────────────────────────────
            Positioned(
              top: -120, right: -100,
              child: _Glow(color: brand.withValues(alpha: 0.20), size: 400),
            ),
            Positioned(
              bottom: -80, left: -60,
              child: _Glow(color: amber.withValues(alpha: 0.10), size: 320),
            ),

            // ── Contenu principal ────────────────────────────────────
            SafeArea(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.of(context).size.height -
                        MediaQuery.of(context).padding.top,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 40),

                        // ── Logo ───────────────────────────────────
                        const _LogoRow(fd: fd),
                        const SizedBox(height: 52),

                        // ── Titre principal ────────────────────────
                        Text(
                          'Les',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18, fontWeight: FontWeight.w300,
                            color: Colors.white.withValues(alpha: 0.45),
                            letterSpacing: 0.5, height: 1.8,
                          ),
                        ),
                        ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [Color(0xFFE07B39), Color(0xFFF4A851), Color(0xFFFFD080)],
                          ).createShader(bounds),
                          child: Text(
                            'services',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 72, fontWeight: FontWeight.w700,
                              letterSpacing: -3, height: 0.9,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        Text(
                          'de votre quartier.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18, fontWeight: FontWeight.w300,
                            color: Colors.white.withValues(alpha: 0.45),
                            letterSpacing: 0.5, height: 1.8,
                          ),
                        ),
                        const SizedBox(height: 40),

                        // ── Trust bar ──────────────────────────────
                        _TrustBar(),
                        const SizedBox(height: 36),

                        // ── Carte formulaire ───────────────────────
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(28),
                          decoration: BoxDecoration(
                            color: navyCard,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.08),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 40,
                                offset: const Offset(0, 16),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bon retour !',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 26, fontWeight: FontWeight.w700,
                                  letterSpacing: -0.8,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Connectez-vous à votre espace',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14, fontWeight: FontWeight.w400,
                                  color: Colors.white.withValues(alpha: 0.45),
                                ),
                              ),
                              const SizedBox(height: 28),

                              Form(
                                key: _formKey,
                                child: Column(
                                  children: [
                                    // Email
                                    _DarkTextField(
                                      controller: _emailCtrl,
                                      label: 'Adresse email',
                                      hint: 'vous@exemple.com',
                                      icon: Icons.mail_outline_rounded,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      validator: (v) {
                                        if (v == null || v.isEmpty) return 'Email requis';
                                        if (!v.contains('@')) return 'Email invalide';
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 14),

                                    // Mot de passe
                                    _DarkTextField(
                                      controller: _passwordCtrl,
                                      label: 'Mot de passe',
                                      hint: '••••••••',
                                      icon: Icons.lock_outline_rounded,
                                      obscureText: _obscure,
                                      textInputAction: TextInputAction.done,
                                      onFieldSubmitted: (_) => _submit(),
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscure
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          color: Colors.white38,
                                          size: 20,
                                        ),
                                        onPressed: () =>
                                            setState(() => _obscure = !_obscure),
                                      ),
                                      validator: (v) =>
                                          (v == null || v.isEmpty) ? 'Mot de passe requis' : null,
                                    ),
                                    const SizedBox(height: 28),

                                    // Bouton connexion
                                    BlocBuilder<AuthCubit, AuthState>(
                                      builder: (context, state) {
                                        final loading = state is AuthLoading;
                                        return SizedBox(
                                          width: double.infinity,
                                          height: 54,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              gradient: const LinearGradient(
                                                colors: [Color(0xFFE07B39), Color(0xFFC0622A)],
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                              ),
                                              borderRadius: BorderRadius.circular(16),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: brand.withValues(alpha: 0.45),
                                                  blurRadius: 24,
                                                  offset: const Offset(0, 8),
                                                ),
                                              ],
                                            ),
                                            child: ElevatedButton(
                                              onPressed: loading ? null : _submit,
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: Colors.transparent,
                                                shadowColor: Colors.transparent,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(16),
                                                ),
                                                elevation: 0,
                                              ),
                                              child: loading
                                                  ? const SizedBox(
                                                      width: 22, height: 22,
                                                      child: CircularProgressIndicator(
                                                        strokeWidth: 2.5,
                                                        color: Colors.white,
                                                      ),
                                                    )
                                                  : Row(
                                                      mainAxisAlignment: MainAxisAlignment.center,
                                                      children: [
                                                        Text(
                                                          'Se connecter',
                                                          style: GoogleFonts.plusJakartaSans(
                                                            fontSize: 16,
                                                            fontWeight: FontWeight.w700,
                                                            color: Colors.white,
                                                            letterSpacing: 0.2,
                                                          ),
                                                        ),
                                                        const SizedBox(width: 8),
                                                        const Icon(
                                                          Icons.arrow_forward_rounded,
                                                          color: Colors.white,
                                                          size: 18,
                                                        ),
                                                      ],
                                                    ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // ── Séparateur ─────────────────────────────
                        Row(
                          children: [
                            Expanded(
                              child: Divider(
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                'ou',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  color: Colors.white.withValues(alpha: 0.3),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // ── Parcourir sans compte ──────────────────
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: OutlinedButton.icon(
                            onPressed: () => context.go(AppConstants.homeRoute),
                            icon: const Icon(Icons.explore_outlined, size: 18),
                            label: Text(
                              'Parcourir sans compte',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white.withValues(alpha: 0.65),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.12),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),

                        // ── Inscription ────────────────────────────
                        Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Pas encore de compte ? ',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  color: Colors.white.withValues(alpha: 0.45),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => context.go(AppConstants.registerRoute),
                                child: Text(
                                  "S'inscrire",
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: brand,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Widgets internes ───────────────────────────────────────────────────────────

class _Glow extends StatelessWidget {
  final Color color;
  final double size;
  const _Glow({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
    );
  }
}

class _LogoRow extends StatelessWidget {
  final String fd;
  const _LogoRow({required this.fd});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42, height: 42,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: const Icon(Icons.location_city_rounded, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 10),
        Text(
          'Kartier',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _TrustBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const avatarColors = [
      Color(0xFFE07B39),
      Color(0xFF7DA87B),
      Color(0xFFF4A851),
      Color(0xFF3B82F6),
    ];
    const labels = ['A', 'K', 'M', 'F'];

    return Row(
      children: [
        // Avatars empilés
        SizedBox(
          width: 4 * 26.0 + 8,
          height: 34,
          child: Stack(
            children: List.generate(4, (i) => Positioned(
              left: i * 22.0,
              child: Container(
                width: 32, height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: avatarColors[i],
                  border: Border.all(color: const Color(0xFF0D0D1A), width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  labels[i],
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white,
                  ),
                ),
              ),
            )),
          ),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13, color: Colors.white.withValues(alpha: 0.55),
                ),
                children: const [
                  TextSpan(
                    text: '200+ prestataires ',
                    style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(text: 'vérifiés'),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '★★★★★  4.8 / 5',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: const Color(0xFFF4A851),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DarkTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final void Function(String)? onFieldSubmitted;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;

  const _DarkTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.onFieldSubmitted,
    this.suffixIcon,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    const border = Color(0x1AFFFFFF);
    const focusBorder = Color(0xFFE07B39);
    const fillColor = Color(0xFF0D0D1A);

    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      validator: validator,
      style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: Colors.white38, size: 20),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: fillColor,
        labelStyle: GoogleFonts.plusJakartaSans(
          color: Colors.white38, fontWeight: FontWeight.w500, fontSize: 14,
        ),
        hintStyle: GoogleFonts.plusJakartaSans(
          color: Colors.white24, fontSize: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: focusBorder, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.red.shade400),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.red.shade400, width: 1.5),
        ),
        errorStyle: GoogleFonts.plusJakartaSans(
          color: Colors.red.shade300, fontSize: 12,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }
}
