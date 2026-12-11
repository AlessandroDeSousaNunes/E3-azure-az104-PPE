---
title: Projet 4 — Réseaux virtuels segmentés avec appairage et NSG (AZ-104)
tags: AZ-104, Azure, PPE
---

# Projet 4 — Réseaux virtuels segmentés avec appairage et NSG

- **Cours :** Cloud Computing — Microsoft Azure (AZ-104) · E3
- **Étudiant :** De Sousa Nunes Alessandro · CFC 3
- **Jour :** vendredi 11 décembre 2026 (PPE)
- **Outil :** portail Azure (interface graphique) ; tests lancés sur les VM avec « Exécuter la commande »

## 1. Contexte et objectif

L'entreprise sépare son environnement de **développement** et son environnement de **production**. Ils doivent pouvoir communiquer, mais **uniquement pour le strict nécessaire**.

| Consigne | Section |
|---|---|
| 1. Créer deux VNet (dev et prod) | §3.1 |
| 2. Déployer une ressource de test dans chaque VNet | §3.2 |
| 3. Configurer un appairage entre les deux | §3.3 |
| 4. Règles NSG limitant les flux au strict nécessaire | §3.4 et §4 |
| 5. Tester et documenter les flux autorisés et bloqués | §5 |

## 2. Architecture

![Schéma réseau du projet 4](IMG{schema-reseau})

| Élément | dev | prod |
|---|---|---|
| Région | Sweden Central | West Europe (voir §7) |
| Réseau virtuel | `vnet-p4-dev` 10.10.0.0/16 | `vnet-p4-prod` 10.20.0.0/16 |
| Sous-réseau | `snet-dev` 10.10.1.0/24 (privé) | `snet-prod` 10.20.1.0/24 (privé) |
| Ressource de test | `vm-p4-dev` 10.10.1.4 | `vm-p4-prod` 10.20.1.4 |
| NSG (sur le sous-réseau) | `nsg-p4-dev` | `nsg-p4-prod` |

Choix :
- **Plages d'adresses qui ne se chevauchent pas** (10.10/16 et 10.20/16) : c'est obligatoire pour un appairage.
- **Aucune IP publique** et aucun port ouvert depuis Internet. Les sous-réseaux sont « privés » : pas d'accès sortant à Internet par défaut.
- **NSG posés sur les sous-réseaux** et pas sur chaque carte réseau : toute VM ajoutée plus tard dans le sous-réseau est protégée de la même façon.
- Tout est dans le groupe de ressources `rg-ppe-p4-reseaux`.

## 3. Réalisation (portail Azure)

### 3.1 Les deux réseaux virtuels

*Réseaux virtuels → Créer* : onglet *Espace d'adressage*, adresse de départ 10.10.0.0/16, puis le sous-réseau par défaut est modifié (nom `snet-dev`, début 10.10.1.0, /24). Même chose pour la prod (10.20.0.0/16, `snet-prod` 10.20.1.0/24).

![Validation de vnet-p4-dev](IMG{p4-01-vnet-dev-verifier})
![Validation de vnet-p4-prod (West Europe)](IMG{p4-02-vnet-prod-verifier})

### 3.2 Une VM de test dans chaque réseau

*Machines virtuelles → Créer* : Ubuntu Server 24.04, taille **B2ts_v2** (2 vCPU, 1 Gio), clé publique SSH existante, **ports entrants publics : aucun**, **IP publique : aucune**, NSG de carte réseau : aucun (le filtrage se fait au niveau du sous-réseau), disque SSD Standard. **Arrêt automatique à 19:00**, sans e-mail de notification.

![Résumé de vm-p4-dev](IMG{p4-03-vm-dev-verifier-base})
![Arrêt automatique et options de gestion](IMG{p4-04-vm-dev-verifier-gestion})

