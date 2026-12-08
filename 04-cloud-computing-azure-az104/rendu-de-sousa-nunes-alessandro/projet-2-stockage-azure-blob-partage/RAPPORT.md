# Projet 2 — Stockage Azure partagé pour une équipe

- **Cours :** Cloud Computing — Microsoft Azure (AZ-104) · E3
- **Étudiant :** De Sousa Nunes Alessandro · CFC 3
- **Jour :** mardi 8 décembre 2026 (PPE, jour 2)
- **Outil :** portail Azure (interface graphique) ; tests HTTP en PowerShell

## 1. Contexte et objectif

Une équipe répartie sur deux sites (Genève et Lausanne) a besoin d'un espace cloud **partagé et sécurisé** pour ses documents, avec des **niveaux d'accès différents** : les documents internes restent privés, et certains fichiers doivent pouvoir être donnés à un partenaire externe, **pour un temps limité**.

| Consigne | Section |
|---|---|
| 1. Créer un compte de stockage et organiser les conteneurs | §3.1 à §3.3 |
| 2. Téléverser des documents de test par dossier logique | §3.4 |
| 3. Générer une URL SAS temporaire pour un partage externe | §3.5 et §4 |
| 4. Configurer une règle de rétention / versionnage | §3.2, §3.6, §3.7 |
| 5. Documenter les niveaux d'accès de chaque conteneur | §5 |

## 2. Ce que j'ai mis en place

| Élément | Nom | Réglage |
|---|---|---|
| Groupe de ressources | `rg-ppe-p2-stockage` | Sweden Central (même région que le projet 1) |
| Compte de stockage | `stppep2az1041208` | StorageV2, Standard, **LRS**, niveau d'accès **chaud** |
| Conteneur | `documents-equipe` | privé — dossiers `geneve/`, `lausanne/`, `commun/` |
| Conteneur | `partage-externe` | privé — fichiers donnés à l'extérieur **uniquement par lien SAS** |
| Conteneur | `archives` | privé — passe automatiquement en stockage moins cher (cycle de vie) |

Sécurité du compte : **accès anonyme désactivé**, **HTTPS obligatoire**, **TLS 1.2 minimum**.
Protection des données : **versionnage des blobs**, **suppression réversible 7 jours** (fichiers et conteneurs), **2 règles de cycle de vie**.

## 3. Réalisation pas à pas (portail Azure)

### 3.1 Compte de stockage

*Comptes de stockage → Créer* : service principal « Stockage Blob », performance **Standard**, redondance **LRS** (3 copies dans un même centre de données : la moins chère, suffisante pour des documents de test).

![Groupe de ressources](captures/p2-01-groupe-ressources.png)
![Compte de stockage : informations de base](captures/p2-02-compte-informations-base.png)

### 3.2 Sécurité et protection des données dès la création

- Onglet **Sécurité** : transfert sécurisé (HTTPS) exigé, **accès anonyme interdit** sur tous les conteneurs, TLS 1.2 minimum, Defender désactivé (payant).
- Onglet **Protection des données** : suppression réversible **7 jours** pour les blobs et pour les conteneurs, **versionnage des blobs** activé.

![Sécurité du compte](captures/p2-03-compte-securite.png)
![Protection des données](captures/p2-04-protection-donnees.png)
![Récapitulatif avant création](captures/p2-05-compte-verifier.png)

### 3.3 Conteneurs

Trois conteneurs, tous **privés** : le portail indique que le niveau d'accès est forcément « Privé (aucun accès anonyme) » puisque l'accès anonyme est désactivé sur le compte.

