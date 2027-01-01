# Atelier 0.2 · prototype pour VPS de test

Un service TailRemote sur un bureau Sway Ubuntu. Chaque fenêtre agent est un autre Sway, imbriqué, avec un conteneur Debian dédié. Seul le fichier de socket Wayland enfant est monté. Le terminal root, le serveur MCP et Firefox communiquent avec ce bureau. Le navigateur utilise un compte non privilégié. Sway et TailRemote tournent sous le compte hôte atelier, sans accès à Docker. Les agents installent leurs paquets dans le conteneur. Leurs outils peuvent demander une autorisation selon les réglages de Codex.

## Préparer la machine

VPS Ubuntu Server 24.04 amd64 vierge avec systemd, Docker autorisé par le fournisseur, SSH et sudo. Pour deux essais, partir sur 4 vCPU, 8 Go et 40 Go de disque. Estimation, aucune mesure en charge. Créer un snapshot avant installation. Utiliser un réseau et des identifiants de test. Installer Tailscale sur le Mac et activer HTTPS dans la console du tailnet. Garder la session SSH ouverte.

Extraire l'archive, entrer dans Atelier. Télécharger le .deb Linux amd64 officiel depuis https://tailremote.com/download et consulter SHA256SUMS.txt de la même version sur https://github.com/LewisOrton/tailremote/releases. Placer ce paquet dans Atelier sous le nom tailremote.deb. Ne pas utiliser une somme recalculée sur le fichier comme valeur de référence.

    python3 check.py
    sudo bash install.sh SOMME_SHA256_OFFICIELLE
    sudo agentctl status

L'installation ajoute le dépôt signé Tailscale si nécessaire, Docker Ubuntu, PipeWire, Sway, un utilisateur atelier et sa session persistante, /opt/atelier et /usr/local/bin/agentctl. Elle construit l'image avec la version de Codex CLI disponible sur npm à la construction. Suivre le lien de connexion Tailscale indiqué dans SSH. L'installation du paquet ne garantit pas la configuration du réseau. Si TailRemote requiert une autorisation pour Serve, vérifier ses instructions et les permissions du compte atelier avant d'autoriser. Ne jamais donner cette autorisation aux agents. Utiliser uniquement le mode Tailscale, limiter l'accès au Mac du testeur et vérifier le pare-feu fournisseur. Ne pas publier de port Docker, de mode Direct ou de service MCP sur Internet. Ouvrir depuis le Mac l'URL privée donnée par le statut. Le terminal Ubuntu est celui du compte atelier, sans sudo. Administrer via SSH.

## Vérifier avant toute utilisation réelle

    sudo bash smoke.sh

Création de test-a et test-b, validation de root et de l'absence du socket Docker, clics et saisies lancés en parallèle, vérification des marqueurs dans chaque terminal puis des deux PNG. Enfin ouverture de deux pages Firefox locales. Le script ne valide pas visuellement les clics ni WebRTC. Si le test échoue, garder les journaux. Vérifier deux couleurs et noms distincts, saisir dans A et vérifier que B reste inchangé. Pour valider le pointeur, faire une capture et cliquer dans le champ de chaque page à ses coordonnées réelles, puis saisir un texte distinct.

    sudo agentctl exec test-a desk shot /tmp/a.png
    sudo docker cp atelier-test-a:/tmp/a.png ./a.png
    sudo agentctl exec test-a desk click 80 120
    sudo agentctl exec test-a desk type bonjour
    sudo agentctl view test-a
    sudo timeout 8 agentctl exec test-b desk shot /tmp/hidden.png
    sudo agentctl view all

Les coordonnées sont indicatives. Vérifier en particulier que B continue à produire de nouvelles images pendant le plein écran de A. Les fenêtres masquées peuvent être ralenties par Wayland. Si besoin garder la mosaïque ou essayer les sorties dédiées. F9 ou Super+A restaure la mosaïque. Super+F bascule le plein écran. Le navigateur peut intercepter les raccourcis, utiliser alors SSH. La barre supérieure sélectionne un agent, la mosaïque ou le terminal Ubuntu. Ctrl+Maj+Gauche/Droite change d'onglet dans le bureau enfant. Ne pas agir en même temps que l'agent dans sa propre fenêtre. Arrêter les deux essais avant de lancer de nouvelles sessions.

    sudo agentctl stop test-a
    sudo agentctl stop test-b

