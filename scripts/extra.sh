#!/usr/bin/env bash

# Made by Arctine Laboratories, for ArctineOS. Licensed under GPL together with ArctineOS!
# 
# Copyright 2026 Arctine Laboratories

set -xeuo pipefail

# git clone https://aur.archlinux.org/yay-bin.git
# 
# pushd yay-bin/
# 	# shellcheck disable=SC1091
# 	source PKGBUILD
# 	# shellcheck disable=SC2154
# 	pacman -S "${depends[@]}" base-devel --noconfirm --needed
# 	chown nobody:nobody -Rv .
# 	sudo -u nobody makepkg -sr
# 	pacman -Uv ./"yay"*.pkg.tar.zst --noconfirm
# popd
# 
# yay -S --noconfirm libselinux

git clone https://github.com/GustavoWidman/nautilus-open-in-ptyxis.git; pushd nautilus-open-in-ptyxis
	chmod +x install.sh
	yes n | ./install.sh || true
popd

