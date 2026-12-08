# Journal de bord — PPE Cloud Computing Azure (AZ-104)

De Sousa Nunes Alessandro · CFC 3 · semaine PPE du 7 au 11 décembre 2026 · un projet par jour

## Lundi 7 décembre — Projet 1 : machine virtuelle Azure

**Fait**
- Lecture des 5 fiches projet et planning de la semaine (un projet par jour, du plus simple au plus avancé).
- Groupe de ressources `rg-ppe-p1-vm`, VM Ubuntu 24.04 `vm-p1-web` (B2ts_v2) avec réseau virtuel, NSG et IP publique, créés dans le portail Azure.
- Clé SSH ed25519 créée sur mon PC ; connexion par clé uniquement, arrêt automatique 19:00.
- Règle SSH du NSG limitée à l'IP de mon PC ; installation de nginx ; tests SSH, HTTP et Network Watcher.
- Schéma réseau, calcul du coût avec les prix officiels Azure, rapport.

**Problèmes et solutions**
- Aucune taille de VM disponible en Switzerland North pour l'abonnement d'essai → région Sweden Central.
- Déploiement échoué `AllocationFailed` (capacité) → redimensionnement en B2ts_v2, proposé par Azure.
- Mon IP publique a changé pendant la journée → SSH bloqué → règle NSG mise à jour.
- Chrome forçait le HTTPS → test HTTP fait en PowerShell et dans un autre navigateur.

**Reste à faire**
- Laisser la VM s'arrêter automatiquement à 19:00 ; tout supprimer en fin de semaine.

**Temps passé :** une journée.

## Mardi 8 décembre — Projet 2 : stockage Azure partagé

**Fait**
- Compte de stockage `stppep2az1041208` (Standard, LRS) : accès anonyme interdit, HTTPS obligatoire, TLS 1.2, versionnage, corbeille 7 jours.
- Trois conteneurs privés : `documents-equipe` (dossiers par site), `partage-externe`, `archives`.
- Envoi de 7 documents de test avec un jeton SAS d'écriture limité (1 h, écriture seule).
- Lien SAS de partage externe en lecture seule sur un seul fichier, testé : lecture OK, sans jeton refusé, écriture refusée, expiration vérifiée.
- Tests du versionnage (restauration de la version 1) et de la corbeille (fichier supprimé puis récupéré).
- Deux règles de cycle de vie : archives vers Cool (30 j) puis Cold (365 j), suppression des versions de plus de 90 jours.
- Tableau des niveaux d'accès, calcul du coût avec les prix officiels, rapport.

**Problèmes et solutions**
- Le formulaire SAS recoche toutes les autorisations quand on réactive le service Blob → vérification des cases avant de générer.
- Avec le versionnage, « Annuler la suppression » ne suffit pas → restauration en définissant la version comme version actuelle.
- L'effet d'une règle de cycle de vie n'est pas visible le jour même → vérification dans la liste et le JSON de la politique.

**Reste à faire**
- Supprimer le compte de stockage en fin de semaine (après accord).
