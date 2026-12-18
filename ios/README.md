# IRIS · iPhone et Apple Watch

## Construire depuis Windows

Le workflow [IRIS iPhone + Watch](https://github.com/the-real-masked-developer/iris/actions/workflows/iphone.yml) exécute deux tests Swift sur macOS puis compile séparément les cibles iOS 17 et watchOS 10. Vérifier le blocage des dépassements avant exécution. Dans Actions, utiliser Run workflow sur main si nécessaire. Attendre la réussite. Dans [les versions privées](https://github.com/the-real-masked-developer/iris/releases), télécharger IRIS-unsigned.ipa et IRIS-unsigned.sha256 de la même préversion. Garder l’IPA intacte. Comparer le résultat de `Get-FileHash .\IRIS-unsigned.ipa -Algorithm SHA256` au fichier .sha256.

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

## Assistant facultatif

Préparer une question depuis la montre ou la galerie. Contrôler le texte OCR, choisir le fournisseur et un modèle disponible, saisir une clé personnelle uniquement sur l’iPhone et confirmer. La clé reste en mémoire pendant la feuille. Les appels peuvent coûter de l’argent. Pour un essai à 0 €, rester en lecture locale. Ne pas envoyer de document sensible. Seule la dernière réponse par capture est conservée. Le texte seul reste temporaire.
