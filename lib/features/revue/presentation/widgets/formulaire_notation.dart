import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/couleurs_statut.dart';
import '../../domain/entities/saisie_revue.dart';
import '../libelles_revue.dart';
import 'selecteur_note.dart';

/// Note (obligatoire) et commentaire (facultatif), contrôlés avec les règles du serveur avant tout
/// envoi : seule une [SaisieRevue] valide est remise à [onEnvoyer].
///
/// Le commentaire n'est jamais tronqué en silence : au-delà de 500 caractères, le compteur et le
/// champ passent en erreur, et l'envoi est refusé jusqu'à correction.
class FormulaireNotation extends StatefulWidget {
  const FormulaireNotation({super.key, required this.envoiEnCours, required this.onEnvoyer});

  /// Une note est en route : la saisie est figée et l'envoi désactivé.
  final bool envoiEnCours;

  final ValueChanged<SaisieRevue> onEnvoyer;

  @override
  State<FormulaireNotation> createState() => _FormulaireNotationState();
}

class _FormulaireNotationState extends State<FormulaireNotation> {
  final _formulaire = GlobalKey<FormState>();
  final _note = GlobalKey<FormFieldState<int>>();
  final _commentaire = TextEditingController();

  @override
  void dispose() {
    _commentaire.dispose();
    super.dispose();
  }

  void _envoyer() {
    if (widget.envoiEnCours || !_formulaire.currentState!.validate()) return;
    final saisie = SaisieRevue.valider(note: _note.currentState!.value, commentaire: _commentaire.text);
    if (saisie != null) widget.onEnvoyer(saisie);
  }

  static String? _message(ErreurSaisieRevue? erreur) => erreur == null ? null : LibellesRevue.erreurSaisie(erreur);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Texte d'erreur en `contenuDanger` : AA sur la feuille dans les deux thèmes, ce que `error`
    // clair n'atteint pas (3,76:1, #43).
    final styleErreur = theme.textTheme.bodySmall?.copyWith(color: CouleursStatut.de(theme).contenuDanger);

    return Form(
      key: _formulaire,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FormField<int>(
            key: _note,
            validator: (note) => _message(SaisieRevue.erreurNote(note)),
            builder: (champ) => SelecteurNote(
              valeur: champ.value,
              erreur: champ.errorText,
              onChanged: widget.envoiEnCours
                  ? null
                  : (note) {
                      champ.didChange(note);
                      if (champ.hasError) champ.validate();
                    },
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _commentaire,
            readOnly: widget.envoiEnCours,
            minLines: 3,
            maxLines: 6,
            maxLength: SaisieRevue.commentaireLongueurMax,
            maxLengthEnforcement: MaxLengthEnforcement.none,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (texte) => _message(SaisieRevue.erreurCommentaire(texte ?? '')),
            decoration: InputDecoration(
              labelText: 'Commentaire (facultatif)',
              alignLabelWithHint: true,
              errorStyle: styleErreur,
              errorMaxLines: 3,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: widget.envoiEnCours ? null : _envoyer,
            icon: widget.envoiEnCours
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send_rounded),
            label: Text(widget.envoiEnCours ? 'Envoi en cours…' : 'Envoyer ma note'),
          ),
        ],
      ),
    );
  }
}
