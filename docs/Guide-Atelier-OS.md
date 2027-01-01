# Guide Atelier OS V4

## Retrouver son bureau dans TailRemote

Ouvrir le lien privé renvoyé par `agentctl status`. À zéro bureau agent, TailRemote
affiche le panneau Atelier OS et le fond anthracite. Si un terminal Ubuntu est déjà
ouvert, il reste affiché. Cliquer sur **Terminal** pour ouvrir un shell sur le VPS,
ou **+ Bureau** pour créer un environnement avec son propre conteneur.

| Dans TailRemote | Résultat |
| --- | --- |
| **Mosaïque** | Réaffiche les bureaux agents en cours, côte à côte. |
| **Terminal** | Ouvre un shell Ubuntu sur le VPS. |
| **+ Bureau** | Crée un nouveau bureau nommé. |
| Clic gauche sur le nom d’un agent actif | Affiche son bureau. |
| **Agents** | Liste tous les bureaux, y compris les bureaux arrêtés. |
| Clic droit sur le nom d’un agent, ou sélection dans **Agents** | Ouvre le menu du bureau. |
| **Ouvrir un terminal** dans le menu d’un agent | Ouvre un shell dans son conteneur. |
| **Ouvrir Firefox** dans le menu d’un agent | Ouvre Firefox avec le profil propre à cet agent. |
| **Arrêter proprement** | Ferme les processus du bureau en gardant son conteneur et son profil. |
| **Reprendre / démarrer** | Réveille un bureau arrêté ou dégèle un bureau suspendu. |
| **Épingler** | Empêche la veille automatique des bureaux gérés par le pool. |

Le bouton de fermeture sur le cadre d’un bureau agent le masque. Pour poursuivre
le travail dans le bureau, le réafficher depuis son nom ou **Mosaïque**. **Suspendre**
gèle les processus en mémoire. La veille automatique arrête le conteneur. Au réveil,
les fichiers, les paquets et le profil Firefox sont conservés. Les processus sont
relancés et Firefox peut proposer de restaurer sa session.

## Commandes depuis le terminal SSH du VPS

Dans les exemples, remplacer `alpha` par le nom technique affiché dans la liste.
Le compte `root` peut omettre `sudo`.

| Commande | Action |
| --- | --- |
| `sudo agentctl list` | Lister les conteneurs et leurs états. `atelier-hub` est le service de gestion. |
| `sudo agentctl status` | Afficher l’état et le lien privé de TailRemote. |
| `sudo agentctl view all` | Revenir à la mosaïque. |
| `sudo agentctl view alpha` | Afficher Alpha agrandi. |
| `sudo agentctl start alpha` | Démarrer un bureau arrêté. |
| `sudo agentctl stop alpha` | Arrêter Alpha en conservant ses données. |
| `sudo agentctl terminal alpha` | Ouvrir un terminal graphique dans Alpha. |
| `sudo agentctl shell alpha` | Entrer dans le conteneur Alpha depuis SSH. |
| `sudo agentctl browser alpha` | Ouvrir Firefox dans Alpha. Un argument URL est facultatif. |
| `sudo agentctl doctor alpha` | Diagnostiquer les fenêtres, le navigateur, les codecs et l’état du relais audio. |
| `sudo agentctl resources` | Afficher le budget CPU et RAM du groupe de conteneurs. |

## Tester le réveil automatique du son sur Alpha et Beta

Alpha et Beta sont des bureaux administrés manuellement. Pour eux, utiliser
**Arrêter proprement** puis **Reprendre / démarrer**. Ce cycle exerce le même
chemin de redémarrage du conteneur que la veille du pool. Attendre la fin des
tâches en cours avant de le lancer. Faire Alpha, puis Beta, permet d’attribuer
chaque bip au bon bureau.

**Depuis TailRemote**

1. Clic droit sur **Alpha** → **Arrêter proprement**. Retrouver Alpha dans **Agents**.
2. Choisir **Reprendre / démarrer**, puis **Ouvrir Firefox**.
3. Lire une vidéo déjà vérifiée. Le son doit revenir sans commande d’activation.
4. Répéter pour **Beta**. Si les deux jouent à la fois, TailRemote peut transmettre leur mélange.

**Depuis le terminal SSH**

Exécuter depuis le clone, par exemple `/home/atelier-os`. Cette séquence attend
le retour du service audio et fait jouer un bip dans chaque conteneur. Elle
n’active pas le relais elle-même.

```bash
cd /home/atelier-os
for bureau in alpha beta; do
    echo "Test de $bureau"
    sudo agentctl stop "$bureau" || break
    if sudo systemctl is-active --quiet "atelier-audio-$bureau.service"; then
        echo "Le relais audio tourne encore après l’arrêt de $bureau."
        break
    fi
    sudo agentctl start "$bureau" || break
    for essai in {1..30}; do
        sudo systemctl is-active --quiet "atelier-audio-$bureau.service" && break
        sleep 2
    done
    sudo bash audio-agent.sh test "$bureau" || break
done
```

Deux bips audibles valident les deux relais jusqu’au Mac après redémarrage.
Pour valider aussi Firefox, le lancer après le réveil et lire une vidéo. Le test
local `sudo bash audio-agent.sh test-browser beta` ouvre une page avec **Jouer le
bip**. Quitter entièrement Firefox avant cette commande.

Si le bip ne revient pas, relever le journal du bureau concerné :

```bash
sudo journalctl -u atelier-audio-setup-beta.service -u atelier-audio-beta.service -n 40 --no-pager
```

## Déconnexion et veille

Fermer TailRemote sur le Mac coupe la session de visualisation. Le service
TailRemote reste sur le VPS, sans délai d’arrêt lié à la fermeture de l’onglet.
Il reste disponible tant que le VPS tourne et que son service est actif.
Une prochaine connexion réutilise le bureau principal. Un agent épinglé ou
un bureau manuel peut donc continuer à travailler sans spectateur.

La veille des bureaux gérés par le pool suit son propre calendrier. Pour un
bureau automatique lié à une conversation, le délai est d’environ 20 minutes
après le dernier signal de fin. Si le bureau est encore marqué actif sans
nouveau signal, le délai de secours est de 2 heures. Le pool vérifie chaque
minute. Les bureaux créés via **+ Bureau** ont aussi un délai de 20 minutes
d’inactivité lorsqu’ils sont dépinglés. Le temps passé à regarder l’écran ou à
cliquer dans une application ne repousse pas ce délai. Épingler le bureau
durant un travail interactif prolongé.
