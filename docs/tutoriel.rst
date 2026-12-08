Tutoriel pour les techniciens
=============================

Cette page sert à reprendre le mini-SOC sans connaître le code : le lancer, vérifier
qu'il marche, lire les alertes et réparer les problèmes les plus courants.

Toutes les commandes se tapent sur la VM, dans le dossier du projet (``~/mini-soc-sae502``).
Celles qui commencent par ``sudo docker exec -it CT-manager ansible...`` demandent le
mot de passe du vault : il faut le demander au responsable du projet.

1. Lancer le SOC
----------------

Première installation sur une VM Debian 13 :

.. code-block:: bash

   git clone https://github.com/noa-etudiant/mini-soc-sae502.git
   cd mini-soc-sae502
   sudo ./bootstrap.sh
   sudo docker exec -it CT-manager ansible-playbook deploy_soc.yml --ask-vault-pass

Les fois suivantes (après un redémarrage de la VM par exemple), seule la dernière
commande est utile. On peut la relancer autant de fois qu'on veut : elle ne refait que
ce qui manque.

**Comment savoir si ça a marché :** à la fin, dans le ``PLAY RECAP``, toutes les lignes
doivent avoir ``failed=0`` et ``unreachable=0``.

2. Vérifier que tout tourne
---------------------------

Les 5 conteneurs doivent être ``Up`` :

.. code-block:: bash

   sudo docker ps

Les attaques simulées partent bien toutes les minutes :

.. code-block:: bash

   sudo docker exec CT-attacker tail /var/log/attack.log

Filebeat arrive à envoyer les logs à Elasticsearch (dernière ligne : ``talk to server... OK``) :

.. code-block:: bash

   sudo docker exec CT-target filebeat test output

3. Se connecter à Kibana
------------------------

Dans le navigateur de la VM : ``http://localhost:5601``, utilisateur ``elastic``.
Pour retrouver le mot de passe (ligne ``vault_elastic_password``) :

.. code-block:: bash

   sudo docker exec -it CT-manager ansible-vault view group_vars/all/vault.yml

Penser à effacer le terminal ensuite (``clear``).

4. Où regarder dans Kibana
--------------------------

=================== ============================================== ============================================
Écran               Chemin dans le menu ☰                          Ce qu'on y voit
=================== ============================================== ============================================
Logs bruts          Analytics > Discover                           chaque requête reçue par Apache
Tableau de bord     Analytics > Dashboards > Mini-SOC - Trafic     requêtes par minute, codes HTTP, pages
                    Apache                                         visées, outils utilisés
Règles              Security > Rules > Detection rules (SIEM)      les 2 règles et leur dernier état
Alertes             Security > Alerts                              les alertes levées par les règles
=================== ============================================== ============================================

Dans Discover, choisir le Data View « Logs Apache (filebeat-*) » en haut à gauche.
Quelques recherches utiles dans la barre de recherche :

* ``http.response.status_code : 404`` : les pages inexistantes ;
* ``http.response.status_code >= 500`` : les erreurs du serveur ;
* ``user_agent.original : *Nmap*`` : les requêtes du scanner Nmap ;
* ``source.ip : 192.168.70.40`` : tout ce qu'a fait une adresse IP.

5. Traiter une alerte
---------------------

Exemple avec une alerte « Trop d'erreurs 404 » :

#. Dans **Security > Alerts**, cliquer sur la flèche à gauche de l'alerte pour ouvrir le détail.
#. Noter l'**IP source** (champ ``source.ip``) et l'heure.
#. Dans **Discover**, chercher ``source.ip : <cette IP>`` sur la même période, pour voir toutes
   les pages demandées par cette IP. Des pages comme ``/.env``, ``/admin`` ou ``/.git/config``
   montrent qu'elle cherche des fichiers sensibles.
#. Regarder si la même IP a aussi déclenché la règle Nmap : si oui, c'est une reconnaissance
   complète (scan de ports puis recherche de pages).
#. Dans **Security > Alerts**, changer le statut de l'alerte en *Acknowledged* (prise en compte)
   puis *Closed* une fois traitée.

Dans ce projet, l'IP ``192.168.70.40`` est CT-attacker : les alertes sont donc normales et
attendues. Pour arrêter les attaques, voir la partie dépannage.

6. Problèmes courants
---------------------

=============================================== =============================================================
Symptôme                                        Solution
=============================================== =============================================================
``Error response from daemon: container ...     La VM a redémarré et CT-manager est arrêté :
is not running``                                ``sudo ./bootstrap.sh``
``Attempting to decrypt but no vault secrets    Il manque ``--ask-vault-pass`` (et ``-it``) à la commande.
found``
Plus de nouveaux logs dans Kibana après un      Apache, Filebeat ou crond ne tournent plus dans les
redémarrage de la VM                            conteneurs : relancer le playbook.
Kibana ne s'ouvre pas tout de suite             Il met 1 à 3 minutes à démarrer. Attendre puis recharger.
Une règle affiche « Failed » une fois           Souvent une recherche trop lente quand la VM est chargée.
                                                Si l'exécution suivante est « Succeeded », rien à faire.
Le playbook échoue sur une tâche                Lire le message en rouge (``fatal``). Le relancer avec
                                                ``-v`` à la fin donne plus de détails.
=============================================== =============================================================

7. Opérations courantes
-----------------------

**Arrêter les attaques simulées** (supprime la ligne cron) :

.. code-block:: bash

   sudo docker exec CT-attacker sh -c "crontab -l | grep -v attack.sh | crontab -"

Le prochain lancement du playbook remettra la ligne.

**Changer le mot de passe du vault :**

.. code-block:: bash

   sudo docker exec -it CT-manager ansible-vault rekey group_vars/all/vault.yml

**Modifier le seuil de la règle 404 :** le plus simple est de le faire dans Kibana
(Security > Rules > la règle > Edit rule settings). Pour que le changement soit gardé
lors d'une réinstallation, il faut aussi modifier la valeur ``value`` dans
``roles/soc_config/tasks/main.yml``.

**Tout supprimer pour repartir de zéro :**

.. code-block:: bash

   sudo docker rm -f CT-manager CT-elasticsearch CT-kibana CT-target CT-attacker
   sudo docker volume rm es-config es-data
   sudo docker network rm infra_soc

Puis reprendre à l'étape 1 (``bootstrap.sh`` et le playbook).
