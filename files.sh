# ─────────────────────────────────────────
# Private files → USB
# ─────────────────────────────────────────
PRIVATE_HOME_FILES=(
    ".ssh"
    ".config/opencode"
    ".local/share/opencode"
    ".config/omniroute"
    ".config/sunshine"
    ".config/kdeconnect"
    ".local/share/metrolist/automatic-backups"
    ".config/YouTube Music/config.json"
    ".config/ytm-player"
    ".zsh_history"
)

PRIVATE_SYSTEM_FILES=(
    "/etc/NetworkManager/system-connections"
)

# ─────────────────────────────────────────
# Public files → dotfiles repo
# Each entry: "<src-relative-to-HOME> <dest-folder-in-dotfiles/home>"
# ─────────────────────────────────────────
PUBLIC_HOME_FILES=(
    ".config/btop                             btop"
    ".config/discover_overlay/config.ini      discord"
    ".gtkrc-2.0                               gtk"
    ".config/gtk-3.0                          gtk"
    ".config/gtk-4.0                          gtk"
    ".config/xsettingsd                       gtk"
    ".config/hypr                             hypr"
    ".config/i3                               i3"
    ".config/fastfetch                        fastfetch"
    ".config/kitty                            kitty"
    ".config/matugen                          matugen"
    ".config/nvim                             nvim"
    ".config/nwg-displays                     nwg"
    ".config/qt5ct                            qt"
    ".config/qt6ct                            qt"
    ".config/quickshell                       quickshell"
    ".config/rog                              rog"
    ".config/skwd-wall-v2                     skwd"
    ".config/waybar                           waybar"
    ".config/brave-flags.conf                 brave"
    ".config/mimeapps.list                    desktop"
    ".icons                                   cursor"
    ".zshrc                                   zsh"
    ".p10k.zsh                                zsh"
    ".gitconfig                               git"
    ".local/bin                               scripts"
    "wallpapers                               wallpapers"
)

# Each entry: "<src-relative-to-SYSTEM>"
PUBLIC_SYSTEM_FILES=(
    "/etc/default/grub"
    "/boot/grub/themes"
    "/usr/share/plymouth/themes/proxzima"
    "/etc/sddm.conf"
    "/usr/share/sddm/themes/silent"
    "/usr/share/sddm/faces"
    "/etc/sddm.conf.d"
    "/etc/pacman.conf"
)
