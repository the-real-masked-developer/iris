# Architecture proposée

L’iPhone conserve les originaux et coordonne les sessions. La montre affiche les miniatures et transmet les commandes. Une commande peut partir de chaque appareil. Aucune disponibilité permanente de l’iPhone en arrière-plan n’est présumée.

1. Associer à chaque capture un identifiant unique, une date et le mode choisi. Persister l’original avant d’annoncer la disponibilité.
2. Transmettre la miniature et son identifiant via WatchConnectivity. Réconcilier la liste après déconnexion. Conserver au choix 20, 50 ou 100 miniatures. Retirer une miniature du cache laisse l’original intact.
3. Résoudre chaque sélection vers son original sur le téléphone. Si celui-ci manque, indiquer « Original indisponible ». Si le téléphone est injoignable, afficher « En attente » et permettre l’annulation.
4. Utiliser un identifiant de requête stable pour les reprises réseau et un nouvel identifiant pour chaque relance volontaire. Vérifier la déduplication avant tout appel facturable.
5. Prévoir des adaptateurs OpenAI et Gemini. Garder les secrets hors du code et des journaux. Afficher le fournisseur destinataire. Une éventuelle copie dans Photos reste indépendante de la galerie interne.

| Donnée | Champs minimaux |
| --- | --- |
| Capture | id, sessionId, createdAt, mode, originalRef, thumbnailRef |
| Analyse | id, requestId, captureIds, provider, state, previousAnalysisId |
| Réponse | analysisId, order, sourceNumber, question, answers[], explanation, state |
| Message | id, threadId, role, text, captureIds, state |

Les champs proposés seront confrontés à des données fictives avant intégration. Prévoir SwiftUI dans ios/ et watchos/, les essais de composants dans hardware/ et le pilotage embarqué dans firmware/ si nécessaire.

## Points à tester sur appareils

Mesurer séparément le délai de l’aperçu, du transfert et de l’analyse. Tester écran verrouillé, téléphone hors portée, montre en veille, reprise et commande simultanée. Évaluer la faisabilité de l’aperçu continu avant de choisir entre flux vidéo et images périodiques.


## Première implémentation iPhone

PhotoSource livre les octets au contrôleur. Camera gère AVFoundation. Archive conserve les originaux et leurs métadonnées par renommage de dossier après écriture. Une session correspond au lancement du processus. La vue de prévisualisation reste liée à AVFoundation et devra être adaptée pour une autre source. Les miniatures et la synchronisation sont différées.


## Prototype P02 et P03

Vision lit les clichés en français et anglais sur iPhone. Les alertes reposent sur des seuils exploratoires. Les lectures sont stockées avec leur original. WatchConnectivity transporte les commandes immédiates avec déduplication en mémoire et un état borné à 55 000 octets, 20 entrées au maximum, une miniature, 5 000 caractères OCR et 3 000 caractères de réponse par entrée. Le dernier état remplace le précédent. Aucune capture différée. La confirmation IA reste sur iPhone.

Les exports Photos, le recadrage, les pièces jointes multiples, le classement des réponses par question, les fils persistants et le cache réglable restent ouverts. Les deux cibles sont assemblées avant signature personnelle. Aucun essai physique n’est déduit de la compilation.
