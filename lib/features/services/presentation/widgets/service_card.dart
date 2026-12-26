import 'package:flutter/material.dart';
import '../../../trust_score/presentation/widgets/badge_trust_score.dart';
import '../../domain/entities/classement_recherche.dart';
import '../../domain/entities/service_offert.dart';
import '../pertinence/badge_meilleure_correspondance.dart';
import '../pertinence/bouton_pertinence.dart';
import '../../../../main.dart' show KColors;

class ServiceCard extends StatelessWidget {
  final ServiceOffert service;
  final VoidCallback? onTap;

  /// Rang du résultat dans la liste reçue du serveur (à partir de 1), ou `null` hors d'une liste
  /// classée (fiche d'un repère de la carte) : il décide du badge « Meilleure correspondance ».
  final int? rang;

  const ServiceCard({super.key, required this.service, this.onTap, this.rang});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trustScore = service.prestataireTrustScore;
    final pertinence = service.pertinence;
    final rang = this.rang;
    final meilleureCorrespondance =
        rang != null && ClassementRecherche.estMeilleureCorrespondance(service, rang: rang);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: const [
            BoxShadow(color: Color(0x0A0F172A), blurRadius: 12, offset: Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header coloré avec catégorie ───────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: _categorieColor(service.categorie).withValues(alpha: 0.08),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _categorieColor(service.categorie).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _categorieIcon(service.categorie),
                      size: 18,
                      color: _categorieColor(service.categorie),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    service.categorie.label,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _categorieColor(service.categorie),
                      letterSpacing: 0.2,
                    ),
                  ),
                  const Spacer(),
                  if (service.distanceKm != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.place_outlined, size: 11, color: KColors.textHint),
                          const SizedBox(width: 3),
                          Text(
                            service.distanceLabel,
                            style: const TextStyle(
                              fontFamily: 'Inter', fontSize: 11,
                              fontWeight: FontWeight.w500, color: KColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            // ── Corps ────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Parmi les trois premiers résultats classés par pertinence (#17).
                  if (meilleureCorrespondance) ...[
                    const BadgeMeilleureCorrespondance(),
                    const SizedBox(height: 10),
                  ],

                  // Titre du service
                  Text(
                    service.titre,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700, letterSpacing: -0.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),

                  // Prestataire
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: KColors.primaryLight,
                        backgroundImage: service.prestatairePhotoUrl != null
                            ? NetworkImage(service.prestatairePhotoUrl!)
                            : null,
                        child: service.prestatairePhotoUrl == null
                            ? Text(
                                service.prestataireNom.isNotEmpty
                                    ? service.prestataireNom[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: KColors.primaryDark,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    service.prestataireNom,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: KColors.textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (service.prestataireVerifie) ...[
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.verified,
                                    size: 14,
                                    color: Color(0xFF059669),
                                  ),
                                ],
                              ],
                            ),
                            const Text(
                              'Prestataire local',
                              style: TextStyle(
                                fontFamily: 'Inter', fontSize: 11,
                                color: KColors.textHint,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Tarif
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [KColors.primary, KColors.primaryDark],
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          service.tarifLabel,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Trust Score du prestataire (#10) et pertinence du résultat (#17), reçus avec
                  // le résultat : rien n'est affiché quand la réponse n'en dit rien.
                  if (trustScore != null || pertinence != null) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (trustScore != null) BadgeTrustScore(apercu: trustScore),
                        if (pertinence != null)
                          BoutonPertinence(
                            service: service,
                            pertinence: pertinence,
                            meilleureCorrespondance: meilleureCorrespondance,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _categorieColor(CategorieService cat) => switch (cat) {
    CategorieService.plomberie       => const Color(0xFF2563EB),
    CategorieService.electricite     => const Color(0xFFF59E0B),
    CategorieService.jardinage       => const Color(0xFF16A34A),
    CategorieService.menage          => const Color(0xFF7C3AED),
    CategorieService.gardiennage     => const Color(0xFFEA580C),
    CategorieService.coursParticuliers => const Color(0xFF0891B2),
    CategorieService.demenagement    => const Color(0xFFBE185D),
    CategorieService.peinture        => const Color(0xFFDC2626),
    CategorieService.informatique    => const Color(0xFF4338CA),
    CategorieService.cuisine         => const Color(0xFFD97706),
    CategorieService.babySitting     => const Color(0xFFDB2777),
    CategorieService.autre           => const Color(0xFF475569),
  };

  IconData _categorieIcon(CategorieService cat) => switch (cat) {
    CategorieService.plomberie         => Icons.plumbing,
    CategorieService.electricite       => Icons.electrical_services,
    CategorieService.jardinage         => Icons.grass,
    CategorieService.menage            => Icons.cleaning_services,
    CategorieService.gardiennage       => Icons.security,
    CategorieService.coursParticuliers => Icons.school,
    CategorieService.demenagement      => Icons.local_shipping,
    CategorieService.peinture          => Icons.format_paint,
    CategorieService.informatique      => Icons.computer,
    CategorieService.cuisine           => Icons.restaurant,
    CategorieService.babySitting       => Icons.child_care,
    CategorieService.autre             => Icons.handyman,
  };
}
