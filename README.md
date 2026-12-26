# win-zero-touch-rust
Automazione Zero-Touch completa per Windows 10/11 scritta in Rust (egui): cross-compilazione da Linux, chiavetta USB unattended, tweak di registro, installazione app via Chocolatey, Office 2024 e ciclo automatico Windows Update.
# ⚡ Windows 10/11 Zero-Touch Automator (Rust + egui)

Una suite completa per automatizzare da zero l'installazione e la configurazione post-setup di **Windows 10 / Windows 11** partendo da **Manjaro / Arch Linux**.

Il progetto genera un **singolo eseguibile nativo Windows (`.exe`)** scritto in **Rust** con interfaccia grafica **egui**, incorporando risorse (sfondo personalizzato e manifest UAC) e preparando una chiavetta USB avviabile completamente *unattended*.

---

## ✨ Funzionalità Incluse

### 💿 1. Preparazione Chiavetta USB Unattended (`crea_usb_win11.sh`)
- Formattazione automatica GPT + NTFS per supportare file `install.wim` > 4 GB.
- Generazione di **`autounattend.xml`** con:
  - Bypass automatico dei controlli hardware (**TPM 2.0, Secure Boot, RAM**).
  - Partizionamento automatico e installazione silenziosa di **Windows 11 Pro (Italiano)**.
  - Salto completo della schermata OOBE (nessun Account Microsoft richiesto, creazione utente locale `Admin` con AutoLogon).
  - Iniezione automatica dei driver (`.inf`) nella cartella `$WinPEDriver$`.
  - Avvio automatico del configuratore Rust al primo accesso (`--unattended`).

### 🖥️ 2. Eseguibile Nativo Post-Installazione (`win_post_setup.exe`)
Dotato di GUI **egui** (utilizzabile sia manualmente che in modalità silenziosa `--unattended`) e privilegi **Amministratore** integrati:
- 🎨 **Sfondo & Lockscreen:** Applica un'immagine personalizzata (incorporata nel binario `.exe`) su Desktop e Schermata di blocco, disabilitando Windows Spotlight.
- 🌑 **Tema Scuro:** Attiva la Dark Mode per interfaccia di sistema e applicazioni.
- 🖱️ **Menu Contestuale Classico:** Ripristina il menu completo del tasto destro su Windows 11.
- 📂 **Esplora File Avanzato:** Mostra le estensioni dei file, apre su *Questo PC* e aggiunge *Copia in / Sposta in* al menu contestuale.
- 🔒 **Disabilitazione UAC:** Rimuove le richieste di conferma del Controllo Account Utente.
- ⚡ **Risparmio Energetico & Boot:** Disattiva sospensione, ibernazione, spegnimento schermo/disco e imposta il timeout di avvio a 3 secondi.
- 🔍 **Ricerca Pulita:** Disabilita suggerimenti web, Bing e Cortana nella barra di ricerca.
- 🛡️ **Security Health:** Ripristina l'icona di Sicurezza di Windows nella barra delle applicazioni.
- 🧹 **Debloat & Privacy:** Disattiva Copilot, Widget/Notizie, telemetria e rimuove le app preinstallate superflue (Teams, Xbox, Clipchamp, Bing News/Weather).
- 🍫 **Installazione App (Chocolatey):** Installa automaticamente *Google Chrome, Firefox, VLC, K-Lite Codec Pack Mega, 7-Zip, Everything, TeraCopy, Adobe Reader, HWiNFO, Java Runtime*.
- 📦 **Office 2024:** Scarica e avvia l'installer ufficiale Microsoft Click-to-Run (Italiano, x64).
- 🔁 **Ciclo Windows Update Automatico:** Installa tutti gli aggiornamenti tramite `PSWindowsUpdate`, riavvia il sistema se necessario e riprende automaticamente al login tramite Attività Pianificata (`SetupWindowsUpdate`) fino al completamento.

---

## 🛠️ Requisiti e Compilazione su Manjaro / Arch Linux

### 1. Compilare l'eseguibile Windows (`.exe`)
Esegui lo script di setup e cross-compilazione:
```bash
chmod +x progetto.sh
./progetto.sh
```
L'eseguibile compilato verrà salvato in:
`win_post_setup/target/x86_64-pc-windows-gnu/release/win_post_setup.exe`

*(Puoi sostituire `win_post_setup/wallpaper.jpg` con una tua immagine prima di compilare per incorporarla direttamente nell'eseguibile).*

### 2. Creare la chiavetta USB avviabile di Windows 11
Collega una chiavetta USB (minimo 8 GB), individua il dispositivo con `lsblk` (es. `/dev/sdb`) ed esegui:
```bash
chmod +x crea_usb_win11.sh
sudo ./crea_usb_win11.sh /percorso/Win11_Italiano.iso /dev/sdX [/percorso/cartella_driver]
```

---

## 🚀 Utilizzo su Windows

- **Modalità Automatica (Zero-Touch):** Avviando il PC dalla chiavetta USB creata, Windows verrà installato e configurato senza alcun intervento manuale.
- **Modalità Manuale / Selettiva:** Puoi copiare `win_post_setup.exe` su qualsiasi PC Windows 10/11 già installato ed eseguirlo con doppio clic per scegliere dalla grafica quali modifiche o programmi applicare.
- **Parametri da riga di comando:**
  - `--unattended` → Avvia automaticamente tutte le voci selezionate senza cliccare.
  - `--resume-update` → Riprende il ciclo di Windows Update dopo un riavvio.

---

## ⚠️ Avvertenze
- Lo script `crea_usb_win11.sh` formatta interamente il dispositivo USB selezionato.
- Il file `autounattend.xml` inclusivo di `WillWipeDisk` **cancella completamente il Disco 0** del computer di destinazione durante il setup di Windows. Assicurati di scollegare eventuali dischi secondari con dati importanti.
- Per completare l'installazione dei pacchetti Chocolatey, Office 2024 e Windows Update è necessaria una connessione Internet attiva al primo avvio.

---

## 📄 Licenza
Distribuito sotto licenza **MIT**.
