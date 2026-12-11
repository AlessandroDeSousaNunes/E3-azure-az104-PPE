# Projet 1 — Déploiement d'une machine virtuelle Azure

- **Cours :** Cloud Computing — Microsoft Azure (AZ-104) · E3
- **Étudiant :** De Sousa Nunes Alessandro · CFC 3
- **Jour :** lundi 7 décembre 2026 (PPE, jour 1)
- **Outil :** portail Azure (interface graphique), abonnement d'essai avec crédit gratuit

## 1. Contexte et objectif

Une petite entreprise veut tester un serveur applicatif dans le cloud avant de décider d'une migration plus large.
Mon objectif : déployer une machine virtuelle (VM) Linux dans Azure, la rendre accessible **à distance de manière sécurisée**, y installer un **service web**, puis documenter la **taille choisie** et son **coût**.

Consignes et où elles sont traitées :

| Consigne | Section |
|---|---|
| 1. Créer un groupe de ressources dédié | §3.1 |
| 2. Déployer une VM avec un réseau virtuel et un NSG | §3.2 à §3.4 |
| 3. Accès distant sécurisé (SSH restreint à une IP) | §3.6 |
| 4. Vérifier l'accessibilité et installer un service de base | §4 |
| 5. Documenter le dimensionnement et le coût | §5 |

## 2. Ce que j'ai déployé

![Schéma réseau du projet 1](schema-reseau.png)

| Ressource | Nom | Détail |
|---|---|---|
| Groupe de ressources | `rg-ppe-p1-vm` | créé en Switzerland North (voir problème n°1) |
| Machine virtuelle | `vm-p1-web` | Ubuntu Server 24.04 LTS, **Standard_B2ts_v2** (2 vCPU, 1 Gio), Sweden Central |
| Disque OS | (géré par Azure) | 30 Gio, **SSD Standard** (LRS) |
| Réseau virtuel | `vnet-swedencentral-1` | 172.16.0.0/16 |
| Sous-réseau | `snet-swedencentral-1` | 172.16.0.0/24 — IP privée de la VM : 172.16.0.4 |
| Carte réseau | `vm-p1-web813` | porte le NSG |
| Groupe de sécurité réseau | `vm-p1-web-nsg` | HTTP 80 ouvert, SSH 22 limité à mon IP |
| IP publique | `vm-p1-web-ip` | Standard, statique : 20.240.190.21 |

Choix de sécurité et d'économie faits dès la création :
- **connexion par clé SSH** (ed25519) et **pas de mot de passe** ;
- **arrêt automatique tous les soirs à 19:00** ;
- IP publique et carte réseau **supprimées avec la VM** (pas de ressources oubliées qui coûtent).

## 3. Réalisation pas à pas (portail Azure)

### 3.1 Groupe de ressources

*Accueil → Groupes de ressources → Créer* : nom `rg-ppe-p1-vm`. Le groupe de ressources sert de « dossier » : toutes les ressources du projet sont dedans, ce qui permet de les retrouver, de suivre leur coût et de tout supprimer d'un coup à la fin.

![Création du groupe de ressources](captures/p1-01-groupe-ressources.png)

### 3.2 Choix de la région et de la taille

