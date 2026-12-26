#!/bin/bash
set -e

if [ "$#" -lt 2 ]; then
    echo "Uso: sudo ./crea_usb_win11.sh /percorso/Win11.iso /dev/sdX [cartella_driver_inf]"
    echo "Esempio: sudo ./crea_usb_win11.sh ~/Scaricati/Win11_24H2_Italian_x64.iso /dev/sdb"
    exit 1
fi

ISO_PATH="$1"
USB_DEV="$2"
DRIVERS_DIR="${3:-}"
EXE_PATH="/home/${SUDO_USER:-$USER}/win_post_setup/target/x86_64-pc-windows-gnu/release/win_post_setup.exe"
MOUNT_POINT="/mnt/win11_usb_build"

if [ ! -f "$ISO_PATH" ]; then
    echo "Errore: File ISO non trovato in $ISO_PATH"
    exit 1
fi

if [ ! -b "$USB_DEV" ]; then
    echo "Errore: Dispositivo USB $USB_DEV non valido."
    exit 1
fi

if [ ! -f "$EXE_PATH" ]; then
    echo "Errore: Eseguibile win_post_setup.exe non trovato in $EXE_PATH"
    exit 1
fi

echo "========================================================"
echo "ATTENZIONE: Tutti i dati su $USB_DEV verranno CANCELLATI!"
echo "Dispositivo selezionato:"
lsblk "$USB_DEV"
echo "========================================================"
read -p "Digita 'SI' per continuare: " CONFIRM
if [ "$CONFIRM" != "SI" ]; then
    echo "Operazione annullata."
    exit 0
fi

echo "=== 1. Installazione tool necessari su Manjaro ==="
pacman -S --needed --noconfirm p7zip parted ntfs-3g

echo "=== 2. Partizionamento GPT e formattazione NTFS di $USB_DEV ==="
umount "${USB_DEV}"* 2>/dev/null || true
parted -s "$USB_DEV" mklabel gpt
parted -s "$USB_DEV" mkpart primary ntfs 1MiB 100%
parted -s "$USB_DEV" set 1 msftdata on
sleep 2

USB_PART="${USB_DEV}1"
if [[ "$USB_DEV" == *"nvme"* ]] || [[ "$USB_DEV" == *"mmcblk"* ]]; then
    USB_PART="${USB_DEV}p1"
fi

mkfs.ntfs -f -L "WIN11_AUTO" "$USB_PART"

echo "=== 3. Montaggio chiavetta ed estrazione ISO Windows 11 ==="
mkdir -p "$MOUNT_POINT"
mount "$USB_PART" "$MOUNT_POINT"
7z x "$ISO_PATH" -o"$MOUNT_POINT" -y

