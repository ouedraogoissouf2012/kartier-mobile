/// Lecture des dates de l'API Kartier.
///
/// Le backend sérialise des `LocalDateTime` Java : des dates sans fuseau, « heure locale du
/// serveur, sans fuseau, comme le reste de l'API » (kartier-backend, `CohortesResponse`), au
/// format `ISO_LOCAL_DATE_TIME` de Jackson : `2026-12-25T10:15:30.123456`, secondes toujours
/// écrites, fraction absente ou privée de ses zéros finaux.
///
/// Kartier sert Abidjan : l'heure du serveur est celle d'`Africa/Abidjan`, UTC+0 toute l'année
/// (sans heure d'été), comme celle d'un conteneur laissé en UTC. Une date sans fuseau est donc
/// lue comme UTC : l'instant reste exact sur un appareil réglé sur un autre fuseau (diaspora,
/// voyage), qui l'affiche ensuite à sa propre heure locale. Une date qui porte un fuseau (`Z` ou
/// `±hh:mm`), si le backend en publie un un jour, est lue avec ce fuseau.
///
/// La lecture est stricte : seule la forme ci-dessus est acceptée, et une date impossible
/// (30 février, 24 h, seconde 60…) est refusée au lieu d'être « normalisée » en silence comme le
/// fait `DateTime.parse`. Toute anomalie lève une [FormatException].
///
/// Rend un instant en UTC (`isUtc`).
DateTime dateDuServeur(Object? brut) {
  if (brut is! String) throw FormatException('date : texte ISO-8601 attendu, reçu $brut');
  final morceaux = _forme.firstMatch(brut);
  if (morceaux == null) throw FormatException('date mal formée : $brut');
  int nombre(int groupe) => int.parse(morceaux.group(groupe)!);

  final annee = nombre(1);
  final mois = nombre(2);
  final jour = nombre(3);
  final heure = nombre(4);
  final minute = nombre(5);
  final seconde = nombre(6);
  // Fraction ramenée à la microseconde, précision de DateTime (et des TIMESTAMP du backend).
  final microsecondes = int.parse((morceaux.group(7) ?? '').padRight(6, '0').substring(0, 6));

  final heureMurale = DateTime.utc(annee, mois, jour, heure, minute, seconde, 0, microsecondes);
  final reconnue = heureMurale.year == annee &&
      heureMurale.month == mois &&
      heureMurale.day == jour &&
      heureMurale.hour == heure &&
      heureMurale.minute == minute &&
      heureMurale.second == seconde;
  if (!reconnue) throw FormatException('date impossible : $brut');

  final signe = morceaux.group(9);
  if (signe == null) return heureMurale; // sans fuseau (heure du serveur, UTC) ou « Z »
  final heuresDecalage = nombre(10);
  final minutesDecalage = nombre(11);
  if (heuresDecalage > 18 || minutesDecalage > 59) throw FormatException('fuseau impossible : $brut');
  final decalage = Duration(hours: heuresDecalage, minutes: minutesDecalage);
  return signe == '+' ? heureMurale.subtract(decalage) : heureMurale.add(decalage);
}

/// `aaaa-mm-jjThh:mm:ss[.fraction][Z|±hh:mm]`.
final _forme = RegExp(
  r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.(\d{1,9}))?(Z|([+-])(\d{2}):(\d{2}))?$',
);