En **Switzerland North**, aucune taille de VM n'était disponible pour mon abonnement d'essai (message `NotAvailableForSubscription`). J'ai donc choisi **Sweden Central**. Dans la liste des tailles, j'ai filtré sur la série B (« burstable » : peu chère, faite pour les charges qui n'utilisent pas tout le processeur en continu). La B1s n'était pas proposée ; la plus petite disponible était la **B2ats_v2** (2 vCPU, 1 Gio, 7,10 $US/mois).

![Liste des tailles : B2ats_v2 disponible en Sweden Central](captures/p1-02-taille-vm.png)

### 3.3 Informations de base et compte administrateur

- Image **Ubuntu Server 24.04 LTS**, architecture x64, type de sécurité « Lancement fiable ».
- Compte administrateur `azureuser` avec **ma clé publique SSH** (la clé privée reste sur mon PC).
- Ports entrants publics : **HTTP (80)** et **SSH (22)**. Azure avertit que le SSH est alors ouvert à tout Internet : je le limite juste après la création (§3.6).

![Informations de base de la VM](captures/p1-03-vm-informations-base.png)
![Compte administrateur par clé SSH et ports entrants](captures/p1-04-vm-compte-ports.png)

### 3.4 Disque, réseau et gestion

- **Disque OS : SSD Standard** au lieu du SSD Premium proposé par défaut (moins cher, suffisant pour un test).
- **Réseau** : nouveau réseau virtuel et sous-réseau, nouvelle IP publique, **NSG « Essentiel »** sur la carte réseau. J'ai coché « Supprimer l'adresse IP publique et la carte réseau lors de la suppression de la VM ».
- **Gestion** : **arrêt automatique à 19:00** (fuseau de Berne).

![Réseau : NSG, ports et suppression automatique](captures/p1-05-vm-reseau-nsg.png)
![Arrêt automatique à 19:00](captures/p1-06-vm-arret-auto.png)

> **Correction du 11 décembre :** ce réglage choisi dans l'assistant **n'a jamais été appliqué**. Le premier déploiement ayant échoué (§3.5), la planification d'arrêt n'a pas été créée. Je m'en suis rendu compte pendant le projet 3 : la VM tournait sans arrêt depuis le 7 décembre. Dans *VM → Opérations → Arrêt automatique*, l'état était « Désactivé ». Je l'ai activé à 19:00, puis j'ai vérifié après actualisation.

![Arrêt automatique trouvé désactivé](captures/p1-19-arret-auto-desactive.png)
![Arrêt automatique activé à 19:00](captures/p1-20-arret-auto-active-19h.png)

L'onglet *Vérifier et créer* affiche le prix horaire et précise que **les crédits de l'abonnement s'appliquent** (les données personnelles de cette page sont masquées).

![Validation et prix horaire](captures/p1-07-vm-verifier-prix.png)

### 3.5 Problème au déploiement, puis correction

Le premier déploiement a échoué : `AllocationFailed` — Azure n'avait **pas assez de capacité** pour la taille B2ats_v2 dans la région à ce moment-là. Le message proposait une taille alternative : **Standard_B2ts_v2**. Les autres ressources (réseau, NSG, IP, carte réseau) avaient bien été créées.

![Erreur d'allocation](captures/p1-08-erreur-allocation.png)

Solution : *VM → Taille → B2ts_v2 → Redimensionner*. La B2ts_v2 a les mêmes caractéristiques (2 vCPU, 1 Gio) pour 7,88 $US/mois au lieu de 7,10. Après le redimensionnement, la VM est passée « En cours d'exécution ».

![Redimensionnement en B2ts_v2](captures/p1-09-redimensionner-b2ts.png)
![Vue d'ensemble de la VM en fonctionnement](captures/p1-18-vm-vue-ensemble.png)

### 3.6 Accès distant sécurisé : SSH limité à mon IP

À la création, la règle SSH du NSG acceptait **toutes** les sources (triangle d'avertissement) :

![NSG avant : SSH ouvert à tous](captures/p1-10-nsg-avant.png)

*VM → Mise en réseau → Paramètres réseau → règle SSH* : source = **IP Addresses**, avec l'adresse IP publique de mon PC.

![Modification de la règle SSH](captures/p1-11-regle-ssh-ip.png)
![NSG après : SSH limité à mon IP](captures/p1-12-nsg-apres.png)

> Problème rencontré : l'adresse IP publique de mon PC **a changé** pendant le travail (connexion avec IP dynamique). Avec l'ancienne IP dans la règle, mon SSH était bloqué (`Connection timed out`). J'ai mis la règle à jour avec la nouvelle IP. C'est la limite d'une règle par IP : il faut la tenir à jour (voir améliorations §7).

## 4. Tests et validation

### 4.1 Connexion SSH et service web

Depuis mon PC, connexion SSH par clé, puis installation de **nginx** (`apt-get install nginx`) et d'une page d'accueil du projet. Le test montre : nom de la VM, version d'Ubuntu, service actif, réponse HTTP 200 sur la VM **et** depuis Internet.

![Test SSH et HTTP dans le terminal](captures/p1-13-terminal-ssh-web.png)
![Page web servie par la VM](captures/p1-14-page-web.png)

### 4.2 Filtrage du NSG prouvé avec Network Watcher

*Network Watcher → Vérification des flux IP* simule un paquet entrant TCP vers le port 22 de la VM et dit quelle règle s'applique :

| Source simulée | Résultat | Règle appliquée |
|---|---|---|
| 203.0.113.50 (une autre adresse) | **Accès refusé** | `DenyAllInBound` |
| IP publique de mon PC | **Accès autorisé** | `SSH` (`vm-p1-web-nsg`) |

![Flux IP : SSH refusé depuis une autre adresse](captures/p1-15-flux-ip-refuse.png)
![Flux IP : SSH autorisé depuis mon IP](captures/p1-16-flux-ip-autorise.png)

### 4.3 Récapitulatif des tests

| # | Test | Attendu | Obtenu |
|---|---|---|---|
| 1 | SSH depuis mon PC (IP autorisée), avec la clé | connexion | ✅ `vm-p1-web`, Ubuntu 24.04.5 LTS |
| 2 | SSH avec une IP non autorisée (après changement de mon IP) | bloqué | ✅ `Connection timed out` |
| 3 | Flux IP : SSH depuis 203.0.113.50 | refusé | ✅ refusé par `DenyAllInBound` |
| 4 | Flux IP : SSH depuis mon IP | autorisé | ✅ autorisé par la règle `SSH` |
| 5 | Service nginx sur la VM | `active` | ✅ `active`, HTTP 200 sur localhost |
| 6 | Site depuis Internet | HTTP 200 | ✅ 200, serveur `nginx/1.24.0 (Ubuntu)` |

### 4.4 Topologie relevée dans le portail

![Topologie réseau générée par Azure](captures/p1-17-topologie.png)

## 5. Dimensionnement et coût estimé

### 5.1 Pourquoi cette taille

Le besoin est un **serveur de test** qui sert une page web statique : peu de calcul, peu de mémoire.
- La série **B** (burstable) accumule des crédits CPU quand la VM est calme et les dépense lors des pics : idéale pour un serveur peu chargé et la moins chère.
- **1 Gio de RAM suffit** : mesuré sur la VM (`free -m`), **290 Mio utilisés sur 835 Mio au total** au démarrage.
- **Disque SSD Standard 30 Gio** : assez pour Ubuntu + nginx, moins cher que le Premium.
- Si l'application grossit, on peut **redimensionner** en quelques clics (fait au §3.5).

### 5.2 Prix (tarif public Azure, Sweden Central, paiement à l'utilisation)

Source : API publique des prix Azure (`prices.azure.com`), consultée le 7 décembre 2026.

| Élément | Prix unitaire | Par mois, VM allumée 24 h/24 (730 h) | Par mois, VM allumée 10 h × 22 jours (220 h) |
|---|---|---|---|
| VM Standard_B2ts_v2 (Linux) | 0,009 CHF/h (0,0108 USD/h) | 6,57 CHF | 1,98 CHF |
| IP publique Standard statique | 0,0042 CHF/h | 3,07 CHF | 3,07 CHF (facturée même VM arrêtée) |
| Disque SSD Standard E4 (32 Gio) | 2,01 CHF/mois | 2,01 CHF | 2,01 CHF |
| **Total estimé** | | **≈ 11,65 CHF/mois** | **≈ 7,06 CHF/mois** |

- Calcul : 0,009 × 730 = 6,57 ; 0,0042 × 730 = 3,07 ; total 6,57 + 3,07 + 2,01 = 11,65 CHF. Les opérations disque (0,0017 CHF par 10 000) sont négligeables ici.
- **L'arrêt automatique à 19:00** évite de payer la VM la nuit : une VM arrêtée (désallouée) ne paie plus que son disque et son IP. Comme il n'était pas actif (voir §3.4), la VM a tourné en continu du 7 au 11 décembre, environ 96 h × 0,009 = **0,87 CHF** de calcul, payés par le crédit gratuit.
- Pour ce projet, tout est **payé par le crédit gratuit** de l'abonnement d'essai : rien n'est facturé tant que l'abonnement n'est pas mis à niveau.

## 6. Problèmes rencontrés et solutions

| Problème | Cause | Solution |
|---|---|---|
| Aucune taille de VM disponible en Switzerland North | restrictions de l'abonnement d'essai dans cette région | VM en **Sweden Central** (le groupe de ressources, simple conteneur, est resté en Switzerland North) |
| Déploiement échoué `AllocationFailed` | plus de capacité B2ats_v2 à ce moment | redimensionnement en **B2ts_v2**, taille proposée par Azure |
| SSH bloqué après un moment | l'IP publique de mon PC a changé | règle SSH mise à jour avec la nouvelle IP |
| La VM ne s'arrêtait pas le soir (découvert le 11.12) | l'arrêt automatique coché dans l'assistant n'a pas été créé, car le 1er déploiement a échoué | arrêt automatique activé à 19:00 dans *Opérations → Arrêt automatique* ; leçon : **vérifier chaque réglage après un déploiement en échec** |
| Chrome n'ouvrait pas le site | Chrome force le HTTPS, la VM ne sert que du HTTP | test fait avec `Invoke-WebRequest` et un autre navigateur (HTTPS : voir améliorations) |

## 7. Bilan et améliorations

**Ce qui fonctionne :** une VM Linux joignable en SSH **uniquement depuis mon IP**, avec un serveur web joignable depuis Internet, un coût maîtrisé (petite taille, disque Standard, arrêt automatique) et des tests prouvés.

**Ce que je ferais pour une vraie entreprise :**
- passer le site en **HTTPS** (certificat, port 443) ;
- remplacer l'ouverture du port 22 par **Azure Bastion** ou un **VPN**, plus pratique avec une IP qui change ;
- mettre un **nom DNS** sur l'IP publique ;
- activer les **mises à jour automatiques** et la **sauvegarde** de la VM.

## 8. Documentation technique (rejouer le projet)

1. Portail Azure → *Groupes de ressources* → **Créer** `rg-ppe-p1-vm`.
2. *Machines virtuelles* → **Créer** : région où une taille B est disponible, Ubuntu 24.04 LTS, taille B2ts_v2, authentification **clé SSH** (clé générée sur le PC : `ssh-keygen -t ed25519`), ports 22 et 80, disque SSD Standard, case « supprimer IP et carte réseau avec la VM », arrêt automatique 19:00.
3. *VM → Paramètres réseau → règle SSH* : source = IP publique du PC.
4. Sur le PC : `ssh -i <clé privée> azureuser@<IP publique>` puis sur la VM :
   ```
   sudo apt-get update
   sudo apt-get install -y nginx
   systemctl is-active nginx
   ```
5. Vérifier : `Invoke-WebRequest http://<IP publique>` (PowerShell) doit répondre 200 ; *Network Watcher → Vérification des flux IP* pour prouver le filtrage.
6. Fin du projet : supprimer le groupe de ressources (toutes les ressources partent avec).
