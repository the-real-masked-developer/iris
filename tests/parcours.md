# Vérifications IRIS 0.4.1

## Contrôles automatisés

La compilation macOS exécute quatre suites avant de produire le paquet. Les données sont fictives.

- ArchiveTest vérifie le rejet d’une image invalide, les identifiants, les originaux après réouverture et la suppression isolée.
- PacketTest vérifie la limite de taille, les pièces jointes, le découpage des questions, le journal, la déduplication, les réponses multiples, le marquage illisible et les cours sélectionnés.
- ProviderTest vérifie les requêtes texte et image et le décodage de réponses simulées des deux fournisseurs. Aucune connexion externe dans ce test.
- CourseTest génère un PDF de deux pages, vérifie le texte par page, un fichier TXT et le rejet d’un PDF vide.

## Essai à effectuer sur appareils

Ces vérifications ne sont pas déclarées réussies avant un essai réel.

| Essai | Résultat attendu |
| --- | --- |
| Photographier deux pages fictives de questions numérotées puis sélectionner les deux clichés | Ordre de sélection conservé, nombre de blocs par photo, texte complet consultable |
| Ouvrir la troisième question sur la montre puis l’assistant et revenir | Même question affichée |
| Recadrer une copie sur iPhone | Original intact, copie distincte et nouvelle transcription |
| Importer un cours PDF scanné et un TXT, décocher le TXT | Préparation locale, pages lisibles signalées, aucun extrait du TXT dans une nouvelle demande |
| Préparer une demande sans clé | Texte et sources consultables, envoi désactivé |
| Mettre la montre hors ligne en cours de rédaction | Brouillon conservé, absence d’envoi ou de prise différée |
| Refuser l’accès à Photos puis consulter la galerie IRIS | Erreur d’export visible, original conservé |
| Réveiller et reconnecter la montre | Instantané actualisé, miniatures et historique consultables |

Pour un test IA réel autorisé séparément, vérifier les numéros, les réponses multiples, la correspondance des citations avec les pages, les versions dans l’historique et l’absence de renvoi après reconnexion. Cette étape peut coûter de l’argent.