Sur chaque VM, un petit service web de test est lancé avec `python3 -m http.server` (déjà présent sur Ubuntu, pas besoin d'Internet) :
- prod : **application web sur le port 80** et **interface d'administration sur le port 8080** ; SSH écoute sur le port 22 ;
- dev : service web sur le port 80.

### 3.3 Appairage (VNet peering)

*vnet-p4-dev → Paramètres → Peerings → Ajouter* : réseau distant `vnet-p4-prod`. Le portail crée **les deux liens d'un coup** : `peer-dev-vers-prod` et `peer-prod-vers-dev`. Réglages :

| Option | Valeur | Pourquoi |
|---|---|---|
| Autoriser l'accès au réseau distant | **oui** (dans les deux sens) | les VM doivent pouvoir se joindre |
| Autoriser le trafic transféré | non | aucun routeur ou pare-feu ne relaie du trafic ici |
| Passerelle / serveur de routes distant | non | pas de VPN ni d'ExpressRoute |

![Paramètres de l'appairage](IMG{p4-07-peering-parametres})
![Appairage « Connected », synchronisation complète](IMG{p4-08-peering-connected})

Comme les deux réseaux sont dans **deux régions différentes**, c'est un **appairage global**. Il fonctionne de la même façon, mais le trafic qui traverse est facturé (§6).

### 3.4 Groupes de sécurité réseau (NSG)

Point important : par défaut, un NSG contient la règle `AllowVnetInBound` (priorité 65000). Elle autorise **tout** le trafic venant du réseau virtuel **et des réseaux appairés**. Sans règle supplémentaire, l'appairage ouvrirait donc tout entre dev et prod (§5.1). Il faut ajouter des règles de **priorité plus forte** (nombre plus petit).

**`nsg-p4-prod`** (West Europe, associé à `snet-prod`) — règles entrantes ajoutées :

| Priorité | Nom | Source | Port | Protocole | Action |
|---|---|---|---|---|---|
| 100 | `Autoriser-HTTP-depuis-dev` | 10.10.1.0/24 (snet-dev) | 80 | TCP | **Autoriser** |
| 4000 | `Bloquer-tout-depuis-dev` | 10.10.0.0/16 (tout vnet-p4-dev) | tous | tous | **Refuser** |

![Règles entrantes de nsg-p4-prod](IMG{p4-10-nsg-prod-regles})

**`nsg-p4-dev`** (Sweden Central, associé à `snet-dev`) — règle entrante ajoutée :

| Priorité | Nom | Source | Port | Protocole | Action |
|---|---|---|---|---|---|
| 4000 | `Bloquer-tout-depuis-prod` | 10.20.0.0/16 (tout vnet-p4-prod) | tous | tous | **Refuser** |

![Règles entrantes de nsg-p4-dev](IMG{p4-11-nsg-dev-regles})

Les règles par défaut restent en dessous : `AllowAzureLoadBalancerInBound` (sondes Azure) et `DenyAllInBound` (tout le reste, dont Internet).

Les NSG sont **à états** : la réponse d'un flux autorisé (HTTP dev → prod) revient toujours, même si `nsg-p4-dev` refuse ce qui vient de la prod. La règle 4000 de dev bloque seulement les connexions **ouvertes** par la prod.

![Les ressources du projet et leurs régions](IMG{p4-13-groupe-ressources})

## 4. Matrice des flux (le « strict nécessaire »)

| Depuis → vers | Web TCP 80 | Admin TCP 8080 | SSH TCP 22 | Ping ICMP |
|---|---|---|---|---|
| dev → prod | **autorisé** (règle 100) | bloqué (règle 4000) | bloqué (règle 4000) | bloqué (règle 4000) |
| prod → dev | bloqué (règle 4000 de dev) | bloqué | bloqué | bloqué |
| Internet → dev / prod | bloqué (pas d'IP publique + `DenyAllInBound`) | bloqué | bloqué | bloqué |

Besoin métier retenu : les développeurs testent leur code contre l'**application web de la prod** (port 80), mais n'ont **ni l'administration (8080), ni SSH** sur la prod. La production n'a **aucune raison d'ouvrir des connexions vers dev**.

## 5. Tests des flux

**Méthode :** le script [`p4.sh`](https://github.com/AlessandroDeSousaNunes/E3-azure-az104-PPE/blob/main/04-cloud-computing-azure-az104/rendu-de-sousa-nunes-alessandro/projet-4-vnet-peering-nsg/p4.sh) est lancé sur la VM de départ avec *VM → Opérations → Exécuter la commande* (aucune IP publique, donc pas de SSH depuis mon PC). Pour chaque flux, il essaie la connexion pendant 4 à 5 secondes au plus. Résultat : **AUTORISE** si la connexion réussit, **BLOQUE** sinon :
- `curl` pour HTTP (ports 80 et 8080) : la page renvoyée est affichée ;
- ouverture d'une connexion TCP sur le port 22 (SSH) ;
- `ping` (ICMP).

### 5.1 Avant les NSG : appairage seul

![Test avant NSG : tout passe de dev vers prod](IMG{p4-09-test-avant-nsg-dev-vers-prod})

**Tout passe**, même SSH et le port d'administration. L'appairage seul ne filtre rien.

### 5.2 Après les NSG : dev → prod

![Test après NSG : seul HTTP 80 passe](IMG{p4-12-test-apres-nsg-dev-vers-prod})

### 5.3 Après les NSG : prod → dev

![Test après NSG : tout est bloqué de prod vers dev](IMG{p4-14-test-apres-nsg-prod-vers-dev})

### 5.4 Bilan

| Flux | Avant NSG | Après NSG | Attendu | Conforme |
|---|---|---|---|---|
| dev → prod HTTP 80 | autorisé | **autorisé** | autorisé | oui |
| dev → prod admin 8080 | autorisé | **bloqué** | bloqué | oui |
| dev → prod SSH 22 | autorisé | **bloqué** | bloqué | oui |
| dev → prod ping | autorisé | **bloqué** | bloqué | oui |
| prod → dev HTTP 80 | — | **bloqué** | bloqué | oui |
| prod → dev 8080 | — | **bloqué** | bloqué | oui |
| prod → dev SSH 22 | — | **bloqué** | bloqué | oui |
| prod → dev ping | — | **bloqué** | bloqué | oui |

**8 flux sur 8 conformes au modèle** après la pose des NSG.

## 6. Coût

Prix officiels (API des prix de détail Azure, en CHF, fichiers dans [`preuves-prix/`](https://github.com/AlessandroDeSousaNunes/E3-azure-az104-PPE/tree/main/04-cloud-computing-azure-az104/rendu-de-sousa-nunes-alessandro/projet-4-vnet-peering-nsg/preuves-prix)) :

| Élément | Prix |
|---|---|
| VM B2ts_v2 Linux, Sweden Central | 0,009 CHF/h |
| VM B2ts_v2 Linux, West Europe | 0,010 CHF/h |
| Disque SSD Standard E4 (30 Gio), par VM | 2,01 CHF/mois (prix du projet 1) |
| Appairage global : données sortantes / entrantes | 0,0292 CHF par Go dans chaque sens |
| Réseaux virtuels, sous-réseaux, NSG | gratuit |

- **Ce projet :** les VM ont tourné environ une heure pour les tests, puis je les ai arrêtées (désallouées). Le trafic de test se compte en kilo-octets. Le coût est donc de quelques centimes, payés par le crédit gratuit.
- **Si l'environnement restait allumé un mois entier** : 2 VM 24 h/24 : (0,009 + 0,010) × 730 = 13,87 CHF ; disques : 2 × 2,01 = 4,02 CHF ; 10 Go échangés entre dev et prod : 10 × (0,0292 + 0,0292) = 0,58 CHF. **Total ≈ 18,47 CHF par mois.**
- Avec l'arrêt automatique (environ 10 h par jour ouvré, 220 h par mois) : 0,019 × 220 = 4,18 CHF de calcul, soit **≈ 8,78 CHF par mois** en tout.
- Un appairage **dans la même région** coûterait moins cher (0,0084 CHF/Go au lieu de 0,0292).

## 7. Problèmes rencontrés et solutions

| Problème | Cause | Solution |
|---|---|---|
| La 2e VM ne passait pas la validation : `QuotaExceeded` | l'abonnement d'essai est limité à **4 vCPU par région**. vm-p1-web (2 vCPU, comptés même quand elle est arrêtée) et vm-p4-dev en prenaient déjà 4 en Sweden Central | prod dans une **autre région**. Je n'ai pas supprimé la VM du projet 1 (choix de garder ce qui est rendu) |
| B2ts_v2 non disponible en Norway East | restriction de l'abonnement d'essai | l'outil « Rechercher des options déployables » du portail a proposé **West Europe** |
| Un premier `vnet-p4-prod`, vide, avait été créé en Sweden Central | prévu avant le problème de quota | supprimé (avec accord), puis recréé en West Europe |
| Pas d'IP publique, donc pas de SSH depuis mon PC | choix de sécurité | tests lancés avec « Exécuter la commande », qui passe par l'agent de la VM |
| Le panneau « Associer un sous-réseau » proposait par défaut le réseau du projet 1 | premier réseau de la liste | choix vérifié avant de valider (`vnet-p4-dev` / `snet-dev`) |
| Une fois, la commande n'a pas été prise (le panneau ne s'était pas chargé) | page du portail pas encore prête | page rechargée, puis vérification avant de cliquer sur Exécuter |

![Erreur de quota (lien vers l'abonnement masqué)](IMG{p4-05-quota-vcpu-depasse})
![Le portail propose West Europe pour la taille B2ts_v2](IMG{p4-06-options-deployables-westeurope})

## 8. Bilan et améliorations

**Ce qui fonctionne :** deux environnements isolés, appairés, sans aucune exposition à Internet. Entre eux, **un seul flux est autorisé** (HTTP de dev vers prod), et c'est prouvé par des tests faits **avant et après** les NSG.

**Pour une vraie entreprise :**
- **groupes de sécurité d'application (ASG)** : écrire « web-prod » au lieu d'adresses IP dans les règles ;
- architecture **hub and spoke** avec **Azure Firewall** au centre, pour filtrer et journaliser tous les flux entre environnements ;
- **journaux de flux** (VNet flow logs) et **Network Watcher**, pour voir qui essaie de passer ;
- **Azure Bastion** pour l'administration, au lieu d'ouvrir SSH ;
- garder les deux environnements **dans la même région** quand le quota le permet (appairage moins cher, latence plus faible).

## 9. Documentation technique (rejouer le projet)

1. *Réseaux virtuels → Créer* `vnet-p4-dev` (Sweden Central, 10.10.0.0/16, sous-réseau `snet-dev` 10.10.1.0/24), puis `vnet-p4-prod` (West Europe, 10.20.0.0/16, `snet-prod` 10.20.1.0/24).
2. *Machines virtuelles → Créer* `vm-p4-dev` et `vm-p4-prod` : Ubuntu 24.04, B2ts_v2, clé SSH, aucun port public, aucune IP publique, NSG de carte : aucun, arrêt automatique 19:00.
3. *vnet-p4-dev → Peerings → Ajouter* : distant `vnet-p4-prod`, accès autorisé dans les deux sens, rien d'autre.
4. *Groupes de sécurité réseau → Créer* `nsg-p4-prod` (West Europe) et `nsg-p4-dev` (Sweden Central), règles du §3.4, puis *NSG → Sous-réseaux → Associer*.
5. *VM → Exécuter la commande → RunShellScript* :
   ```bash
   bash p4.sh serveur prod                  # sur vm-p4-prod : web :80, admin :8080
   bash p4.sh serveur dev                   # sur vm-p4-dev : web :80
   bash p4.sh test 10.20.1.4 vm-p4-prod     # sur vm-p4-dev
   bash p4.sh test 10.10.1.4 vm-p4-dev      # sur vm-p4-prod
   ```
6. Fin du projet : supprimer le groupe de ressources `rg-ppe-p4-reseaux`.
