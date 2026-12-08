Sécurité
========

Mots de passe
-------------

Les 3 secrets du projet sont tirés au hasard (``openssl rand``) et stockés dans
``group_vars/all/vault.yml``, chiffré en AES256 avec ``ansible-vault`` :

* le mot de passe de ``elastic`` ;
* le mot de passe de ``kibana_system`` ;
* la clé de chiffrement des objets Kibana.

Le fichier chiffré est sur GitHub, ce qui ne pose pas de problème sans le mot de passe du
vault. Celui-ci est demandé à chaque lancement (``--ask-vault-pass``) et n'est écrit nulle part.
Les tâches qui manipulent un mot de passe ont ``no_log: true`` pour qu'il n'apparaisse pas
dans le terminal.

Fichiers exclus de GitHub
-------------------------

Le ``.gitignore`` exclut la clé SSH d'Ansible (``ssh_keys/``), un éventuel fichier
``.vault_pass`` et la documentation générée.

Elasticsearch et Kibana
-----------------------

* la sécurité d'Elasticsearch est activée : sans mot de passe, il répond 401 ;
* les échanges avec Elasticsearch sont en HTTPS (TLS 1.3) ;
* Kibana utilise un compte dédié (``kibana_system``) et non le super-utilisateur ;
* ``filebeat.yml`` contient un mot de passe, il est en mode 0600 (lisible par root seulement) ;
* Filebeat est téléchargé avec vérification de son empreinte sha512.

Limites connues
---------------

* le certificat d'Elasticsearch est auto-signé : Filebeat et Kibana ne le vérifient pas
  (``verification_mode: none``). La connexion est chiffrée mais pas authentifiée.
  Amélioration possible : copier le certificat de l'autorité d'Elasticsearch vers Filebeat
  et Kibana ;
* Filebeat envoie les logs avec le compte ``elastic``. Il vaudrait mieux un compte dédié
  qui n'a que le droit d'écrire dans les index ``filebeat-*`` ;
* Kibana est en HTTP sur le port 5601 ;
* Ansible se connecte en root dans les conteneurs.
