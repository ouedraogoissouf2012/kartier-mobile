import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur.dart';
import 'package:kartier_mobile/core/configuration/configuration_serveur_invalide.dart';
import 'package:kartier_mobile/core/configuration/ecran_configuration_invalide.dart';
import 'package:kartier_mobile/core/network/api_client.dart';
import 'package:kartier_mobile/injection/injection.dart';
import 'package:kartier_mobile/main.dart' as app;

// Le vrai point d'entrée (#22) : sans adresse du serveur à la compilation (cas de cette passe de tests), main() s'arrête
// sur l'écran explicatif, avant de construire la moindre dépendance réseau.

void main() {
  tearDown(getIt.reset);

  testWidgets('main() sans $cleUrlServeur : écran explicatif, erreur signalée, aucune dépendance construite',
      (tester) async {
    // main() est `void … async` : l'adresse refusée l'arrête avant son premier `await`, rien à attendre.
    app.main();
    await tester.pump();

    expect(find.byType(EcranConfigurationInvalide), findsOneWidget);
    expect(find.text('Kartier ne peut pas démarrer'), findsOneWidget);
    // L'erreur que main() a signalée au journal, recueillie par le binding de test.
    expect(
      tester.takeException(),
      isA<ConfigurationServeurInvalide>().having((e) => e.motif, 'motif', MotifConfigurationInvalide.absente),
    );
    expect(getIt.isRegistered<ApiClient>(), isFalse);
  }, skip: const bool.hasEnvironment(cleUrlServeur));
}
