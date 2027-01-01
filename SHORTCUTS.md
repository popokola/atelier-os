# Raccourcis Atelier OS V4

| Touche transmise au VPS | Action |
| --- | --- |
| Alt + Tab / Alt + Maj + Tab | Fenêtre visible suivante / précédente dans le bureau principal |
| Alt + F4 | Fermer l’application active. Le terminal Code initial V3 est protégé. |
| Super + Entrée | Ouvrir un terminal Ubuntu |
| Super + F | Basculer le plein écran Sway |
| Super + A | Vue d’ensemble et réaffichage des bureaux masqués |
| Super + M / F9 | Revenir à la mosaïque |
| Super + Espace | Basculer la fenêtre active en mode flottant ou mosaïque |
| Ctrl + Maj + T / W | Ouvrir / fermer un terminal Foot configuré par Atelier |
| Ctrl + Maj + Gauche / Droite | Changer l’onglet Sway dans un bureau agent |

Les raccourcis Ctrl + Maj + T et W restent natifs dans Firefox. Le terminal
Code initial des conteneurs V3 conserve son ancienne configuration. Les
terminaux ajoutés depuis le panneau reçoivent la configuration V4.

Le clic droit sur un agent ouvre ses actions. Le clic gauche sélectionne son
bureau. Le double-clic sur l’icône dans la barre de titre maximise ou restaure.
En mode flottant, glisser la partie libre du titre ou tirer un bord à la
souris. Le menu paramètres permet de retrouver les terminaux réduits.

Super correspond au modificateur que TailRemote transmet comme touche Meta
au serveur. macOS ou le navigateur local peut intercepter une combinaison avant
sa transmission. Les actions principales sont disponibles dans le panneau.

La configuration livrée est dans `/opt/atelier/host/shortcuts.conf`. Pour
surcharger une combinaison sans modifier le fichier livré, placer les commandes
`unbindsym` puis `bindsym` dans `/opt/atelier/host/local.conf`, puis recharger
Sway depuis le compte de bureau.

```bash
uid=$(id -u atelier)
sudo -u atelier env XDG_RUNTIME_DIR="/run/user/$uid" \
  systemctl --user show-environment | sed -n 's/^SWAYSOCK=//p'
sudo -u atelier env SWAYSOCK=CHEMIN_AFFICHE swaymsg reload
```
