Installation et lancement
=========================

Prérequis
---------

* une VM Debian 13 avec 8 Go de RAM (Elasticsearch et Kibana en prennent environ 3 Go) ;
* un accès Internet (images Docker, paquets) ;
* ``git`` et un utilisateur qui a les droits ``sudo`` ;
* le mot de passe du vault Ansible.

Pourquoi un script bootstrap
----------------------------

Ansible tourne dans le conteneur CT-manager, mais il faut Docker pour créer ce conteneur.
``bootstrap.sh`` règle ce problème : c'est le seul script lancé à la main, une seule fois.
Il installe Docker et le serveur SSH, crée le réseau ``infra_soc``, génère la clé SSH
d'Ansible, construit l'image de CT-manager et le démarre. On peut le relancer sans risque.

Déploiement
-----------

.. code-block:: bash

   git clone https://github.com/noa-etudiant/mini-soc-sae502.git
   cd mini-soc-sae502
   sudo ./bootstrap.sh
   sudo docker exec -it CT-manager ansible-playbook deploy_soc.yml --ask-vault-pass

Sur une VM vide, le playbook met environ 10 minutes (téléchargement d'Elasticsearch
et de Kibana compris). Les lignes ``FAILED - RETRYING`` pendant les tâches d'attente sont
normales : Ansible attend qu'Elasticsearch puis Kibana aient fini de démarrer.

Le playbook ``deploy_soc.yml`` enchaîne 5 blocs :

#. ``vm_prep`` sur la VM ;
#. ``siem`` sur la VM (Elasticsearch et Kibana) ;
#. ``target`` dans CT-target ;
#. ``attacker`` dans CT-attacker ;
#. ``soc_config`` sur CT-manager lui-même (requêtes à l'API de Kibana).

Accès à Kibana
--------------

Depuis la VM : ``http://localhost:5601``, utilisateur ``elastic``.
Le mot de passe s'affiche avec :

.. code-block:: bash

   sudo docker exec -it CT-manager ansible-vault view group_vars/all/vault.yml

Après un redémarrage de la VM
-----------------------------

Les conteneurs redémarrent tout seuls (``restart: unless-stopped``), mais pas les services
lancés à l'intérieur (Apache, Filebeat, crond), car il n'y a pas de systemd dans un
conteneur. Il suffit de relancer le playbook : il voit ce qui ne tourne plus et le relance.

Générer cette documentation
---------------------------

.. code-block:: bash

   sudo docker exec CT-manager sphinx-build -b html docs docs/_build/html

Puis ouvrir ``docs/_build/html/index.html`` dans le navigateur de la VM.
