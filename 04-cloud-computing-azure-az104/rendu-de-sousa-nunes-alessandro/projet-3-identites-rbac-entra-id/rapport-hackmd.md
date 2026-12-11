---
title: Projet 3 — Identités et accès avec Entra ID et Azure RBAC (AZ-104)
tags: AZ-104, Azure, PPE
---

# Projet 3 — Gestion des identités et des accès avec Entra ID et Azure RBAC

- **Cours :** Cloud Computing — Microsoft Azure (AZ-104) · E3
- **Étudiant :** De Sousa Nunes Alessandro · CFC 3
- **Jours :** mercredi 9 décembre 2026 (mise en place), vendredi 11 décembre 2026 (tests et documentation)
- **Outil :** portail Azure (interface graphique) ; tests lancés sur une VM avec « Exécuter la commande »

## 1. Contexte et objectif

L'entreprise veut que **chaque équipe n'ait accès qu'aux ressources dont elle a besoin** (principe du moindre privilège), avec une gestion centralisée des identités dans Microsoft Entra ID.

| Consigne | Section |
|---|---|
| 1. Créer au moins 3 utilisateurs et 2 groupes dans Entra ID | §3 et §4.2 à §4.4 |
| 2. Définir un modèle de rôles selon les besoins métier | §2 |
| 3. Attribuer des rôles RBAC aux groupes sur des groupes de ressources ciblés | §4.3 |
| 4. Tester les permissions avec un compte de chaque profil | §6 et §7 |
| 5. Documenter le modèle d'accès (matrice rôles/ressources) | §5 |

## 2. Besoins métier et modèle de rôles

Besoins métier retenus pour ce projet :

- l'équipe **Développement** crée et modifie les ressources de **dev**. Elle doit pouvoir **regarder la prod** pour comprendre un problème, mais **sans rien y changer** ;
- les **Auditeurs** contrôlent la **prod** en lecture seule. Ils n'ont rien à faire dans dev ;
- l'**Administrateur** (mon compte) gère l'abonnement et donne les accès.
- Personne d'autre que l'administrateur ne doit pouvoir **donner des droits**, pour éviter qu'un utilisateur s'ajoute lui-même des droits supplémentaires.

| Profil | Groupe Entra ID | Rôle Azure (RBAC) | Étendue | Pourquoi ce rôle |
|---|---|---|---|---|
| Administrateur | — (mon compte) | **Propriétaire** | abonnement (déjà en place) | gère tout, y compris les accès |
| Développeur | `grp-ppe-p3-developpeurs` | **Contributeur** | `rg-ppe-p3-dev` | créer, modifier, supprimer en dev, **sans** pouvoir donner des droits |
| Développeur | `grp-ppe-p3-developpeurs` | **Lecteur** | `rg-ppe-p3-prod` | voir la prod pour diagnostiquer, sans la modifier |
| Auditeur | `grp-ppe-p3-auditeurs` | **Lecteur** | `rg-ppe-p3-prod` | lecture seule de la prod |

Les rôles sont donnés **aux groupes, jamais aux personnes** : pour qu'une nouvelle personne ait les accès, il suffit de l'ajouter au bon groupe. Les rôles sont **intégrés** à Azure : je n'ai pas eu besoin de rôle personnalisé.

## 3. Contrainte : l'annuaire de l'école

Mon compte Azure est un compte de l'annuaire Entra ID de l'école. Dans cet annuaire, je suis un **utilisateur simple** : le bouton « Créer un utilisateur » est **grisé**. Je peux seulement inviter des externes et créer des groupes de sécurité.

![« Créer un utilisateur » grisé dans l'annuaire de l'école](IMG{p3-02-annuaire-creer-utilisateur-grise})

Sur l'abonnement, mon compte est **Propriétaire**, je peux donc donner des rôles Azure :

