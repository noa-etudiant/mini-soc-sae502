#!/bin/sh
# Simule une attaque sur CT-target. Lancé toutes les minutes par cron.
# Alpine n'a pas bash, d'où /bin/sh.

CIBLE=192.168.70.30

echo "$(date) : début de l'attaque" >> /var/log/attack.log

# 1. On cherche des pages sensibles qui n'existent pas -> erreurs 404
for page in admin wp-login.php .env phpmyadmin config.php backup.zip .git/config login.php; do
    curl -s -o /dev/null "http://$CIBLE/$page"
done

# 2. On appelle le script cassé -> erreur 500
curl -s -o /dev/null "http://$CIBLE/cgi-bin/erreur.cgi"

# 3. Scan Nmap des ports 22 et 80.
# Le script http-title fait une requête sur Apache avec le User-Agent
# "Nmap Scripting Engine", qui se retrouve dans les logs.
# La sortie va dans attack.log pour pouvoir vérifier que le scan a bien marché.
nmap -sV -p 22,80 --script http-title "$CIBLE" >> /var/log/attack.log 2>&1

echo "$(date) : fin de l'attaque" >> /var/log/attack.log
