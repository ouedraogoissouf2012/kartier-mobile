/// Formats de pièce d'identité acceptés par le serveur (kartier-backend `TypeDocumentKyc`, #8), qui les
/// reconnaît à leurs premiers octets, jamais au nom du fichier ni au type annoncé.
enum FormatPieceIdentite {
  jpeg('image/jpeg', 'jpg'),
  png('image/png', 'png'),
  pdf('application/pdf', 'pdf');

  const FormatPieceIdentite(this.typeMime, this.extension);

  final String typeMime;

  /// Sans le point.
  final String extension;
}
