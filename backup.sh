#!/usr/bin/env bash

# Script para respaldar una instalacion de Arch Linux con Hyprland.
# Guarda configuraciones, paquetes instalados y sube los cambios al repositorio.

REPO_URL="git@github.com:dpatzan2/Arch-linux-hyprland-custom.git"
BACKUP_DIR="$HOME/.dotfiles-repo"

if [[ "${BASH_SOURCE[0]}" == */* ]]; then
  SCRIPT_DIR="${BASH_SOURCE[0]%/*}"
else
  SCRIPT_DIR="."
fi

GREEN="\033[0;32m"
YELLOW="\033[1;33m"
RED="\033[0;31m"
BLUE="\033[0;34m"
RESET="\033[0m"

DRY_RUN=false
SAVED_ITEMS=()
MISSING_ITEMS=()
WARNINGS=()
PUSH_OK=false

CONFIG_DIRS=(
  hypr
  waybar
  wofi
  kitty
  rofi
  dunst
  mako
  swaylock
  nvim
  gtk-3.0
  gtk-4.0
  fastfetch
)

HOME_FILES=(
  .bashrc
  .zshrc
  .bash_profile
  .gitconfig
)

usage() {
  echo "Uso: $0 [--dry-run]"
}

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

record_warning() {
  WARNINGS+=("$1")
  warn "$1"
}

run_cmd() {
  if "$DRY_RUN"; then
    printf "[dry-run] %s\n" "$*"
    return 0
  fi

  "$@"
}

copy_dir() {
  local src="$1"
  local dest="$2"
  local label="$3"

  if [ -d "$src" ]; then
    if "$DRY_RUN"; then
      printf "[dry-run] Copiaria directorio: %s -> %s\n" "$src" "$dest"
      SAVED_ITEMS+=("$label")
      return 0
    fi

    rm -rf "$dest"
    if cp -a "$src" "$dest"; then
      SAVED_ITEMS+=("$label")
    else
      record_warning "No se pudo copiar $label"
    fi
  else
    MISSING_ITEMS+=("$label")
  fi
}

copy_file() {
  local src="$1"
  local dest="$2"
  local label="$3"

  if [ -f "$src" ]; then
    if "$DRY_RUN"; then
      printf "[dry-run] Copiaria archivo: %s -> %s\n" "$src" "$dest"
      SAVED_ITEMS+=("$label")
      return 0
    fi

    if [ -e "$dest" ] && [ "$src" -ef "$dest" ]; then
      SAVED_ITEMS+=("$label")
      return 0
    fi

    if cp -a "$src" "$dest"; then
      SAVED_ITEMS+=("$label")
    else
      record_warning "No se pudo copiar $label"
    fi
  else
    MISSING_ITEMS+=("$label")
  fi
}

write_readme() {
  local readme="$BACKUP_DIR/README.md"
  local backup_date
  local backup_host
  local fetch_output

  if "$DRY_RUN"; then
    printf "[dry-run] Generaria %s\n" "$readme"
    SAVED_ITEMS+=("README.md")
    return 0
  fi

  backup_date="$(date '+%Y-%m-%d %H:%M:%S %Z')"
  backup_host="$(hostname 2>/dev/null || echo desconocido)"

  if command -v fastfetch >/dev/null 2>&1; then
    fetch_output="$(fastfetch --logo none --pipe false 2>/dev/null || fastfetch 2>/dev/null || true)"
  elif command -v neofetch >/dev/null 2>&1; then
    fetch_output="$(neofetch --stdout 2>/dev/null || neofetch 2>/dev/null || true)"
  else
    fetch_output="fastfetch/neofetch no esta instalado."
  fi

  {
    echo "# Arch Linux Hyprland Backup"
    echo
    echo "- Fecha del backup: $backup_date"
    echo "- Hostname: $backup_host"
    echo
    echo "## Informacion del sistema"
    echo
    echo '```text'
    printf "%s\n" "$fetch_output"
    echo '```'
    echo
    echo "## Restaurar desde cero"
    echo
    echo "1. Instala Arch Linux y entra al usuario donde quieres restaurar la configuracion."
    echo "2. Instala Git y OpenSSH si no estan instalados:"
    echo
    echo '```bash'
    echo "sudo pacman -S --needed git openssh"
    echo '```'
    echo
    echo "3. Configura tu llave SSH con acceso a GitHub."
    echo "4. Clona este repositorio:"
    echo
    echo '```bash'
    echo "git clone $REPO_URL ~/.dotfiles-repo"
    echo '```'
    echo
    echo "5. Entra al repositorio:"
    echo
    echo '```bash'
    echo "cd ~/.dotfiles-repo"
    echo '```'
    echo
    echo "6. Da permisos de ejecucion al script de restauracion:"
    echo
    echo '```bash'
    echo "chmod +x restore.sh"
    echo '```'
    echo
    echo "7. Ejecuta la restauracion:"
    echo
    echo '```bash'
    echo "./restore.sh"
    echo '```'
    echo
    echo "8. Reinicia Hyprland o haz reboot para aplicar los cambios."
  } >"$readme"

  if [ $? -eq 0 ]; then
    SAVED_ITEMS+=("README.md")
  else
    record_warning "No se pudo generar README.md"
  fi
}

print_summary() {
  echo
  info "Resumen del backup"

  if [ "${#SAVED_ITEMS[@]}" -gt 0 ]; then
    ok "Guardado:"
    printf "  ${GREEN}- %s${RESET}\n" "${SAVED_ITEMS[@]}"
  else
    warn "No se guardaron archivos ni carpetas."
  fi

  if [ "${#MISSING_ITEMS[@]}" -gt 0 ]; then
    warn "No existia:"
    printf "  ${YELLOW}- %s${RESET}\n" "${MISSING_ITEMS[@]}"
  fi

  if [ "${#WARNINGS[@]}" -gt 0 ]; then
    error "Avisos:"
    printf "  ${RED}- %s${RESET}\n" "${WARNINGS[@]}"
  fi

  if "$DRY_RUN"; then
    warn "Dry-run activo: no se hicieron cambios reales."
  elif "$PUSH_OK"; then
    ok "Push exitoso."
  else
    error "El push no fue exitoso."
  fi
}

for arg in "$@"; do
  case "$arg" in
    --dry-run)
      DRY_RUN=true
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      error "Argumento no reconocido: $arg"
      usage
      exit 1
      ;;
  esac
done

if "$DRY_RUN"; then
  warn "Modo dry-run: solo se mostrara lo que se haria."
fi

if [ ! -d "$BACKUP_DIR" ]; then
  info "Clonando repositorio en $BACKUP_DIR"
  if ! run_cmd git clone "$REPO_URL" "$BACKUP_DIR"; then
    record_warning "No se pudo clonar el repositorio."
  fi
elif [ -d "$BACKUP_DIR/.git" ]; then
  info "Actualizando repositorio en $BACKUP_DIR"
  if ! run_cmd git -C "$BACKUP_DIR" pull; then
    record_warning "No se pudo hacer git pull."
  fi
else
  record_warning "$BACKUP_DIR existe, pero no parece ser un repositorio Git."
fi

if [ -d "$BACKUP_DIR" ] || "$DRY_RUN"; then
  run_cmd mkdir -p "$BACKUP_DIR/config" "$BACKUP_DIR/home" "$BACKUP_DIR/packages"

  for dir in "${CONFIG_DIRS[@]}"; do
    copy_dir "$HOME/.config/$dir" "$BACKUP_DIR/config/$dir" "~/.config/$dir"
  done

  for file in "${HOME_FILES[@]}"; do
    copy_file "$HOME/$file" "$BACKUP_DIR/home/$file" "~/$file"
  done

  copy_file "$SCRIPT_DIR/backup.sh" "$BACKUP_DIR/backup.sh" "backup.sh"
  copy_file "$SCRIPT_DIR/restore.sh" "$BACKUP_DIR/restore.sh" "restore.sh"

  if "$DRY_RUN"; then
    printf "[dry-run] Generaria %s\n" "$BACKUP_DIR/packages/pkglist.txt"
    printf "[dry-run] Generaria %s\n" "$BACKUP_DIR/packages/aur-pkglist.txt"
    SAVED_ITEMS+=("packages/pkglist.txt" "packages/aur-pkglist.txt")
  else
    if pacman -Qqe >"$BACKUP_DIR/packages/pkglist.txt"; then
      SAVED_ITEMS+=("packages/pkglist.txt")
    else
      record_warning "No se pudo generar packages/pkglist.txt"
    fi

    if pacman -Qqem >"$BACKUP_DIR/packages/aur-pkglist.txt"; then
      SAVED_ITEMS+=("packages/aur-pkglist.txt")
    else
      record_warning "No se pudo generar packages/aur-pkglist.txt"
    fi
  fi

  write_readme

  if "$DRY_RUN"; then
    printf "[dry-run] Ejecutaria git add -A en %s\n" "$BACKUP_DIR"
    printf "[dry-run] Ejecutaria git commit con mensaje: backup: %s\n" "$(date '+%Y-%m-%d %H:%M')"
    printf "[dry-run] Ejecutaria git push\n"
  elif [ -d "$BACKUP_DIR/.git" ]; then
    if ! git -C "$BACKUP_DIR" add -A; then
      record_warning "No se pudo ejecutar git add."
    fi

    if git -C "$BACKUP_DIR" diff --cached --quiet; then
      warn "No hay cambios nuevos para commitear."
    elif ! git -C "$BACKUP_DIR" commit -m "backup: $(date '+%Y-%m-%d %H:%M')"; then
      record_warning "No se pudo crear el commit."
    fi

    if git -C "$BACKUP_DIR" push; then
      PUSH_OK=true
    else
      record_warning "No se pudo hacer git push."
    fi
  fi
else
  record_warning "No se puede continuar porque $BACKUP_DIR no existe."
fi

print_summary
