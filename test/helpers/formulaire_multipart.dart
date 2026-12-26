import 'dart:convert';
import 'dart:typed_data';

/// Une partie d'un formulaire `multipart/form-data` (RFC 7578) : ses en-têtes (noms en minuscules)
/// et son contenu exact.
class PartieMultipart {
  const PartieMultipart(this.entetes, this.contenu);

  final Map<String, String> entetes;
  final Uint8List contenu;
}

/// Découpe [corps], tel qu'il est parti sur le réseau, selon la frontière annoncée dans
/// [typeContenu] (`multipart/form-data; boundary=…`). Lecture octet par octet : le contenu binaire
/// d'une partie (une photo) est rendu sans aucune transformation. Lève une [FormatException] si le
/// corps n'est pas un formulaire bien formé, pour qu'un encodage défectueux ne passe pas inaperçu.
List<PartieMultipart> lirePartiesMultipart(Uint8List corps, String typeContenu) {
  final frontiere = RegExp(r'^multipart/form-data;\s*boundary=(.+)$').firstMatch(typeContenu)?.group(1);
  if (frontiere == null) throw FormatException('pas un formulaire multipart : $typeContenu');
  final delimiteur = ascii.encode('--$frontiere');
  final sautDeLigne = ascii.encode('\r\n');

  var position = _chercher(corps, delimiteur, 0);
  if (position != 0) throw const FormatException('le corps ne commence pas par la frontière');
  final parties = <PartieMultipart>[];
  while (true) {
    position += delimiteur.length;
    if (_commencePar(corps, ascii.encode('--'), position)) return parties; // frontière finale
    if (!_commencePar(corps, sautDeLigne, position)) throw const FormatException('frontière sans saut de ligne');
    position += sautDeLigne.length;
    final finEntetes = _chercher(corps, ascii.encode('\r\n\r\n'), position);
    if (finEntetes < 0) throw const FormatException('en-têtes de partie non terminés');
    final entetes = <String, String>{};
    for (final ligne in utf8.decode(corps.sublist(position, finEntetes)).split('\r\n')) {
      final deuxPoints = ligne.indexOf(':');
      if (deuxPoints < 0) throw FormatException('en-tête mal formé : $ligne');
      entetes[ligne.substring(0, deuxPoints).trim().toLowerCase()] = ligne.substring(deuxPoints + 1).trim();
    }
    final debutContenu = finEntetes + 4;
    final suivant = _chercher(corps, [...sautDeLigne, ...delimiteur], debutContenu);
    if (suivant < 0) throw const FormatException('partie sans frontière de fin');
    parties.add(PartieMultipart(entetes, Uint8List.fromList(corps.sublist(debutContenu, suivant))));
    position = suivant + sautDeLigne.length;
  }
}

int _chercher(Uint8List corps, List<int> motif, int depuis) {
  for (var i = depuis; i <= corps.length - motif.length; i++) {
    if (_commencePar(corps, motif, i)) return i;
  }
  return -1;
}

bool _commencePar(Uint8List corps, List<int> motif, int position) {
  if (position + motif.length > corps.length) return false;
  for (var j = 0; j < motif.length; j++) {
    if (corps[position + j] != motif[j]) return false;
  }
  return true;
}
