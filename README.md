# Atelier OS V4

Atelier OS utilise Ubuntu Server 24.04 amd64, un hub SSH pour T3 Code, un TailRemote et un Sway indépendant par agent. Il est destiné à un administrateur unique et à du code de confiance. MANUEL-v2.md décrit l’ancien mode manuel.

[Guide d’utilisation Atelier OS](docs/Guide-Atelier-OS.md) avec les commandes SSH, les actions TailRemote et le test du réveil audio.

## Mise à jour d’un VPS V3

Sur le VPS, depuis le clone du dépôt et une fois ces changements publiés sur sa branche suivie :

```bash
git pull --ff-only
sudo bash measure.sh 30
sudo bash update.sh
sudo agentctl doctor
sudo bash measure.sh 30
```

Effectuer les deux mesures avec le même nombre de bureaux, la même charge et les mêmes réglages TailRemote. Le script échantillonne les compteurs Linux, les services et le budget Docker. Le panneau affiche la RAM utilisée / disponible et le disque libre.

La mise à jour construit une image pour les prochains conteneurs, sauvegarde les fichiers sous `/var/backups/atelier`, redémarre le gestionnaire et recharge Sway en place. Choisir un moment sans commandes synchrones Atelier en cours. Les conteneurs, volumes, données du hub et clés SSH sont conservés. Les images des conteneurs déjà créés, ainsi que la configuration chargée par les Sway enfants en cours, restent celles de leur démarrage. La V4 lance son navigateur diagnostiquable dans les conteneurs existants via `agentctl browser` et le client du hub. Le découplage du terminal Code et du conteneur s’applique aux nouveaux conteneurs V4.

Pour revenir à la configuration sauvegardée, utiliser l’identifiant affiché par le script :

```bash
sudo ls -1 /var/backups/atelier
sudo bash update.sh --rollback IDENTIFIANT_DE_SAUVEGARDE
sudo agentctl status
```

## Bureau et diagnostic

Le panneau gère la vue d’ensemble, les terminaux et la sélection des agents. Les aperçus sont les surfaces Sway existantes. Cliquer sur un aperçu ou sur un nom pour prendre le focus. Le clic droit sur le nom ouvre les actions, dont CPU/RAM, renommage, pause et reprise. Le dossier d’agents permet d’accéder aux bureaux arrêtés. Le symbole de fenêtre dans un titre accepte le double-clic. La maximisation conserve le panneau. Le plein écran Sway laisse les boutons Atelier accessibles en surimpression.

Réduire ou fermer le cadre d’un bureau agent le masque. Suspendre gèle ses processus, reprendre les libère et arrêter termine les processus tout en conservant le conteneur. Supprimer demande une confirmation, efface le conteneur et conserve les volumes. Les raccourcis figurent dans [SHORTCUTS.md](SHORTCUTS.md).

```bash
sudo agentctl doctor
sudo agentctl doctor beta
sudo bash smoke-pool.sh
sudo bash smoke-video.sh beta
```

Le test vidéo lit deux mires muettes embarquées, AV1/WebM et H.264/MP4. Il rapporte pour chacune le nombre d’images décodées, les images perdues ou une erreur du lecteur. Exécuter le test dans le bureau qui pose problème et garder son onglet au premier plan. Si les deux mires s’affichent, relever le message exact du lecteur TikTok ou YouTube, puis comparer avec une capture du bureau. Si le test décode des images mais que la mire reste invisible dans TailRemote, la capture et le flux distant doivent être examinés. Le test muet ne couvre pas l’acheminement du son.

### Son dans TailRemote

Chaque bureau démarre automatiquement son serveur PulseAudio privé et son
relais vers PipeWire. Le relais revient au réveil d’un bureau et s’arrête avec
son conteneur. Les nouveaux conteneurs ont déjà les dépendances. Pour les
anciens, la première activation installe les paquets nécessaires en arrière-plan.
La mise à jour programme aussi cette activation pour les bureaux déjà en cours.

Aucun socket audio de l’hôte n’est monté dans les conteneurs. Les relais actifs
envoient leur sortie à la session TailRemote de l’hôte. Si plusieurs agents
jouent simultanément, TailRemote peut transmettre leur mélange.

