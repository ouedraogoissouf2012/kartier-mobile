import 'package:flutter/foundation.dart';

/// Mode de compilation de l'application : il décide des adresses de serveur acceptées (#22).
///
/// Passé en paramètre là où une règle en dépend (plutôt que `kReleaseMode` lu sur place) : les règles de la
/// version de production se testent ainsi sans la compiler.
enum ModeCompilation {
  /// `flutter run` : développement, serveur local.
  debug,

  /// `flutter run --profile` : mesures de performance sur un appareil, serveur de développement.
  profile,

  /// Version distribuée (`flutter build apk`, `appbundle`, `ipa`).
  release;

  /// Le mode de CETTE compilation, d'après les constantes du framework.
  static ModeCompilation get courant => depuis(release: kReleaseMode, profile: kProfileMode);

  /// Mode correspondant aux constantes du framework. Les deux ne sont jamais vraies ensemble ; si elles l'étaient, la
  /// règle la plus stricte s'appliquerait (release).
  static ModeCompilation depuis({required bool release, required bool profile}) {
    if (release) return ModeCompilation.release;
    if (profile) return ModeCompilation.profile;
    return ModeCompilation.debug;
  }

  /// HTTP en clair toléré : hors version de production seulement, pour un serveur de développement local.
  bool get accepteHttpEnClair => this != ModeCompilation.release;

  /// Serveur sur le poste de développement ou le réseau local toléré : hors version de production seulement.
  bool get accepteHoteDeReseauLocal => this != ModeCompilation.release;
}
