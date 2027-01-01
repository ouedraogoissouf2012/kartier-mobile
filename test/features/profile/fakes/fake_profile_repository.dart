import 'dart:async';

import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/features/profile/domain/entities/prestataire_profile.dart';
import 'package:kartier_mobile/features/profile/domain/repositories/profile_repository.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';

/// Profil complet : deux services (dont un indisponible sans tarif), quatre avis révélés.
PrestataireProfile profilDeTest({
  String id = 'p-1',
  String nom = 'Awa Koné',
  String? photoUrl,
  String? quartierNom = 'Cocody, Abidjan',
  double? noteMoyenne = 4.25,
  int nbEvaluations = 4,
  List<ServiceOffert>? services,
  List<Evaluation>? evaluations,
}) =>
    PrestataireProfile(
      id: id,
      nom: nom,
      email: 'awa@example.com',
      telephone: '0700000000',
      photoUrl: photoUrl,
      quartierNom: quartierNom,
      noteMoyenne: noteMoyenne,
      nbEvaluations: nbEvaluations,
      services: services ??
          [
            ServiceOffert(
              id: 'svc-1',
              prestataireId: id,
              prestataireNom: nom,
              categorie: CategorieService.plomberie,
              titre: 'Réparation de fuites',
              description: 'Robinets, chasses d’eau, canalisations.',
              tarif: 15000,
              disponible: true,
            ),
            ServiceOffert(
              id: 'svc-2',
              prestataireId: id,
              prestataireNom: nom,
              categorie: CategorieService.coursParticuliers,
              titre: 'Soutien scolaire en maths',
              disponible: false,
            ),
          ],
      evaluations: evaluations ??
          [
            Evaluation(
              id: 'ev-1',
              evaluateurNom: 'Yao Kouassi',
              note: 5,
              commentaire: 'Travail soigné, ponctuelle.',
              createdAt: DateTime(2026, 12, 20, 14, 30),
            ),
            Evaluation(
              id: 'ev-2',
              evaluateurNom: 'Marie Bamba',
              note: 4,
              createdAt: DateTime(2026, 12, 18, 9, 5),
            ),
          ],
    );

/// Nouveau prestataire : ni service, ni avis, ni quartier.
PrestataireProfile profilNouveau({String id = 'p-2'}) => profilDeTest(
      id: id,
      nom: 'Ibrahim Diallo',
      quartierNom: null,
      noteMoyenne: null,
      nbEvaluations: 0,
      services: const [],
      evaluations: const [],
    );

const statsDeTest = PrestataireStats(
  totalDemandes: 12,
  demandesAcceptees: 3,
  demandesTerminees: 7,
  demandesRefusees: 2,
  tauxAcceptation: 83,
);

/// Substitut en mémoire de [ProfileRepository] pour les lectures de la page profil.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({PrestataireProfile? profil}) : profil = profil ?? profilDeTest();

  PrestataireProfile profil;
  PrestataireStats stats = statsDeTest;

  /// Provenance de mon profil et de mes statistiques (copie locale hors ligne, #15).
  Provenance provenanceProfil = const DuServeur();
  Provenance provenanceStats = const DuServeur();

  /// Levée par les lectures quand elle n'est pas nulle.
  Object? erreurLecture;

  /// Levée par la lecture des statistiques seulement.
  Object? erreurStats;

  /// Si elle est fixée, chaque lecture du profil attend qu'elle soit complétée.
  Completer<void>? lectureRetenue;

  final List<String> profilsLus = [];
  int nbLecturesMonProfil = 0;

  Future<PrestataireProfile> _lire() async {
    final retenue = lectureRetenue;
    if (retenue != null) await retenue.future;
    final erreur = erreurLecture;
    if (erreur != null) throw erreur;
    return profil;
  }

  @override
  Future<PrestataireProfile> getProfile(String userId) {
    profilsLus.add(userId);
    return _lire();
  }

  @override
  Future<Lecture<PrestataireProfile>> getMyProfile() async {
    nbLecturesMonProfil++;
    return Lecture(await _lire(), provenanceProfil);
  }

  @override
  Future<Lecture<PrestataireStats>> getMesStats() async {
    final erreur = erreurStats ?? erreurLecture;
    if (erreur != null) throw erreur;
    return Lecture(stats, provenanceStats);
  }

  @override
  Future<PrestataireProfile> updateProfile({
    String? nom,
    String? telephone,
    String? photoUrl,
    String? quartierId,
  }) =>
      throw UnimplementedError('hors du périmètre de la page profil');
}
