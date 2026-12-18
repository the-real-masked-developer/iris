# IRIS · iPhone et Apple Watch

## Construire depuis Windows

Le workflow [IRIS iPhone + Watch](https://github.com/the-real-masked-developer/iris/actions/workflows/iphone.yml) exécute les suites de tests Swift sur macOS puis compile séparément les cibles iOS 17 et watchOS 10. Vérifier le blocage des dépassements avant exécution. Dans Actions, utiliser Run workflow sur main si nécessaire. Attendre la réussite. Dans [les préversions](https://github.com/the-real-masked-developer/iris/releases), télécharger IRIS-unsigned.ipa et IRIS-unsigned.sha256 de la même préversion. Garder l’IPA intacte. Comparer le résultat de `Get-FileHash .\IRIS-unsigned.ipa -Algorithm SHA256` au fichier .sha256.

Sur un Mac avec Xcode, SDK watchOS et XcodeGen, la commande équivalente depuis la racine est `bash ios/build.sh`. Le script vérifie les exécutables et les identifiants avant de réunir les deux apps dans une IPA non signée.

## Installation personnelle sur Windows

L’IPA doit être signée pour les deux appareils. [WatchBridge](https://github.com/AdminZachary/WatchBridge) est une piste tierce non officielle. Vérifier la compatibilité des versions installées, la provenance du logiciel et les implications de lui confier un compte Apple. Ne jamais déposer de clé, mot de passe ou fichier de jumelage dans GitHub ou le chat.

1. Garder la montre jumelée à l’iPhone. Suivre la préparation des appareils et le mode développeur décrits par WatchBridge. Utiliser uniquement des appareils personnels de confiance.
2. Choisir l’IPA combinée originale pour la signature locale et l’installation iPhone puis Watch. Si une révocation de certificat est proposée, interrompre et vérifier les conséquences sur SideStore et les autres apps.
3. Vérifier les deux icônes et les deux lancements. Prévoir le renouvellement des profils gratuits sous sept jours. Vérifier séparément la montre. Cette procédure reste à tester sur les appareils réels.

## Essai sans API

Ouvrir IRIS sur iPhone, autoriser la caméra et rester sur le viseur. Ouvrir IRIS sur la Watch et choisir Capture. Demander un aperçu ponctuel, puis une prise. L’aperçu déclenche une photo temporaire sans archivage. Les modes classent les prises. Le choix du grand-angle ou du téléobjectif se fait sur iPhone 14 Pro Max.

Comparer la transcription locale à la [mire](../tests/optique.md). Vérifier les deux orientations paysage, le déclenchement simultané, la perte de connexion, la reprise et la suppression. Vérifier que le téléphone verrouillé ne capture rien. Contrôler les originaux après redémarrage. La galerie est soumise aux paramètres de sauvegarde iOS et peut disparaître à la désinstallation.

Les alertes de cadrage, luminosité et contraste sont indicatives. La Watch reçoit un extrait des dernières lectures. Les originaux et le texte intégral restent consultables sur iPhone. Les données de la montre peuvent être anciennes après une coupure.

## Questions et cours

1. Dans la galerie, choisir les photos du sujet avec le bouton + dans l’ordre souhaité. La sélection apparaît dans le titre du bouton d’analyse. « Voir les questions de la sélection » groupe les questions par photo. Pour une seule photo, ouvrir directement « Questions » sous sa vignette. Les numéros 1., 1), Q2 et Question 3 servent de repères. Une liste non numérotée peut rester en un seul bloc. Contrôler le texte intégral et recadrer une copie si besoin.
2. Sur iPhone, ouvrir « Cours de référence » et importer un ou plusieurs PDF déverrouillés ou TXT UTF-8. Vérifier la liste des pages. Une page PDF contenant peu de texte passe par Vision. Les schémas ne sont pas interprétés. L’app conserve le texte sur l’iPhone. Le document original dans Fichiers reste intact.
3. Choisir une question ou la série complète. Les cours cochés dans la galerie servent de sélection initiale pour les nouveaux fils, y compris les demandes de la montre. Le choix reste modifiable dans l’assistant pour cet envoi. Une relance reprend les références de la version concernée.
4. Appuyer sur « Préparer les extraits et la demande » puis « Vérifier le texte et les extraits ». Le traitement est local. Les passages sont classés par mots communs à la demande et au sujet dans une enveloppe de 48 000 caractères répartie entre les cours. Une sélection par mots peut omettre des synonymes ou des traductions. Le modèle reçoit le texte des photos sélectionnées, y compris les autres questions visibles sur une même photo. Le recadrage permet d’isoler une question.
5. Les images sont facultatives. Si l’envoi est autorisé, choisir un modèle disponible chez le fournisseur, saisir sa clé uniquement dans l’app et confirmer l’envoi. La clé reste en mémoire pendant la session de l’assistant. L’appel peut être facturé. Le fournisseur reçoit les extraits, leurs noms de fichiers, la demande et, si activés, les six derniers échanges et les images réduites. Pour une relance indépendante, désactiver l’historique. Une réponse antérieure peut citer une référence décochée depuis.
6. Sur les deux écrans, balayer les réponses, ouvrir le sommaire, déplier les explications et contrôler les références D1, D2 et les numéros de page. Ce sont des indications du modèle, à confronter au cours. « Relancer cette question » et « Relancer la série » ouvrent une nouvelle demande. L’historique conserve chaque réponse. Une réponse non structurée reste visible en texte libre.

## Synchronisation

Laisser la caméra IRIS au premier plan sur l’iPhone pour accepter une commande Watch. L’aperçu est ponctuel. Les brouillons de la montre restent disponibles hors ligne. Une demande préparée sur la montre se confirme sur l’iPhone. La sélection dans Photos Apple se fait aussi sur le téléphone. La synchronisation de fond peut différer de l’état immédiat. L’historique de la montre contient les 100 derniers échanges et jusqu’à 20, 50 ou 100 lectures. Le cache ne remplace pas la sauvegarde des originaux.

Supprimer un cliché ne supprime pas les discussions. Effacer séparément les fils concernés et les brouillons pour retirer les textes conservés. Une copie exportée dans Photos reste indépendante de la galerie IRIS.
