# Some contents of this code have been borrowed from bootcrew/mono at https://github.com/bootcrew/mono/blob/main/arch/Containerfile, that being licensed under the Apache 2.0 license.

# Copy airootfs and Milanium to target for building
FROM scratch AS ctx

# Copy scripts, airootfs and Milanium
COPY scripts /scripts
COPY airootfs /airootfs
COPY arctine-pkg /milanium
COPY packages.x86_64 /packagelist.x64

# Arch Linux itself
FROM quay.io/archlinux/archlinux:latest AS base

FROM base AS system

# bootc packages obtained from https://github.com/distrolabs/ABBoC
COPY --from=ghcr.io/distrolabs/abboc:latest /pkgout /bootcpkgs
RUN grep "= */var" /etc/pacman.conf | sed "/= *\/var/s/.*=// ; s/ //" | xargs -n1 sh -c 'mkdir -p "/usr/lib/sysimage/$(dirname $(echo $1 | sed "s@/var/@@"))" && mv -v "$1" "/usr/lib/sysimage/$(echo "$1" | sed "s@/var/@@")"' '' && \
    sed -i -e "/= *\/var/ s/^#//" -e "s@= */var@= /usr/lib/sysimage@g" -e "/DownloadUser/d" /etc/pacman.conf

## THIS HAS BEEN TAKEN FROM https://github.com/bootcrew/mono/pull/9
# Remove NoExtract rules, otherwise no additional languages and help pages can be installed
# See https://gitlab.archlinux.org/archlinux/archlinux-docker/-/blob/master/pacman-conf.d-noextract.conf?ref_type=heads
RUN sed -i 's/^[[:space:]]*NoExtract/#&/' /etc/pacman.conf

RUN pacman -Syu --noconfirm

RUN --mount=type=tmpfs,dst=/tmp --mount=type=cache,dst=/usr/lib/sysimage/cache/pacman pacman -Sy glibc --noconfirm

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    pacman -Sy --noconfirm $(cat /ctx/packagelist.x64)

RUN pacman -U --noconfirm /bootcpkgs/*.pkg.tar.zst \
    && rm -rf /bootcpkgs

COPY --from=ctx /milanium /milanium
COPY --from=ctx /airootfs /airootfs

WORKDIR /milanium
RUN chown -Rv nobody:nobody /milanium

USER nobody

RUN makepkg -d --noconfirm

USER root
RUN pacman -U --noconfirm ./milanium*.pkg.tar.zst

WORKDIR /centrum
RUN chown -Rv nobody:nobody /centrum

USER nobody
RUN git clone https://github.com/ArctineLabs/Centrum.git .
RUN makepkg -d --noconfirm

USER root
RUN pacman -U --noconfirm ./centrum*.pkg.tar.zst

RUN --mount=type=tmpfs,dst=/tmp --mount=type=tmpfs,dst=/root \
    --mount=type=bind,from=ctx,source=/,target=/ctx \
    /ctx/scripts/initramfs.sh

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    sed -i 's|^HOME=.*|HOME=/var/home|' "/etc/default/useradd" && \
    /ctx/scripts/bootc-rootfs.sh

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    /ctx/scripts/extra.sh

RUN git clone 

ARG CODENAME
ARG MAJOR_VERSION

RUN echo -e "\nIMAGE_VERSION=$(date +%y.%m)" >> /Arctine/Filesystem/Replace/usr/lib/os-release && \
    echo "VERSION_ID=$(date +%y.%m)" >> /Arctine/Filesystem/Replace/usr/lib/os-release && \
    echo "CODENAME=${CODENAME}" >> /Arctine/Filesystem/Replace/usr/lib/os-release

RUN source /Arctine/Filesystem/Replace/usr/lib/os-release && \
    sed -i "s|^PRETTY_NAME=.*|PRETTY_NAME=\"ArctineOS ${VERSION_ID} ${CODENAME}\"|" /Arctine/Filesystem/Replace/usr/lib/os-release

# Nix
RUN mkdir -p /nix
RUN pacman -S --noconfirm nix
RUN echo -e 'd /var/nix 0755 root root - -\nd /var/nix/store 1775 root root - -' \
    > /usr/lib/tmpfiles.d/nix-storage.conf
# Invoke filesystem file replacements
RUN /Arctine/Scripts/hookhelper filesystem

# Generate initramfs
RUN dracut --force "$(find /usr/lib/modules -maxdepth 1 -type d | grep -v -E "*.img" | tail -n 1)/initramfs.img"

# Enable the nix daemon and mount
RUN systemctl enable nix.mount nix-daemon.service

# Homebrew
COPY --from=ghcr.io/ublue-os/brew:latest /system_files /
RUN --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /usr/bin/systemctl preset brew-setup.service && \
    /usr/bin/systemctl preset brew-update.timer && \
    /usr/bin/systemctl preset brew-upgrade.timer

# Cleanup
WORKDIR /
RUN pacman -R mkinitcpio mkinitcpio-archiso --noconfirm
RUN rm -rfv /milanium /airootfs /centrum

# Permission setting
RUN echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/10-wheel && \
    chmod 440 /etc/sudoers.d/10-wheel && \
    visudo -c

RUN chmod 644 /usr/share/gnome-background-properties/spookymonth.xml
RUN chmod 644 /usr/share/gnome-background-properties/kariya.xml
RUN chmod 644 /usr/share/gnome-background-properties/samichlaus.xml

RUN chmod 4755 /usr/bin/newgidmap && \
    chmod 4755 /usr/bin/newuidmap

# Hopes and prayers to end GSConnect's complaints, and other mountfooleries.
RUN printf 'd /var/usrlocal/share 0755 root root -\nL /var/usrlocal/share/glib-2.0 - - - - /usr/share/glib-2.0\n' \
    > /usr/lib/tmpfiles.d/arctine-glib.conf

# Locale generation
RUN locale-gen

# Enabling Network Manager
RUN /usr/bin/systemctl enable NetworkManager

# Fixing resolv.conf permissions
RUN chmod 644 /etc/resolv.conf

# Making installer executable
RUN chmod +x /Arctine/GumpackNG/*.sh

# Fixes
## Distrobox create
RUN sudo sed -i 's/rslave=":rslave"/rslave=",rslave"/' /usr/bin/distrobox-create

# Either to be fixed, or to be completely removed.
# RUN mkdir -p /usr/lib/bootupd/updates /usr/lib/bootupd/components /boot/efi /boot/grub
# RUN if [ -d /usr/share/grub ]; then cp -r /usr/share/grub/* /boot/grub/ || true; fi
# RUN mkdir -p /run 
# RUN --mount=type=tmpfs,dst=/tmp bootupctl backend generate-update-metadata /

LABEL \
    org.opencontainers.image.title="ArctineOS" \
    org.opencontainers.image.description="ArctineOS - simple, opinionated, easy" \
    org.opencontainers.image.url="https://arctine.rootsource.cc/OS" \
    org.opencontainers.image.source="https://github.com/ArctineLabs/OS" \
    org.opencontainers.image.licenses="GPL-3.0-or-later" \
    containers.bootc="1"

RUN bootc container lint
