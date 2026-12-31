#!/bin/bash

TO_DISK=

# Root or not?

if [ "$EUID" -ne 0 ]
    then echo -e "Please run the installer with administrative permissions (using root).\nBitte führen Sie den Installer mit Administratorrechten aus.\nSvp, exécutez l'installateur en tant qu'administrateur."
    exit
fi

# Eligible or not?

export InstallerRequirements_BootMode=
export InstallerRequirements_BootMode_Judgement=
export InstallerRequirements_Memory=
export InstallerRequirements_Memory_Judgement=
export InstallerRequirements_BootMode=
export InstallerRequirements_JudgementScore=0
export InstallerRequirements_CanInstall=no

# Get system information

## BootMode

if [[ -d /sys/firmware/efi ]]; then
    InstallerRequirements_BootMode=UEFI
    InstallerRequirements_JudgementScore=$((InstallerRequirements_JudgementScore + 1))
    InstallerRequirements_BootMode_Judgement="GOOD"
else
    InstallerRequirements_BootMode=BIOS
    InstallerRequirements_BootMode_Judgement="BAD"
fi

## Memory

InstallerRequirements_Memory=$(free --giga | awk '/^Mem:/{print $2}')
if [[ $InstallerRequirements_Memory -gt 3 ]]; then
    if [[ $InstallerRequirements_Memory -gt 7 ]]; then
        InstallerRequirements_JudgementScore=$((InstallerRequirements_JudgementScore + 4))
        InstallerRequirements_Memory_Judgement="GOOD"
    else
        InstallerRequirements_JudgementScore=$((InstallerRequirements_JudgementScore + 2))
        InstallerRequirements_Memory_Judgement="OK"
    fi
else
        InstallerRequirements_Memory_Judgement="BAD"
fi


# Get language

case $(gum choose --header "Language / Langue / Sprache / Idioma:" --label-delimiter=":" "English:en" "Schweizer Hochdeutsch:de_CH" "Bundesdeutsch (DE):de_DE" "Français:fr") in #"Debug from source"
    "en")
        source /Arctine/Library/Translations/GumpackNG/install/en.arctinelocale
    ;;
    "fr")
        source /Arctine/Library/Translations/GumpackNG/install/fr.arctinelocale
    ;;
    "de_CH")
        source /Arctine/Library/Translations/GumpackNG/install/de_CH.arctinelocale
    ;;
    "de_DE")
        source /Arctine/Library/Translations/GumpackNG/install/de_DE.arctinelocale
    ;;
    "es")
        source /Arctine/Library/Translations/GumpackNG/install/es.arctinelocale
    ;;
    *)
        exit 1
    ;;
esac

checkrequirements() {
    ## Check if installation is even possible

    case $InstallerRequirements_JudgementScore in
        3|5)
            InstallerRequirements_CanInstall=yes
        ;;
        1|2|4)
            InstallerRequirements_CanInstall=no
        ;;
    esac

    gum format -- "# $arlo_GumpackNG_checkrequirements_SystemRequirements" \
        "- $arlo_GumpackNG_checkrequirements_BootedMode: $InstallerRequirements_BootMode ($InstallerRequirements_BootMode_Judgement)" \
        "- $arlo_GumpackNG_checkrequirements_RAM: $InstallerRequirements_Memory $arlo_GumpackNG_checkrequirements_GB ($InstallerRequirements_Memory_Judgement)" \
        "- $arlo_GumpackNG_checkrequirements_Network" \
        "- $arlo_GumpackNG_checkrequirements_20GBFreeStorage"

    case $InstallerRequirements_Memory_Judgement in
        GOOD)
            echo "$arlo_GumpackNG_checkrequirements_Judgement_Memory_Good ($InstallerRequirements_Memory $arlo_GumpackNG_checkrequirements_GB > 8 $arlo_GumpackNG_checkrequirements_GB)"
        ;;
        OK)
            arlo_GumpackNG_checkrequirements_Judgement_Memory_Ok
        ;;
        BAD)
            echo "$arlo_GumpackNG_checkrequirements_Judgement_Memory_Bad"
        ;;
    esac

    case $InstallerRequirements_BootMode_Judgement in
        GOOD)
            echo "$arlo_GumpackNG_checkrequirements_Judgement_Boot_Good"
        ;;
        BAD)
            echo "$arlo_GumpackNG_checkrequirements_Judgement_Boot_Bad"
        ;;
    esac

    case $InstallerRequirements_CanInstall in
        yes)
            case $(gum choose --header "$arlo_GumpackNG_checkrequirements_Accept" "$arlo_GumpackNG_Yes" "$arlo_GumpackNG_No") in
                "$arlo_GumpackNG_Yes")
                    true
                ;;
                "$arlo_GumpackNG_No")
                    exit 1
                ;;
            esac
        ;;
        no)
            echo "$arlo_GumpackNG_checkrequirements_Fail"
            read -rp "$arlo_GumpackNG_checkrequirements_Fail_EnterToExit"
            exit 1
        ;;
    esac
}

diskselect() {
    TO_DISK=$(zenity --forms --add-list Disks --list-values="$(lsblk -pdno NAME | while IFS= read -r line; do echo "${line}|"; done | tr -d '\n' | sed 's/|$//')" --text "Select disk to install ArctineOS") || exit 1
    export TO_DISK
}

askforconfirm() {
    if zenity --question --text="Confirm installation to $TO_DISK? All data on the selected disk will be wiped."; then
        true
    else
        exit 1
    fi
}

installation() {
    sudo bootc install to-disk "$TO_DISK" \
      --wipe \
      --filesystem btrfs \
      --bootloader systemd \
      --composefs-backend \
      --karg=rhgb \
      --source-imgref docker://ghcr.io/arctinelabs/arctineos:latest \
      --target-imgref ghcr.io/arctinelabs/arctineos:latest | while IFS= read -r line; do echo "# $line"; done | zenity --progress --title="Installing to $TO_DISK..." --pulsate
}

askforreboot() {
    if zenity --question --text="$arlo_GumpackNG_Installation_End_Header" --ok-label="" --cancel-label=""; then
        reboot
    else
        exit
    fi
}

checkrequirements
diskselect
askforconfirm
installation
askforreboot