Pour un Firefox qui était ouvert avant la mise à jour, quitter le navigateur une
fois et le rouvrir depuis le panneau. Ensuite le démarrage du son ne demande plus
de commande manuelle. Activer le son du lecteur TailRemote.

```bash
sudo agentctl doctor beta
sudo bash audio-agent.sh test-host beta
sudo bash audio-agent.sh test beta
```

Le premier bip teste l’hôte vers le Mac. Le second teste le relais complet depuis
Beta. Si le premier fonctionne mais que le second échoue, consulter
`journalctl -u atelier-audio-setup-beta.service -u atelier-audio-beta.service --no-pager -n 40`.
Pour tester spécifiquement Firefox, le quitter complètement, lancer
`sudo bash audio-agent.sh test-browser beta` et cliquer sur **Jouer le bip**.

## 1. Installation initiale

Prendre un snapshot. Prévoir SSH avec sudo, systemd, Docker autorisé par le fournisseur, 4 vCPU, 8 Gio et 40 Go pour un essai à deux bureaux (estimation). Installer Tailscale sur le Mac et activer les certificats HTTPS du réseau privé. Télécharger le .deb Linux amd64 officiel sur https://tailremote.com/download dans le même dossier que l'archive, le nommer tailremote.deb. Relever la somme officielle SHA256SUMS.txt sur https://github.com/LewisOrton/tailremote/releases.

Sur le Mac ajouter à ~/.ssh/config en adaptant la machine, le compte et la clé d'administration. Vérifier la clé d'hôte auprès du fournisseur.

    Host atelier-vps
        HostName ADRESSE_DU_VPS
        User ubuntu
        IdentityFile ~/.ssh/id_ed25519
        IdentitiesOnly yes
        ForwardAgent no

Depuis le Mac :

    scp Atelier-VPS-v4.tar.gz tailremote.deb atelier-vps:
    ssh atelier-vps

Dans SSH :

    tar -xzf Atelier-VPS-v4.tar.gz
    mv tailremote.deb Atelier/
    cd Atelier
    python3 check.py
    python3 check-pool.py
    sudo bash install.sh SOMME_SHA256_OFFICIELLE
    sudo agentctl status
    sudo bash smoke-pool.sh

Le script installe Docker, Sway, Tailscale et le paquet TailRemote, crée l'utilisateur atelier, le groupe cgroup, le service de gestion et le conteneur atelier-hub. Suivre la demande de connexion Tailscale en SSH. Si TailRemote demande une autorisation Serve, vérifier ses instructions et les droits du compte atelier. Conserver SSH. Ne pas exposer Docker, le gestionnaire ou TailRemote sur Internet. Ouvrir le lien privé affiché par le statut. Le test démarre deux bureaux temporaires, vérifie les systèmes de fichiers, les captures et un redémarrage. Vérifier visuellement les deux pages puis la mise en veille. Le test ne lance pas un vrai modèle.

## 2. Un seul environnement de travail T3 Code

Revenir sur le Mac. Créer la clé dédiée uniquement si elle n'existe pas. Garder la clé privée sur le Mac.

    ssh-keygen -t ed25519 -f ~/.ssh/atelier_agent
    ssh -t atelier-vps "sudo agentctl ssh hub '$(cut -d ' ' -f1,2 ~/.ssh/atelier_agent.pub)'"

Copier dans ~/.ssh/config le seul bloc Host atelier-hub affiché. La commande remplace la clé publique dédiée du hub. Comparer à la première connexion la dernière empreinte affichée. L'alias utilise ProxyJump via le VPS sans publier un port par agent. Le serveur du VPS doit autoriser la redirection SSH vers le bridge Docker. En cas de changement d'IP du hub, régénérer le bloc.

    ssh atelier-hub
    cd /work
    codex login --device-auth
    codex

Dans Codex, vérifier /hooks, inspecter et approuver les commandes /usr/local/bin/atelier hook si demandées. Vérifier que les hooks sont activés et acceptés pour cet utilisateur. Ne pas accepter à l'aveugle ceux d'un projet inconnu. Créer un dépôt de test sous /work avant d'ouvrir T3 Code si nécessaire. Sur le Mac, dans T3 Code, Settings → Environments → Add environment → SSH, saisir atelier-hub, puis ouvrir le dossier du projet sous /work et choisir le fournisseur Codex du serveur. Aucun alias supplémentaire par conversation. L'alias atelier-vps sert uniquement à l'administration. Les deux connexions SSH sont chaînées derrière une entrée T3 Code.

