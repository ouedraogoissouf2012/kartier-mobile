import 'package:flutter/material.dart';

import '../../domain/entities/role_inscription.dart';

/// Choix du profil à l'inscription, intégré au [Form] pour la validation.
///
/// Un [RadioGroup] de [RadioListTile] : les lecteurs d'écran annoncent des boutons radio
/// exclusifs (coché / non coché) et les flèches du clavier passent d'un profil à l'autre.
/// Seuls les profils de [RoleInscription] sont proposés : jamais administrateur (#20).
class ChampRoleInscription extends FormField<RoleInscription> {
  ChampRoleInscription({
    super.key,
    super.validator,
    super.enabled,
    ValueChanged<RoleInscription>? onChanged,
  }) : super(
          builder: (etat) => _SelecteurRole(etat: etat, onChanged: onChanged),
        );
}

class _OptionRole {
  const _OptionRole(this.role, this.titre, this.description, this.icone);

  final RoleInscription role;
  final String titre;
  final String description;
  final IconData icone;
}

const _options = [
  _OptionRole(
    RoleInscription.client,
    'Client',
    'Je cherche des services près de chez moi',
    Icons.person_outline_rounded,
  ),
  _OptionRole(
    RoleInscription.prestataire,
    'Prestataire',
    'Je propose mes services dans mon quartier',
    Icons.home_repair_service_outlined,
  ),
];

class _SelecteurRole extends StatelessWidget {
  const _SelecteurRole({required this.etat, required this.onChanged});

  final FormFieldState<RoleInscription> etat;
  final ValueChanged<RoleInscription>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final erreur = etat.errorText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RadioGroup<RoleInscription>(
          groupValue: etat.value,
          onChanged: (role) {
            if (role == null) return;
            etat.didChange(role);
            onChanged?.call(role);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, option) in _options.indexed) ...[
                if (index > 0) const SizedBox(height: 12),
                _TuileRole(
                  option: option,
                  choisie: etat.value == option.role,
                  active: etat.widget.enabled,
                  enErreur: erreur != null,
                ),
              ],
            ],
          ),
        ),
        if (erreur != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              erreur,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
            ),
          ),
      ],
    );
  }
}

class _TuileRole extends StatelessWidget {
  const _TuileRole({
    required this.option,
    required this.choisie,
    required this.active,
    required this.enErreur,
  });

  final _OptionRole option;
  final bool choisie;
  final bool active;
  final bool enErreur;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final bordure = choisie
        ? BorderSide(color: couleurs.primary, width: 2)
        : BorderSide(color: enErreur ? couleurs.error : couleurs.outline);

    return RadioListTile<RoleInscription>(
      value: option.role,
      enabled: active,
      controlAffinity: ListTileControlAffinity.trailing,
      // Le pastillage du choix reste lisible (≥ 3:1) sur le fond de la tuile choisie,
      // ce que `primary` n'assure pas sur `primaryContainer` en thème clair.
      activeColor: couleurs.onSurface,
      tileColor: choisie ? couleurs.primaryContainer : couleurs.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: bordure),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      secondary: Icon(option.icone, color: couleurs.onPrimaryContainer),
      title: Text(option.titre),
      subtitle: Text(option.description),
    );
  }
}
