import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/demande_inscription.dart';
import '../../domain/entities/regles_inscription.dart';
import '../../domain/entities/role_inscription.dart';
import '../viewmodels/auth_cubit.dart';
import '../viewmodels/validateurs_inscription.dart';
import '../widgets/bandeau_erreur_auth.dart';
import '../widgets/champ_role_inscription.dart';
import '../widgets/hero_auth.dart';

/// Création de compte : choix du profil (client ou prestataire), identité, contact et mot
/// de passe. Les règles viennent du domaine ([ValidateursInscription]), l'envoi de
/// l'[AuthCubit] ; la page ne fait que composer et présenter.
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formulaire = GlobalKey<FormState>();
  final _prenom = TextEditingController();
  final _nom = TextEditingController();
  final _email = TextEditingController();
  final _telephone = TextEditingController();
  final _motDePasse = TextEditingController();

  RoleInscription? _role;
  bool _motDePasseMasque = true;

  /// Après une première tentative, chaque erreur se met à jour pendant la saisie.
  bool _envoiTente = false;

  /// Échec du dernier envoi fait depuis cette page. Une erreur antérieure du cubit (une
  /// connexion ratée, par exemple) n'est donc jamais affichée ici.
  CauseErreurAuth? _echec;

  @override
  void dispose() {
    _prenom.dispose();
    _nom.dispose();
    _email.dispose();
    _telephone.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  void _envoyer() {
    setState(() => _envoiTente = true);
    final invalides = _formulaire.currentState!.validateGranularly();
    if (invalides.isNotEmpty) {
      Scrollable.ensureVisible(
        invalides.first.context,
        alignment: 0.1,
        duration: const Duration(milliseconds: 250),
      );
      return;
    }
    context.read<AuthCubit>().register(
          DemandeInscription(
            prenom: _prenom.text,
            nom: _nom.text,
            email: _email.text,
            telephone: _telephone.text,
            motDePasse: _motDePasse.text,
            role: _role!,
          ),
        );
  }

  void _surEtatAuth(BuildContext context, AuthState etat) {
    switch (etat) {
      case AuthAuthenticated():
        context.go(AppConstants.homeRoute);
      case AuthLoading():
        setState(() => _echec = null);
      case AuthError(:final cause):
        setState(() => _echec = cause);
      default:
        break;
    }
  }

  void _surEmailModifie(String _) {
    // L'adresse signalée comme déjà utilisée vient d'être changée : le signalement est caduc.
    if (_echec == CauseErreurAuth.emailDejaUtilise) setState(() => _echec = null);
  }

  void _allerALaConnexion() => context.go(AppConstants.loginRoute);

  @override
  Widget build(BuildContext context) {
    // Page sans AppBar : icônes de la barre d'état lisibles sur le fond, hero compris.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: BlocConsumer<AuthCubit, AuthState>(
          listener: _surEtatAuth,
          buildWhen: (avant, apres) => (avant is AuthLoading) != (apres is AuthLoading),
          builder: (context, etat) {
            final enCours = etat is AuthLoading;
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const HeroAuth(
                    surtitre: 'Rejoindre Kartier',
                    titre: 'Créer votre compte',
                    sousTitre: 'Trouvez ou proposez des services près de chez vous.',
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                      child: _formulaireInscription(context, enCours: enCours),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _formulaireInscription(BuildContext context, {required bool enCours}) {
    final textes = Theme.of(context).textTheme;
    final echec = _echec;

    return Form(
      key: _formulaire,
      autovalidateMode: _envoiTente ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text('Je suis', style: textes.titleMedium)),
            const SizedBox(height: 12),
            ChampRoleInscription(
              enabled: !enCours,
              validator: ValidateursInscription.role,
              onChanged: (role) => setState(() => _role = role),
            ),
            const SizedBox(height: 28),
            Semantics(header: true, child: Text('Vos informations', style: textes.titleMedium)),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: _champsIdentite(enCours: enCours),
              ),
            ),
            if (echec != null) ...[
              const SizedBox(height: 20),
              BandeauErreurAuth(
                message: echec.message,
                libelleAction: echec == CauseErreurAuth.emailDejaUtilise ? 'Se connecter' : null,
                onAction: echec == CauseErreurAuth.emailDejaUtilise ? _allerALaConnexion : null,
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: enCours ? null : _envoyer,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: enCours ? const _EnvoiEnCours() : const Text('Créer mon compte'),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Déjà un compte ?', style: textes.bodyMedium),
                TextButton(
                  onPressed: enCours ? null : _allerALaConnexion,
                  child: const Text('Se connecter'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _champsIdentite({required bool enCours}) {
    const espace = SizedBox(height: 16);
    final masque = _motDePasseMasque;

    return Column(
      children: [
        TextFormField(
          controller: _prenom,
          enabled: !enCours,
          decoration: const InputDecoration(
            labelText: 'Prénom',
            prefixIcon: Icon(Icons.person_outline_rounded),
          ),
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.givenName],
          autovalidateMode: AutovalidateMode.onUnfocus,
          validator: ValidateursInscription.prenom,
        ),
        espace,
        TextFormField(
          controller: _nom,
          enabled: !enCours,
          decoration: const InputDecoration(
            labelText: 'Nom',
            prefixIcon: Icon(Icons.badge_outlined),
          ),
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.familyName],
          autovalidateMode: AutovalidateMode.onUnfocus,
          validator: (saisie) => ValidateursInscription.nom(saisie, prenom: _prenom.text),
        ),
        espace,
        TextFormField(
          controller: _email,
          enabled: !enCours,
          decoration: const InputDecoration(
            labelText: 'Adresse email',
            prefixIcon: Icon(Icons.mail_outline_rounded),
          ),
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          autovalidateMode: AutovalidateMode.onUnfocus,
          forceErrorText: _echec == CauseErreurAuth.emailDejaUtilise ? 'Adresse déjà utilisée' : null,
          onChanged: _surEmailModifie,
          validator: ValidateursInscription.email,
        ),
        espace,
        TextFormField(
          controller: _telephone,
          enabled: !enCours,
          decoration: const InputDecoration(
            labelText: 'Téléphone',
            helperText: 'Facultatif · ex. +225 07 00 00 00 00',
            prefixIcon: Icon(Icons.phone_outlined),
          ),
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.telephoneNumber],
          autovalidateMode: AutovalidateMode.onUnfocus,
          validator: ValidateursInscription.telephone,
        ),
        espace,
        TextFormField(
          controller: _motDePasse,
          enabled: !enCours,
          obscureText: masque,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'Mot de passe',
            helperText: 'Au moins ${ReglesInscription.longueurMinMotDePasse} caractères',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              tooltip: masque ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
              icon: Icon(masque ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              onPressed: () => setState(() => _motDePasseMasque = !masque),
            ),
          ),
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.newPassword],
          autovalidateMode: AutovalidateMode.onUnfocus,
          onFieldSubmitted: (_) => _envoyer(),
          validator: ValidateursInscription.motDePasse,
        ),
      ],
    );
  }
}

class _EnvoiEnCours extends StatelessWidget {
  const _EnvoiEnCours();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
        SizedBox(width: 12),
        Flexible(child: Text('Création du compte…')),
      ],
    );
  }
}