## Travailler avec un agent

    sudo agentctl start front
    sudo agentctl attach front

Dans tmux, lancer codex login --device-auth si disponible pour le compte, puis codex. Vérifier /mcp et la présence de atelier. Utiliser Ctrl+B puis D pour détacher SSH sans arrêter le travail. Autre possibilité après authentification, sudo agentctl code front ouvre Codex dans une nouvelle fenêtre tmux. Répéter avec un autre nom pour un autre agent. Aucun modèle n'est authentifié automatiquement. Le terminal de l'agent est root. apt-get update puis apt-get install -y fonctionnent dans son conteneur sous réserve des politiques du client IA. Le navigateur peut être lancé par l'agent via browser URL en arrière-plan.

    sudo agentctl browser front https://example.org
    sudo agentctl list
    sudo agentctl view front
    sudo agentctl view all
    sudo agentctl shell front
    sudo docker stats --no-stream
    sudo agentctl stop front
    sudo agentctl start front

Chaque session démarre explicitement. Les conteneurs arrêtés conservent leurs paquets, profils et identifiants. Le volume atelier-NOM-work conserve /work au-delà du conteneur. Sauvegarder le code ailleurs. Après redémarrage relancer start pour chaque session. Aucun effacement automatique. Pour retirer définitivement un essai, après sauvegarde et arrêt, supprimer uniquement le conteneur et le réseau nommés via docker rm atelier-NOM et docker network rm atelier-NOM. Le volume reste présent. Pour supprimer toute la machine de test, révoquer les sessions IA, retirer le nœud Tailscale et restaurer le snapshot.

## Écrans TailRemote, expérimental

    sudo agentctl outputs
    sudo agentctl display-add
    sudo agentctl outputs

On peut aussi créer un écran depuis Displays dans TailRemote. Si une nouvelle sortie active apparaît, par exemple HEADLESS-2, déplacer la fenêtre puis choisir cette sortie dans TailRemote.

    sudo agentctl place front HEADLESS-2
    sudo agentctl place front HEADLESS-1

Remplacer les noms par ceux affichés. Avant de retirer une sortie, ramener les fenêtres sur la principale. La mosaïque concerne les fenêtres sur chaque sortie. Une sortie seule ne crée aucune isolation. Le Sway imbriqué reste nécessaire. La création de plusieurs sorties par le client et leur persistance après déconnexion dépendent de la version de TailRemote. Tester redimensionnement, déconnexion/reconnexion et routage des clics. Un seul hôte TailRemote, aucun client VNC.

## Limites et diagnostic

Le prototype n'est pas une barrière contre du code hostile. Docker standard partage le noyau. Le socket de session expose des protocoles du compositeur enfant. Les conteneurs ont Internet et peuvent joindre des services accessibles depuis le VPS, y compris d'éventuelles métadonnées cloud. Ne pas leur donner de secrets d'administration, ne pas utiliser de rôle cloud privilégié. Éviter les comptes personnels et le partage du presse-papiers. Utiliser des VM dédiées pour du code non fiable. Aucun montage du répertoire personnel hôte, aucun mode privileged, aucun socket Docker. Les seuls outils MCP sont shot, move, click, type et key. Les actions shell du client IA restent distinctes.

Les conteneurs partagent atelierpool.slice sous systemd/cgroup v2. CPU sans quota par agent, concurrence selon les poids du noyau. Mémoire collective avec récupération renforcée à partir de 75 % de la RAM, plafond à 80 %, swap désactivé pour ce groupe. Les 20 % restants restent hors de portée des conteneurs, sans garantie contre une saturation par les autres services. Un agent gourmand peut encore provoquer un arrêt pour manque de mémoire dans le groupe. Aucun partage égal garanti. Limites de 1024 processus et 1 Gio de /dev/shm par conteneur, sans préallocation. Démarrage refusé sous 1 Gio disponible ou 3 Gio de disque libre. Pas de quota disque. Surveiller sudo agentctl resources, sudo docker stats, df -h. Les sessions restent actives après déconnexion. Les anciens conteneurs v1 conservent leurs paramètres. Pour tester la v2 sur une ancienne installation, sauvegarder /work, arrêter les anciens agents, relancer install.sh et utiliser des noms neufs. Ne pas supprimer les anciens volumes avant validation.

    sudo journalctl -b _UID=$(id -u atelier) -n 150
    sudo docker logs atelier-front
    sudo docker inspect atelier-front --format '{{.State.OOMKilled}}'
    sudo agentctl status
    sudo agentctl outputs

