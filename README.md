# PC Wake

Application Android native et widget pour envoyer un paquet Wake-on-LAN à un PC du réseau local.

Le dépôt est volontairement générique : aucune adresse MAC, adresse IP de ton LAN ou identification de ton ordinateur n'est intégrée au code public. La configuration personnelle reste dans un fichier local ignoré par Git, puis est importée dans l'application sur la tablette.

## Fonctionnalités

- Bouton d'envoi dans l'application.
- Widget Android 1 × 1 : un appui envoie le Wake-on-LAN sans ouvrir l'application.
- Configuration modifiable : adresse MAC, broadcast IPv4 et port UDP.
- Import d'un fichier JSON de configuration depuis l'écran Configuration.
- Envoi de trois Magic Packets de 102 octets, espacés de 500 ms.
- Pas de compte, serveur, publicité, service cloud ou collecte de données.
- L'application confirme l'envoi des paquets, pas le démarrage effectif du PC.

## Importer ta configuration personnelle

Le dépôt ne contient que des valeurs génériques. Pour réutiliser les paramètres déjà présents dans ton script PowerShell local :

1. Copie ton script `WakeOnLAN.ps1` dans le dossier du projet, ou conserve-le à son emplacement actuel.
2. Depuis PowerShell, exécute :

   ```powershell
   .\Export-LocalConfig.ps1
   ```

   Si le script d'origine n'est pas à côté du projet, une fenêtre te permettra de le sélectionner. Tu peux aussi préciser son chemin :

   ```powershell
   .\Export-LocalConfig.ps1 -SourceScriptPath "D:\chemin\WakeOnLAN.ps1"
   ```

3. Le script extrait seulement l'adresse MAC cible, l'adresse de broadcast et le port UDP. Il ignore l'adresse IP source du PC portable, qui n'est pas nécessaire sur Android.
4. Le fichier privé est créé dans `.local\pc-wake-config.json`. Ce dossier est ignoré par Git et ne doit pas être publié.
5. Transfère `pc-wake-config.json` vers la tablette (Quick Share, câble USB ou autre méthode locale).
6. Dans PC Wake, ouvre **Configuration** → **Importer un fichier JSON**, sélectionne le fichier, puis reviens à l'accueil.

Le format du fichier est versionné (`schemaVersion: 1`). Les paramètres sont enregistrés dans le stockage privé de l'application Android ; le fichier source peut ensuite être supprimé de la tablette.

### Valeurs génériques par défaut

Un APK construit depuis le dépôt public démarre avec une adresse MAC nulle, qui sert de valeur de remplacement et empêche l'envoi tant qu'une vraie configuration n'a pas été importée ou saisie. L'adresse de broadcast initiale est `255.255.255.255`.

## Nettoyer l'historique avant de rendre le dépôt public

La première version du dépôt a été publiée en privé avec une configuration réseau personnelle. Avant de passer le dépôt en public, il faut remplacer l'historique de `main`, pas seulement supprimer les valeurs dans un nouveau commit.

Après avoir appliqué la mise à jour des fichiers dans ton clone local, exécute :

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Publish-Public-CleanMain.ps1"
```

Le script :

- vérifie que le remote est bien `Hitman47/PC-Wake` et que la branche active est `main` ;
- refuse de continuer si d'autres branches ou tags distants risquent de conserver l'ancien historique ;
- prépare un dépôt temporaire contenant les sources nettoyées ;
- exclut `.git`, `.local`, `local.properties` et `WakeOnLAN.ps1` ;
- demande une confirmation explicite, puis remplace l'historique distant de `main` par un commit propre ;
- resynchronise le clone local existant.

Cette opération réécrit l'historique de `main`. Ne l'exécute qu'après avoir vérifié que les fichiers nettoyés sont bien ceux que tu souhaites publier. Le fichier personnel exporté dans `.local` est préservé localement et n'est jamais copié dans le dépôt temporaire.

Une fois le script terminé, passe le dépôt en **Public** dans GitHub → **Settings** → **General** → **Danger Zone** → **Change repository visibility**. Le job Android est configuré pour être ignoré tant que le dépôt est privé, afin d'éviter de consommer des minutes Actions privées. Après le changement en public, lance une première exécution manuelle depuis l'onglet **Actions** → **Android build** → **Run workflow**.

## Compilation locale

Prérequis : JDK 17, Android SDK Platform 36, Android Build Tools 36.0.0 et Gradle 9.6.0.

Depuis la racine du projet :

```powershell
gradle --no-daemon :app:testDebugUnitTest :app:assembleDebug
```

L'APK de test est généré ici :

```text
app/build/outputs/apk/debug/app-debug.apk
```

## Compilation GitHub Actions

Le workflow `.github/workflows/android-build.yml` lance les tests unitaires puis compile l'APK à chaque push ou pull request vers le dépôt. Le fichier `app-debug.apk` est publié comme artefact `pc-wake-debug-apk` pendant 30 jours.

Le workflow utilise Gradle 9.6.0, Android Gradle Plugin 9.5.0, JDK 17 et Android SDK 36. Le job est volontairement ignoré lorsque le dépôt est privé, afin de ne pas consommer de minutes GitHub Actions privées. Il s'exécute lorsque le dépôt est public. L'APK généré est générique : importe ton JSON personnel dans l'application après l'installation.

## Installation sur Android

1. Télécharger l'artefact `pc-wake-debug-apk` depuis l'exécution GitHub Actions et extraire l'archive.
2. Copier `app-debug.apk` sur la tablette, puis l'ouvrir.
3. Autoriser ponctuellement l'installation depuis la source utilisée si Android le demande.
4. Ouvrir PC Wake → **Configuration** → **Importer un fichier JSON** et sélectionner le fichier exporté depuis le script PowerShell.
5. Ajouter le widget : appui long sur l'écran d'accueil Samsung → **Widgets** → **PC Wake** → widget 1 × 1.
6. Vérifier que la tablette est connectée au Wi-Fi du même réseau local que le PC.

## Permissions Android

- `INTERNET` : envoi des paquets UDP sur le LAN.
- `ACCESS_NETWORK_STATE` : repérage de l'interface Wi-Fi afin de lier le socket à ce réseau.

Aucune permission de localisation, aucun accès général aux fichiers et aucun compte ne sont nécessaires. Le sélecteur de documents Android donne à l'application un accès ponctuel au seul JSON choisi.

## Limites connues

- Le widget affiche le résultat de l'envoi (`ENVOYÉ` ou `ERREUR`), pas l'état réel du PC.
- Le réseau Wi-Fi doit laisser passer les broadcasts entre les clients et le réseau Ethernet. Un Wi-Fi invité ou une isolation des clients peut bloquer le paquet.
- L'application est conçue pour le réseau local uniquement ; aucune redirection de port Internet n'est nécessaire.
