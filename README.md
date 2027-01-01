# Kartier — application mobile

Application Flutter de Kartier, la place de marché des services de proximité (clients et prestataires).
Architecture : Clean Architecture par fonctionnalité (`lib/features/<f>/{data,domain,presentation}`), cubits, injection
par `get_it` (`lib/injection/injection.dart`).

Flutter **3.38.5**, figé (identique à `.metadata` et à la CI).

## Configuration du serveur (`KARTIER_URL_SERVEUR`)

L'adresse du serveur n'est écrite nulle part dans le code : elle est fournie **à la compilation**, par une seule
constante, `KARTIER_URL_SERVEUR`, qui donne la **racine** du serveur (schéma, hôte, port éventuel, et préfixe de chemin
éventuel d'un mandataire inverse). L'application en dérive, sur le même hôte :

| Usage | Adresse dérivée | Exemple pour `https://api.example.org` |
| --- | --- | --- |
| API REST (Dio) | `<racine>/api/v1` | `https://api.example.org/api/v1` |
| Chat en temps réel (STOMP sur SockJS) | `<racine>/ws` | `https://api.example.org/ws`, transport `wss://api.example.org/ws/…/websocket` |

Le client SockJS déduit lui-même le WebSocket : `wss://` depuis `https://`, `ws://` depuis `http://`.

La valeur est validée au démarrage (`lib/core/configuration/configuration_serveur.dart`). Si elle est invalide,
l'application **s'arrête** sur un écran « Kartier ne peut pas démarrer » qui donne le détail (aussi écrit au journal de
l'appareil) : aucune adresse par défaut, aucun repli, aucune requête.

| Règle | Développement (`debug`, `profile`) | Version de production (`release`) |
| --- | --- | --- |
| Schéma | `https://` ou `http://` | `https://` seulement |
| Hôte | tout hôte (`10.0.2.2`, réseau local, `localhost`…) | hôte public seulement : ni `localhost`, ni nom sans domaine, ni `*.local`, ni adresse privée, de bouclage ou de lien local |
| Absente ou vide | refusée | refusée |

Refusées dans tous les modes : espace, schéma autre que http(s) (`ws://`, `ftp://`, schéma absent), identifiants
(`https://nom:secret@…`), requête ou fragment, port hors de 1–65535, barre oblique doublée ou segment `.`/`..`, et
chemin qui finit déjà par `/api/v1` ou `/ws` (l'application les ajoute). Une barre finale unique est tolérée.

### Développement local

Le backend tourne sur le poste de développement, port 8080. Des fichiers d'exemple pour `--dart-define-from-file` sont
versionnés dans `config/environnements/` ; tout autre fichier `.json` de ce dossier est ignoré par git (l'adresse d'un
poste ne doit jamais être commitée).

| Cible | Commande |
| --- | --- |
| Émulateur Android (`10.0.2.2` = le poste vu de l'émulateur) | `flutter run --dart-define-from-file=config/environnements/emulateur-android.exemple.json` |
| Téléphone physique sur le réseau local | copier `reseau-local.exemple.json` en `reseau-local.json`, y remplacer `192.0.2.10` par l'adresse IP du poste sur le réseau (`ipconfig`), puis `flutter run --dart-define-from-file=config/environnements/reseau-local.json`. Le backend doit écouter sur le réseau (pas seulement `127.0.0.1`) et le pare-feu laisser passer le port 8080. |
| Simulateur iOS (il partage le réseau du Mac) | `flutter run --dart-define-from-file=config/environnements/simulateur-ios.exemple.json` — le projet `ios/` n'est pas encore versionné |

Sans fichier : `flutter run --dart-define=KARTIER_URL_SERVEUR=http://10.0.2.2:8080`. `run.bat` transmet ses arguments à
`flutter run` (`run.bat --dart-define-from-file=config\environnements\emulateur-android.exemple.json`). Dans VS Code,
mettre le même argument dans `toolArgs` de la configuration de lancement.

### Version de production

```sh
flutter build apk --release --dart-define=KARTIER_URL_SERVEUR=https://<domaine du serveur de production>
flutter build appbundle --release --dart-define=KARTIER_URL_SERVEUR=https://<domaine du serveur de production>
```

Le domaine de production n'est pas encore choisi : il sera fourni par l'équipe (idéalement par une variable du pipeline
de publication, jamais commitée). Une compilation ne peut pas vérifier une constante `--dart-define` : une version
construite sans elle, ou avec une adresse HTTP ou locale, **se construit**, puis s'arrête dès son lancement sur l'écran
d'erreur. Lancer la version une fois avant de la distribuer.

### Sécurité du transport

- **Le client HTTP de Dart n'est soumis ni à la politique Android ni à l'ATS d'iOS** (Flutter 3.38.5 : le moteur laisse
  `may_insecurely_connect_to_all_domains` à vrai sur les deux plateformes). Dio et le WebSocket du chat passeraient donc
  en clair sans rien dire : c'est l'application qui refuse `http://` en production, au démarrage.
- **Android** : le trafic en clair est refusé par défaut (`targetSdk` 35 ≥ 28) pour le réseau natif ; aucun manifeste
  hors `debug` ne le rouvre, et aucun greffon (`test/android/trafic_en_clair_android_test.dart`). Rien n'est ouvert en
  `debug` non plus : l'API n'en a pas besoin. À n'ajouter (`android:usesCleartextTraffic` dans
  `android/app/src/debug/AndroidManifest.xml`) que si un composant natif doit un jour lire une URL HTTP locale.
- **iOS** : à la création du projet `ios/`, ne pas ajouter `NSAllowsArbitraryLoads` à `Info.plist` : inutile au client
  de Dart, il ouvrirait le réseau natif au clair en production.

## Tests

Les commandes de la CI (`.github/workflows/ci.yml`) :

```sh
flutter pub get --enforce-lockfile
flutter analyze --fatal-infos --fatal-warnings
flutter test --coverage
# Version de production simulée : kReleaseMode vrai, adresse HTTP refusée au démarrage.
flutter test --dart-define=dart.vm.product=true --dart-define=KARTIER_URL_SERVEUR=http://10.0.2.2:8080 test_release
```

Les tests unitaires ne lisent pas `KARTIER_URL_SERVEUR` : ils construisent leur configuration eux-mêmes.
