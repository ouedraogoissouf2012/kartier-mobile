import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur_invalide.dart';
import 'package:kartier_mobile/core/configuration/demarrage_configuration.dart';
import 'package:kartier_mobile/core/configuration/ecran_configuration_invalide.dart';
import 'package:kartier_mobile/core/configuration/mode_compilation.dart';

// Version de production SIMULÉE avec les vraies constantes du framework (#22), hors de test/ : ce fichier ne tourne
// que dans l'étape dédiée de la CI, compilé avec
//   flutter test --dart-define=dart.vm.product=true --dart-define=KARTIER_URL_SERVEUR=http://10.0.2.2:8080 test_release
// `dart.vm.product=true` rend `kReleaseMode` vrai (flutter_tools laisse la ligne de commande fixer cette constante en
// debug : packages/flutter_tools/lib/src/compile.dart). Les règles de production sont ainsi éprouvées par le chemin
// réel `ModeCompilation.courant` → `ConfigurationServeur.deCetteCompilation()`, pas seulement par un mode injecté.
//
// Aucun testWidgets ici : `flutter test` garde les assertions actives, et avec kReleaseMode vrai le framework lève dès
// qu'un arbre de widgets se construit (`_focusDebug was called in Release mode`, widgets/focus_manager.dart, mesuré).
// L'écran et main() sont testés en debug, dans test/.

void main() {
  test('compilée comme une version de production (sinon l’étape a perdu sa constante)', () {
    expect(kReleaseMode, isTrue, reason: 'lancer avec --dart-define=dart.vm.product=true');
    expect(ModeCompilation.courant, ModeCompilation.release);
  });

  test('l’adresse HTTP fournie à la compilation est refusée : HTTPS seulement en production', () {
    expect(const String.fromEnvironment(cleUrlServeur), startsWith('http://'),
        reason: 'lancer avec --dart-define=$cleUrlServeur=http://…');
    expect(
      ConfigurationServeur.deCetteCompilation,
      throwsA(isA<ConfigurationServeurInvalide>()
          .having((e) => e.motif, 'motif', MotifConfigurationInvalide.httpEnClairEnProduction)),
    );
  });

  test('démarrage : arrêté sur l’écran explicatif, aucune configuration rendue, aucun repli', () {
    final affiches = <Widget>[];
    final signalees = <FlutterErrorDetails>[];
    final gestionnaireDOrigine = FlutterError.onError;
    FlutterError.onError = signalees.add;
    addTearDown(() => FlutterError.onError = gestionnaireDOrigine);

    final configuration =
        configurationAuDemarrage(lire: ConfigurationServeur.deCetteCompilation, afficher: affiches.add);

    expect(configuration, isNull);
    expect(affiches.single, isA<EcranConfigurationInvalide>());
    expect((affiches.single as EcranConfigurationInvalide).erreur.motif,
        MotifConfigurationInvalide.httpEnClairEnProduction);
    expect(signalees, hasLength(1));
  });

  test('la même compilation accepte une adresse HTTPS publique', () {
    final configuration = ConfigurationServeur.depuis('https://api.example.org', mode: ModeCompilation.courant);

    expect(configuration.urlApi.toString(), 'https://api.example.org/api/v1');
  });
}
