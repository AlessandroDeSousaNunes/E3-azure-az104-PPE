#!/bin/bash
# Projet 4 - flux entre environnements dev et prod.
#   p4.sh serveur dev|prod      : demarre les services de test (prod : web 80 + admin 8080 ; dev : web 80)
#   p4.sh test <ip> <nom>       : teste les flux depuis cette VM vers <ip>
case "$1" in
serveur)
  mkdir -p /srv/web
  echo "vm-p4-$2 : application web (port 80)" > /srv/web/index.html
  systemctl stop web80 admin8080 2>/dev/null
  systemd-run --unit=web80 python3 -m http.server 80 --directory /srv/web >/dev/null 2>&1
  [ "$2" = prod ] && systemd-run --unit=admin8080 python3 -m http.server 8080 --directory /srv/web >/dev/null 2>&1
  sleep 2
  echo "Services en ecoute sur $(hostname) ($(hostname -I | awk '{print $1}')) :"
  ss -ltn | awk 'NR>1 {print "  " $4}' | grep -E ':(22|80|8080)$' | sort -u
  ;;
test)
  CIBLE="$2"; NOM="$3"
  echo "Heure du test : $(date '+%d.%m.%Y %H:%M:%S %Z')"
  echo "Depuis $(hostname) ($(hostname -I | awk '{print $1}'))  vers  $NOM ($CIBLE)"
  echo
  essai() { # libelle, commande
    if timeout 5 bash -c "$2" >/tmp/p4-sortie 2>&1; then r="AUTORISE"; else r="BLOQUE"; fi
    printf '%-30s -> %s\n' "$1" "$r"
  }
  essai "Web    TCP 80   (HTTP)"  "curl -sf --max-time 4 http://$CIBLE/ >/dev/null"
  [ "$r" = AUTORISE ] && echo "       reponse : $(curl -s --max-time 4 http://$CIBLE/)"
  essai "Admin  TCP 8080 (HTTP)"  "curl -sf --max-time 4 http://$CIBLE:8080/ >/dev/null"
  essai "SSH    TCP 22"           "echo > /dev/tcp/$CIBLE/22"
  essai "Ping   ICMP"             "ping -c 2 -W 2 $CIBLE"
  rm -f /tmp/p4-sortie
  ;;
esac
