# IRIS sur iPhone · P01

Prototype SwiftUI pour iOS 17 ou ultérieur. Les deux modes classent les prises. Ils utilisent les mêmes réglages automatiques. Les libellés ×1 et ×3 correspondent aux objectifs physiques de l’iPhone 14 Pro Max. Le curseur dans la galerie agrandit uniquement la consultation.

## Compilation

Sur macOS avec Xcode et XcodeGen, exécuter `cd ios && xcodegen generate && open IRIS.xcodeproj` depuis la racine. Choisir son équipe de signature et un identifiant disponible dans Signing & Capabilities. Lancer sur l’iPhone. Le simulateur ne valide pas les objectifs.

Depuis Windows, le workflow manuel **IRIS iPhone** teste l’archive sur macOS puis prépare une IPA non signée. Vérifier le quota macOS avant lancement. Une signature et un profil de provisionnement sont nécessaires pour l’installation. Aucun certificat dans le dépôt.

## Contrôles sur téléphone

1. Refuser l’accès, vérifier le message puis réautoriser dans Réglages. Contrôler l’aperçu au retour.
2. En paysage, cadrer les quatre repères de la mire. Vérifier les deux sens de rotation sur l’original. Suivre [le protocole](../tests/optique.md) et reporter les valeurs dans une copie du CSV.
3. Vérifier les modes, l’indisponibilité du déclencheur pendant la sauvegarde, le nombre de prises et la relecture après fermeture complète.
4. Passer en arrière-plan et revenir. Vérifier l’arrêt puis la reprise de la caméra. Ouvrir la galerie et supprimer un cliché fictif. Vérifier que les autres restent lisibles.

Les originaux restent dans Application Support, soumis aux paramètres de sauvegarde iOS. Aucune copie dans Photos, aucun envoi à un fournisseur. La désinstallation peut effacer la galerie. Aucun résultat matériel validé.
