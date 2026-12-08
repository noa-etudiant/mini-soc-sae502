Mini-SOC automatisé avec Ansible
================================

Documentation technique du projet SAÉ 5.02.

Le projet déploie automatiquement, avec Ansible, un petit SOC sur une VM Debian :
un serveur Apache cible, un conteneur qui l'attaque toutes les minutes, Filebeat qui
envoie les logs d'Apache à Elasticsearch, et Kibana qui les affiche et lève des alertes.

Tout se lance avec deux commandes : ``bootstrap.sh`` puis le playbook ``deploy_soc.yml``.

.. toctree::
   :maxdepth: 2
   :caption: Sommaire

   tutoriel
   architecture
   installation
   roles
   securite
   tests