À vérifier sur la cible réelle : démarrage Sway sans GPU avec pixman, rendu imbriqué, reconnaissance de la fenêtre par PID, autorisations TailRemote et Tailscale Serve, chargement de Firefox, Codex et MCP. L'installateur cible un VPS neuf et ne gère pas les migrations de configurations existantes.

## Explorer un fork

Sur une machine de développement avec Git et accès à GitHub, lancer bash explore-tailremote.sh sans sudo. Le script crée une branche locale sur la révision courante, affiche son identifiant et recherche les parties qui gèrent sorties et entrées. Il ne publie rien. Le prototype fonctionne indépendamment du dépôt. Si le sélecteur intégré ne suffit pas, la première modification à étudier serait un libellé convivial par sortie dans le client, avec retour à la sortie principale à la fermeture de la fenêtre. Garder la gestion des conteneurs séparée du client. Vérifier la licence AGPL-3.0 du dépôt https://github.com/LewisOrton/tailremote avant distribution.

## Mac · Accès Codex ou T3 Code

Le VPS et son compte administrateur SSH sont à créer chez ton hébergeur. Utiliser Ubuntu Server 24.04 amd64. Vérifier la clé d'hôte auprès de l'hébergeur. Créer sur le Mac dans ~/.ssh/config une entrée adaptée à la clé privée d'administration et au compte fournis. Ici ubuntu est un exemple. Une fois Tailscale opérationnel, préférer son IP privée.

    Host atelier-vps
        HostName ADRESSE_DU_VPS
        User ubuntu
        IdentityFile ~/.ssh/id_ed25519
        IdentitiesOnly yes
        ForwardAgent no

Après avoir placé l'archive et le .deb dans le répertoire courant du Mac, transférer les fichiers et lancer l'installation comme indiqué au début du guide.

    scp Atelier-VPS-v3.tar.gz tailremote.deb atelier-vps:
    ssh atelier-vps
    tar -xzf Atelier-VPS-v3.tar.gz
    mv tailremote.deb Atelier/
    cd Atelier
    sudo bash install.sh SOMME_SHA256_OFFICIELLE
    sudo agentctl start front
    sudo agentctl attach front

Dans le terminal du conteneur, utiliser codex login --device-auth puis codex. Le compte du Mac n'est pas transmis. Ne pas copier le dossier .codex du Mac. Détacher via Ctrl+B puis D. Depuis le Mac pour reprendre la même session, utiliser ssh -t atelier-vps 'sudo agentctl attach front'. Ne pas lancer deux agents sur un seul bureau.

### Connexion graphique de T3 Code à un conteneur

Sur le Mac, créer une clé dédiée si elle n'existe pas. Garder la clé privée sur le Mac. La commande ssh ci-dessous remplace uniquement la clé publique d'accès Atelier de ce conteneur.

    ssh-keygen -t ed25519 -f ~/.ssh/atelier_agent
    ssh -t atelier-vps "sudo agentctl ssh front '$(cut -d ' ' -f1,2 ~/.ssh/atelier_agent.pub)'"

Copier le bloc Host atelier-front affiché dans ~/.ssh/config. En cas de bloc Host * générique, placer les deux alias spécifiques avant ce bloc. Tester ssh atelier-front et comparer la clé d'hôte avec la dernière empreinte affichée. Le serveur SSH interne est activé seulement après ajout de clé, via le bridge Docker et ProxyJump, sans port publié. La redirection TCP locale doit être autorisée par le SSH du VPS. Si l'IP Docker change, régénérer le bloc. L'utilisateur root dans le conteneur peut modifier son serveur SSH et lire ses propres identifiants. Utiliser uniquement des agents de confiance sur ce VPS de test.

    ssh -t atelier-front 'cd /work && codex login --device-auth'
    ssh atelier-front 'id; command -v codex; echo "$WAYLAND_DISPLAY"'

Dans T3 Code sur le Mac, Settings → Environments → Add environment → SSH, saisir atelier-front et ouvrir /work. Créer un deuxième alias en répétant la procédure avec back. Ne pas utiliser atelier-vps comme environnement de travail, il donne accès à l'hôte. Un nouvel environnement ne reprend pas une conversation tmux existante. Pour le bureau distant, sudo agentctl status sur le VPS puis ouvrir le lien privé dans le navigateur du Mac.
