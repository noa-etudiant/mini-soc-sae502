Architecture
============

Machine hôte
------------

Une seule VM Debian 13 sous VMware (8 Go de RAM, 4 processeurs, 25 Go de disque).
Elle fait tourner Docker. Les 5 conteneurs tournent directement dessus, sans Docker-in-Docker.

Réseau
------

Tous les conteneurs sont sur le réseau Docker bridge ``infra_soc`` en ``192.168.70.0/24``.
La VM elle-même est joignable depuis ce réseau à l'adresse ``192.168.70.1`` (la passerelle).

Conteneurs
----------

================== =============== ================================================
Conteneur          Adresse IP      Rôle
================== =============== ================================================
CT-manager         192.168.70.10   Ansible + Sphinx, pilote tout le reste
CT-elasticsearch   192.168.70.20   Stockage des logs (port 9200, HTTPS)
CT-kibana          192.168.70.25   Interface web et alertes (port 5601)
CT-target          192.168.70.30   Apache + Filebeat
CT-attacker        192.168.70.40   Alpine avec curl et nmap, attaque toutes les minutes
================== =============== ================================================

Elasticsearch et Kibana utilisent les images officielles d'Elastic (version 8.17.0).
CT-target (Debian) et CT-attacker (Alpine) sont construits à partir des Dockerfiles
du dossier ``docker/``, avec un serveur SSH pour qu'Ansible puisse s'y connecter.

Circulation des données
-----------------------

::

    CT-attacker  --(HTTP, curl + nmap, toutes les minutes)-->  Apache (CT-target)
    Apache       --(écrit)-->  /var/log/apache2/access.log et error.log
    Filebeat     --(lit les logs, envoie en HTTPS)-->  Elasticsearch
    Kibana       --(lit Elasticsearch)-->  Discover, dashboard, règles de détection

Il n'y a pas de Logstash : Filebeat envoie directement à Elasticsearch, et c'est le
module Apache de Filebeat qui découpe les lignes de log (code HTTP, URL, User-Agent...).

Comment Ansible se connecte
---------------------------

* à la VM et à CT-target / CT-attacker : en SSH, avec la clé créée par ``bootstrap.sh``
  (dossier ``ssh_keys/``, jamais envoyé sur GitHub) ;
* à Elasticsearch et Kibana : pas de SSH (images officielles). Ansible crée les conteneurs
  depuis la VM avec les modules ``community.docker``, puis les configure par leur API REST
  avec le module ``uri``.