## 3. Essai réel

Dans deux fils Codex distincts, demander « Exécute atelier wake, puis atelier browser https://example.org et donne-moi le nom du bureau. » Les deux noms doivent différer et rester stables dans le même fil. Le nom apparaît dans la barre du bureau TailRemote. Double-cliquer sur l’icône du titre pour agrandir, F9 pour revenir à la mosaïque. Dans chaque fil, vérifier que atelier run id renvoie root et que les clics restent dans la bonne page. Si aucun bureau ne démarre, contrôler /hooks, la version de Codex, l'identité de connexion et la présence de CODEX_THREAD_ID dans les commandes shell du modèle. La prise en charge par le client T3 doit être validée en situation réelle. Si le client bloque le socket, vérifier la politique d'accès au projet. Ne pas désactiver globalement les protections du client. L'outil refuse de choisir une session par défaut sans identifiant.

## Fonctionnement et limites

- Premier message Codex (UserPromptSubmit) → création ou réveil d'un bureau. Pas de lancement à la simple ouverture d'un onglet vide. Le navigateur est lancé à la demande. Les commandes du modèle passent par atelier run, atelier browser et atelier desk. La consigne est injectée par le hook. Aucun détournement automatique des commandes shell natives. Les commandes ordinaires de T3, Codex et les éditions intégrées ont lieu dans le hub partagé. Le serveur MCP graphique de la V2 est retiré du hub pour éviter de cibler un écran commun.
- Une session Codex principale correspond à une clé dérivée de session_id. Le CLI lit CODEX_THREAD_ID. Les sous-agents d'un même fil peuvent partager la session. Si T3 crée une nouvelle session Codex, un nouveau bureau est alloué. Ne pas utiliser plusieurs comptes non fiables sur ce hub.
- Après Stop, Interrupt ou SessionEnd, arrêt au bout de 20 minutes, contrôle toutes les minutes. À défaut d'événement final, délai de secours de 2 heures depuis le dernier signal. Les commandes synchrones atelier run en cours conservent leur bureau. Les processus détachés et la souris humaine ne renouvellent pas le délai. Demander à l'agent atelier pin pour maintenir son espace, puis atelier unpin. Un arrêt ferme les processus et les onglets, conserve le conteneur, les paquets, le profil et les fichiers. Le réveil relance les processus de base. Aucune destruction automatique de données ou de volumes. Surveiller le disque.
- Pool limité à huit bureaux automatiques pour ce test, délais configurables dans host/pool. CPU sans quota individuel, partage de RAM collectif (75 % seuil de pression, 80 % plafond pour le hub et les conteneurs). Un agent peut épuiser le budget collectif. Sway et TailRemote restent sur l'hôte. Les bureaux masqués peuvent être ralentis. Utiliser la mosaïque si nécessaire.
- Le volume atelier-projects monté sur /work est partagé et modifiable par tous les agents. Préférer des clones séparés par tâche. Les anciens volumes V2 ne sont pas importés. Les paquets installés via atelier run sont propres au conteneur. Les services web lancés dans un bureau sont joignables depuis son navigateur via localhost, pas depuis localhost du hub.
- Modèle de confiance : seul le hub reçoit le socket du gestionnaire. Aucun socket Docker dans les conteneurs. Le hub a accès à tous les espaces automatiques et aux identifiants Codex utilisés sur ce hub. Aucun cloisonnement fort entre conversations. Docker partage le noyau. Pas de filtrage sortant ni d'isolation des métadonnées cloud. Utiliser un VPS de test sans secrets sensibles, un compte à privilèges limités et un réseau privé. Le socket permet au hub de lancer des commandes root dans ses conteneurs, jamais une commande arbitraire directement sur le VPS.
- Diagnostic par SSH admin : sudo agentctl list, sudo agentctl resources, sudo agentctl view all, sudo journalctl -u atelierpool.service -n 100, sudo docker logs atelier-hub, sudo docker stats --no-stream. Si besoin, sudo agentctl stop NOM puis demander atelier wake. Pour revenir en arrière, révoquer les sessions de test et restaurer le snapshot.
