import 'package:kartier_mobile/core/hors_ligne/lecture.dart';
import 'package:kartier_mobile/features/demandes/domain/entities/demande.dart';
import 'package:kartier_mobile/features/demandes/domain/repositories/demande_repository.dart';
import 'package:kartier_mobile/features/services/domain/entities/service_offert.dart';

Demande demandeDeTest(
  String id, {
  StatutDemande statut = StatutDemande.ouverte,
  String titre = 'Fuite sous l’évier',
  String? clientNom = 'Yao Kouassi',
  String? prestataireNom = 'Awa Koné',
  String? description,
  String? adresse,
}) =>
    Demande(
      id: id,
      clientId: 'u-client-1',
      clientNom: clientNom,
      prestataireId: 'u-presta-1',
      prestataireNom: prestataireNom,
      categorie: CategorieService.plomberie,
      titre: titre,
      description: description,
      adresse: adresse,
      statut: statut,
    );

typedef CreationDemande = ({
  String? prestataireId,
  CategorieService categorie,
  String titre,
  String? description,
  String? adresse,
});

/// Substitut en mémoire de [DemandeRepository] : il tient les listes du client
/// et du prestataire, applique les changements de statut et enregistre les appels.
class FakeDemandeRepository implements DemandeRepository {
  FakeDemandeRepository({List<Demande>? mesDemandes, List<Demande>? demandesRecues})
      : mesDemandes = mesDemandes ?? [],
        demandesRecues = demandesRecues ?? [];

  List<Demande> mesDemandes;
  List<Demande> demandesRecues;

  /// Provenance des lectures (copie locale hors ligne, #15).
  Provenance provenance = const DuServeur();

  Object? erreurLecture;
  Object? erreurMiseAJour;
  Object? erreurCreation;

  int nbLecturesMesDemandes = 0;
  int nbLecturesRecues = 0;
  final List<({String demandeId, StatutDemande statut})> misesAJour = [];
  final List<CreationDemande> creations = [];

  @override
  Future<Demande> createDemande({
    String? prestataireId,
    required CategorieService categorie,
    required String titre,
    String? description,
    String? adresse,
    double? latitude,
    double? longitude,
  }) async {
    creations.add((
      prestataireId: prestataireId,
      categorie: categorie,
      titre: titre,
      description: description,
      adresse: adresse,
    ));
    final erreur = erreurCreation;
    if (erreur != null) throw erreur;
    final creee = demandeDeTest('dem-nouvelle', titre: titre);
    mesDemandes = [creee, ...mesDemandes];
    return creee;
  }

  @override
  Future<Lecture<List<Demande>>> getMesDemandes() async {
    nbLecturesMesDemandes++;
    final erreur = erreurLecture;
    if (erreur != null) throw erreur;
    return Lecture(List.of(mesDemandes), provenance);
  }

  @override
  Future<Lecture<List<Demande>>> getDemandesRecues() async {
    nbLecturesRecues++;
    final erreur = erreurLecture;
    if (erreur != null) throw erreur;
    return Lecture(List.of(demandesRecues), provenance);
  }

  @override
  Future<Demande> updateStatut({required String demandeId, required StatutDemande statut}) async {
    misesAJour.add((demandeId: demandeId, statut: statut));
    final erreur = erreurMiseAJour;
    if (erreur != null) throw erreur;
    Demande changer(Demande d) => d.id == demandeId ? _avecStatut(d, statut) : d;
    mesDemandes = mesDemandes.map(changer).toList();
    demandesRecues = demandesRecues.map(changer).toList();
    return [...mesDemandes, ...demandesRecues].firstWhere((d) => d.id == demandeId);
  }

  static Demande _avecStatut(Demande d, StatutDemande statut) => Demande(
        id: d.id,
        clientId: d.clientId,
        clientNom: d.clientNom,
        prestataireId: d.prestataireId,
        prestataireNom: d.prestataireNom,
        categorie: d.categorie,
        titre: d.titre,
        description: d.description,
        adresse: d.adresse,
        latitude: d.latitude,
        longitude: d.longitude,
        statut: statut,
        createdAt: d.createdAt,
        updatedAt: d.updatedAt,
      );
}
