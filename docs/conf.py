# Configuration de Sphinx pour la documentation du mini-SOC
# Génération (depuis la VM) :
#   sudo docker exec CT-manager sphinx-build -b html docs docs/_build/html

project = "Mini-SOC SAÉ 5.02"
author = "Noa"
copyright = "2026, Noa"
language = "fr"

extensions = []
exclude_patterns = ["_build"]

html_theme = "sphinx_rtd_theme"
