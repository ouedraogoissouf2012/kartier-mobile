import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../libelles_vocal.dart';
import '../viewmodels/lecture_vocale_cubit.dart';

/// Lecteur d'un message vocal ou d'un aperçu : lecture et pause, barre de progression que l'on peut
/// déplacer, durée (totale à l'arrêt, position pendant l'écoute). Un seul lecteur joue à la fois : il
/// suit l'état partagé de [LectureVocaleCubit].
class LecteurVocal extends StatefulWidget {
  const LecteurVocal({super.key, required this.source, required this.couleur, this.couleurTexte, this.styleTexte});

  final SourceVocale source;

  /// Icônes, curseur et piste parcourue (contraste de 3:1 au moins avec le fond).
  final Color couleur;

  /// Durée et explications (4,5:1 au moins avec le fond) ; [couleur] à défaut.
  final Color? couleurTexte;
  final TextStyle? styleTexte;

  @override
  State<LecteurVocal> createState() => _LecteurVocalState();
}

class _LecteurVocalState extends State<LecteurVocal> {
  /// Position, en millisecondes, pendant que l'utilisateur déplace le curseur.
  double? _glissement;

  @override
  Widget build(BuildContext context) {
    final cle = widget.source.cle;
    return BlocBuilder<LectureVocaleCubit, EtatLectureVocale>(
      buildWhen: (avant, apres) => avant.cle == cle || apres.cle == cle,
      builder: (context, etat) {
        final phase = etat.phaseDe(cle);
        final echec = etat.echecDe(cle);
        final duree = etat.dureeDe(cle) ?? widget.source.dureeAnnoncee;
        final ouverte = phase == PhaseLecture.lecture || phase == PhaseLecture.pause;
        final max = math.max(1, duree.inMilliseconds).toDouble();
        // Un déplacement du curseur interrompu par la fin de la piste ne fige pas la barre.
        final glissement = ouverte ? _glissement : null;
        final valeur = (glissement ?? etat.positionDe(cle).inMilliseconds.toDouble()).clamp(0.0, max);
        final style = (widget.styleTexte ?? Theme.of(context).textTheme.bodySmall)
            ?.copyWith(color: widget.couleurTexte ?? widget.couleur);

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _BoutonLecture(source: widget.source, phase: phase, couleur: widget.couleur),
                Expanded(
                  child: Semantics(
                    label: LibellesVocal.positionLecture,
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        activeTrackColor: widget.couleur,
                        inactiveTrackColor: widget.couleur.withValues(alpha: 0.35),
                        thumbColor: widget.couleur,
                        disabledActiveTrackColor: widget.couleur.withValues(alpha: 0.5),
                        disabledInactiveTrackColor: widget.couleur.withValues(alpha: 0.35),
                        disabledThumbColor: widget.couleur.withValues(alpha: 0.6),
                        overlayColor: widget.couleur.withValues(alpha: 0.12),
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6, disabledThumbRadius: 5),
                      ),
                      child: Slider(
                        value: valeur,
                        max: max,
                        onChanged: ouverte ? (v) => setState(() => _glissement = v) : null,
                        onChangeEnd: ouverte ? _chercher : null,
                        semanticFormatterCallback: (v) => '${LibellesVocal.duree(Duration(milliseconds: v.round()))} '
                            'sur ${LibellesVocal.dureeMessage(duree)}',
                      ),
                    ),
                  ),
                ),
                Text(
                  ouverte ? LibellesVocal.duree(Duration(milliseconds: valeur.round())) : LibellesVocal.dureeMessage(duree),
                  semanticsLabel: ouverte ? null : LibellesVocal.messageVocal(duree),
                  style: style,
                ),
              ],
            ),
            if (echec != null)
              Semantics(
                container: true,
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 12, bottom: 4),
                  child: Text(LibellesVocal.echecLecture(echec), style: style),
                ),
              ),
          ],
        );
      },
    );
  }

  void _chercher(double millisecondes) {
    setState(() => _glissement = null);
    context.read<LectureVocaleCubit>().chercher(widget.source, Duration(milliseconds: millisecondes.round()));
  }
}

class _BoutonLecture extends StatelessWidget {
  const _BoutonLecture({required this.source, required this.phase, required this.couleur});

  final SourceVocale source;
  final PhaseLecture phase;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    if (phase == PhaseLecture.chargement) {
      return SizedBox.square(
        dimension: 48,
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: couleur,
              semanticsLabel: LibellesVocal.chargement,
            ),
          ),
        ),
      );
    }
    final enLecture = phase == PhaseLecture.lecture;
    return IconButton(
      color: couleur,
      tooltip: enLecture ? LibellesVocal.mettreEnPause : LibellesVocal.ecouter,
      onPressed: () => context.read<LectureVocaleCubit>().basculer(source),
      icon: Icon(enLecture ? Icons.pause_rounded : Icons.play_arrow_rounded),
    );
  }
}
