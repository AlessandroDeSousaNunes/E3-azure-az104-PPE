---
title: Projet 5 — Architecture haute disponibilité avec supervision et budget (AZ-104)
tags: AZ-104, Azure, PPE
---

# Projet 5 — Architecture haute disponibilité avec supervision et budget

- **Cours :** Cloud Computing — Microsoft Azure (AZ-104) · E3
- **Étudiant :** De Sousa Nunes Alessandro · CFC 3
- **Jours :** vendredi 11 décembre 2026 (déploiement et tests), samedi 12 décembre 2026 (tableau de bord et rapport)
- **Outil :** portail Azure (interface graphique) ; tests depuis mon PC avec `curl` vers l'IP publique de l'équilibreur

## 1. Contexte et objectif

Une application de production doit être **toujours disponible**, **absorber les pics de charge**, être **supervisée** et rester **dans un budget**.

| Consigne | Section |
|---|---|
| 1. Concevoir l'architecture cible (scale set, load balancer, disponibilité) | §2 |
| 2. Déployer un groupe identique avec règle de mise à l'échelle automatique | §3.1, §3.2 |
| 3. Mettre un Load Balancer Azure devant le scale set | §3.3 |
| 4. Alertes Azure Monitor sur des métriques clés (CPU, disponibilité) + tableau de bord | §3.4, §3.5 |
| 5. Budget prévisionnel avec alertes de dépassement | §3.6, §5 |
| Architecture déployée **et testée** | §4 |

## 2. Architecture

