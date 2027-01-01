# Atelier OS — passation à l’agent de développement

**État V4 · validation locale et intégration VPS à vérifier**

La V4 remplace le statut swaybar par un panneau GTK 3 et layer-shell. Le panneau
reste sur la session Wayland de l’hôte. Sway IPC fournit les événements et les
fenêtres en direct. Le socket Unix de gestion graphique est distinct du socket
du hub, vérifie l’UID de l’utilisateur atelier et ne reçoit que des opérations
prédéfinies. Le gestionnaire accède à Docker et partage les verrous des
conversations avec ces actions. GTK évite une session de bureau supplémentaire
et permet de gérer les confirmations et la saisie des noms depuis TailRemote.
Waybar aurait simplifié les modules, alors que les dialogues et contrôles
auraient quand même demandé un composant supplémentaire.

La capture de terrain montre deux Firefox ouverts. L’ancien smoke test validait
seulement l’existence du PNG. La V4 observe les fenêtres enfants, compare les
titres après deux saisies en parallèle et vérifie aussi la capture d’un bureau
masqué. Le test vidéo produit du WebM muet local et distingue cette mesure de la
lecture YouTube et des statistiques TailRemote. Le VPS n’a pas été accessible
depuis le poste de développement et les mesures avant/après restent à réaliser.

La passation V3 ci-dessous conserve le contexte et les critères d’intégration.
Consulter le README et SHORTCUTS.md pour les commandes actuelles.

Le projet s’appelle Atelier OS. Dans les sources, les commandes et les archives, il s’appelle aussi Atelier ou Atelier VPS. Il s’installe par-dessus Ubuntu Server. Aucune image ISO n’a été créée. Les sources de référence sont dans le dossier contenant ce fichier. Si tu n’as reçu que ce Markdown, demande aussi l’archive des sources avant de modifier le projet.

## Commencer ici

1. Lis ce fichier puis `README.md`, qui décrit l’installation V3. `MANUEL-v2.md` explique l’ancien mode manuel. Ne configure pas un alias SSH par agent en suivant la V2.
2. Relis `host/pool`, `host/agentctl`, `image/atelier` et `image/hub` avant de changer le cycle de vie. Si les sources ont évolué depuis cette note, vérifie les écarts.
3. Depuis la racine du dossier Atelier, lance `python3 check.py` et `python3 check-pool.py`. Ces tests locaux ne nécessitent ni sudo ni VPS.
4. Si l’utilisateur demande simplement de poursuivre, priorité à un essai de bout en bout avec deux conversations réelles sur un VPS de test. Vérifie la machine cible avant toute installation. Aucun accès VPS, compte ou déploiement opérationnel n’est fourni dans cette archive.

## Ce que veut l’utilisateur

Depuis son Mac, l’utilisateur veut ouvrir **un seul environnement T3 Code**, ou utiliser directement Codex CLI par SSH. Chaque conversation principale doit pouvoir développer, installer ses dépendances et manipuler son propre navigateur sans prendre le focus d’une autre. Depuis **un seul TailRemote par VPS**, l’utilisateur veut voir le bureau Ubuntu et la mosaïque, agrandir une fenêtre, intervenir si nécessaire, puis revenir à la vue d’ensemble.

Les noms frontend, backend et testing étaient des exemples. Il n’y a qu’un VPS. Les sessions sont créées au fil du travail. Le modèle est appelé à distance. Le VPS exécute les outils, compilations, navigateurs et bureaux. L’objectif est de rester léger et de laisser un agent seul utiliser la puissance disponible.

## Choix déjà faits

- Inspiration T3OS pour la création à la demande. Atelier est un projet indépendant. Pas de VNC, Xvfb, GNOME complet ni VM par agent dans la conception retenue.
- Option B retenue. Un bureau Sway principal sans écran physique, une fenêtre Sway imbriquée par espace et un seul serveur TailRemote. Une simple sortie vidéo supplémentaire ne garantit pas une souris indépendante.
- Docker par espace. L’agent peut installer des paquets en root **dans son conteneur**. Firefox ESR y tourne sous un compte non privilégié. L’hôte reste administré séparément via SSH.
- Le navigateur démarre à la demande. Une session graphique est demandée dès le premier message Codex, même si ce message ne nécessite pas de navigateur. Optimisation possible après mesure.
- V1 a introduit les bureaux manuels et les outils graphiques. V2 a ajouté le budget partagé et SSH par conteneur. V3 ajoute le hub unique et l’orchestration par conversation. Le mode manuel reste disponible pour le diagnostic.
- Aucun fork TailRemote publié ou intégré. Le script `explore-tailremote.sh` prépare seulement une branche locale d’étude. Le mode expérimental de sorties supplémentaires est facultatif. Valider d’abord la mosaïque.

## Parcours d’une conversation

