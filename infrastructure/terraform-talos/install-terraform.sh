#!/bin/bash

############################
# Installation de terraform
############################

# Installation des dépendances
sudo apt-get update && sudo apt-get install -y gnupg software-properties-common

# Installation de la clef GPG de HASHICORP
wget -O- https://apt.releases.hashicorp.com/gpg | gpg --dearmor | sudo tee /usr/share/keyrings/hashicorp-archive-keyring.gpg > /dev/null

# Vérification de l'empreinte de la clef
gpg --no-default-keyring --keyring /usr/share/keyrings/hashicorp-archive-keyring.gpg --fingerprint

# Ajout des dépots HASHICORP
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list

# Mise a jour de la liste de packets et installation de Terraform
sudo apt update
sudo apt-get install terraform

