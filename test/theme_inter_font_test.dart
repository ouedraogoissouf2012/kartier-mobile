import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kartier_mobile/main.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Désactive le chargement réseau des polices en environnement de test.
    // GoogleFonts retourne quand même le bon fontFamily dans le TextStyle.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('textTheme utilise la police Inter (GoogleFonts)', (tester) async {
    late ThemeData theme;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(builder: (context) {
          theme = Theme.of(context);
          return const SizedBox.shrink();
        }),
      ),
    );
    expect(theme.textTheme.bodyMedium?.fontFamily, contains('Inter'));
  });

  testWidgets('filledButtonTheme textStyle utilise la police Inter', (tester) async {
    late ThemeData theme;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(builder: (context) {
          theme = Theme.of(context);
          return const SizedBox.shrink();
        }),
      ),
    );
    final style = theme.filledButtonTheme.style;
    final textStyle = style?.textStyle?.resolve({WidgetState.pressed});
    expect(textStyle?.fontFamily, contains('Inter'));
  });
}