![Création d'un conteneur privé](captures/p2-06-conteneur-prive.png)
![Les trois conteneurs privés](captures/p2-07-conteneurs-prives.png)

### 3.4 Téléversement des documents de test

J'ai préparé 7 petits documents de test (marqués « DOCUMENT DE TEST ») rangés par site.
Pour les envoyer en gardant les dossiers, j'ai créé dans le portail un **jeton SAS d'écriture** très limité, puis je l'ai utilisé avec l'API REST du stockage depuis PowerShell :

| Réglage du jeton SAS d'écriture | Valeur |
|---|---|
| Service | Blob uniquement |
| Type de ressource | Objet uniquement |
| Autorisations | **Écriture + Créer** seulement (ni lecture, ni liste, ni suppression) |
| Validité | 13:48 → **14:55** le 8 décembre (environ 1 heure) |
| Protocole | **HTTPS uniquement** |

![Paramètres du jeton SAS d'écriture](captures/p2-08-sas-ecriture-parametres.png)

Résultat : les 7 envois répondent **HTTP 201 Created**. Le portail montre l'arborescence :

![Dossiers du conteneur documents-equipe](captures/p2-09-dossiers-equipe.png)
![Contenu du dossier geneve](captures/p2-10-dossier-geneve.png)

| Conteneur | Fichiers |
|---|---|
| `documents-equipe` | `geneve/compte-rendu-reunion.txt`, `geneve/planning-equipe.csv`, `lausanne/notes-site.txt`, `lausanne/budget-exemple.csv`, `commun/procedure-depot.md` |
| `partage-externe` | `livrable-client.txt` |
| `archives` | `ancien-projet-2025.txt` |

### 3.5 Lien SAS de partage externe (lecture seule, temporaire)

Sur le fichier `partage-externe/livrable-client.txt` : *Générer une signature d'accès partagé* avec **Lecture** seulement, expiration **14:25** (environ 30 minutes), **HTTPS uniquement**. Le lien donné au partenaire ne fonctionne que pour ce fichier, en lecture, et jusqu'à l'heure d'expiration. La signature (`sig=`) est masquée sur les captures : c'est elle qui donne l'accès.

![Génération du lien SAS en lecture seule](captures/p2-17-sas-lecture.png)

### 3.6 Versionnage : récupérer une ancienne version

1. J'ai envoyé une **version 2** de `commun/procedure-depot.md` par-dessus la version 1.
2. Onglet **Versions** du fichier : Azure a gardé la version 1 (204 octets).
3. **Définir comme version actuelle** sur la version 1 : le contenu redevient « version 1 », et les deux anciennes versions restent disponibles.

![Liste des versions](captures/p2-11-versions.png)
![Versions après restauration](captures/p2-12-versions-apres-restauration.png)
![Contenu : la version 1 est restaurée](captures/p2-13-version1-restauree.png)

### 3.7 Suppression réversible : récupérer un fichier supprimé

1. Suppression de `lausanne/budget-exemple.csv` : le portail confirme qu'il passe en **suppression réversible**.
2. Filtre « objets blob actifs et supprimés » : le fichier est encore là (« Version précédente »).
3. Restauration : *Voir les versions → Définir comme version actuelle* → le fichier redevient « Version actuelle ».

![Confirmation de suppression réversible](captures/p2-14-suppression-reversible.png)
![Le fichier supprimé est toujours visible](captures/p2-15-blob-supprime-visible.png)
![Fichier récupéré](captures/p2-16-fichier-recupere.png)

### 3.8 Règles de cycle de vie (rétention)

*Gestion des données → Gestion du cycle de vie* :

| Règle | Portée | Action |
|---|---|---|
| `archives-vers-froid` | blobs dont le nom commence par `archives/` | **30 jours** sans modification → niveau **sporadique** (Cool) ; **365 jours** → niveau **froid** (Cold) |
| `anciennes-versions-90j` | tout le compte, versions précédentes | version créée il y a plus de **90 jours** → **supprimée** |

La première règle fait baisser le prix des documents qu'on ne consulte plus ; la seconde évite que les anciennes versions s'accumulent et coûtent de plus en plus. Azure indique qu'une règle peut prendre jusqu'à 24 heures pour s'appliquer, et elle agit après 30 jours : son effet ne peut donc pas être observé le jour même, mais la règle est active et visible en JSON.

![Conditions de la règle archives-vers-froid](captures/p2-20-cycle-de-vie-conditions.png)
![Filtre sur le préfixe archives/](captures/p2-21-cycle-de-vie-filtre.png)
![Règle active](captures/p2-22-regle-active.png)
![Politique complète en JSON](captures/p2-23-politique-cycle-de-vie.png)

Vue d'ensemble finale du compte (accès anonyme désactivé, suppression réversible 7 jours, versionnage, TLS 1.2) :

![Vue d'ensemble du compte de stockage](captures/p2-19-compte-vue-ensemble.png)

## 4. Tests du partage SAS

Les tests sont faits depuis mon PC avec PowerShell (`Invoke-WebRequest`). La signature n'est jamais affichée.

![Tests 1 à 4 du lien SAS](captures/p2-18-tests-sas.png)

| # | Test | Attendu | Obtenu |
|---|---|---|---|
| 1 | Lire le fichier **avec** le lien SAS de lecture | lecture OK | ✅ **HTTP 200**, contenu affiché |
| 2 | Lire le même fichier **sans jeton** | refusé | ✅ **HTTP 409** « Public access is not permitted on this storage account » |
| 3 | **Modifier** le fichier avec le lien de lecture seule | refusé | ✅ **HTTP 403** (autorisation insuffisante) |
| 4 | Lire avec le jeton d'**écriture seule** | refusé | ✅ **HTTP 403** |
| 5 | Lire avec le lien **après son expiration** (14:25) | refusé | ✅ **HTTP 403** à 14:25:23 (voir §4.1) |
| 6 | Envoyer les 7 documents avec le jeton d'écriture | créés | ✅ 7 × **HTTP 201** |
| 7 | Restaurer une ancienne version | version 1 restaurée | ✅ |
| 8 | Récupérer un fichier supprimé | fichier récupéré | ✅ |

### 4.1 Expiration du lien

Le lien SAS de lecture expirait à **14:25:00**. Le même lien, utilisé à **14:25:23**, est refusé : **HTTP 403** « Server failed to authenticate the request ». Le partenaire n'a donc plus accès au fichier, sans que j'aie besoin de faire quoi que ce soit.

![Test 5 : lien SAS expiré](captures/p2-24-test-expiration.png)

## 5. Niveaux d'accès par conteneur

| Conteneur | Contenu | Accès anonyme | Équipe interne | Partenaire externe | Protection |
|---|---|---|---|---|---|
| `documents-equipe` | documents de travail par site | ❌ interdit | ✅ portail Azure (compte de l'entreprise) | ❌ aucun | versionnage + corbeille 7 j |
| `partage-externe` | livrables à transmettre | ❌ interdit | ✅ portail Azure | ✅ **lien SAS** : lecture seule, un seul fichier, durée limitée, HTTPS | versionnage + corbeille 7 j |
| `archives` | anciens documents | ❌ interdit | ✅ portail Azure | ❌ aucun | cycle de vie : Cool à 30 j, Cold à 365 j |

Règles appliquées :
- **Moindre privilège** : chaque lien SAS ne donne que ce qui est nécessaire (lecture seule pour le partenaire, écriture seule pour l'envoi), sur la plus petite portée possible (un fichier) et pour une **durée courte**.
- Un lien SAS est comme une clé : celui qui l'a peut l'utiliser. Il ne doit être envoyé qu'au destinataire, et jamais publié.

## 6. Coût

Prix publics Azure (API `prices.azure.com`, Sweden Central, CHF, consultés le 8 décembre 2026) :

| Élément | Prix |
|---|---|
| Stockage niveau **chaud** (Hot LRS) | 0,0154 CHF par Go et par mois |
| Stockage niveau **sporadique** (Cool LRS) | 0,0084 CHF par Go et par mois |
| Écritures (Hot) | 0,0418 CHF pour 10 000 opérations |
| Lectures (Hot) | 0,0033 CHF pour 10 000 opérations |

- **Ce projet :** environ 1,5 Ko de données → coût pratiquement **nul** (couvert par le crédit gratuit).
- **Exemple pour une vraie équipe** (hypothèse) : 50 Go de documents actifs en chaud + 50 Go d'archives en sporadique + 20 000 écritures et 200 000 lectures par mois :
  50 × 0,0154 = 0,77 ; 50 × 0,0084 = 0,42 ; 2 × 0,0418 = 0,08 ; 20 × 0,0033 = 0,07 → **≈ 1,34 CHF par mois**.
- Le versionnage et la corbeille gardent d'anciennes copies, qui sont facturées comme des données : la règle `anciennes-versions-90j` limite ce coût.

## 7. Problèmes rencontrés et solutions

| Problème | Solution |
|---|---|
| En désactivant puis réactivant le service Blob dans le formulaire SAS, le portail recoche **toutes** les autorisations | vérifier les cases juste avant de générer le jeton, et ne garder que Écriture + Créer |
| « Annuler la suppression » ne remettait pas le fichier : avec le **versionnage**, un fichier supprimé devient une « version précédente » | restaurer en **définissant cette version comme version actuelle** |
| L'effet d'une règle de cycle de vie n'est pas visible tout de suite (jusqu'à 24 h, puis 30 jours) | règle vérifiée dans la vue liste et dans le JSON de la politique |

## 8. Bilan et améliorations

**Ce qui fonctionne :** un stockage organisé par conteneurs et par dossiers, entièrement privé, un partage externe sûr par lien SAS temporaire en lecture seule, et une protection contre les erreurs (versions + corbeille) avec une rétention automatique.

**Pour une vraie entreprise :**
- donner l'accès interne par **Microsoft Entra ID + rôles RBAC** (« Lecteur des données Blob ») au lieu de la clé du compte, puis **désactiver les clés** ;
- utiliser des SAS de **délégation d'utilisateur** (signés par Entra ID) ou une **stratégie d'accès stockée**, que l'on peut révoquer ;
- limiter l'accès réseau (pare-feu du compte, point de terminaison privé) ;
- surveiller les accès avec les journaux de diagnostic.

## 9. Documentation technique (rejouer le projet)

1. *Groupes de ressources → Créer* `rg-ppe-p2-stockage`.
2. *Comptes de stockage → Créer* : Blob, Standard, LRS ; onglet Sécurité : HTTPS exigé, accès anonyme décoché, TLS 1.2 ; onglet Protection des données : corbeille 7 j (blobs et conteneurs) + versionnage.
3. *Conteneurs → Ajouter* : `documents-equipe`, `partage-externe`, `archives` (privés).
4. Envoi des fichiers : *Signature d'accès partagé* du compte (Blob, Objet, Écriture + Créer, 1 h, HTTPS), puis en PowerShell :
   ```
   Invoke-WebRequest -Method Put -InFile fichier.txt -Headers @{'x-ms-blob-type'='BlockBlob'} `
     -Uri "https://<compte>.blob.core.windows.net/<conteneur>/<dossier>/<fichier>?<jeton SAS>"
   ```
5. Partage : sur le fichier, *Générer une signature d'accès partagé* → Lecture, expiration courte, HTTPS → donner l'URL au partenaire.
6. Cycle de vie : *Gestion du cycle de vie → Ajouter une règle* (voir §3.8).
7. Fin du projet : supprimer le groupe de ressources.
