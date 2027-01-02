# Gold Farm Tool (WoW Forever)

Auteur : Loktar. Ancien nom : GPH (les réglages et l'historique sont gardés).

![Gold Farm Tool 2.0](docs/screenshots/hero.png)

Petite fenêtre déplaçable qui mesure la rentabilité d'un farm :
monstres tués, butin et sa valeur, chrono de run, or total et or par heure.
**Autonome : aucun autre addon n'est nécessaire.**

## Installation

Le dossier des addons de WoW Forever est
`C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`.
À la fin, il doit contenir `AddOns\GoldFarmTool\GoldFarmTool.toc` (pas de dossier en trop entre les deux).

**Option 1 : depuis GitHub**

1. Télécharger le zip : https://github.com/YohanDerai/GoldFarmTool/archive/refs/heads/main.zip
2. L'ouvrir : il contient un dossier `GoldFarmTool-main`.
3. Copier le dossier `GoldFarmTool` qui est **dedans** vers le dossier `AddOns` (le reste ne sert pas au jeu).

**Option 2 : avec le zip de l'addon** (par exemple `GoldFarmTool-2.1.0.zip` reçu d'un ami)

1. Clic droit sur le zip, « Extraire tout… », et choisir le dossier `AddOns` comme destination.
2. C'est tout : le zip contient directement le dossier `GoldFarmTool`.

