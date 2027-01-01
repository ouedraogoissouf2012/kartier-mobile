import 'package:flutter_test/flutter_test.dart';
import 'package:kartier_mobile/core/configuration/hote_reseau_local.dart';

// Un hôte « de réseau local » n'est joignable que depuis le poste de développement ou son réseau : jamais
// depuis le téléphone d'un utilisateur. La version de production le refuse (#22).
void main() {
  group('hôtes de réseau local', () {
    for (final hote in [
      // Noms réservés au poste ou au réseau local.
      'localhost',
      'LOCALHOST',
      // Nom d'une seule étiquette : résolu par le réseau local seulement (aucun hôte public sans domaine).
      'serveur',
      'mon-poste',
      'app.localhost',
      'serveur.local',
      'SERVEUR.LOCAL',
      'box.home.arpa',
      'home.arpa',
      'api.internal',
      // IPv4 : bouclage, privé (RFC 1918), lien local, partage d'opérateur (RFC 6598), « ce réseau ».
      '127.0.0.1',
      '127.255.255.254',
      '10.0.2.2',
      '10.255.255.255',
      '172.16.0.1',
      '172.31.255.255',
      '192.168.0.1',
      '192.168.255.255',
      '169.254.10.20',
      '100.64.0.1',
      '100.127.255.255',
      '0.0.0.0',
      // IPv6 : bouclage, non spécifiée, adresses uniques locales (fc00::/7), lien local (fe80::/10).
      '::1',
      '::',
      'fc00::1',
      'fd12:3456::1',
      'fe80::1',
      'febf::1',
      // IPv4 privée transportée dans une IPv6.
      '::ffff:192.168.1.20',
      '::ffff:127.0.0.1',
      // Inclassable : la règle de sécurité refuse ce qu'elle ne sait pas classer.
      'pas:une:adresse',
    ]) {
      test('$hote : réseau local', () {
        expect(estHoteDeReseauLocal(hote), isTrue);
      });
    }
  });

  group('hors des plages de réseau local', () {
    for (final hote in [
      'api.example.org',
      'example.org',
      // Le mot « local » ou « localhost » dans un nom public ne suffit pas.
      'localhost.example.org',
      'local.example.org',
      'serveur-local.example.org',
      'internal.example.org',
      // Le domaine local doit être une étiquette entière, pas une fin de mot.
      'kartier.nonlocal',
      // Juste hors des plages privées.
      '172.15.255.255',
      '172.32.0.0',
      '192.167.255.255',
      '192.169.0.0',
      '100.63.255.255',
      '100.128.0.0',
      '169.253.255.255',
      '128.0.0.1',
      '11.0.0.1',
      '8.8.8.8',
      // IPv6 publiques, et juste hors des bornes de fc00::/7 et fe80::/10.
      '2001:4860::8888',
      'fbff::1',
      'fec0::1',
      'fe7f::1',
      '::ffff:8.8.8.8',
      // Pas une IPv4 transportée (préfixe ::ffff: incomplet), même si les 4 derniers octets ressemblent à 192.168.1.20.
      '::ff00:c0a8:114',
    ]) {
      test('$hote : hors réseau local', () {
        expect(estHoteDeReseauLocal(hote), isFalse);
      });
    }
  });
}
