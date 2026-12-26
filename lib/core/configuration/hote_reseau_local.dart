/// Vrai si [hote] (nom, adresse IPv4 ou IPv6 sans crochets) désigne le poste de développement ou un réseau local :
/// il n'est jamais joignable depuis le téléphone d'un utilisateur. La version de production le refuse (#22).
bool estHoteDeReseauLocal(String hote) {
  final nom = hote.toLowerCase();
  if (nom.contains(':')) return _ipv6Locale(nom);
  final ipv4 = _ipv4(nom);
  if (ipv4 != null) return _ipv4Locale(ipv4);
  // Un nom d'une seule étiquette (« localhost », « serveur ») n'est résolu que sur le réseau local.
  if (!nom.contains('.')) return true;
  return _domainesLocaux.any((domaine) => nom == domaine || nom.endsWith('.$domaine'));
}

/// Domaines réservés au poste ou au réseau local : `localhost` (RFC 6761), `local` (mDNS, RFC 6762), `home.arpa`
/// (réseaux domestiques, RFC 8375), `internal` (usage privé, ICANN 2024).
const _domainesLocaux = ['localhost', 'local', 'home.arpa', 'internal'];

final _formeIpv4 = RegExp(r'^\d{1,3}(?:\.\d{1,3}){3}$');

List<int>? _ipv4(String nom) {
  if (!_formeIpv4.hasMatch(nom)) return null;
  try {
    return Uri.parseIPv4Address(nom);
  } on FormatException {
    return null;
  }
}

bool _ipv4Locale(List<int> o) =>
    o[0] == 0 || // « ce réseau » 0.0.0.0/8
    o[0] == 10 || // privé 10.0.0.0/8 (dont 10.0.2.2, le poste vu de l'émulateur Android)
    o[0] == 127 || // bouclage 127.0.0.0/8
    (o[0] == 100 && o[1] >= 64 && o[1] <= 127) || // partage d'opérateur 100.64.0.0/10
    (o[0] == 169 && o[1] == 254) || // lien local 169.254.0.0/16
    (o[0] == 172 && o[1] >= 16 && o[1] <= 31) || // privé 172.16.0.0/12
    (o[0] == 192 && o[1] == 168); // privé 192.168.0.0/16

bool _ipv6Locale(String nom) {
  final List<int> o;
  try {
    o = Uri.parseIPv6Address(nom);
  } on FormatException {
    // Inclassable : la règle de sécurité refuse ce qu'elle ne sait pas classer.
    return true;
  }
  final prefixeNul = o.take(15).every((octet) => octet == 0);
  if (prefixeNul && (o[15] == 0 || o[15] == 1)) return true; // non spécifiée (::) et bouclage (::1)
  if ((o[0] & 0xFE) == 0xFC) return true; // adresses uniques locales fc00::/7
  if (o[0] == 0xFE && (o[1] & 0xC0) == 0x80) return true; // lien local fe80::/10
  final ipv4Transportee = o.take(10).every((octet) => octet == 0) && o[10] == 0xFF && o[11] == 0xFF;
  if (ipv4Transportee) return _ipv4Locale(o.sublist(12)); // ::ffff:a.b.c.d
  return false;
}