![Schéma d'architecture du projet 5](IMG{schema-architecture-p5})

| Élément | Choix |
|---|---|
| Région | West Europe (voir §6, quota) |
| Groupe de ressources | `rg-ppe-p5-ha` |
| Groupe identique | `vmss-p5-web`, orchestration **flexible**, Ubuntu 24.04, `Standard_B2ts_v2` (2 vCPU, 1 Gio), disque SSD Standard |
| Application | petite page web sur le port 80 qui affiche **le nom de la VM** (script de démarrage cloud-init, §3.1) |
| Équilibreur de charge | `lb-p5-web`, SKU **Standard**, public, règle TCP 80 → 80, sonde d'intégrité TCP 80, pool `bepool` |
| Réseau | `vnet-westeurope` / `snet-westeurope-1` (172.17.0.0/24). **Les VM n'ont pas d'IP publique** : on passe uniquement par l'équilibreur |
| Sécurité | NSG des cartes réseau : seul HTTP 80 est autorisé depuis Internet (pas de SSH ouvert) |
| Mise à l'échelle | min 1 · défaut 2 · max 2 ; CPU > 70 % → +1 ; CPU < 25 % → −1 ; moyenne sur 5 min |
| Supervision | 2 règles d'alerte de métrique + tableau de bord `tdb-ppe-p5-ha` |
| Coûts | budget `budget-p5-ha`, 40 CHF par mois, seuils 50 / 80 / 100 % |

**Pourquoi c'est « haute disponibilité » :** il y a toujours au moins une VM, et normalement deux. L'équilibreur n'envoie le trafic qu'aux VM dont la sonde répond. Si une VM tombe, l'autre continue à servir le site (test §4.2). Si la charge monte, une VM est ajoutée automatiquement (test §4.3).

**Limite (honnête) :** avec l'abonnement d'essai, la taille B2ts_v2 n'existe qu'en **zone 2** de West Europe. J'ai donc choisi « zone : aucune ». Les VM sont dans le même centre de données : la solution résiste à la panne d'une VM, mais **pas à la panne d'une zone entière**. En production, il faudrait des VM réparties sur les zones 1, 2 et 3 (§7).

## 3. Réalisation (portail Azure)

### 3.1 Le groupe identique (scale set)

*Groupes de machines virtuelles identiques → Créer* : nom `vmss-p5-web`, West Europe, zone aucune, orchestration flexible, image Ubuntu 24.04, taille B2ts_v2, authentification par **clé SSH** (ma clé publique existante), disque **SSD Standard** (moins cher que Premium).

Dans *Paramètres avancés → Données personnalisées*, un script cloud-init (fichier [`script-demarrage-cloud-init.sh`](https://github.com/AlessandroDeSousaNunes/E3-azure-az104-PPE/blob/main/04-cloud-computing-azure-az104/rendu-de-sousa-nunes-alessandro/projet-5-ha-scale-set-monitor-budget/script-demarrage-cloud-init.sh)) crée la page et lance un petit serveur web au premier démarrage de chaque VM :

```bash
#!/bin/bash
mkdir -p /srv/web
echo "PPE AZ-104 projet 5 - page servie par $(hostname)" > /srv/web/index.html
systemd-run --unit=web80 python3 -m http.server 80 --directory /srv/web
```

Chaque nouvelle VM, y compris celles ajoutées par la mise à l'échelle, se configure donc **toute seule**, sans intervention.

![Paramètres avancés : script de démarrage](IMG{p5-05-script-demarrage})
![Résumé avant création](IMG{p5-01-resume-vmss})

### 3.2 Règle de mise à l'échelle automatique

Dans l'onglet *De base → Mode de mise à l'échelle : mise à l'échelle automatique*, j'ai modifié la condition par défaut : **minimum 1, maximum 2, par défaut 2** ; **scale-out** si le CPU moyen dépasse **70 %**, +1 instance ; **scale-in** s'il descend sous **25 %**, −1 instance ; durée d'observation **5 minutes**.

Le maximum est 2 parce que l'abonnement d'essai est limité à **4 vCPU par région** (2 VM × 2 vCPU).

![Réglage de la condition](IMG{p5-02-regle-autoscale-detail})
![Condition enregistrée : (1, 2, 2) et (70 %, 25 %)](IMG{p5-03-regle-autoscale-resume})

### 3.3 L'équilibreur de charge

Dans l'onglet *Mise en réseau* : IP publique **désactivée** sur les cartes réseau, port entrant HTTP 80 autorisé, puis *Options d'équilibrage de charge → Équilibreur de charge Azure → Créer un équilibreur de charge* : `lb-p5-web`, public, TCP, règle d'équilibrage 80 → 80, **sans** règle NAT entrante (je n'ai pas besoin de SSH sur les VM).

![Création de l'équilibreur depuis l'assistant](IMG{p5-04-equilibreur-charge})

Le déploiement a créé 6 ressources : groupe identique, paramètre d'autoscale, équilibreur, IP publique, NSG et réseau virtuel.

![Déploiement réussi](IMG{p5-06-deploiement-reussi})
![Équilibreur : pool de 2 VM, règle TCP/80, sonde TCP:80](IMG{p5-07-lb-vue-ensemble})
![Les 2 instances en exécution](IMG{p5-08-instances-2-execution})

### 3.4 Alertes Azure Monitor

Deux règles d'alerte de métrique, **sans e-mail** (choix fait au début du projet) :

| Règle | Ressource | Condition | Gravité | Rôle |
|---|---|---|---|---|
| `alerte-p5-cpu-eleve` | vmss-p5-web | CPU moyen **> 80 %** sur 5 min, vérifié chaque minute | 2 – Avertissement | prévenir d'une surcharge (un peu au-dessus du seuil d'autoscale de 70 %) |
| `alerte-p5-disponibilite-backend` | lb-p5-web | *Health Probe Status* moyen **< 90 %** sur 5 min | 1 – Erreur | prévenir qu'une VM du pool ne répond plus |

Les alertes apparaissent dans *Monitor → Alertes*. Pour recevoir un e-mail ou un SMS, il suffirait d'ajouter un destinataire au groupe d'actions (§3.6).

![Condition de l'alerte CPU](IMG{p5-10-alerte-cpu-condition})
![Résumé de l'alerte CPU (0,10 USD par mois)](IMG{p5-11-alerte-cpu-resume})
![Condition de l'alerte de disponibilité](IMG{p5-12-alerte-sonde-condition})
![Résumé de l'alerte de disponibilité](IMG{p5-13-alerte-sonde-resume})
![Les deux règles actives](IMG{p5-14-regles-alerte-actives})

### 3.5 Tableau de bord

Tableau de bord privé `tdb-ppe-p5-ha`, fait en épinglant des graphiques de *Métriques* :
- CPU moyen du groupe identique sur la dernière heure (état actuel) ;
- CPU moyen sur 48 h (on voit le pic du test de charge du 11 décembre) ;
- *Health Probe Status* de l'équilibreur sur 48 h.

![Tableau de bord tdb-ppe-p5-ha](IMG{p5-24-tableau-de-bord})

Sur 48 h, le portail fait des moyennes par tranches de 30 minutes : le pic de 100 % du test (§4.3) apparaît donc « écrasé » à environ 30 %. Le détail minute par minute est dans la capture p5-19.

### 3.6 Budget

*Groupe de ressources rg-ppe-p5-ha → Budgets → Ajouter* : `budget-p5-ha`, **mensuel**, **40 CHF**, avec trois seuils sur le coût réel :

| Seuil | Montant |
|---|---|
| 50 % | 20 CHF |
| 80 % | 32 CHF |
| 100 % | 40 CHF |

Le portail **exige un e-mail ou un groupe d'actions** pour chaque seuil. Pour respecter « pas d'e-mail », j'ai créé un groupe d'actions vide, `ag-p5-sans-notification` (aucune notification, aucune action, gratuit), et je l'ai attaché aux trois seuils. Les dépassements restent visibles dans *Cost Management*.

![Montant du budget](IMG{p5-16-budget-montant})
![Seuils 50 / 80 / 100 % avec le groupe d'actions sans notification](IMG{p5-17-budget-seuils})
![Budget créé](IMG{p5-18-budget-cree})

## 4. Tests

Les fichiers bruts sont dans [`preuves-tests/`](https://github.com/AlessandroDeSousaNunes/E3-azure-az104-PPE/tree/main/04-cloud-computing-azure-az104/rendu-de-sousa-nunes-alessandro/projet-5-ha-scale-set-monitor-budget/preuves-tests). Toutes les requêtes viennent de mon PC : `curl http://20.126.49.106/` (IP publique de l'équilibreur).

### 4.1 Répartition de charge

10 requêtes à la suite : **6 servies par `vmss-p5-w0MBU5B`, 4 par `vmss-p5-wVHJ4W7`**. Les deux VM reçoivent du trafic. ([test1-repartition.txt](https://github.com/AlessandroDeSousaNunes/E3-azure-az104-PPE/blob/main/04-cloud-computing-azure-az104/rendu-de-sousa-nunes-alessandro/projet-5-ha-scale-set-monitor-budget/preuves-tests/test1-repartition.txt))

```
15:25:32  PPE AZ-104 projet 5 - page servie par vmss-p5-w0MBU5B
15:25:32  PPE AZ-104 projet 5 - page servie par vmss-p5-wVHJ4W7
15:25:32  PPE AZ-104 projet 5 - page servie par vmss-p5-w0MBU5B
...
```

### 4.2 Panne d'une VM

Pendant qu'une requête partait toutes les 2 secondes, j'ai **arrêté (libéré)** l'instance `vmss-p5-web_8e84d379` (vmss-p5-wVHJ4W7) depuis *Instances → Arrêter*.

Résultat : **120 requêtes, 119 réponses**, toutes servies par l'autre VM. **Une seule requête perdue** (15:26:20), celle qui était en cours quand la VM s'est arrêtée. La sonde a retiré la VM du pool en quelques secondes. ([test2-panne-une-vm.txt](https://github.com/AlessandroDeSousaNunes/E3-azure-az104-PPE/blob/main/04-cloud-computing-azure-az104/rendu-de-sousa-nunes-alessandro/projet-5-ha-scale-set-monitor-budget/preuves-tests/test2-panne-une-vm.txt))

Ce que je n'avais pas prévu : 6 secondes plus tard (15:26:26), la **mise à l'échelle automatique** a fait un *scale-in* 2 → 1, car le CPU moyen était sous 25 %. Elle a choisi de **supprimer** l'instance que je venais d'arrêter. Le portail ne montrait donc plus qu'une seule VM.

![Une seule instance après le test](IMG{p5-09-autoscale-scale-in-2-vers-1})

### 4.3 Montée en charge (scale-out)

Sur la VM restante, *Exécuter la commande → RunShellScript* a lancé deux boucles qui occupent les 2 vCPU pendant 12 minutes (elles s'arrêtent seules) :

```bash
systemd-run --unit=charge1 timeout 720 sh -c 'while :; do :; done'
systemd-run --unit=charge2 timeout 720 sh -c 'while :; do :; done'
```

![CPU à 96 % juste après le lancement](IMG{p5-15-charge-cpu-run-command})

Pendant ce temps, une requête partait toutes les 5 secondes ([test3-autoscale.txt](https://github.com/AlessandroDeSousaNunes/E3-azure-az104-PPE/blob/main/04-cloud-computing-azure-az104/rendu-de-sousa-nunes-alessandro/projet-5-ha-scale-set-monitor-budget/preuves-tests/test3-autoscale.txt)) :

| Heure (11.12) | Événement |
|---|---|
| 15:35:10 | début de la charge CPU sur `vmss-p5-w0MBU5B` (seule VM) |
| ~15:36 | le CPU moyen atteint 100 % ([p5-19](IMG{p5-19-metrique-cpu-100})) |
| 15:39:31 → 15:40:27 | **11 requêtes sans réponse** : la seule VM est saturée |
| 15:41:55 | **scale-out 1 → 2** lancé par l'autoscale |
| 15:42 | l'alerte `alerte-p5-cpu-eleve` se déclenche |
| 15:43:28 | la nouvelle VM `vmss-p5-wBCZXFW` répond ; ensuite les réponses alternent entre les 2 VM |
| 15:45 | l'alerte `alerte-p5-disponibilite-backend` se déclenche (la nouvelle VM était dans le pool avant d'être prête, la sonde est descendue vers 37 %) |
| 15:47:10 | fin de la charge |
| 15:52:56 | **scale-in 2 → 1** terminé (CPU revenu sous 25 %) |

**Bilan : 129 requêtes, 118 réponses, 11 sans réponse.**

L'autoscale a fonctionné dans les deux sens. Mais **avec une seule VM, il y a eu environ une minute sans réponse** avant l'arrivée de la deuxième : il faut environ 7 minutes entre le début de la charge et une VM prête (5 min d'observation, puis le démarrage). C'est pourquoi en production on garde **au minimum 2 instances** (§7).

![Métrique CPU à 100 %](IMG{p5-19-metrique-cpu-100})
![Deux instances après le scale-out](IMG{p5-20-instances-apres-scale-out})
![Historique : scale-in 15:26, scale-out 15:41, scale-in terminé 15:52](IMG{p5-25-autoscale-historique-complet})
![Sonde d'intégrité de l'équilibreur (creux vers 15:42)](IMG{p5-23-metrique-sonde-lb})

### 4.4 Les alertes se déclenchent vraiment

Les deux règles se sont déclenchées pendant le test, puis sont repassées à « Résolu » toutes seules quand tout est redevenu normal :

![Historique des alertes : les deux déclenchées puis résolues](IMG{p5-27-historique-alertes-declenchees})

| Test | Attendu | Obtenu |
|---|---|---|
| Répartition de charge | les 2 VM répondent | **conforme** (6 / 4) |
| Panne d'une VM | le site reste disponible | **conforme** (119/120, 1 requête perdue pendant l'arrêt) |
| Pic de charge | une VM est ajoutée automatiquement | **conforme** (1 → 2 à 15:41:55) |
| Fin du pic | une VM est retirée | **conforme** (2 → 1 à 15:52:56) |
| Alerte CPU | déclenchée pendant la charge | **conforme** (15:42) |
| Alerte de disponibilité | déclenchée si la sonde baisse | **conforme** (15:45) |

## 5. Budget prévisionnel

Prix officiels (API des prix de détail Azure, en CHF, fichiers dans [`preuves-prix/`](https://github.com/AlessandroDeSousaNunes/E3-azure-az104-PPE/tree/main/04-cloud-computing-azure-az104/rendu-de-sousa-nunes-alessandro/projet-5-ha-scale-set-monitor-budget/preuves-prix)) :

| Élément | Prix |
|---|---|
| VM B2ts_v2 Linux, West Europe | 0,010 CHF/h |
| Disque SSD Standard E4 (32 Gio), par VM | 2,01 CHF/mois |
| Équilibreur Standard (jusqu'à 5 règles) | 0,0209 CHF/h |
| IP publique Standard statique | 0,0042 CHF/h |
| Données traitées par l'équilibreur | 0,0042 CHF/Go |
| Règle d'alerte de métrique | 0,10 USD/mois chacune (affiché par le portail) |
| Groupe d'actions sans notification, tableau de bord, budget | gratuit |

**Prévision pour un mois complet (730 h) :**

| Poste | 1 instance | 2 instances |
|---|---|---|
| VM | 0,010 × 730 = 7,30 | 14,60 |
| Disques | 2,01 | 4,01 |
| Équilibreur | 0,0209 × 730 = 15,26 | 15,26 |
| IP publique | 0,0042 × 730 = 3,07 | 3,07 |
| **Total (CHF)** | **27,63** | **36,93** |

Il faut ajouter 2 × 0,10 USD pour les alertes, et quelques centimes de données (quelques Go par mois pour un petit site).

**Choix du budget : 40 CHF par mois**, soit le maximum possible avec 2 instances, arrondi. Les seuils servent à :
- **50 % (20 CHF)** : on est à mi-chemin, rien d'anormal en milieu de mois ;
- **80 % (32 CHF)** : coût plus élevé que le cas à 1 instance, la charge reste haute longtemps ;
- **100 % (40 CHF)** : dépassement, il faut regarder pourquoi (instances en plus, trafic).

**À retenir :** l'**équilibreur Standard coûte plus cher qu'une VM** (15,26 contre 7,30 CHF par mois). Pour un petit site, c'est le prix de la haute disponibilité.

**Coût réel :** le 12 décembre vers 16 h, le budget indiquait **0,28 CHF dépensés (0,71 %)**. Le portail met à jour les coûts avec plusieurs heures de retard. D'après les prix, l'environnement allumé coûte environ **0,95 CHF par jour** (1 VM + équilibreur + IP + disque), payé par le crédit gratuit.

![Budget : 0,28 CHF dépensés](IMG{p5-26-budget-depenses})

## 6. Problèmes rencontrés et solutions

| Problème | Cause | Solution |
|---|---|---|
| Plus de place pour 2 VM : quota de **4 vCPU par région** | les VM des projets 1 et 4 occupaient déjà Sweden Central et West Europe (les vCPU sont comptés même VM arrêtée) | suppression de `vm-p4-prod` (projet 4 terminé, avec accord) ; P5 en West Europe |
| B2ts_v2 en West Europe : seulement en zone 2 | restriction de l'abonnement d'essai | « zone : aucune » (limite expliquée au §2) |
| Bouton *Créer* : « Échec du démarrage du déploiement » | l'assistant voulait créer « (Nouveau) rg-ppe-p5-ha », alors que ce groupe existait déjà depuis un premier essai ; la liste du portail n'était pas à jour | *Télécharger un modèle pour automation → Déployer* : mêmes réglages, avec le groupe existant |
| Dans ce formulaire, la clé SSH et les données personnalisées étaient vides | ce sont des paramètres protégés, que le modèle exporté ne contient pas | clé publique recollée ; script encodé en **base64** (le modèle le transmet tel quel) |
| Le modèle contenait des ressources « NAT Gateway » (payantes) | modèle générique de l'assistant | vérifié avant de déployer : listes vides, donc **aucune passerelle NAT créée** |
| Pendant le test de panne, l'instance arrêtée a été supprimée | l'autoscale a fait un scale-in (CPU < 25 %) au même moment | expliqué au §4.2 ; c'est le comportement normal avec un minimum de 1 |
| 1 minute sans réponse pendant le pic | une seule VM saturée, et il faut environ 7 min pour en ajouter une | en production : minimum 2 instances, seuil plus bas (§7) |
| Budget : « Ajouter » grisé, puis « Impossible de récupérer les informations de facturation » | chargement de *Cost Management* incomplet | ouvert depuis *Cost Management → Budgets*, portée choisie à nouveau |
| Budget : un e-mail est obligatoire pour chaque seuil | règle du portail | groupe d'actions vide `ag-p5-sans-notification` |
| Métriques et coûts en retard | délai normal d'Azure Monitor (quelques minutes) et de la facturation (quelques heures) | attente, puis vérification |

## 7. Bilan et améliorations

**Ce qui fonctionne :** le site est servi par un groupe identique derrière un équilibreur de charge, sans IP publique sur les VM. Il **survit à la panne d'une VM**, **ajoute et retire des VM tout seul** selon le CPU, est **supervisé** (2 alertes et un tableau de bord) et **suivi par un budget**. Les tests le prouvent : les alertes se sont vraiment déclenchées.

**Pour une vraie production :**
- **minimum 2 instances** (jamais 1) et un maximum plus élevé, pour ne jamais avoir de minute sans réponse ;
- VM réparties sur **3 zones de disponibilité** (taille disponible partout, ou autre abonnement) ;
- un vrai serveur web (nginx) et une **sonde HTTP** sur une page `/sante`, au lieu d'une sonde TCP ;
- **Application Gateway avec WAF** devant, pour le HTTPS et la protection web ;
- groupe d'actions avec un **e-mail ou une notification Teams** pour l'équipe d'astreinte ;
- **Log Analytics** et **VM Insights** pour garder l'historique et voir la mémoire et le disque ;
- **instances réservées** ou plan d'économies si l'application tourne toute l'année.

## 8. Documentation technique (rejouer le projet)

1. *Groupes de machines virtuelles identiques → Créer* : `vmss-p5-web`, groupe `rg-ppe-p5-ha`, West Europe, zone aucune, flexible, Ubuntu 24.04, B2ts_v2, clé SSH, SSD Standard.
2. *Mise à l'échelle automatique* : condition (1, 2, 2), CPU > 70 % → +1, CPU < 25 % → −1, 5 minutes.
3. *Mise en réseau* : carte réseau sans IP publique, port HTTP 80 ; équilibreur Azure → créer `lb-p5-web` (public, TCP, 80 → 80, pas de NAT).
4. *Paramètres avancés → Données personnalisées* : [`script-demarrage-cloud-init.sh`](https://github.com/AlessandroDeSousaNunes/E3-azure-az104-PPE/blob/main/04-cloud-computing-azure-az104/rendu-de-sousa-nunes-alessandro/projet-5-ha-scale-set-monitor-budget/script-demarrage-cloud-init.sh).
5. Si le groupe de ressources existe déjà : *Télécharger un modèle pour automation → Déployer*, choisir le groupe existant, recoller la clé publique et le script en base64.
6. *Monitor → Alertes → Créer une règle* : CPU > 80 % (vmss-p5-web) et Health Probe Status < 90 % (lb-p5-web), actions : aucune.
7. *Métriques → Enregistrer dans le tableau de bord → Épingler* (nouveau tableau `tdb-ppe-p5-ha`).
8. *Cost Management → Budgets → Ajouter* : 40 CHF par mois, seuils 50 / 80 / 100 %, groupe d'actions `ag-p5-sans-notification`.
9. Tests depuis un PC : `curl http://<IP de l'équilibreur>/` en boucle ; arrêter une instance ; charge CPU avec *Exécuter la commande*.
10. Fin du projet : supprimer le groupe de ressources `rg-ppe-p5-ha` (le budget et les alertes partent avec lui) et le tableau de bord.
