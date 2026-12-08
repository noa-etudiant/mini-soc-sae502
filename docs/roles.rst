Rôles Ansible
=============

Fichiers principaux :

* ``inventory/hosts.yml`` : 3 groupes, ``vm`` (192.168.70.1), ``target`` (.30), ``attacker`` (.40) ;
* ``ansible.cfg`` : connexion en root avec la clé ``ssh_keys/id_ed25519`` ;
* ``group_vars/all/vars.yml`` : version d'Elastic et noms des mots de passe ;
* ``group_vars/all/vault.yml`` : les mots de passe, chiffrés ;
* ``deploy_soc.yml`` : le playbook principal.

vm_prep
-------

Cible : la VM.

* installe Docker et ``python3-docker`` (nécessaire aux modules docker d'Ansible) ;
* règle ``vm.max_map_count=262144`` dans ``/etc/sysctl.d/99-elasticsearch.conf``.
  Elasticsearch refuse de démarrer en dessous. Le réglage se fait sur la VM car les
  conteneurs utilisent son noyau ;
* vérifie le réseau ``infra_soc`` ;
* copie les Dockerfiles et la clé publique sur la VM, construit les images ``soc-target``
  et ``soc-attacker``, lance les deux conteneurs et attend que SSH réponde.

siem
----

Cible : la VM (modules docker + API).

* conteneur Elasticsearch 8.17.0 : mot de passe ``elastic`` pris dans le vault,
  2 Go de RAM au maximum dont 1 Go pour Java, 2 volumes (config et données).
  Au premier démarrage, Elasticsearch active seul la sécurité et le HTTPS ;
* attente qu'Elasticsearch réponde (jusqu'à 30 essais, toutes les 10 s) ;
* mot de passe du compte ``kibana_system`` défini par l'API, seulement si la connexion
  avec ce compte échoue. Depuis la version 8, Kibana n'a plus le droit d'utiliser ``elastic`` ;
* conteneur Kibana relié à Elasticsearch, avec la clé de chiffrement du vault
  (obligatoire pour les règles d'alerte) ;
* attente que l'API de Kibana réponde.

target
------

Cible : CT-target (en SSH).

* Apache, une page d'accueil et un script CGI qui plante exprès (pour avoir des erreurs 500) ;
* Filebeat 8.17.0 téléchargé depuis Elastic, avec vérification de l'empreinte sha512 ;
* ``filebeat.yml`` généré par le template Jinja2 ``templates/filebeat.yml.j2``
  (mode 0600, vérifié par ``filebeat test config`` avant d'être installé) ;
* module apache activé, lecture de ``/var/log/apache2/access.log`` et ``error.log`` ;
* Filebeat lancé en arrière-plan (pas de systemd dans le conteneur), et redémarré
  si sa configuration change.

attacker
--------

Cible : CT-attacker (en SSH, Alpine donc module ``apk``).

* ``curl``, ``nmap`` et les scripts NSE de Nmap ;
* le script ``/opt/attack.sh`` : 8 pages inexistantes (404), le script cassé (500),
  et un scan ``nmap -sV --script http-title`` qui laisse la signature Nmap dans les logs ;
* une ligne cron qui le lance toutes les minutes, et démarrage de ``crond``.

soc_config
----------

Cible : CT-manager lui-même (``localhost``), qui envoie des requêtes à l'API de Kibana.
Pour chaque objet, Ansible vérifie d'abord s'il existe (réponse 200 ou 404) et ne le crée
que s'il manque.

* Data View ``filebeat-*`` (id ``filebeat``) ;
* dashboard « Mini-SOC - Trafic Apache » importé depuis ``files/dashboard_apache.ndjson`` :
  requêtes par minute, codes HTTP, pages les plus demandées, User-Agents ;
* règle de détection « Trop d'erreurs 404 » : type seuil, au moins 10 erreurs 404 venant
  de la même IP en 2 minutes, gravité moyenne ;
* règle de détection « Scan Nmap détecté » : une alerte par requête dont le User-Agent
  contient ``Nmap``, gravité haute.

Les alertes se lisent dans Kibana, menu Security puis Alerts.
