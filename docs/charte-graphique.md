# Charte graphique « soŋayca »

Identité visuelle de Gao senni firiji (app contributeur, back-office, icônes, écran de lancement).
Elle repose sur deux idées : **la langue** (soŋay ciine, écrite avec son alphabet propre : a b c d e f g h i j k l m n ɲ ŋ o p r s š t u w y z ž) et
**le pays sonray** : la case ronde, le banco, le fleuve, les champs de mil et les pâturages de bourgou.

> Les noms sonray utilisés ci-dessous (Isa, hayni…) sont des repères de conception.
> Ils doivent être vérifiés par l'équipe linguistique avant toute utilisation publique.

## 1. Logo

![Logo soŋayca](logo-soŋayca.png)

| Fichier | Usage |
|---|---|
| `client/assets/brand/emblem.svg` | Emblème seul (rond) : avatars, barre latérale réduite, favicon |
| `client/assets/brand/logo-horizontal.svg` | Emblème + « soŋayca » + « GAO SENNI FIRIJI » : en-têtes, documents |
| `client/assets/brand/logo-vertical.svg` | Version empilée : écran de lancement, affiches, réseaux sociaux |
| `client/assets/brand/wordmark.svg` | Mot « soŋayca » seul |
| `client/assets/brand/icon.svg` | Icône d'application (fond sable) |

Le texte des SVG est vectorisé (aucune police requise). Dans l'application, on utilise les widgets
`SonrayEmblem`, `SonrayLogo` et `SonrayWordmark` (`client/lib/widgets/brand.dart`).

### Ce que raconte l'emblème

Tout est **circulaire**, comme l'architecture sonray :

- **l'enceinte ronde perlée** : la concession (fu) et son mur de banco, avec un rang de perles ;
- **la case ronde en nattes** (coupole, nervures et bandes tressées) au centre, porte en arc ;
- **le grenier rond en banco** au toit de paille conique : **l'agriculture** ;
- **la tête de zébu aux cornes en lyre** au faîte de la case : **l'élevage** ;
- **les épis de mil** à gauche : les champs ;
- **le fleuve Isa (Niger)** avec ses vagues, **la pirogue, la perche et le poisson** : **la pêche** ;
- **le soleil en cercles concentriques** derrière la case : le Sahel.

### Le mot « soŋayca »

Composé en **Charis Mali Bold** (SIL), police conçue pour les langues du Mali : le **ŋ** y garde sa forme
africaine, avec une longue queue. Le ŋ est l'élément signature du nom : on ne le remplace jamais par « ng ».

### Règles

- Zone de protection : un espace libre égal à la hauteur du « ŋ » autour du logo.
- Taille minimale : emblème de 24 px (écran) ou 8 mm (impression) ; en dessous, n'utiliser que l'emblème.
- Sur un fond sombre ou en dégradé : `SonrayLogo(onDark: true)` (mot en blanc ; l'emblème ne change pas).
- À éviter : déformer, recolorer l'emblème, l'ombrer, le poser sur une photo chargée, écrire « Songhay » à la place.

## 2. Couleurs

Jetons définis dans `client/lib/core/theme.dart` (`AppColors`). **Aucune couleur en dur dans les écrans.**

| Jeton | Hex | Sens | Usage |
|---|---|---|---|
| `banco` | `#B4532A` | Terre crue des cases et des greniers | Couleur principale : boutons, liens, focus |
| `bancoDark` | `#8A3B1C` | Banco à l'ombre | Texte de marque, enceinte du logo, éléments actifs |
| `bancoLight` | `#C9874F` | Banco au soleil | Dégradés, bronze du podium |
| `fleuve` | `#1D5C73` | Le fleuve Isa (Niger) : la pêche | Couleur secondaire, liens d'information |
| `fleuveDeep` | `#123E4F` | Eau profonde | Dégradé fleuve, icônes de menu |
| `fleuveLight` | `#7FB3C2` | Reflets | Vagues, graphiques |
| `mil` | `#D9A21B` | Le mil (hayni) : l'agriculture | Accent, récompenses, sélection (fond de puce) |
| `milLight` | `#F2D58A` | Soleil, paille | Halo, fonds d'accent |
| `bourgou` | `#5D7B2F` | Le bourgou des pâturages : l'élevage | Succès, validations |
| `sable` | `#F7EFE1` | Dunes, cour de la concession | Fond de l'application |
| `sableDark` | `#EBDCC2` | Sable humide | Fonds secondaires, pistes de progression |
| `ink` | `#2B1D14` | Charbon de bois | Texte principal |
| `muted` | `#7A6655` | Terre sèche | Texte secondaire |
| `warning` / `danger` | `#B7791F` / `#B3261E` | — | États d'alerte et d'erreur |

Dégradés : `kGradientBanco` (terre, action principale), `kGradientFleuve` (fleuve, campagnes,
back-office), `kGradientMil` (récompenses), `kGradientBourgou` (réussite).

Accessibilité : texte blanc sur `banco`, `bancoDark`, `fleuve`, `fleuveDeep`, `bourgou` (contraste ≥ 4,5:1).
Sur `mil` et `milLight`, le texte est toujours `ink`, jamais blanc. Pour du petit texte coloré sur fond
`sable`, utiliser `bancoDark` (6,7:1) plutôt que `banco` (4,4:1) ; c'est le réglage par défaut des boutons texte.

## 3. Typographie

| Rôle | Police | Graisse |
|---|---|---|
| Mot « soŋayca », titres (headline, title, barre d'application, dialogues) | **Charis Mali** (`AppFonts.display`) | 600–700 |
| Texte courant, formulaires, boutons | **Noto Sans** (`AppFonts.body`) | 400–700 |

Les deux polices sont embarquées (licence SIL OFL, `client/assets/fonts/LICENSE-OFL.txt`) : elles couvrent
ɲ ŋ š ž hors connexion sur toutes les plateformes. Pour un grand titre ponctuel : `AppTheme.display(taille)`.

## 4. Formes et motifs

- **Rondeur** : les boutons et les puces sont en galet (`StadiumBorder`), le bouton flottant est rond, et les
  cartes ont des coins arrondis (`AppRadii` : 12 / 18 / 24 / 32).
- **Motif de concession** (`SonrayMotif`) : cercles concentriques et rang de perles en filigrane, posés
  derrière les en-têtes en dégradé.
- **Frise de nattes** (`SonrayFrieze`) : chevrons banco et mil ponctués de grains, comme les nattes tressées
  des cases. Elle sert de séparateur en bas des écrans de marque (lancement, connexion du back-office).

## 5. Déclinaisons techniques

| Support | Fichiers |
|---|---|
| Android | `mipmap-*/ic_launcher.png`, icône adaptative (`mipmap-anydpi-v26`, fond `sable`), écran de lancement `launch_background.xml` + `drawable-*/splash_emblem.png` |
| iOS | `AppIcon.appiconset` (fond sable, sans transparence), `LaunchImage.imageset` |
| Web | `favicon.png`, `icons/Icon-*.png` (dont *maskable*), `manifest.json` (`theme_color` banco, `background_color` sable) |

Les sources sont les SVG de `client/assets/brand/`. Pour régénérer les PNG, rastériser `icon.svg`
(fond plein) et `emblem.svg` (transparent) aux tailles déjà présentes dans les dossiers ci-dessus.
