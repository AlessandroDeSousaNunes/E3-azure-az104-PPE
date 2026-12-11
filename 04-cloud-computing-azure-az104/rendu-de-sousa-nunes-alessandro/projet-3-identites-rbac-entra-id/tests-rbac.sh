#!/bin/bash
# Tests RBAC du projet 3, executes sur la VM vm-p1-web.
# Chaque identite managee obtient un jeton Entra ID aupres de la VM (IMDS, sans mot de passe)
# puis essaie des actions sur l'API Azure Resource Manager. Le jeton n'est jamais affiche.
QUI_TEST="$1"                     # dev ou audit
SUB="<ID-abonnement>"   # remplacé dans la copie publiée
ARM=https://management.azure.com
RG=/subscriptions/$SUB/resourceGroups
RES="$RG/rg-ppe-p3-identites/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-ppe-p3-$QUI_TEST"
ENC=$(python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1],safe=""))' "$RES")
TOKEN=$(curl -s -H Metadata:true "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=$ARM/&msi_res_id=$ENC" \
        | python3 -c 'import sys,json;print(json.load(sys.stdin)["access_token"])')
CLAIMS=$(echo "$TOKEN" | python3 -c '
import sys,json,base64
p=sys.stdin.read().strip().split(".")[1]; p+="="*(-len(p)%4)
c=json.loads(base64.urlsafe_b64decode(p))
print(c.get("xms_mirid","?").split("/")[-1], c.get("oid",""))')
NOM=${CLAIMS% *}; OID=${CLAIMS#* }
if [ "$QUI_TEST" = dev ]; then GROUPE=grp-ppe-p3-developpeurs; else GROUPE=grp-ppe-p3-auditeurs; fi

echo "Heure du test : $(date '+%d.%m.%Y %H:%M:%S %Z')"
echo "Identite connectee (lue dans le jeton) : $NOM   (membre du groupe $GROUPE)"
echo

n=0; ok=0
essai() { # description, methode, chemin, attendu (200/201/403), corps json
  n=$((n+1))
  if [ -n "$5" ]; then
    code=$(curl -s -o /tmp/rep.json -w '%{http_code}' -X "$2" -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d "$5" "$ARM$3")
  else
    code=$(curl -s -o /tmp/rep.json -w '%{http_code}' -X "$2" -H "Authorization: Bearer $TOKEN" "$ARM$3")
  fi
  if [ "${code:0:1}" = 2 ]; then res=AUTORISE; else res=REFUSE; fi
  if [ "${4:0:1}" = 2 ]; then att=autorise; else att=refuse; fi
  if [ "${res,,}" = "$att" ]; then verdict=conforme; ok=$((ok+1)); else verdict="NON CONFORME"; fi
  printf '[%d] %-40s %-4s HTTP %s -> %-8s attendu %-8s %s\n' "$n" "$1" "$2" "$code" "$res" "$att" "$verdict"
  python3 -c '
import json
try: d=json.load(open("/tmp/rep.json"))
except Exception: d={}
e=d.get("error",{})
if e: print("    code Azure : "+e.get("code",""))
elif "value" in d: print("    %d ressource(s) visible(s)" % len(d["value"]))
'
}
NSG='{"location":"swedencentral"}'
ROLE='{"properties":{"roleDefinitionId":"/subscriptions/'$SUB'/providers/Microsoft.Authorization/roleDefinitions/acdd72a7-3385-48ef-bd42-f606fba81ae7","principalId":"'$OID'","principalType":"ServicePrincipal"}}'
GUID=$(python3 -c 'import uuid;print(uuid.uuid4())')

if [ "$QUI_TEST" = dev ]; then
  essai "Lire le groupe rg-ppe-p3-dev"            GET "$RG/rg-ppe-p3-dev?api-version=2021-04-01" 200
  essai "Creer un NSG dans rg-ppe-p3-dev"         PUT "$RG/rg-ppe-p3-dev/providers/Microsoft.Network/networkSecurityGroups/nsg-test-dev?api-version=2023-09-01" 201 "$NSG"
  essai "Lister les ressources de rg-ppe-p3-dev"  GET "$RG/rg-ppe-p3-dev/resources?api-version=2021-04-01" 200
  essai "Lister les ressources de rg-ppe-p3-prod" GET "$RG/rg-ppe-p3-prod/resources?api-version=2021-04-01" 200
  essai "Creer un NSG dans rg-ppe-p3-prod"        PUT "$RG/rg-ppe-p3-prod/providers/Microsoft.Network/networkSecurityGroups/nsg-test-prod?api-version=2023-09-01" 403 "$NSG"
  essai "Donner un role sur rg-ppe-p3-dev"        PUT "$RG/rg-ppe-p3-dev/providers/Microsoft.Authorization/roleAssignments/$GUID?api-version=2022-04-01" 403 "$ROLE"
  essai "Lire rg-ppe-p1-vm (hors perimetre)"      GET "$RG/rg-ppe-p1-vm?api-version=2021-04-01" 403
else
  essai "Lire le groupe rg-ppe-p3-prod"           GET "$RG/rg-ppe-p3-prod?api-version=2021-04-01" 200
  essai "Lister les ressources de rg-ppe-p3-prod" GET "$RG/rg-ppe-p3-prod/resources?api-version=2021-04-01" 200
  essai "Creer un NSG dans rg-ppe-p3-prod"        PUT "$RG/rg-ppe-p3-prod/providers/Microsoft.Network/networkSecurityGroups/nsg-test-prod?api-version=2023-09-01" 403 "$NSG"
  essai "Lire le groupe rg-ppe-p3-dev"            GET "$RG/rg-ppe-p3-dev?api-version=2021-04-01" 403
  essai "Creer un NSG dans rg-ppe-p3-dev"         PUT "$RG/rg-ppe-p3-dev/providers/Microsoft.Network/networkSecurityGroups/nsg-test-audit?api-version=2023-09-01" 403 "$NSG"
  essai "Donner un role sur rg-ppe-p3-prod"       PUT "$RG/rg-ppe-p3-prod/providers/Microsoft.Authorization/roleAssignments/$GUID?api-version=2022-04-01" 403 "$ROLE"
  essai "Lire rg-ppe-p1-vm (hors perimetre)"      GET "$RG/rg-ppe-p1-vm?api-version=2021-04-01" 403
fi
echo
echo "Bilan : $ok / $n resultats conformes au modele de roles"
rm -f /tmp/rep.json
