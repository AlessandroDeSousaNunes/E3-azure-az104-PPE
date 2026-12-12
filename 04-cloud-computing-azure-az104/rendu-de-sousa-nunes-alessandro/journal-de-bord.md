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

## Mercredi 9 décembre — Projet 3 : identités et accès (Entra ID, RBAC)

**Fait**
- Vérification de mes droits : utilisateur simple dans l'annuaire de l'école (« Créer un utilisateur » grisé), mais Propriétaire de l'abonnement.
- Groupes de ressources `rg-ppe-p3-dev`, `rg-ppe-p3-prod`, `rg-ppe-p3-identites`.
- Groupes de sécurité `grp-ppe-p3-developpeurs` et `grp-ppe-p3-auditeurs`.
- Rôles : Contributeur sur dev et Lecteur sur prod pour les développeurs, Lecteur sur prod pour les auditeurs ; contrôle avec « Vérifier l'accès ».
- Deux identités managées de test (une par profil), mises dans les groupes et attachées à la VM du projet 1.

**Problèmes et solutions**
- Impossible de créer des utilisateurs dans l'annuaire de l'école → identités managées comme comptes de test.
- Mon IP publique (mobile) change sans arrêt → SSH impossible → tests lancés avec « Exécuter la commande » dans le portail.
- L'onglet du portail s'est figé pendant le premier test → résultat non lisible, test relancé vendredi.

**Reste à faire**
- Relancer les tests et lire les résultats, rapport et HackMD.

## Vendredi 11 décembre — Fin du projet 3, projets 4 et 5

**Fait**
- Tests effectifs des permissions depuis la VM : 14 appels à l'API Azure, 14 résultats conformes au modèle (autorisé : 2xx ; refusé : 403 `AuthorizationFailed`).
- Découverte : la VM du projet 1 tournait sans arrêt depuis lundi, car son arrêt automatique n'avait jamais été créé (premier déploiement en échec). VM arrêtée, arrêt automatique activé à 19:00, rapport et note HackMD du projet 1 corrigés.
- Matrice rôles/ressources, rapport et note HackMD du projet 3.
- Projet 4 : deux réseaux `vnet-p4-dev` (Sweden Central) et `vnet-p4-prod` (West Europe), une VM de test sans IP publique dans chacun, appairage global, NSG sur les sous-réseaux.
- Tests des flux avant et après les NSG : avant, tout passe ; après, seul HTTP 80 de dev vers prod est autorisé (8 flux sur 8 conformes). VM arrêtées après les tests.
- Projet 5 : groupe identique `vmss-p5-web` (2 VM, West Europe) derrière l'équilibreur de charge `lb-p5-web`, règle de mise à l'échelle automatique (CPU > 70 % → +1, < 25 % → −1), deux alertes Azure Monitor (CPU, disponibilité de la sonde), budget de 40 CHF par mois avec seuils 50 / 80 / 100 %.
- Tests du projet 5 : les 2 VM répondent à tour de rôle ; panne d'une VM → 119 requêtes sur 120 servies ; charge CPU → scale-out 1 → 2 en environ 7 minutes, puis scale-in ; les deux alertes se sont déclenchées puis résolues.

**Problèmes et solutions**
- Quota de 4 vCPU par région atteint (la VM du projet 1 compte même arrêtée) → prod du projet 4 placée en West Europe, seule région proposée par le portail pour la taille B2ts_v2.
- Pas d'IP publique sur les VM → tests avec « Exécuter la commande ».
- Projet 5 : plus de vCPU libres → suppression de `vm-p4-prod` (projet 4 terminé, avec accord).
- Projet 5 : « Échec du démarrage du déploiement » (le groupe de ressources existait déjà) → déploiement par « Télécharger un modèle → Déployer » avec le groupe existant.
- Projet 5 : le budget exige un e-mail par seuil → groupe d'actions vide, sans notification.
- Projet 5 : avec une seule VM saturée, environ une minute sans réponse avant l'arrivée de la deuxième → noté dans le rapport (en production : minimum 2 instances).

**Reste à faire**
- Tableau de bord, rapport et note HackMD du projet 5.

## Samedi 12 décembre — Fin du projet 5

**Fait**
- Tableau de bord `tdb-ppe-p5-ha` : CPU (1 h et 48 h) et état de la sonde de l'équilibreur (48 h).
- Vérification : les deux alertes se sont bien déclenchées le 11 (15:42 et 15:45), puis sont passées à « Résolu ». Coût réel affiché par le budget : 0,28 CHF.
- Schéma d'architecture, rapport, note HackMD du projet 5.

**Problèmes et solutions**
- Session du portail expirée → reconnexion.
- Sur 48 h, le portail moyenne les métriques par 30 minutes (le pic de 100 % apparaît à environ 30 %) → explication dans le rapport et capture minute par minute.

**Reste à faire**
- Supprimer les ressources de la semaine (après accord).