Ensuite, relancer WoW (ou `/reload` s'il était ouvert) et vérifier que « Gold Farm Tool » est coché
dans la liste des addons de l'écran des personnages. `/gft` ouvre la fenêtre.

## Utilisation

- `/gft` : affiche / cache la fenêtre. Clic gauche maintenu dans la fenêtre : la déplacer.
  **Bords et coins** : cliquer-glisser pour l'agrandir ou la réduire (liseré clair au survol).
  Très basse, elle passe en mode compact : chrono, total et or / heure.
- **Options** : clic droit sur la fenêtre, engrenage en haut, ou `/gft options`.
  Curseur **Fond** (0 % = transparent, 100 % = plein), boutons **Transparent** et **Opaque**.
  Curseur **Portraits des boss** : leur taille dans l'onglet Donjon (elle ne change jamais avec la fenêtre ;
  s'il manque de la place, les noms puis les titres disparaissent, et la molette fait défiler les portraits, hors combat).
  Aussi `/gft fond 50`, `/gft fond noir`, `/gft fond transparent`.
  Curseur **Taille générale** : agrandit ou réduit tout, texte compris (appliqué quand tu relâches la souris).
  **Langue** : English ou Français, en direct. Par défaut : celle du jeu, anglais si ce n'est pas le français.
  Les noms de boss, d'objets et de zones restent dans la langue du jeu. Textes anglais : `Locale.lua`.
  **Thème** : menu déroulant, appliqué en direct. Aussi `/gft theme heure`.
  - **Moderne** : fond ardoise tout simple, sans décor.
  - **Heure dynamique** : le ciel suit l'heure du jeu (aube, jour, coucher, nuit), avec des transitions douces.
  - **Région dynamique** : décor et couleurs du lieu où tu es ; les lieux proches se partagent un décor, et le passage de l'un à l'autre se fait en fondu (`Skins.lua`, listes `MAPS` et `AREAS`).
  - **Obsidienne**, **Classique** (pierre, métal, boutons rouges), **Couleur de classe**, **Faction**, **Murloc**, **Gobelin**, **Fléau**.
  Couleurs : `Theme.lua`. Décors : `Skins.lua` et le dossier `Media`.
- **Courbe** dans la case « Or / heure » : l'or par heure depuis le début de la session.
- **Bienvenue et tutoriel** (`Welcome.lua`) : à la première connexion, choix de la langue et du thème, puis 21 pages qui entourent
  chaque bouton et l'expliquent. À revoir dans les options ou avec `/gft tuto`.
- **Trait sous le chrono** : avance jusqu'à l'objectif de temps (Farming) ou avec les boss tués (Donjon), vert à la fin.
- **Démarrer / Pause** : le chrono. En pause, rien n'est compté (pratique en ville).
  Par défaut le chrono démarre tout seul au premier kill ou butin.
- **Reset** : termine la session et l'enregistre dans l'**historique**.
- **Annuler** : remet tout à zéro **sans rien enregistrer**. Gold Farm Tool reste « arrêté » (quêtes, monstres au passage)
  jusqu'à ce que tu cliques sur **Démarrer**. Confirmation demandée à partir de 10 min de session.
- **Net HDV** : ce que rapporterait le butin vendu à l'hôtel des ventes, les 5 % gardés par l'HV déduits (prix de l'HV ;
  objets liés, gris et sans prix exclus). **Vente PNJ** : le même butin vendu aux marchands.
- Ligne **Objets ramassés** (clic pour replier, ou `/gft butin`) : liste des objets, survol = infobulle,
  avec quantité et valeur « HV » / « PNJ » (« - » = invendable).
- Onglets **Monstres** (kills, valeur rapportée, valeur par kill), **Récolte** et **Historique** (sessions passées, record).

## Désenchantement

Survole une arme ou une armure verte, bleue ou violette dans une liste de Gold Farm Tool (butin, détail d'un run, loots d'un boss) :
deux fiches s'ouvrent côte à côte. À gauche, l'objet avec les seules lignes du jeu : rien d'ajouté par les autres addons, pas de comparaison
avec ton équipement. À droite, le désenchantement : la valeur moyenne en grand, les matériaux possibles avec leurs quantités, leurs chances et
leur prix à l'HV, puis ce qui rapporte le plus, désenchanter ou vendre. Hors de Gold Farm Tool (sacs, HV...), les infobulles ne changent pas.
Le jeu ne donne pas ces taux : ce sont ceux connus de WoW Classic, par niveau d'objet (`Disenchant.lua`).

## Consommables (onglet Conso)

Élixirs, potions, parchemins, huiles, nourriture : chaque consommable utilisé est compté tout seul, et son prix à l'HV est retiré
de l'or total et de l'or par heure. L'onglet **Conso** (Farming et Donjon) en donne la liste et le coût.

- **Net = gagné - consommables** : affiché dans la case du total, en tête de l'onglet Conso, dans le détail de chaque run et
  de chaque session, et dans le chat à la fin de chaque run.
- Net : le prix entier est retiré tout de suite. **Or / heure** : il est réparti sur la durée de l'effet, pour ne pas
  démarrer très négatif. Un élixir d'une heure à 5 po coûte 5 po / h dès le début ; une potion est répartie sur 10 min.
- Prix : celui de l'annonce à l'HV, sans la taxe ; sinon le prix PNJ.
- Bu dans les 10 minutes avant de démarrer ou d'entrer dans un donjon : compté pour ce run.
- **Ajouter à la main** : clic sur un consommable des sacs. **Croix rouge** : en retirer un.
- Une huile à plusieurs charges n'est comptée qu'à sa dernière charge.
- Le coût est gardé dans l'historique, par run et par session.

## Échanges et partage du butin

Un échange avec un membre du groupe est compté tout seul : ce que tu reçois s'ajoute au butin, ce que tu donnes en est retiré.
Le partage s'affiche alors en haut de la liste du butin (cliquer le titre le replie).

- **À partager** = tout ce que tu as (or et butin) + ce que tu as déjà donné. **Part de chacun** : à parts égales entre toi et ceux
  qui farment avec toi. **Reste à donner** = sa part - ce que tu lui as déjà donné (objets et or).
- Chacun paie ses consommables : les tiens sont retirés de ta part seulement.
- Compté aussi dehors, jusqu'à 1 h après la sortie ou la pause, et si le groupe vient d'être dissous. Pas après un **Reset** : la session est finie.
- Pas comptés : les échanges annulés, ceux avec quelqu'un hors du groupe, l'eau et la nourriture de mage, et ce que tu donnes
  sans l'avoir ramassé pendant la session (une potion au soigneur).
- **Croix rouge** d'un échange : ne plus le compter ; recliquer le compte de nouveau. **Clic sur un échange** : son détail.
- **PL ou farm ensemble** : celui qui te passe du butin farme avec toi, il a une part. Celui qui te paie en or sans te passer de
  butin (PL, objet du boss) laisse un **pourboire** : compté dans ton gain, rien à partager. Si GFT se trompe : ligne « PL de X ? »
  dans le partage, ou clic sur l'échange puis « partager ». Le choix tient jusqu'au Reset.
- **Clic sur « Reste à donner »** : payé autrement (courrier...).
- Le partage est gardé dans l'historique. Ce que l'autre a ramassé et gardé sans te le passer n'est pas visible pour Gold Farm Tool.

## Historique par zone

Une ligne par zone, la plus rentable en premier, avec son or / heure moyen. Cliquer une zone déplie ses sessions
(date, durée, or / heure), recliquer la replie. Survoler une ligne donne le détail (total, kills, prises, record...).
Une zone avec moins de 10 minutes en tout est grisée et placée à la fin.
La **croix rouge** supprime une zone entière, ou une seule session, après confirmation (définitif).
Une session est rangée dans la zone où il y a eu le plus de kills et de récoltes.

## Onglet Métiers

Pour ceux qui enchantent ou fabriquent pour les autres, posés en capitale. **Démarrer**, puis tout se compte seul :

- **Échanges** : l'or reçu de n'importe quel joueur, moins l'or rendu. Les composants du client sont notés, jamais comptés.
- **Courrier** : l'or pris dans la boîte aux lettres, avec le nom de l'expéditeur. Pas comptés : les mises rendues par l'HV et l'or
  envoyé par tes autres personnages (ceux déjà connectés avec Gold Farm Tool sur ce compte).
- **Ventes HV** : l'or d'une vente, sans la caution rendue (elle était déjà à toi).
- **Croix rouge** : retire un paiement du total, ou le remet.
- Onglets du bas : **Paiements**, **Clients** (total par joueur, le dernier qui a payé en haut), **Historique**.
- Onglet affiché et rien d'autre en cours : le premier paiement lance le chrono. Un monstre tué ou une récolte relance le farm.
- Pas comptés : les composants que tu fournis toi-même.

## Onglet Donjon

Trois onglets tout en haut : **Farming** (extérieur), **Donjon** et **Métiers**. Chacun a son chrono, son or et son historique.
Gold Farm Tool passe seul sur Donjon quand tu entres dans un donjon (le farm se met en pause). Il y reste à la sortie tant que tu n'as pas fait **Reset**.
Les 35 donjons et ailes, leurs boss et leurs loots sont dans Gold Farm Tool (`Data.lua`), plus Onyxia (raid, sans loot pour l'instant).
Portrait absent de `Data.lua` : Gold Farm Tool le demande au jeu. Donjon ou raid inconnu : le run est compté, sans portraits.
Ailes (Monastère, Stratholme, Pic Rochenoire, Hache-tripes) : reconnues par la salle ou au premier boss tué.

- **Portraits ronds** : les boss rares en premier (cercle bleu), puis les boss (cercle doré). Boss mort : noir et blanc, croix rouge.
- **Clic gauche** : cible le boss s'il est assez proche (ne touche pas au chrono). Un rare reçoit aussi un crâne sur la tête.
- **Chercher les rares** : l'onglet **Boss** ouvert, recliquer dessus (loupe) essaie de cibler tous les rares du donjon, hors combat.
  Trouvé : cercle vert, crâne, et il devient ta cible. Trop loin, le jeu ne les voit pas : reclique en avançant.
- **Hors donjon** : plus de portraits.
- **Flèche** (à côté de l'engrenage) : la liste de tous les donjons, avec leur image et le niveau de leurs boss.
  Un clic déplie les boss d'un donjon, un clic sur un boss déplie ses loots et leurs prix.
- **Clic droit** : ses loots (même fond que la fenêtre Gold Farm Tool), avec le prix HV ou PNJ. « reçu » : ramassé pendant ce run. Maj + clic : lien dans le chat.
- **Clic molette** : marque un boss mort ou vivant à la main.
- **Rare mort** : reconnu par le cadavre que tu fouilles, par son butin (ramassé ou tiré aux dés par n'importe qui du groupe),
  ou par son niveau. Deux rares du même niveau et aucun butin vu : Gold Farm Tool te demande de cliquer sur son portrait près du corps.
- **Alerte des rares** : dès que la barre de vie d'un rare apparaît (touche V), un son au choix (options : **Son des rares**, 14 sons ou aucun),
  son nom au milieu de l'écran et une tête de mort au-dessus de lui, visible par toi seul. En donjon comme en farm.
- **Portrait qui scintille** : rare trouvé (cercle vert) ou aperçu (cercle orange), jusqu'à sa mort.
- **Même place** : Seigneur magus / Seigneur de guerre Pierre-du-pic, et les trois rares du Cimetière, ne sont jamais là ensemble.
  Quand l'un est trouvé ou meurt, la lueur des autres s'arrête (liste dans `Bosses.lua`).
- Cercle orange : un rare a été aperçu, par toi ou par la cible d'un membre du groupe. Le jeu cache son nom : Gold Farm Tool se fie au portrait argenté,
  au niveau et à la barre de mana ou de rage, donc parfois plusieurs candidats.
- Groinfendu, Pyromancien Loregrain et Tsu'zee n'ont pas de portrait argenté : ils ne s'allument qu'au début du combat, ou avec **Chercher les rares**.
- **Chrono** : part au premier combat, ou dès l'entrée, ou à la main avec **Démarrer** (options : **Chrono de donjon**), et s'arrête en sortant du donjon.
  Il repart au retour : une session peut contenir plusieurs runs, sans le temps passé dehors entre deux.
- **Run 3 · 8:12** (en haut à droite) : le run en cours, de l'entrée à la dernière sortie. Un run se termine quand le donjon
  est réinitialisé, quand tu entres dans un autre, ou après 30 min dehors. Son temps s'affiche dans le chat,
  dans « Temps moyen » et en haut de l'onglet Historique. Moins de 5 min sans aucun boss : pas compté comme un run.
- **Un seul chrono à la fois** : démarrer un onglet met les autres en pause.
- **Resets** (barre du bas) : le jeu autorise 5 resets par heure, tous donjons confondus (constaté en jeu le 14/12/2026).
  Chaque reset prend une place, rendue 1 h plus tard ; entrer dans un donjon neuf ne coûte rien, et un donjon que le jeu
  réinitialise seul (30 min dehors) non plus. Case pleine : disponible ; sinon elle se remplit et affiche le temps restant.
  Survol : quel donjon a pris chaque place et quand elle revient. Le chat rappelle combien il en reste après chaque reset,
  et prévient quand un reset revient après un blocage. Compté par personnage.
  Raids compris (constaté le 30/12/2026 : même règle, 5 par heure). Un raid ne prend une place que si le jeu annonce son reset.
  Reset fait par un autre personnage du groupe pendant que tu es déconnecté : compté à ta reconnexion, et le run se termine.
  Sorti à pied sans te déconnecter : compté aussitôt si l'autre personnage a GFT aussi et était dans ton groupe pendant le run.
  GFT le voit à la salle où tu réapparais, au message du GFT de l'autre compte, ou au plus tard quand un boss déjà tué
  meurt encore. Le chef qui réinitialise sans être entré le voit compté aussi.
- Après un **Reset**, un **Annuler** ou une réinitialisation du donjon, tous les boss s'affichent de nouveau vivants.
- **Reset** (onglet Donjon) réinitialise aussi le donjon dans le jeu, comme le menu clic droit sur ton portrait :
  dehors seulement, et chef du groupe si tu es en groupe. **Reset GFT**, à côté de l'engrenage, ne touche pas au donjon du jeu.
- **Clic sur la barre des resets** : réinitialise le donjon dans le jeu **sans arrêter le chrono** (pour enchaîner les runs).
  Confirmation demandée si le dernier boss n'est pas mort.
- **Reset** enregistre toute la session avec ses runs (détail au survol dans l'Historique), **Annuler** la jette.
- En combat, la fenêtre ne peut pas être déplacée tant que les portraits sont affichés (règle du jeu).

## Prix de l'hôtel des ventes

Gold Farm Tool relève les prix tout seul quand tu ouvres l'hôtel des ventes (toutes les 15 min au plus, limite du jeu).
Garde la fenêtre ouverte jusqu'au message « prix de l'HV enregistrés ». Tes recherches les mettent aussi à jour.
`/gft scan` lance une lecture, `/gft scan auto` coupe ou remet la lecture automatique.
Si Auctionator est installé, Gold Farm Tool prend ses prix tout seul. Si le scan automatique d'Auctionator est coupé (c'est le cas d'origine), Gold Farm Tool scanne à sa place.
Le jeu n'accepte qu'un scan toutes les 15 min, tous addons confondus : quand un autre addon scanne l'HV, Gold Farm Tool lit aussi le résultat.
Pour choisir : Options (roue crantée) > **Prix de l'HV** : **Auctionator** ou **GFT** (seulement les prix lus par Gold Farm Tool).
Armes et armures : s'il ne reste que des annonces bien trop chères, Gold Farm Tool compte l'objet à son prix bas habituel des derniers jours.

## Métiers de récolte

Chaque butin est classé selon sa source : **Monstres, Pêche, Herboristerie, Minage, Dépeçage,
Malles ouvertes** (depuis les sacs) et **Coffres au sol**.
L'onglet **Récolte** donne pour chaque activité : nombre d'actions (prises, plantes, filons...) et par heure,
valeur totale et par action, et les objets les plus fréquents avec leur taux (ex. « Malle cerclée de mithril 2,0 % »).
Une malle pêchée puis ouverte n'est pas comptée deux fois : sa valeur est remplacée par celle de son contenu,
détaillé par type de malle. Le dépeçage ne compte pas de kill.

## Remous élémentaires (minicarte et carte)

Pêcher dans un remous d'eau élémentaire pose une icône d'essence d'eau sur la minicarte, là où tu étais,
avec un minuteur de 70 min. Chaque prise le relance : il compte donc depuis la dernière.
- **OK** en vert : c'est l'heure d'aller voir. Sans garantie : un autre joueur a pu passer.
- Remous loin : l'icône reste au bord de la minicarte, dans sa direction.
- Icône grise : tu as changé de layer depuis.
- Carte (M) : la même icône et son minuteur, à l'endroit exact, sur la carte de la zone.
- Clic droit sur l'icône (carte ou minicarte) : effacer le point et son minuteur. Sinon elle disparaît 3 h après la dernière prise.

70 min est une moyenne des estimations trouvées (30 min, 1 h, 1 à 3 h) : rien de confirmé sur Forever.
`/gft remous` affiche les retours réellement mesurés ; `/gft remous 45` change la durée.

## Commandes

| Commande | Effet |
|---|---|
| `/gft start`, `/gft pause`, `/gft reset`, `/gft annuler` | chrono |
| `/gft mini \| normal \| grand` | tailles toutes faites (sinon : tirer les bords) |
| `/gft recolte` | résumé par activité dans le chat |
| `/gft remous 70` | durée du minuteur des remous élémentaires (0 = off) |
| `/gft farming`, `/gft donjon` | choisit l'onglet du haut |
| `/gft butin` | affiche / cache la liste des objets ramassés |
| `/gft stats` | résumé dans le chat (+ 3 objets les plus rentables) |
| `/gft historique` | 10 dernières sessions et record d'or/heure |
| `/gft prix auto \| hv \| vendeur` | source des prix (auto = le plus haut entre HV et vendeur) |
| `/gft scan`, `/gft scan auto` | relève les prix de l'HV ; à chaque ouverture (on/off) |
| `/gft objectif 60` | durée d'un run : alerte quand elle est atteinte (0 = off) |
| `/gft sacs 2` | alerte quand il reste 2 places dans les sacs (0 = off) |
| `/gft auto`, `/gft son`, `/gft lock`, `/gft echelle 1.2` | réglages |
| `/gft debug` | comment les kills sont détectés, Auctionator présent ou non |

## Ce qui est compté

- **Or ramassé** : messages « Vous ramassez … » / « Votre part du butin … ».
- **Objets** : messages « Vous recevez le butin … » (monstres, dépeçage, récolte, pêche).
  Pas les récompenses de quête, achats ou objets fabriqués.
- **Valeur** : prix de l'HV si connu (ouvrir l'HV de temps en temps), sinon prix vendeur.
  Objets gris et liés quand ramassés : toujours prix vendeur.
- **Kills** : le journal de combat est bloqué pour les addons sur Forever. Gold Farm Tool regarde donc
  les barres de vie / la cible (un monstre engagé qui meurt), le message d'XP, et les cadavres fouillés.
  Chaque monstre n'est compté qu'une fois.
- **Bourse** : variation réelle de ton or depuis le début (inclut ventes et réparations).

## Tests hors jeu

```powershell
lua development\tests\run_tests.lua
```

`development/render` dessine la fenêtre sans le jeu (`scene.lua` puis `render.py`), pour vérifier un thème.

Police : [Outfit](https://github.com/Outfitio/Outfit-Fonts), licence libre SIL OFL 1.1 (texte dans `Gold Farm Tool/Fonts/LICENSE.txt`).

Boss et loots : données de l'addon AtlasLoot Continued (Okrah, Lag, Daviesh et contributeurs), licence **GPL v2**.
Gold Farm Tool est donc lui aussi sous GPL v2 (texte dans `Gold Farm Tool/LICENSE.txt`) : si tu le partages, laisse ce fichier et ce crédit.
