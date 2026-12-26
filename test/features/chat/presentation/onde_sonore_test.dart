import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/features/chat/presentation/widgets/onde_sonore.dart';

PeintreOnde _peintre(List<double> niveaux, {int barres = 4}) =>
    PeintreOnde(niveaux: niveaux, couleur: Colors.black, barres: barres);

void main() {
  test('niveaux alignés à droite (le plus récent au bout), barres au repos devant', () {
    expect(_peintre(const [0.5, 1.0]).hauteurs(40), const [2.0, 2.0, 20.0, 40.0]);
  });

  test('plus de niveaux que de barres : seuls les derniers', () {
    expect(_peintre(const [0.1, 0.2, 0.25, 0.5, 0.75, 1.0]).hauteurs(40), const [10.0, 20.0, 30.0, 40.0]);
  });

  test('niveaux hors bornes ramenés de 0 à 1 ; le silence reste visible', () {
    expect(_peintre(const [-1, 0, 2, 0.01]).hauteurs(40), const [2.0, 2.0, 40.0, 2.0]);
  });

  test('repeint seulement si les niveaux ou la couleur changent', () {
    final peintre = _peintre(const [0.5]);
    expect(peintre.shouldRepaint(_peintre(const [0.5])), isFalse);
    expect(peintre.shouldRepaint(_peintre(const [0.6])), isTrue);
    expect(peintre.shouldRepaint(_peintre(const [0.5, 0.5])), isTrue);
    expect(peintre.shouldRepaint(PeintreOnde(niveaux: const [0.5], couleur: Colors.red, barres: 4)), isTrue);
  });

  testWidgets('décorative : absente de l’arbre sémantique', (tester) async {
    final poignee = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: OndeSonore(niveaux: [0.5, 0.8], couleur: Colors.black)),
    ));

    expect(find.byType(OndeSonore), findsOneWidget);
    expect(tester.getSemantics(find.byType(OndeSonore)).label, isEmpty);
    poignee.dispose();
  });
}