echo "=== 4. Generazione autounattend.xml (Zero-Touch + Bypass TPM/RAM) ==="
cat << 'XML_EOF' > "$MOUNT_POINT/autounattend.xml"
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend">
    <settings pass="windowsPE">
        <component name="Microsoft-Windows-International-Core-WinPE" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
            <SetupUILanguage>
                <UILanguage>it-IT</UILanguage>
            </SetupUILanguage>
            <InputLocale>0410:00000410</InputLocale>
            <SystemLocale>it-IT</SystemLocale>
            <UILanguage>it-IT</UILanguage>
            <UserLocale>it-IT</UserLocale>
        </component>
        <component name="Microsoft-Windows-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
            <RunSynchronous>
                <RunSynchronousCommand wcm:action="add" xmlns:wcm="http://microsoft.com">
                    <Order>1</Order>
                    <Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassTPMCheck /t REG_DWORD /d 1 /f</Path>
                </RunSynchronousCommand>
                <RunSynchronousCommand wcm:action="add" xmlns:wcm="http://microsoft.com">
                    <Order>2</Order>
                    <Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassSecureBootCheck /t REG_DWORD /d 1 /f</Path>
                </RunSynchronousCommand>
                <RunSynchronousCommand wcm:action="add" xmlns:wcm="http://microsoft.com">
                    <Order>3</Order>
                    <Path>reg add HKLM\SYSTEM\Setup\LabConfig /v BypassRAMCheck /t REG_DWORD /d 1 /f</Path>
                </RunSynchronousCommand>
            </RunSynchronous>
            <DiskConfiguration>
                <Disk wcm:action="add" xmlns:wcm="http://microsoft.com">
                    <DiskID>0</DiskID>
                    <WillWipeDisk>true</WillWipeDisk>
                    <CreatePartitions>
                        <CreatePartition wcm:action="add">
                            <Order>1</Order>
                            <Type>EFI</Type>
                            <Size>260</Size>
                        </CreatePartition>
                        <CreatePartition wcm:action="add">
                            <Order>2</Order>
                            <Type>MSR</Type>
                            <Size>16</Size>
                        </CreatePartition>
                        <CreatePartition wcm:action="add">
                            <Order>3</Order>
                            <Type>Primary</Type>
                            <Extend>true</Extend>
                        </CreatePartition>
                    </CreatePartitions>
                    <ModifyPartitions>
                        <ModifyPartition wcm:action="add">
                            <Order>1</Order>
                            <PartitionID>1</PartitionID>
                            <Format>FAT32</Format>
                            <Label>System</Label>
                        </ModifyPartition>
                        <ModifyPartition wcm:action="add">
                            <Order>2</Order>
                            <PartitionID>3</PartitionID>
                            <Format>NTFS</Format>
                            <Label>Windows</Label>
                        </ModifyPartition>
                    </ModifyPartitions>
                </Disk>
            </DiskConfiguration>
            <ImageInstall>
                <OSImage>
                    <InstallTo>
                        <DiskID>0</DiskID>
                        <PartitionID>3</PartitionID>
                    </InstallTo>
                    <InstallFrom>
                        <MetaData wcm:action="add">
                            <Key>/IMAGE/NAME</Key>
                            <Value>Windows 11 Pro</Value>
                        </MetaData>
                    </InstallFrom>
                </OSImage>
            </ImageInstall>
            <UserData>
                <AcceptEula>true</AcceptEula>
                <ProductKey>
                    <Key>VK7JG-NPHTM-C97JM-9MPGT-3V66T</Key>
                </ProductKey>
            </UserData>
        </component>
    </settings>
    <settings pass="oobeSystem">
        <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
            <OOBE>
                <HideEULAPage>true</HideEULAPage>
                <HideOEMRegistrationScreen>true</HideOEMRegistrationScreen>
                <HideOnlineAccountScreens>true</HideOnlineAccountScreens>
                <HideWirelessSetupInOOBE>true</HideWirelessSetupInOOBE>
                <ProtectYourPC>3</ProtectYourPC>
            </OOBE>
            <UserAccounts>
                <LocalAccounts>
                    <LocalAccount wcm:action="add">
                        <Password>
                            <Value></Value>
                            <PlainText>true</PlainText>
                        </Password>
                        <Name>Admin</Name>
                        <Group>Administrators</Group>
                    </LocalAccount>
                </LocalAccounts>
            </UserAccounts>
            <AutoLogon>
                <Enabled>true</Enabled>
                <Username>Admin</Username>
                <Password>
                    <Value></Value>
                    <PlainText>true</PlainText>
                </Password>
            </AutoLogon>
            <FirstLogonCommands>
                <SynchronousCommand wcm:action="add" xmlns:wcm="http://microsoft.com">
                    <Order>1</Order>
                    <CommandLine>C:\Windows\Setup\Scripts\win_post_setup.exe --unattended</CommandLine>
                    <Description>Avvio automatico Post-Setup Rust</Description>
                </SynchronousCommand>
            </FirstLogonCommands>
        </component>
    </settings>
</unattend>
XML_EOF

echo "=== 5. Copia di win_post_setup.exe nella cartella OEM ==="
OEM_DIR="$MOUNT_POINT/sources/\$OEM\$/\$\$/Setup/Scripts"
mkdir -p "$OEM_DIR"
cp "$EXE_PATH" "$OEM_DIR/win_post_setup.exe"

if [ -n "$DRIVERS_DIR" ] && [ -d "$DRIVERS_DIR" ]; then
    echo "=== 6. Copia dei driver estratti (.inf) in \$WinPEDriver\$ ==="
    mkdir -p "$MOUNT_POINT/\$WinPEDriver\$"
    cp -r "$DRIVERS_DIR/." "$MOUNT_POINT/\$WinPEDriver\$/"
fi

echo "=== 7. Sincronizzazione e smontaggio sicuro ==="
sync
umount "$MOUNT_POINT"
rmdir "$MOUNT_POINT"

echo ""
echo "========================================================"
echo "CHIAVETTA USB PRONTA!"
echo "Avvia il PC target da USB: Windows 11 verra' installato,"
echo "configurato e aggiornato senza alcun clic."
echo "========================================================"
