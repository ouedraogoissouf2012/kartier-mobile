/// Règles de préparation d'une photo de pièce d'identité avant son envoi.
///
/// Le serveur refuse une pièce de plus de [tailleMaxOctets] (413). Une photo de téléphone est donc
/// réduite et réencodée en JPEG : 2000 pixels sur le côté le plus long gardent une carte d'identité
/// lisible (environ 400 points par pouce quand la carte occupe 70 % de la largeur de la photo) pour
/// quelques centaines de kilo-octets, ce qui compte sur un forfait mobile.
///
/// Le décodage se fait en mémoire, environ 4,5 octets par pixel : au-delà de [pixelsSourceMax]
/// (photo de 64 Mpx ou plus prise en pleine définition), la photo est refusée avec une explication
/// plutôt que de risquer l'arrêt de l'application faute de mémoire.
class ReglesPieceIdentite {
  const ReglesPieceIdentite({
    this.tailleMaxOctets = 5 * 1024 * 1024,
    this.coteMaxPixels = 2000,
    this.pixelsSourceMax = 52 * 1000 * 1000,
    this.qualitesJpeg = const [85, 75, 65],
  });

  static const standard = ReglesPieceIdentite();

  /// 5 Mio : `DocumentKyc.TAILLE_MAX_OCTETS` et `spring.servlet.multipart.max-file-size` du backend.
  final int tailleMaxOctets;

  final int coteMaxPixels;

  /// Assez pour les capteurs de 50 Mpx (8160 × 6120), en dessous de ceux de 64 Mpx.
  final int pixelsSourceMax;

  /// Qualités JPEG essayées dans l'ordre, jusqu'à ce que la pièce tienne dans [tailleMaxOctets].
  final List<int> qualitesJpeg;

  /// Dimensions après réduction : le côté le plus long ramené à [coteMaxPixels], proportions
  /// gardées (arrondi au plus proche, au moins un pixel). Une photo plus petite n'est jamais agrandie.
  (int, int) dimensionsReduites(int largeur, int hauteur) {
    if (largeur <= 0 || hauteur <= 0) {
      throw ArgumentError('dimensions invalides : $largeur × $hauteur');
    }
    final coteLong = largeur > hauteur ? largeur : hauteur;
    if (coteLong <= coteMaxPixels) return (largeur, hauteur);
    final echelle = coteMaxPixels / coteLong;
    int reduire(int cote) {
      final reduit = (cote * echelle).round();
      return reduit < 1 ? 1 : reduit;
    }

    return (reduire(largeur), reduire(hauteur));
  }
}
