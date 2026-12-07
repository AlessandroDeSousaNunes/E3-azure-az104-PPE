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