![Mon accès : Propriétaire de l'abonnement](IMG{p3-01-mon-acces-proprietaire})

**Ce que j'ai fait à la place :**
- les **2 groupes** demandés sont créés normalement (§4.2) ;
- à la place des 3 utilisateurs, j'ai **3 identités** : mon compte (profil Administrateur) et **2 identités managées** `id-ppe-p3-dev` et `id-ppe-p3-audit` (une par profil, §4.4). Une identité managée est une identité Entra ID **sans mot de passe** : elle se met dans un groupe et reçoit des rôles **exactement comme un utilisateur** ;
- je n'ai **pas** testé avec mon compte, car un Propriétaire de l'abonnement réussirait tous les tests. Les tests (§7) sont faits **avec les identités de test**.

La consigne « 3 utilisateurs » n'est donc remplie qu'avec 1 vrai utilisateur et 2 identités managées. Pour la remplir avec de vrais comptes, il faudrait un annuaire de test où je suis administrateur (voir §10).

## 4. Réalisation (portail Azure)

### 4.1 Groupes de ressources ciblés

| Groupe de ressources | Rôle dans le projet |
|---|---|
| `rg-ppe-p3-dev` | environnement de développement |
| `rg-ppe-p3-prod` | environnement de production |
| `rg-ppe-p3-identites` | contient les 2 identités managées de test (aucun des 2 groupes n'y a d'accès) |

Région : Sweden Central (comme les projets 1 et 2).

### 4.2 Groupes de sécurité dans Entra ID

*Entra ID → Groupes → Nouveau groupe* : type **Sécurité**, appartenance **Affecté** (membres ajoutés à la main), avec une description qui rappelle les droits du groupe.

![Création du groupe des développeurs](IMG{p3-04-groupe-developpeurs-formulaire})
![Les 2 groupes créés](IMG{p3-05-groupes-crees})

### 4.3 Attribution des rôles RBAC aux groupes

*Groupe de ressources → Contrôle d'accès (IAM) → Ajouter une attribution de rôle* → rôle → membres = le groupe.

- Sur `rg-ppe-p3-dev` : **Contributeur** pour `grp-ppe-p3-developpeurs`. Le portail range ce rôle dans les « rôles d'administrateur privilégié », parce qu'il donne beaucoup de droits : il faut donc le limiter au groupe de ressources dev.

![Contributeur sur rg-ppe-p3-dev pour les développeurs](IMG{p3-06-attribution-contributeur-dev})

- Sur `rg-ppe-p3-prod` : **Lecteur** pour les 2 groupes.

![Lecteur sur rg-ppe-p3-prod pour les 2 groupes](IMG{p3-07-attribution-lecteur-prod})

Résultat dans l'onglet *Attributions de rôles* de chaque groupe de ressources. Mon rôle Propriétaire est **hérité** de l'abonnement. Un compte de l'école a un rôle hérité de la racine : je l'ai masqué.

![Attributions sur rg-ppe-p3-dev](IMG{p3-08-attributions-dev})
![Attributions sur rg-ppe-p3-prod](IMG{p3-09-attributions-prod})

### 4.4 Identités de test (une par profil)

1. *Identités managées → Créer* : `id-ppe-p3-dev` et `id-ppe-p3-audit` dans `rg-ppe-p3-identites`.
2. *Groupe → Membres → Ajouter des membres* : `id-ppe-p3-dev` va dans **Développeurs**, `id-ppe-p3-audit` va dans **Auditeurs**. Mon compte est aussi membre des 2 groupes. Le portail l'a mis **propriétaire** des groupes, puisque c'est moi qui les ai créés.

![Membres du groupe Développeurs](IMG{p3-13-membres-developpeurs})
![Membres du groupe Auditeurs](IMG{p3-14-membres-auditeurs})

3. Pour pouvoir **utiliser** ces identités, je les ai attachées à la VM du projet 1 (*VM → Sécurité → Identité → Affecté par l'utilisateur*). La VM peut alors obtenir un jeton Entra ID **au nom de** chaque identité, sans mot de passe.

![Les 2 identités attachées à la VM](IMG{p3-15-vm-identites-attachees})

## 5. Matrice des rôles et des ressources

**Qui a quel rôle, où :**

| Profil (groupe) | `rg-ppe-p3-dev` | `rg-ppe-p3-prod` | `rg-ppe-p3-identites` | reste de l'abonnement |
|---|---|---|---|---|
| Administrateur (mon compte) | Propriétaire (hérité) | Propriétaire (hérité) | Propriétaire (hérité) | Propriétaire |
| Développeurs (`grp-ppe-p3-developpeurs`) | **Contributeur** | **Lecteur** | aucun accès | aucun accès |
| Auditeurs (`grp-ppe-p3-auditeurs`) | aucun accès | **Lecteur** | aucun accès | aucun accès |

**Ce que chaque rôle permet :**

| Rôle | Lire | Créer / modifier / supprimer | Donner des rôles |
|---|---|---|---|
| Lecteur | oui | non | non |
| Contributeur | oui | oui | **non** |
| Propriétaire | oui | oui | oui |

**Résultat attendu pour chaque profil :**

| Action | Développeur | Auditeur |
|---|---|---|
| Lire dev | autorisé | **refusé** |
| Créer dans dev | autorisé | **refusé** |
| Lire prod | autorisé | autorisé |
| Créer dans prod | **refusé** | **refusé** |
| Donner un rôle | **refusé** | **refusé** |
| Toucher une autre ressource (ex. `rg-ppe-p1-vm`) | **refusé** | **refusé** |

## 6. Vérification de la configuration (« Vérifier l'accès »)

*IAM → Vérifier l'accès* montre les rôles qu'un groupe a sur une ressource (directs ou hérités) :

| Groupe | Ressource | Résultat |
|---|---|---|
| Auditeurs | `rg-ppe-p3-dev` | **0 attribution** : aucun accès |
| Développeurs | `rg-ppe-p3-dev` | Contributeur |
| Développeurs | `rg-ppe-p3-prod` | Lecteur |

![Auditeurs sur dev : aucun rôle](IMG{p3-10-verif-auditeurs-dev-aucun})
![Développeurs sur dev : Contributeur](IMG{p3-11-verif-developpeurs-dev-contributeur})
![Développeurs sur prod : Lecteur](IMG{p3-12-verif-developpeurs-prod-lecteur})

Cette vérification confirme la configuration, mais ne prouve pas qu'Azure **bloque** vraiment une action. D'où les tests du §7.

## 7. Tests effectifs des permissions (autorisé / refusé)

**Méthode :** un script ([`tests-rbac.sh`](https://github.com/AlessandroDeSousaNunes/E3-azure-az104-PPE/blob/main/04-cloud-computing-azure-az104/rendu-de-sousa-nunes-alessandro/projet-3-identites-rbac-entra-id/tests-rbac.sh)) tourne sur la VM. Je l'ai lancé depuis le portail avec *VM → Opérations → Exécuter la commande*, sans SSH (voir §9). Pour une identité de test, le script :
1. demande un **jeton Entra ID** au service de métadonnées de la VM (`169.254.169.254`), au nom de l'identité choisie. Le jeton n'est **jamais affiché** : le script affiche seulement le nom de l'identité lu dans le jeton ;
2. envoie de vraies requêtes à l'API Azure Resource Manager (`management.azure.com`) : lire, créer un groupe de sécurité réseau (NSG, gratuit), donner un rôle ;
3. compare le code HTTP reçu au résultat attendu de la matrice (§5) : **2xx = autorisé**, **403 `AuthorizationFailed` = refusé**.

### 7.1 Profil Développeur (`id-ppe-p3-dev`) — 7 / 7 conformes

| # | Action | Code HTTP | Résultat | Attendu |
|---|---|---|---|---|
| 1 | Lire `rg-ppe-p3-dev` | 200 | autorisé | autorisé |
| 2 | Créer le NSG `nsg-test-dev` dans dev | 200 | autorisé | autorisé |
| 3 | Lister les ressources de dev | 200 (1 ressource) | autorisé | autorisé |
| 4 | Lister les ressources de prod | 200 | autorisé | autorisé |
| 5 | Créer un NSG dans prod | 403 `AuthorizationFailed` | **refusé** | refusé |
| 6 | Donner un rôle sur dev | 403 `AuthorizationFailed` | **refusé** | refusé |
| 7 | Lire `rg-ppe-p1-vm` (hors périmètre) | 403 `AuthorizationFailed` | **refusé** | refusé |

![Tests du profil Développeur](IMG{p3-16-test-identite-dev})

> Test 2 : la réponse est 200 et non 201 (« créé ») parce que le NSG existait déjà. Il avait été créé par un premier lancement du test le 9 décembre, dont je n'ai pas pu lire la sortie (onglet du portail figé, §9). 200 veut dire que la mise à jour est **acceptée** : l'action est bien autorisée.

Le test 6 est important : un Contributeur peut tout faire dans dev, **sauf donner des droits**. Un développeur ne peut donc pas s'ajouter lui-même des accès.

### 7.2 Profil Auditeur (`id-ppe-p3-audit`) — 7 / 7 conformes

| # | Action | Code HTTP | Résultat | Attendu |
|---|---|---|---|---|
| 1 | Lire `rg-ppe-p3-prod` | 200 | autorisé | autorisé |
| 2 | Lister les ressources de prod | 200 | autorisé | autorisé |
| 3 | Créer un NSG dans prod | 403 `AuthorizationFailed` | **refusé** | refusé |
| 4 | Lire `rg-ppe-p3-dev` | 403 `AuthorizationFailed` | **refusé** | refusé |
| 5 | Créer un NSG dans dev | 403 `AuthorizationFailed` | **refusé** | refusé |
| 6 | Donner un rôle sur prod | 403 `AuthorizationFailed` | **refusé** | refusé |
| 7 | Lire `rg-ppe-p1-vm` (hors périmètre) | 403 `AuthorizationFailed` | **refusé** | refusé |

![Tests du profil Auditeur](IMG{p3-17-test-identite-audit})

**Bilan : 14 tests sur 14 conformes.** Chaque profil peut faire ce dont il a besoin, et rien d'autre.

## 8. Coût

| Élément | Coût |
|---|---|
| Groupes Entra ID, attributions de rôles RBAC | gratuit |
| Identités managées | gratuit |
| NSG de test `nsg-test-dev` | gratuit |
| VM utilisée pour lancer les tests (VM du projet 1) | 0,009 CHF/h de calcul quand elle tourne |

Les tests eux-mêmes ont pris quelques minutes de VM. Ce qui a coûté, c'est que la VM du projet 1 **n'était jamais arrêtée** : son arrêt automatique n'avait pas été créé (voir §9). Elle a tourné environ 96 h, soit environ 0,87 CHF de calcul, payés par le crédit gratuit. Elle est maintenant arrêtée (désallouée), et l'arrêt automatique de 19:00 est actif.

## 9. Problèmes rencontrés et solutions

| Problème | Solution |
|---|---|
| « Créer un utilisateur » grisé dans l'annuaire de l'école | groupes créés normalement, identités managées comme comptes de test (§3) |
| Mon compte est Propriétaire : un test avec lui réussirait toujours | tests faits avec les identités de test de chaque profil |
| Mon IP publique (connexion mobile) changeait toutes les quelques minutes, ce qui bloquait le SSH vers la VM (règle NSG limitée à une IP) | tests lancés avec **« Exécuter la commande »** du portail, qui passe par l'agent de la VM et pas par le SSH |
| L'onglet du portail ne répondait plus pendant une exécution (captures impossibles) | ouverture d'un nouvel onglet, puis relance du test le 11.12 |
| La VM du projet 1 tournait encore le 9.12 alors qu'elle devait s'arrêter à 19:00 | arrêt automatique trouvé « Désactivé » : activé à 19:00, VM arrêtée, rapport du projet 1 corrigé |
| Le nom du groupe n'était pas pris au premier clic dans le formulaire | cliquer deux fois dans le champ avant de taper |

## 10. Bilan et améliorations

**Ce qui fonctionne :** un modèle d'accès par groupes avec des rôles intégrés, limités chacun à **un groupe de ressources**. Il est vérifié dans le portail et **prouvé par 14 vrais appels à l'API Azure**, tous conformes.

**Pour une vraie entreprise :**
- créer de **vrais comptes utilisateurs** dans un annuaire dont l'équipe IT est administratrice, avec **MFA obligatoire** (accès conditionnel) ;
- **PIM (Privileged Identity Management)** : rôles Contributeur et Propriétaire donnés **seulement quand on en a besoin**, pour une durée limitée, avec validation ;
- **revues d'accès** régulières des membres des groupes ;
- **groupes dynamiques** (par exemple selon le service RH), pour que les arrivées et les départs mettent les accès à jour tout seuls ;
- **verrou** (« lock ») sur la prod, en plus du RBAC, contre les suppressions par erreur.

## 11. Documentation technique (rejouer le projet)

1. *Groupes de ressources → Créer* : `rg-ppe-p3-dev`, `rg-ppe-p3-prod`, `rg-ppe-p3-identites`.
2. *Entra ID → Groupes → Nouveau groupe* : Sécurité, Affecté → `grp-ppe-p3-developpeurs`, `grp-ppe-p3-auditeurs`.
3. *rg-ppe-p3-dev → IAM → Ajouter une attribution de rôle* : Contributeur → `grp-ppe-p3-developpeurs`.
4. *rg-ppe-p3-prod → IAM → Ajouter une attribution de rôle* : Lecteur → les 2 groupes.
5. *Identités managées → Créer* `id-ppe-p3-dev` et `id-ppe-p3-audit`, puis les ajouter chacune à son groupe (*Groupe → Membres → Ajouter*).
6. *VM → Identité → Affecté par l'utilisateur → Ajouter* : les 2 identités.
7. *VM → Exécuter la commande → RunShellScript* : `bash tests-rbac.sh dev`, puis `bash tests-rbac.sh audit`. Le principe du script :
   ```bash
   # jeton au nom de l'identité choisie (sans mot de passe)
   curl -H Metadata:true "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://management.azure.com/&msi_res_id=<ID de l'identité>"
   # puis, par exemple, essayer de créer un NSG dans la prod
   curl -X PUT -H "Authorization: Bearer <jeton>" -H "Content-Type: application/json" -d '{"location":"swedencentral"}' \
     "https://management.azure.com/subscriptions/<abonnement>/resourceGroups/rg-ppe-p3-prod/providers/Microsoft.Network/networkSecurityGroups/nsg-test-prod?api-version=2023-09-01"
   ```
8. Fin du projet : supprimer `rg-ppe-p3-dev`, `rg-ppe-p3-prod`, `rg-ppe-p3-identites` et les 2 groupes Entra ID.
