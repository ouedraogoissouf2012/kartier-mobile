import '../../../trust_score/domain/entities/apercu_trust_score.dart';
import 'pertinence_matching.dart';

enum CategorieService {
  plomberie,
  electricite,
  jardinage,
  menage,
  gardiennage,
  coursParticuliers,
  demenagement,
  peinture,
  informatique,
  cuisine,
  babySitting,
  autre;

  String get label => switch (this) {
    CategorieService.plomberie => 'Plomberie',
    CategorieService.electricite => 'Electricité',
    CategorieService.jardinage => 'Jardinage',
    CategorieService.menage => 'Ménage',
    CategorieService.gardiennage => 'Gardiennage',
    CategorieService.coursParticuliers => 'Cours particuliers',
    CategorieService.demenagement => 'Déménagement',
    CategorieService.peinture => 'Peinture',
    CategorieService.informatique => 'Informatique',
    CategorieService.cuisine => 'Cuisine',
    CategorieService.babySitting => 'Baby-sitting',
    CategorieService.autre => 'Autre',
  };

  String get apiValue => switch (this) {
    CategorieService.coursParticuliers => 'COURS_PARTICULIERS',
    CategorieService.babySitting => 'BABY_SITTING',
    _ => name.toUpperCase(),
  };

  static CategorieService fromApi(String value) {
    return CategorieService.values.firstWhere(
      (c) => c.apiValue == value,
      orElse: () => CategorieService.autre,
    );
  }
}

class ServiceOffert {
  final String id;
  final String prestataireId;
  final String prestataireNom;
  final String? prestatairePhotoUrl;
  final double? prestataireLatitude;
  final double? prestataireLongitude;
  final CategorieService categorie;
  final String titre;
  final String? description;
  final double? tarif;
  final bool disponible;
  final double? distanceKm;
  final bool prestataireVerifie;

  /// Trust Score du prestataire, tel que la recherche le donne avec chaque résultat (#13) :
  /// calculé, ou pas encore. `null` quand la réponse n'en dit rien (service publié, services
  /// d'un profil) : rien n'est alors affiché à sa place.
  final ApercuTrustScore? prestataireTrustScore;

  /// Pertinence du résultat pour la recherche qui l'a trouvé, et ce qui l'explique (#17). `null`
  /// quand la réponse n'en dit rien (service publié, serveur d'avant #13) ou en dit quelque chose
  /// d'incohérent : rien n'est alors affiché à sa place.
  final PertinenceMatching? pertinence;

  const ServiceOffert({
    required this.id,
    required this.prestataireId,
    required this.prestataireNom,
    this.prestatairePhotoUrl,
    this.prestataireLatitude,
    this.prestataireLongitude,
    required this.categorie,
    required this.titre,
    this.description,
    this.tarif,
    required this.disponible,
    this.distanceKm,
    this.prestataireVerifie = false,
    this.prestataireTrustScore,
    this.pertinence,
  });

  /// Distance lisible : en mètres sous 1 km, en kilomètres au dixième au-delà, avec la virgule
  /// décimale (« 1,3 km ») comme les autres nombres de l'application (Trust Score, pertinence).
  String get distanceLabel {
    if (distanceKm == null) return '';
    if (distanceKm! < 1) return '${(distanceKm! * 1000).round()} m';
    return '${distanceKm!.toStringAsFixed(1).replaceFirst('.', ',')} km';
  }

  String get tarifLabel {
    if (tarif == null) return 'Prix à discuter';
    return '${tarif!.toStringAsFixed(0)} FCFA/h';
  }
}
