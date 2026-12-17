# WallSwitch

Utilitaire macOS natif qui associe deux fonds d'écran à l'apparence système :
un pour le Light Mode, un pour le Dark Mode. Quand macOS change d'apparence
(manuellement ou via Auto), le fond d'écran correspondant est appliqué
immédiatement.

## Architecture

- **SwiftUI** pour l'unique fenêtre, **AppKit / NSWorkspace** pour le système.
- **Aucun timer, aucun polling.** L'application dort jusqu'à recevoir :
  - `AppleInterfaceThemeChangedNotification` (changement Light/Dark/Auto),
  - `NSWorkspace.didWakeNotification` (changement d'apparence pendant la veille),
  - `NSApplication.didChangeScreenParametersNotification` (écran ajouté ou modifié),
  - `NSWorkspace.sessionDidBecomeActiveNotification` (retour de session).
- **Fermer la fenêtre ne quitte pas l'application.** L'observateur reste actif
  (processus unique, 0 % CPU et 0 réveil au repos). Cmd+Q ou le bouton
  « Quit WallSwitch » quittent réellement.
- **Comportement par défaut :** lancement à la session activé (via
  `SMAppService.mainApp`), aucun icône dans le Dock, aucun icône dans la barre
  de menus. Au lancement automatique par la session, la fenêtre n'est pas
  affichée : seul l'observateur démarre en arrière-plan.
- **Réouverture de la fenêtre :** relancer WallSwitch depuis le Finder, Spotlight
  ou le Launchpad envoie un événement de réouverture et affiche la fenêtre. Si
  l'icône du Dock ou l'icône de la barre de menus est activée, elles permettent
  aussi de rouvrir la fenêtre (menu : Open WallSwitch / Quit WallSwitch).
- **Ouverture à la session :** l'application s'enregistre une seule fois au
  premier lancement, et uniquement depuis `/Applications` ou `~/Applications`
  (les builds Xcode dans DerivedData ne s'enregistrent pas). L'interrupteur
  reflète ensuite le statut système réel et ne ré-enregistre jamais l'app
  après que l'utilisateur l'a désactivée. Si macOS demande une autorisation,
  un message indique de l'activer dans Réglages Système > Général > Éléments
  d'ouverture.
- **Icône du Dock :** bascule la politique d'activation entre accessoire
  (aucun icône Dock) et application normale.
- **Icône de la barre de menus :** ajoute/retire un `NSStatusItem` avec le menu
  Switch to Dark/Light Mode, Open / Quit. Le basculement d'apparence passe par
  System Events ; macOS demande l'autorisation Automatisation au premier usage.

## Stockage et fiabilité

- Les images choisies sont **copiées** dans
  `Application Support/Wallpapers/` du conteneur sandboxé (`Light.<ext>`,
  `Dark.<ext>`). Le fond d'écran ne dépend donc plus du fichier d'origine :
  déplacement, suppression ou permission révoquée sur la source n'ont aucun
  effet. Seuls les fichiers du conteneur font foi ; `UserDefaults` ne stocke que
  le nom d'origine pour l'affichage et les préférences d'interface.
- Accès aux fichiers via `NSOpenPanel` + `startAccessingSecurityScopedResource`.
- Chaque image est validée avec ImageIO (décodage d'une vignette) avant d'être
  acceptée ; un format invalide laisse la configuration existante intacte et
  affiche un message sous la colonne concernée.
- L'import est atomique (copie temporaire puis remplacement).
- L'application est appliquée à **tous les écrans** ; les options existantes
  (cadrage, couleur de fond) sont conservées.
- Un écran qui affiche déjà la bonne image n'est pas modifié.
- Image absente ou illisible : aucun fond d'écran n'est remplacé, la vignette
  affiche « Image unavailable » et l'application ne plante pas.
- Supprimer une image ne change pas le fond d'écran courant.

## Interface

Une seule fenêtre compacte, sans sidebar, à fond translucide (vibrancy macOS) :

- deux cartes Light Mode / Dark Mode avec aperçu (vignette décodée en 1200 px
  max, chargée hors du thread principal et libérée avec la fenêtre), nom du
  fichier, « Choose Image… » et « Remove ». Un badge « Active » indique
  l'apparence système en cours ;
- une carte de réglages avec les interrupteurs « Open at login », « Show icon
  in Dock » et « Show icon in menu bar », puis le bouton « Quit WallSwitch ».

Sur macOS 26 et ultérieur, les cartes et le bouton Quit utilisent Liquid Glass
(`glassEffect`, `GlassEffectContainer`, `.buttonStyle(.glass)`). Les versions
antérieures utilisent des matériaux translucides natifs. Les transitions se
limitent aux retours d'appui et de survol.

## Compiler et installer

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -project WallSwitch.xcodeproj -scheme WallSwitch -configuration Release build
```

Pour bénéficier de l'ouverture à la session par défaut, copier `WallSwitch.app`
dans `/Applications` (ou `~/Applications`) puis la lancer une première fois.
Cible : macOS 14.0+. Sandbox et Hardened Runtime activés.
