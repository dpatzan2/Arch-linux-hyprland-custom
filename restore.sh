#!/usr/bin/env bash

# Script para restaurar una instalacion de Arch Linux con Hyprland.
# Instala paquetes y copia configuraciones guardadas en el repositorio.

REPO_URL="git@github.com:dpatzan2/Arch-linux-hyprland-custom.git"
BACKUP_DIR="$HOME/.dotfiles-repo"

GREEN="\033[0;32m"
YELLOW="\033[1;33m"
RED="\033[0;31m"
BLUE="\033[0;34m"
RESET="\033[0m"

info() {
  printf "${BLUE}%s${RESET}\n" "$1"
}

ok() {
  printf "${GREEN}%s${RESET}\n" "$1"
}

warn() {
  printf "${YELLOW}%s${RESET}\n" "$1"
}

error() {
  printf "${RED}%s${RESET}\n" "$1"
}

run_or_warn() {
  local message="$1"
  shift

  if "$@"; then
    ok "$message"
    return 0
  fi

  error "Fallo: $message"
  return 1
}

if [ ! -d "$BACKUP_DIR" ]; then
  info "Clonando repositorio en $BACKUP_DIR"
  if ! git clone "$REPO_URL" "$BACKUP_DIR"; then
    error "No se pudo clonar el repositorio. Se intentara continuar si hay archivos locales."
  fi
elif [ -d "$BACKUP_DIR/.git" ]; then
  info "Repositorio ya clonado. Actualizando cambios."
  if ! git -C "$BACKUP_DIR" pull; then
    warn "No se pudo actualizar el repositorio. Se usara la copia local."
  fi
else
  warn "$BACKUP_DIR existe, pero no parece ser un repositorio Git."
fi

if [ ! -d "$BACKUP_DIR" ]; then
  error "No existe $BACKUP_DIR. No hay datos para restaurar."
  exit 1
fi

if [ -f "$BACKUP_DIR/packages/pkglist.txt" ]; then
  info "Instalando paquetes de pacman."
  if ! sudo pacman -S --needed - <"$BACKUP_DIR/packages/pkglist.txt"; then
    error "No se pudieron instalar todos los paquetes de pacman."
  fi
else
  warn "No existe packages/pkglist.txt. Se omite pacman."
fi

if [ -f "$BACKUP_DIR/packages/aur-pkglist.txt" ]; then
  if command -v yay >/dev/null 2>&1; then
    info "Instalando paquetes AUR con yay."
    if ! yay -S --needed - <"$BACKUP_DIR/packages/aur-pkglist.txt"; then
      error "No se pudieron instalar todos los paquetes AUR con yay."
    fi
  elif command -v paru >/dev/null 2>&1; then
    info "Instalando paquetes AUR con paru."
    if ! paru -S --needed - <"$BACKUP_DIR/packages/aur-pkglist.txt"; then
      error "No se pudieron instalar todos los paquetes AUR con paru."
    fi
  else
    warn "No se encontro yay ni paru. Instala un helper AUR y luego instala packages/aur-pkglist.txt."
  fi
else
  warn "No existe packages/aur-pkglist.txt. Se omite AUR."
fi

if [ -d "$BACKUP_DIR/config" ]; then
  info "Copiando configuraciones a ~/.config/"
  mkdir -p "$HOME/.config"

  shopt -s nullglob dotglob
  for item in "$BACKUP_DIR"/config/*; do
    name="$(basename "$item")"
    dest="$HOME/.config/$name"

    if [ -e "$dest" ] && ! rm -rf "$dest"; then
      error "No se pudo reemplazar ~/.config/$name"
      continue
    fi

    if run_or_warn "Copiado ~/.config/$name" cp -a "$item" "$HOME/.config/"; then
      :
    fi
  done
  shopt -u nullglob dotglob
else
  warn "No existe config/. Se omiten configuraciones."
fi

if [ -d "$BACKUP_DIR/home" ]; then
  info "Copiando archivos al home."

  shopt -s nullglob dotglob
  for item in "$BACKUP_DIR"/home/*; do
    name="$(basename "$item")"
    if run_or_warn "Copiado ~/$name" cp -a "$item" "$HOME/"; then
      :
    fi
  done
  shopt -u nullglob dotglob
else
  warn "No existe home/. Se omiten archivos del home."
fi

ok "Restauracion terminada."
warn "Reinicia Hyprland o haz reboot para aplicar los cambios."
