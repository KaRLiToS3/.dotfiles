#!/bin/bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "❌ This script must be run as root. Please use sudo." >&2
    exit 1
fi

# Determine the real user's home directory (even when using sudo)
if [ -n "${SUDO_USER:-}" ]; then
    USER_HOME=$(getent passwd "$SUDO_USER" | cut -d: -f6)
else
    USER_HOME="$HOME"
fi

#Enable services
systemctl enable NetworkManager.service
systemctl start NetworkManager.service
systemctl start sshd.service

sleep 2  # Wait for NetworkManager to start

if ! ping -q -w 1 -c 1 8.8.8.8 > /dev/null; then
  echo "❌ No internet connection. Please check your network settings." >&2
  exit 1
fi

# Install pacman packages
read -p "Do you want to install the packages (you will be prompted to choose pacman and/or yay lists)? (y/N) " answer
if [[ "$answer" =~ ^[Yy]$ ]]; then
    if [[ -f $USER_HOME/.dotfiles/pkgs/install.sh ]]; then
        bash $USER_HOME/.dotfiles/pkgs/install.sh
    else
        echo "❌ The file $USER_HOME/.dotfiles/pkgs/install.sh doesn't exist." >&2
    fi
    cp -r $USER_HOME/.dotfiles/pacman/pacman.conf /etc/pacman.conf
fi

# Setup zsh
read -p "Do you want to use zsh as the default shell (I recommend doing so)? (y/N) " answer
if [[ "$answer" =~ ^[Yy]$ ]]; then
    sudo -u "$SUDO_USER" chsh -s /bin/zsh
    sudo -u "$SUDO_USER" env RUNZSH=no sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    echo "✅ Zsh has been set as the default shell for the user $SUDO_USER and root."
fi

shopt -s dotglob nullglob
read -p "Do you want to create all links to the files in the .dotfiles? WARNING: All previous config files will be removed (y/N) " answer
if [[ "$answer" =~ ^[Yy]$ ]]; then

    echo "Removing the old files and linking to new ones..."

    # Remove old dotfiles and link new ones, excluding .git and going 1 depth in folders
    for dir in "$USER_HOME"/.dotfiles/.*; do
        basename=${dir##*/}
        
        # Skip . .. and .git* directories
        [[ "$basename" == "." || "$basename" == ".." || "$basename" == .git* ]] && continue

        if [[ -d "$dir" ]]; then
            # Create target directory once
            mkdir -p "$USER_HOME/$basename"
            
            for folder in "$dir"/*; do
                # Skip if folder doesn't exist (due to nullglob in empty dirs)
                [[ -e "$folder" ]] || continue
                
                # Use parameter expansion instead of basename command
                fname=${folder##*/}
                
                echo "Removing $USER_HOME/$basename/$fname..."
                rm -rf "$USER_HOME/$basename/$fname"
                echo "Linking $folder to $USER_HOME/$basename/$fname"
                ln -sf "$folder" "$USER_HOME/$basename/$fname"
            done
        else
            echo "Removing $USER_HOME/$basename..."
            rm -f "$USER_HOME/$basename"
            echo "Linking $dir to $USER_HOME/$basename"
            ln -sf "$dir" "$USER_HOME/$basename"
        fi
    done

    # fontconfig >= 2.19 no longer reads ~/.fonts. Link file by file: a .local/
    # folder in the repo would make the loop above delete ~/.local/share
    mkdir -p "$USER_HOME/.local/share/fonts"
    for font in "$USER_HOME"/.dotfiles/.fonts/*; do
        ln -sf "$font" "$USER_HOME/.local/share/fonts/"
    done

    #Change ownership of the .dotfiles directory
    chown -R "$SUDO_USER":"$SUDO_USER" "$USER_HOME"

    # Waybar's hover-bridge module is compiled, not tracked
    sudo -u "$SUDO_USER" make -C "$USER_HOME/.dotfiles/.config/waybar/hover-bridge"
fi
shopt -u dotglob nullglob

# root setup
read -p "Do you want to copy the files for the root user? (y/N) " answer
if [[ "$answer" =~ ^[Yy]$ ]]; then
    echo "Installing oh-my-zsh for root user..."
    chsh -s /bin/zsh
    env RUNZSH=no sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"

    echo "Copying files to root user..."
    cp -r $USER_HOME/.dotfiles/.oh-my-zsh/custom /root/.oh-my-zsh/
    cp -r $USER_HOME/.dotfiles/.zsh /root/
    cp -r $USER_HOME/.dotfiles/.p10k.zsh /root/
    cp -r $USER_HOME/.dotfiles/.zshrc /root/
fi

# --- CHECK AUDIO PROFILE ---
read -p "Do you want to setup audio profile? (y/N) " answer
if [[ "$answer" =~ ^[Yy]$ ]]; then
    echo "🔊 Checking audio profile..."
    cp $USER_HOME/.dotfiles/audio/alsa-base.conf /etc/modprobe.d/alsa-base.conf
    sudo -u "$SUDO_USER" systemctl --user enable --now pipewire pipewire-pulse wireplumber

    PROFILE="output:analog-stereo+input:analog-stereo"

    sudo -u "$SUDO_USER" pactl list short cards | awk '{print $2}' | while read -r CARD; do
      echo "Applying profile '$PROFILE' to card $CARD"
      if sudo -u "$SUDO_USER" pactl set-card-profile "$CARD" "$PROFILE"; then
        echo "✅ Successfully set profile '$PROFILE' for card $CARD"
      else
        echo "❌ Failed to set profile '$PROFILE' for card $CARD" >&2
      fi
    done

    mkinitcpio -P
fi

# Setup login and desktop environment
read -p "Do you want to setup the login and desktop environment? (y/N) " answer
if [[ "$answer" =~ ^[Yy]$ ]]; then
    if [[ -f $USER_HOME/.dotfiles/sddm/setup.sh ]]; then
        bash $USER_HOME/.dotfiles/sddm/setup.sh
    else
        echo "❌ The file $USER_HOME/.dotfiles/sddm/setup.sh doesn't exist." >&2
    fi
fi

# Thunar setup
read -p "Do you want to setup Thunar? (y/N) " answer
if [[ "$answer" =~ ^[Yy]$ ]]; then
    sudo -u "$SUDO_USER" gsettings set org.gnome.desktop.interface icon-theme 'Tela-circle-red'
fi

#Cusror theme
read -p "Do you want to apply the Bibata Cursor Theme? (y/N) " answer
if [[ "$answer" =~ ^[Yy]$ ]]; then
    if [[ -d /usr/share/icons/Bibata-Modern-Classic ]]; then
        ln -sf /usr/share/icons/Bibata-Modern-Classic /usr/share/icons/default
    else
        echo "❌ Bibata Cursor Theme is not installed. Please install it first." >&2
    fi
fi
echo "✅ Post-installation setup completed successfully."