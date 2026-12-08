# mini-soc-sae502

SAÉ 5.02 – déploiement d'un mini-SOC avec Ansible.

## Objectif

Un SOC surveille des machines pour repérer les attaques. Ici on en monte un petit,
entièrement avec Ansible, sur une seule VM Debian avec Docker :

- un serveur web cible (Apache) dont les logs sont envoyés par Filebeat ;
- un conteneur attaquant qui fait des requêtes suspectes et un scan Nmap toutes les minutes ;
- Elasticsearch qui stocke les logs, et Kibana qui les affiche (dashboard) et lève des alertes.

Le but n'est pas juste d'installer un site web, mais de voir l'attaque arriver dans le SIEM
et de la détecter avec des règles.

## Architecture

Tout tourne dans des conteneurs sur le réseau Docker `infra_soc` (192.168.70.0/24) :

| Conteneur        | IP             | Rôle                                                 |
|------------------|----------------|------------------------------------------------------|
| CT-manager       | 192.168.70.10  | Ansible (lance le playbook) + génération de la doc   |
| CT-elasticsearch | 192.168.70.20  | stockage et recherche des logs (HTTPS, port 9200)    |
| CT-kibana        | 192.168.70.25  | interface web, dashboard, règles de détection (5601) |
| CT-target        | 192.168.70.30  | Apache + Filebeat                                    |
| CT-attacker      | 192.168.70.40  | curl + nmap lancés par cron                          |

La VM elle-même est vue comme 192.168.70.1 (passerelle du réseau).

Flux :

```
CT-attacker --(HTTP : 404, erreur 500, scan Nmap)--> CT-target (Apache)
CT-target   --(Filebeat, HTTPS 9200)-------------> CT-elasticsearch
CT-kibana   --(kibana_system, HTTPS 9200)--------> CT-elasticsearch
CT-manager  --(SSH)------------------------------> VM, CT-target, CT-attacker
CT-manager  --(API HTTP 5601)--------------------> CT-kibana
navigateur de la VM --> localhost:5601 (Kibana)
```

Les données d'Elasticsearch sont gardées dans les volumes Docker `es-config` et `es-data`.

## Prérequis

- une VM Debian 13 avec 8 Go de RAM (Elasticsearch et Kibana en prennent environ 3 Go) ;
- un accès Internet ;
- `git` et un utilisateur avec les droits `sudo` ;
- le mot de passe du vault Ansible.

## Lancement

```bash
git clone https://github.com/noa-etudiant/mini-soc-sae502.git
cd mini-soc-sae502
sudo ./bootstrap.sh
sudo docker exec -it CT-manager ansible-playbook deploy_soc.yml --ask-vault-pass
```

`bootstrap.sh` est le seul script lancé à la main : il installe Docker, crée le réseau,
génère la clé SSH d'Ansible et démarre CT-manager. Tout le reste est fait par le playbook
(environ 10 minutes la première fois).

Ensuite, ouvrir `http://localhost:5601` depuis la VM, utilisateur `elastic`.
Le mot de passe se lit avec :

```bash
sudo docker exec -it CT-manager ansible-vault view group_vars/all/vault.yml
```

Un 2e lancement du playbook doit finir avec `changed=0` (idempotence).

## Organisation du dépôt

```
bootstrap.sh              prépare la VM et démarre CT-manager
deploy_soc.yml            playbook principal (5 blocs, un par rôle)
ansible.cfg               config Ansible (inventaire, clé SSH, utilisateur root)
inventory/hosts.yml       groupes vm, target, attacker
group_vars/all/vars.yml   toutes les variables (IP, versions, mémoire, seuils...)
group_vars/all/vault.yml  mots de passe chiffrés avec ansible-vault
docker/                   Dockerfiles de CT-manager, CT-target, CT-attacker
roles/
  vm_prep/     Docker, vm.max_map_count, réseau, conteneurs target et attacker
  siem/        conteneurs Elasticsearch et Kibana, mot de passe kibana_system
  target/      Apache, page d'erreur 500, Filebeat (module apache)
  attacker/    curl, nmap, script d'attaque lancé par cron
  soc_config/  Data View, dashboard et 2 règles de détection dans Kibana (API)
docs/                     documentation Sphinx
```

Ordre du playbook : la VM d'abord (sans Docker rien ne marche), puis le SIEM
(Filebeat a besoin d'Elasticsearch), puis la cible, l'attaquant, et enfin la config
de Kibana (il faut qu'il y ait des logs pour que le Data View serve à quelque chose).

## Variables principales

Elles sont toutes dans `group_vars/all/vars.yml`, on les change sans toucher aux tâches :

| Variable             | Valeur       | Effet                                             |
|----------------------|--------------|---------------------------------------------------|
| `elk_version`        | 8.17.0       | version d'Elasticsearch, Kibana et Filebeat       |
| `ip_*`               | 192.168.70.x | adresse de chaque conteneur                       |
| `es_memoire`         | 2g           | RAM max du conteneur Elasticsearch                |
| `kibana_port`        | 5601         | port de Kibana sur la VM                          |
| `seuil_404`          | 10           | nombre de 404 par IP pour déclencher l'alerte     |
| `fenetre_detection`  | 2m           | période regardée par les règles de détection      |
| `frequence_attaque`  | `*`          | champ minute du cron (`*/5` = toutes les 5 min)   |

Les règles de détection ne sont créées que si elles n'existent pas : pour qu'un nouveau
`seuil_404` soit pris en compte, il faut supprimer la règle dans Kibana puis relancer.

## Secrets

Les mots de passe (`elastic`, `kibana_system`) et la clé de chiffrement de Kibana sont
dans `group_vars/all/vault.yml`, chiffré en AES256 avec `ansible-vault`.
`vars.yml` ne contient que des renvois (`elastic_password: "{{ vault_elastic_password }}"`).
La clé SSH est générée par `bootstrap.sh` sur la VM et n'est pas dans le dépôt (`.gitignore`).

## Détections

- **Trop d'erreurs 404** (règle à seuil) : une même IP fait au moins `seuil_404` erreurs 404
  en `fenetre_detection` → recherche de pages cachées.
- **Scan Nmap** (règle de requête) : User-Agent contenant `Nmap` → reconnaissance.

Les alertes sont dans Kibana : menu → Security → Alerts.
Le dashboard « Mini-SOC - Trafic Apache » est dans Analytics → Dashboards.

## Documentation

La doc complète est dans `docs/` (Sphinx). Pour la générer :

```bash
sudo docker exec CT-manager sphinx-build -b html docs docs/_build/html
```

puis ouvrir `docs/_build/html/index.html`.