```text
Mac ── T3 Code ou Codex CLI ── SSH via atelier-vps ── atelier-hub
                                                         │
                               hook Codex → client atelier
                                                         │ socket Unix
Ubuntu ── atelierpool.service → host/pool → agentctl start auto-…
                                              ├─ Sway enfant sur l’hôte
                                              └─ Docker + terminal + Firefox
Mac ── TailRemote / Tailscale ── Sway principal ── fenêtres des agents
```

Le Mac connaît deux alias. `atelier-vps` désigne l’administration et le saut SSH. `atelier-hub` est l’unique environnement à déclarer dans T3 Code. Le compte Codex doit être connecté dans le hub. Examiner et approuver ses hooks dans `/hooks` si nécessaire. L’ouverture d’un onglet vide ne déclenche rien.

1. `image/hub` installe les hooks si le fichier de configuration n’existe pas. Au premier `UserPromptSubmit`, `image/atelier hook` envoie `begin` avec le `session_id` au gestionnaire via `/run/atelier-pool/api`.
2. `host/pool` dérive un nom stable `auto-` suivi des 16 premiers caractères hexadécimaux du SHA-256 de l’identifiant. Il enregistre l’état sous `/var/lib/atelier-pool`, puis crée ou redémarre le bureau. La barre abrège le nom. Utiliser le nom complet pour les commandes d’administration.
3. Les commandes du modèle identifient le même bureau avec `CODEX_THREAD_ID`. L’égalité entre cet identifiant et celui du hook est une hypothèse critique à vérifier dans chaque client. Sans identifiant, la CLI refuse de choisir une session par défaut.
4. Les événements `Stop`, `Interrupt` et `SessionEnd` signalent la fin d’activité. La veille arrête le conteneur et le bureau. Elle conserve fichiers, profil et paquets. Les processus et onglets ouverts ne sont pas restaurés à l’identique.

**Limite essentielle.** Codex s’exécute dans le hub. Le hook ajoute des consignes au modèle. Seules les commandes passant par `atelier run`, `atelier browser` et `atelier desk` ciblent explicitement le conteneur dédié. Les commandes natives, le terminal T3 et les modifications intégrées restent côté hub. Ne pas annoncer une isolation totale ni un routage transparent. L’outil MCP graphique V2 est retiré du hub pour éviter un écran commun. Les sous-agents d’une même conversation peuvent partager son espace.

### Commandes à faire exécuter par le modèle dans un fil Codex

```bash
atelier wake
atelier run id
atelier run bash -lc 'pwd && git status --short'
atelier browser https://example.org
atelier desk shot - > "/tmp/atelier-${CODEX_THREAD_ID}.png"
atelier desk key ctrl+l
atelier pin
atelier unpin
```

Ces commandes supposent que le modèle dispose de `CODEX_THREAD_ID`. Pour installer des paquets, utiliser `atelier run bash -lc 'apt-get update && apt-get install -y ...'` avec les vrais noms de paquets. Les politiques d’approbation du client restent applicables. Un serveur web lancé dans le bureau doit être testé depuis son propre navigateur. Le localhost du hub est différent.

### Commandes depuis une session SSH administrateur du VPS

```bash
sudo agentctl list
sudo agentctl resources
sudo agentctl status
sudo agentctl view all
sudo docker stats --no-stream
sudo journalctl -u atelierpool.service -n 100
sudo docker logs atelier-hub
```

Pour isoler visuellement une fenêtre, cliquer sur son nom ou lancer `sudo agentctl view NOM_COMPLET`. F9 ou Super+A ramène la mosaïque. Éviter de saisir du texte en même temps que l’agent dans sa fenêtre.

## Ressources et sécurité

| Paramètre | Valeur V3 | Fichier |
|---|---|---|
| CPU | Pas de quota individuel, poids du groupe 100 | host/atelierpool.slice |
| RAM du hub et des conteneurs | Pression à 75 %, plafond collectif à 80 %, swap du groupe désactivé | host/atelierpool.slice |
| Démarrage | Vérifie 1 Gio disponible et 3 Gio libres sur le stockage Docker standard | host/agentctl |
| Processus / mémoire partagée | 1 024 PID et 1 Gio de /dev/shm par bureau | host/agentctl |
| Concurrence automatique | 8 bureaux maximum, sans garantie de capacité réelle | host/pool |
| Veille | 20 min après la fin, contrôle chaque minute, secours à 2 h sans signal actif | host/pool |

Une commande synchrone en cours retient son verrou. Une tâche détachée, un simple spectateur ou la souris humaine ne renouvellent pas le délai. Utiliser `atelier pin` pour maintenir le bureau, puis `atelier unpin`. Le nombre de conteneurs arrêtés et leur occupation disque ne sont pas limités. Aucun effacement automatique des données.

