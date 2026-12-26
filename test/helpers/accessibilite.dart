import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Rapport de contraste WCAG entre deux couleurs opaques.
double contraste(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final clair = la > lb ? la : lb;
  final sombre = la > lb ? lb : la;
  return (clair + 0.05) / (sombre + 0.05);
}

/// Couleur réellement peinte pour le texte trouvé par [cible] (une seule occurrence). Un `Text`
/// doté d'un `semanticsLabel` place une annotation sémantique au-dessus de son paragraphe :
/// on descend donc jusqu'au `RichText`.
Color couleurDuTexte(WidgetTester tester, Finder cible) {
  final paragraphe = find.descendant(of: cible, matching: find.byType(RichText), matchRoot: true);
  return tester.renderObject<RenderParagraph>(paragraphe).text.style!.color!;
}

/// Libellés des textes qui échouent au contraste WCAG AA (`textContrastGuideline`), pour
/// tolérer les défauts connus du design system sans masquer les nouveaux.
Future<Set<String>> libellesEnEchecDeContraste(WidgetTester tester) async {
  final evaluation = await textContrastGuideline.evaluate(tester);
  return RegExp(r'label: "([^"]*)"')
      .allMatches(evaluation.reason ?? '')
      .map((correspondance) => correspondance.group(1)!)
      .toSet();
}
