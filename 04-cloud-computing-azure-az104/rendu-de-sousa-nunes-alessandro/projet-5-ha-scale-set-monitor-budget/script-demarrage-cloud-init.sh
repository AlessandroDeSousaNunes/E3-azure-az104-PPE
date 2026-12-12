#!/bin/bash
mkdir -p /srv/web
echo "PPE AZ-104 projet 5 - page servie par $(hostname)" > /srv/web/index.html
systemd-run --unit=web80 python3 -m http.server 80 --directory /srv/web