Le projet vise un utilisateur de confiance sur une machine de test. Le volume `atelier-projects` est partagé en lecture/écriture sous `/work`. Deux fils peuvent modifier les mêmes fichiers. Préférer des clones séparés pour les tâches concurrentes. Le hub peut piloter tous les bureaux et contient les identifiants Codex. Aucun conteneur ne reçoit le socket Docker. Le gestionnaire de l’hôte opère avec privilèges. Préserver la validation des opérations, des chemins et des noms. Ne jamais rendre son socket accessible depuis Internet. Docker partage le noyau, et les accès sortants et métadonnées cloud ne sont pas filtrés par Atelier. Ne pas utiliser cette version pour exécuter du code hostile ou accueillir plusieurs utilisateurs non fiables.

## Carte du code

| Chemin | Responsabilité |
|---|---|
| install.sh | Cible Ubuntu Server 24.04 amd64, Docker systemd/cgroup v2, Sway, Tailscale, paquet TailRemote vérifié, construction de l’image et démarrage |
| host/atelier.service, host/main.conf, host/ready | Bureau principal 1600 × 900 par défaut et démarrage TailRemote |
| host/nest, host/child.conf, host/desktop, host/view | Bureaux imbriqués, barre, focus et plein écran |
| host/atelierpool.service, host/pool, host/agentctl | Gestionnaire, suivi des sessions, Docker, SSH et vues |
| image/Dockerfile, image/hub, image/atelier | Image Debian, hooks et client de commande |
| image/boot, image/browser, image/desk | Terminal tmux, Firefox, captures, pointeur et clavier |
| image/AGENTS.md | Consignes des conteneurs manuels. Ne pas le confondre avec ce document de passation. |
| check.py, check-pool.py, check-desktop.py | Tests locaux et simulations |
| smoke-pool.sh, smoke.sh | Essais V3 automatique et mode manuel, à exécuter sur le VPS de test |

## Vérifications et prochaine itération

**Rejoué avec succès localement lors de la passation** — `python3 check.py` et `python3 check-pool.py`. Ils couvrent notamment certaines vérifications de syntaxe, les identifiants, la génération SSH simulée, le dialogue MCP, les événements simulés, la concurrence, les délais et le transport sur une paire de sockets. Docker et Sway ne sont pas installés dans l’environnement de rédaction. Aucune mesure de performance ni validation graphique en conditions réelles.

**Critères de validation sur le VPS**, dans cet ordre :

- [ ] Suivre le README sur une machine vierge avec snapshot. Noter les versions exactes de Docker, Sway, TailRemote, T3 Code et Codex. L’image installe actuellement le Codex disponible à la construction.
- [ ] Lancer `sudo bash smoke-pool.sh` depuis la racine du projet. Ce script simule des identifiants, sans véritable modèle. Inspecter les deux pages dans TailRemote.
- [ ] Depuis un seul environnement T3 Code, ouvrir deux fils Codex. Faire exécuter `atelier wake` à chacun. Vérifier deux noms distincts et stables, sans création d’un troisième bureau après le premier appel. Refaire le test dans Codex CLI.
- [ ] Faire saisir deux textes différents dans deux pages de test en parallèle. Contrôler les captures, le focus et la poursuite du rendu du bureau masqué pendant le plein écran. Vérifier que les captures PNG restent lisibles si une commande produit des avertissements.
- [ ] Installer un paquet de test via `atelier run` dans A. Vérifier son absence dans B et dans le hub. Confirmer que les fichiers communs sont visibles comme prévu.
- [ ] Épingler A, terminer B et contrôler son arrêt après 20 à 21 minutes. Réveiller B et vérifier la persistance du profil, des paquets et des fichiers. Dépingler A. Tester aussi la déconnexion du Mac.
- [ ] Relever CPU, RAM et disque avec zéro, un puis deux bureaux et avec ou sans spectateur. Mesurer avant de modifier les plafonds.
- [ ] Documenter les anomalies reproductibles, corriger la première cause bloquante et ajouter un test de régression. Tenir à jour ce fichier et le README.

Après validation, les pistes prioritaires sont le routage fiable des commandes hors du hub, la séparation optionnelle des copies de travail, la récupération après panne, les noms de fenêtres lisibles et le lancement graphique au premier besoin réel. Le support natif de l’application Codex Mac, Claude Code et OpenCode reste à étudier. Ne pas les présenter comme intégrés.

## Consigne de reprise à copier dans le prochain fil

> Lis HANDOFF.md et README.md, puis vérifie les sources réelles et relance les deux tests locaux. Reprends Atelier OS V3 là où la validation s’est arrêtée. Conserve une seule entrée T3 Code, un TailRemote par VPS et un environnement graphique par conversation. Dis-moi ce que tu as pu vérifier réellement, ce qui reste simulé et la première correction utile. N’efface aucun volume ni projet.
