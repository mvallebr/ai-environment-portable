#!/bin/sh
# Telegram Desktop (flatpak) sem o falso positivo de "Screen Reader mode".
#
# Causa: o flatpak sempre injeta AT_SPI_BUS_ADDRESS apontando para o proxy de
# acessibilidade (/run/flatpak/at-spi-bus). O Qt entao reporta
# QAccessible::isActive() == true e o Telegram liga o modo leitor de tela, mesmo
# sem nenhum leitor de tela em execucao.
# Upstream: https://github.com/telegramdesktop/tdesktop/issues/30511
#
# `flatpak override --env=AT_SPI_BUS_ADDRESS=` NAO resolve: o flatpak reescreve a
# variavel depois do override. O unset precisa rodar dentro do sandbox, e o
# Exec do .desktop precisa apontar para este wrapper em vez do flatpak run
# direto (com DBusActivatable=false, senao o D-Bus ativa o app pelo caminho
# antigo e o wrapper e ignorado).
set -e

FLATPAK_APP="${TELEGRAM_FLATPAK_APP:-org.telegram.desktop}"
BIN_IN_SANDBOX="${TELEGRAM_BIN_IN_SANDBOX:-/app/bin/Telegram}"

exec flatpak run --branch=stable --arch=x86_64 --command=sh "$FLATPAK_APP" -c \
	'unset AT_SPI_BUS_ADDRESS; exec "$0" "$@"' "$BIN_IN_SANDBOX" "$@"
