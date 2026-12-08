Tests et problèmes rencontrés
=============================

Méthode
-------

Chaque étape a été développée sur la branche ``dev``, testée sur la VM, puis fusionnée dans
``main``. Pour chaque rôle, deux vérifications :

* un premier lancement du playbook avec ``failed=0`` ;
* un deuxième lancement avec ``changed=0`` (idempotence : rien n'est refait si tout est déjà en place).

Vérifications à la main
-----------------------

============================== ======================================================== ==========================
Ce qu'on vérifie               Commande                                                 Résultat attendu
============================== ======================================================== ==========================
Ansible joint les 3 machines   ``ansible all -m ping --ask-vault-pass``                 3 fois ``pong``
Sécurité d'Elasticsearch       ``curl -k https://192.168.70.20:9200``                   erreur 401
Apache répond                  ``curl http://192.168.70.30``                            la page CT-target
Filebeat joint Elasticsearch   ``filebeat test output`` (dans CT-target)                ``talk to server... OK``
Les logs arrivent              ``curl -k -u elastic .../filebeat-*/_count``             count supérieur à 0
Le cron attaque                ``tail /var/log/attack.log`` (dans CT-attacker)          une attaque par minute
============================== ======================================================== ==========================

Test depuis une VM vierge
-------------------------

La VM a été remise à zéro (conteneurs, images, volumes, réseau, fichiers de ``vm_prep``),
puis le dépôt a été cloné depuis ``main`` :

* ``bootstrap.sh`` puis le playbook : ``failed=0`` sur les 4 hôtes, environ 10 minutes ;
* le Data View, le dashboard et les 2 règles sont créés par l'API ;
* les alertes des deux règles apparaissent quelques minutes après.

Attention : ``docker system prune --volumes`` ne supprime pas les volumes nommés.
Pour repartir vraiment de zéro, il faut aussi ``docker volume rm es-config es-data``.

Problèmes rencontrés
--------------------

**Module docker d'Ansible et Debian 13.**
CT-manager était d'abord en Debian 12. Son module docker était trop vieux pour la librairie
python ``requests`` de la VM Debian 13 (erreur ``Not supported URL scheme http+docker``).
Solution : passer CT-manager en Debian 13.

**CT-manager arrêté après un reboot.**
Le conteneur ne redémarrait pas avec la VM. Solution : ``--restart unless-stopped``.

**Pas de systemd dans les conteneurs.**
Le paquet Filebeat ne fournit qu'un service systemd. Filebeat et crond sont donc lancés
en arrière-plan par Ansible, après avoir vérifié avec ``pgrep`` qu'ils ne tournent pas déjà.

**Nmap ne laissait aucune trace.**
Le filtre Nmap ne trouvait rien dans Kibana. En lançant le scan à la main : ``could not locate
nse_main.lua``. Sur Alpine, les scripts NSE sont dans les paquets ``nmap-nselibs`` et
``nmap-scripts``. Depuis, la sortie de Nmap est gardée dans ``attack.log``.

**ansible-vault view.**
La commande cherchait ``less``, absent de CT-manager. Solution : ``PAGER=cat``.

Améliorations possibles
-----------------------

* la règle Nmap crée une alerte par requête, soit plusieurs par minute : en vrai, cela
  noierait l'analyste. Il faudrait regrouper les alertes par IP source ;
* vérifier les certificats (voir la page Sécurité) ;
* relancer automatiquement Apache, Filebeat et crond au démarrage des conteneurs.
