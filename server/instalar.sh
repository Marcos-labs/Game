#!/usr/bin/env bash
# Prepara el VPS (Debian/Ubuntu): relay + versión web + servicios que arrancan solos.
#
#   ./server/instalar.sh              instala todo y arranca
#   ./server/instalar.sh --sin-web    solo multijugador (mucho más rápido)
#
# Volver a ejecutarlo tras un "git pull" actualiza todo.
set -euo pipefail

DOMAIN="${DOMAIN:-pointy-earthen-museum.ngrok-free.dev}"
PORT="${PORT:-8765}"
GODOT_VERSION="4.7"
WEB=1
[ "${1:-}" = "--sin-web" ] && WEB=0

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
USER_NAME="$(id -un)"
SUDO=""; [ "$(id -u)" = 0 ] || SUDO="sudo"
CACHE="$HOME/.cache/daemon-build"

echo "==> Paquetes"
$SUDO apt-get update -qq
$SUDO apt-get install -y -qq python3 python3-venv curl unzip fontconfig >/dev/null
[ "$WEB" = 0 ] || $SUDO apt-get install -y -qq blender python3-numpy >/dev/null  # los modelos del juego son .blend

echo "==> Servidor"
python3 -m venv "$ROOT/server/.venv"
"$ROOT/server/.venv/bin/pip" install -q -r "$ROOT/server/requirements.txt"

if [ "$WEB" = 1 ]; then
	case "$(uname -m)" in
		x86_64) ARCH=x86_64 ;;
		aarch64) ARCH=arm64 ;;
		*) echo "Arquitectura no soportada: usa --sin-web"; exit 1 ;;
	esac
	BASE="https://github.com/godotengine/godot/releases/download/$GODOT_VERSION-stable"
	GODOT="$CACHE/Godot_v$GODOT_VERSION-stable_linux.$ARCH"
	TEMPLATES="$HOME/.local/share/godot/export_templates/$GODOT_VERSION.stable"
	mkdir -p "$CACHE" "$TEMPLATES"
	if [ ! -x "$GODOT" ]; then
		echo "==> Descargando Godot"
		curl -fL# -o "$CACHE/godot.zip" "$BASE/Godot_v$GODOT_VERSION-stable_linux.$ARCH.zip"
		unzip -qo "$CACHE/godot.zip" -d "$CACHE" && rm "$CACHE/godot.zip"
	fi
	if [ ! -f "$TEMPLATES/web_nothreads_release.zip" ]; then
		echo "==> Descargando plantillas web (más de 1 GB, solo la primera vez)"
		curl -fL# -o "$CACHE/templates.tpz" "$BASE/Godot_v$GODOT_VERSION-stable_export_templates.tpz"
		unzip -qoj "$CACHE/templates.tpz" 'templates/web_nothreads*' 'templates/version.txt' -d "$TEMPLATES"
		rm "$CACHE/templates.tpz"
	fi
	# Godot necesita saber dónde está Blender; la primera apertura crea sus ajustes.
	"$GODOT" --headless --editor --quit --path "$ROOT" >"$CACHE/editor.log" 2>&1 || true
	SETTINGS="$(find "${XDG_CONFIG_HOME:-$HOME/.config}/godot" -name 'editor_settings-4*.tres' -print -quit)"
	[ -n "$SETTINGS" ] || { echo "Godot no ha creado sus ajustes. Mira $CACHE/editor.log"; exit 1; }
	sed -i '/blender_path/d' "$SETTINGS"
	echo "filesystem/import/blender/blender_path = \"$(command -v blender)\"" >>"$SETTINGS"
	echo "==> Compilando la versión web (tarda unos minutos)"
	mkdir -p "$ROOT/build/web" && touch "$ROOT/build/.gdignore"
	rm -f "$ROOT"/build/web/*
	"$GODOT" --headless --path "$ROOT" --import >"$CACHE/import.log" 2>&1 || true
	"$GODOT" --headless --path "$ROOT" --export-release Web "$ROOT/build/web/index.html" >"$CACHE/export.log" 2>&1 || true
	# Godot reescribe los .import al compilar; se restauran para que "git pull" no se atasque.
	git -C "$ROOT" checkout -q -- '*.import' 2>/dev/null || true
	if [ ! -s "$ROOT/build/web/index.pck" ]; then
		echo "Ha fallado la compilación. Mira $CACHE/export.log (¿poca RAM o disco?)"; exit 1
	fi
fi

RELAY="$ROOT/server/.venv/bin/python $ROOT/server/relay.py --host 127.0.0.1 --port $PORT"
[ "$WEB" = 1 ] && RELAY="$RELAY --web $ROOT/build/web"

if [ "${SIN_SERVICIOS:-0}" = 1 ]; then
	echo "Listo. Arranca con: $RELAY"; exit 0
fi

echo "==> Servicios"
unit() { # nombre, descripción, orden
	$SUDO tee "/etc/systemd/system/$1.service" >/dev/null <<UNIT
[Unit]
Description=$2
After=network-online.target
Wants=network-online.target

[Service]
User=$USER_NAME
ExecStart=$3
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
UNIT
	$SUDO systemctl daemon-reload
	$SUDO systemctl enable -q "$1"
	$SUDO systemctl restart "$1"
}
unit daemon-relay "A-Loan relay" "$RELAY"

if command -v ngrok >/dev/null; then
	unit daemon-ngrok "A-Loan tunel ngrok" "$(command -v ngrok) http --url=$DOMAIN $PORT --log=stdout"
	echo "Listo: https://$DOMAIN/health"
	echo "Si no responde: journalctl -u daemon-ngrok -n 30"
else
	echo "Relay en marcha, pero falta ngrok. Instálalo y vuelve a ejecutar este script."
fi
