#!/bin/bash
set -e

PROJECT_NAME="win_post_setup"

echo "=== 1. Installazione dipendenze di sistema su Manjaro ==="
sudo pacman -S --needed --noconfirm rustup mingw-w64-gcc python-pillow
rustup default stable
rustup target add x86_64-pc-windows-gnu

echo "=== 2. Creazione struttura del progetto Rust ==="
rm -rf "$PROJECT_NAME"
cargo new "$PROJECT_NAME"
cd "$PROJECT_NAME"

# Genera un'immagine wallpaper.jpg valida (1920x1080 scura minimal)
python3 -c '
from PIL import Image, ImageDraw
img = Image.new("RGB", (1920, 1080), color=(18, 22, 29))
d = ImageDraw.Draw(img)
d.rectangle([0, 1040, 1920, 1080], fill=(0, 120, 212))
img.save("wallpaper.jpg", "JPEG", quality=90)
'
echo "-> Creato wallpaper.jpg di default."

echo "=== 3. Scrittura Cargo.toml ==="
cat << 'CARGO_EOF' > Cargo.toml
[package]
name = "win_post_setup"
version = "2.0.0"
edition = "2021"

[dependencies]
eframe = "0.29"
winreg = "0.52"
reqwest = { version = "0.12", features = ["blocking", "rustls-tls"] }

[build-dependencies]
embed-resource = "2.5"

[profile.release]
opt-level = "z"
lto = true
codegen-units = 1
strip = true
CARGO_EOF

echo "=== 4. Scrittura app.manifest e app.rc (Privilegi Amministratore UAC) ==="
cat << 'MANIFEST_EOF' > app.manifest
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<assembly xmlns="urn:schemas-microsoft-com:asm.v1" manifestVersion="1.0">
  <trustInfo xmlns="urn:schemas-microsoft-com:asm.v3">
    <security>
      <requestedPrivileges>
        <requestedExecutionLevel level="requireAdministrator" uiAccess="false" />
      </requestedPrivileges>
    </security>
  </trustInfo>
</assembly>
MANIFEST_EOF

cat << 'RC_EOF' > app.rc
1 24 "app.manifest"
RC_EOF

cat << 'BUILD_EOF' > build.rs
fn main() {
    if std::env::var("CARGO_CFG_TARGET_OS").unwrap_or_default() == "windows" {
        embed_resource::compile("app.rc", embed_resource::NONE);
    }
}
BUILD_EOF

echo "=== 5. Scrittura src/main.rs completo ==="
cat << 'RUST_EOF' > src/main.rs
#![windows_subsystem = "windows"]

use eframe::egui;
use std::env;
use std::fs;
use std::os::windows::process::CommandExt;
use std::path::Path;
use std::process::Command;
use std::sync::mpsc::{channel, Receiver, Sender};
use std::thread;
use winreg::enums::*;
use winreg::RegKey;

const CREATE_NO_WINDOW: u32 = 0x08000000;
const WALLPAPER_BYTES: &[u8] = include_bytes!("../wallpaper.jpg");

#[derive(Clone)]
struct TaskItem {
    name: &'static str,
    enabled: bool,
}

struct SetupApp {
    tasks: Vec<TaskItem>,
    logs: Vec<String>,
    is_running: bool,
    auto_started: bool,
    rx: Receiver<String>,
    tx: Sender<String>,
}

impl SetupApp {
    fn new(resume_mode: bool) -> Self {
        let (tx, rx) = channel();
        let mut app = Self {
            tasks: vec![
                TaskItem { name: "🎨 Sfondo & Lockscreen Personalizzati (No Spotlight)", enabled: true },
                TaskItem { name: "🌑 Tema Scuro Completo (Sistema & App)", enabled: true },
                TaskItem { name: "🖱️ Menu Contestuale Classico Windows 11", enabled: true },
                TaskItem { name: "📂 Estensioni File Visibili & Copia in / Sposta in", enabled: true },
                TaskItem { name: "🔒 Disabilitazione UAC (Controllo Account Utente)", enabled: true },
                TaskItem { name: "⚡ Risparmio Energetico Disattivato & Boot Timeout 3s", enabled: true },
                TaskItem { name: "🔍 Ricerca Pulita (Disabilita Bing & Cortana)", enabled: true },
                TaskItem { name: "🛡️ Ripristino Icona Sicurezza Windows nella Tray", enabled: true },
                TaskItem { name: "🧹 Rimozione Bloatware & Telemetria (Copilot, Widget, Teams)", enabled: true },
                TaskItem { name: "🔄 Riavvio Explorer per Applicare Subito la Grafica", enabled: true },
                TaskItem { name: "🍫 App Base via Chocolatey (Chrome, Firefox, VLC, 7Zip, ecc.)", enabled: true },
                TaskItem { name: "📦 Scarica e Avvia Office 2024 (Italiano x64 Ufficiale)", enabled: true },
                TaskItem { name: "🔁 Ciclo Windows Update Automatico con Riavvii", enabled: true },
            ],
            logs: vec!["Sistema pronto. Seleziona le opzioni o avvia in modalità automatica.".into()],
            is_running: false,
            auto_started: false,
            rx,
            tx,
        };

        if resume_mode {
            app.logs.push("Ripresa automatica post-riavvio per Windows Update...".into());
            app.start_update_only();
        }

        app
    }

    fn start_all(&mut self) {
        self.is_running = true;
        let tx = self.tx.clone();
        let flags: Vec<bool> = self.tasks.iter().map(|t| t.enabled).collect();

        thread::spawn(move || {
            if flags[0] { log(&tx, "[1/13] Impostazione Sfondo e Lockscreen..."); apply_wallpaper(); }
            if flags[1] { log(&tx, "[2/13] Attivazione Tema Scuro..."); apply_dark_mode(); }
            if flags[2] { log(&tx, "[3/13] Ripristino Menu Contestuale Classico..."); apply_classic_context_menu(); }
            if flags[3] { log(&tx, "[4/13] Estensioni File e Copia/Sposta in..."); apply_explorer_tweaks(); }
            if flags[4] { log(&tx, "[5/13] Disabilitazione UAC..."); disable_uac(); }
            if flags[5] { log(&tx, "[6/13] Configurazione Risparmio Energetico e Boot 3s..."); apply_power_and_boot(); }
            if flags[6] { log(&tx, "[7/13] Pulizia Ricerca (No Bing/Cortana)..."); clean_search(); }
            if flags[7] { log(&tx, "[8/13] Ripristino Icona Security Health..."); fix_security_tray(); }
            if flags[8] { log(&tx, "[9/13] Rimozione Bloatware e Telemetria..."); debloat_windows(&tx); }
            if flags[9] { log(&tx, "[10/13] Riavvio Esplora Risorse..."); restart_explorer(); }
            if flags[10] { log(&tx, "[11/13] Installazione Chocolatey e Software Base..."); install_choco_apps(&tx); }
            if flags[11] { log(&tx, "[12/13] Download e Avvio Office 2024 IT x64..."); install_office_2024(&tx); }
            if flags[12] { log(&tx, "[13/13] Avvio Ciclo Windows Update..."); run_windows_update_cycle(&tx); }

            log(&tx, "✅ CONFIGURAZIONE COMPLETATA CON SUCCESSO!");
        });
    }

    fn start_update_only(&mut self) {
        self.is_running = true;
        let tx = self.tx.clone();
        thread::spawn(move || {
            run_windows_update_cycle(&tx);
        });
    }
}

impl eframe::App for SetupApp {
    fn update(&mut self, ctx: &egui::Context, _frame: &mut eframe::Frame) {
        while let Ok(msg) = self.rx.try_recv() {
            if msg.contains("COMPLETATA") || msg.contains("Nessun aggiornamento") {
                self.is_running = false;
            }
            self.logs.push(msg);
        }

        if !self.auto_started && env::args().any(|a| a == "--unattended") {
            self.auto_started = true;
            self.start_all();
        }

        egui::CentralPanel::default().show(ctx, |ui| {
            ui.heading("⚡ Windows 10/11 Post-Install Automator");
            ui.label("Configurazione automatica di registro, software, Office 2024 e Windows Update.");
            ui.separator();

            ui.horizontal(|ui| {
                if ui.add_enabled(!self.is_running, egui::Button::new("▶ AVVIA TUTTO ORA")).clicked() {
                    self.start_all();
                }
                if ui.add_enabled(!self.is_running, egui::Button::new("Seleziona Tutto")).clicked() {
                    for t in &mut self.tasks { t.enabled = true; }
                }
                if ui.add_enabled(!self.is_running, egui::Button::new("Deseleziona Tutto")).clicked() {
                    for t in &mut self.tasks { t.enabled = false; }
                }
                if self.is_running {
                    ui.spinner();
                    ui.label("Operazioni in corso...");
                }
            });

            ui.add_space(8.0);
            egui::ScrollArea::vertical().id_salt("tasks_scroll").max_height(280.0).show(ui, |ui| {
                for task in &mut self.tasks {
                    ui.checkbox(&mut task.enabled, task.name);
                }
            });

            ui.separator();
            ui.label("Log in tempo reale:");
            egui::ScrollArea::vertical().id_salt("logs_scroll").stick_to_bottom(true).show(ui, |ui| {
                for line in &self.logs {
                    ui.monospace(line);
                }
            });
        });

        if self.is_running {
            ctx.request_repaint();
        }
    }
}

fn log(tx: &Sender<String>, msg: &str) {
    let _ = tx.send(msg.to_string());
}

fn run_ps(script: &str) -> String {
    let output = Command::new("powershell.exe")
        .args(["-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", script])
        .creation_flags(CREATE_NO_WINDOW)
        .output();

    match output {
        Ok(o) => String::from_utf8_lossy(&o.stdout).to_string(),
        Err(e) => e.to_string(),
    }
}

fn apply_wallpaper() {
    let dir = r"C:\Windows\Web\CustomWallpaper";
    let _ = fs::create_dir_all(dir);
    let img_path = format!(r"{}\wallpaper.jpg", dir);
    let _ = fs::write(&img_path, WALLPAPER_BYTES);

    let hkcu = RegKey::predef(HKEY_CURRENT_USER);
    if let Ok((key, _)) = hkcu.create_subkey(r"Control Panel\Desktop") {
        let _ = key.set_value("Wallpaper", &img_path);
        let _ = key.set_value("WallpaperStyle", &"10");
    }
    if let Ok((key, _)) = hkcu.create_subkey(r"Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager") {
        let _ = key.set_value("RotatingLockScreenEnabled", &0u32);
        let _ = key.set_value("RotatingLockScreenOverlayEnabled", &0u32);
        let _ = key.set_value("SubscribedContent-338387Enabled", &0u32);
    }

    let hklm = RegKey::predef(HKEY_LOCAL_MACHINE);
if let Ok((key, _)) = hklm.create_subkey(r"SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP") {
let _ = key.set_value("LockScreenImagePath", &img_path);
let _ = key.set_value("LockScreenImageUrl", &img_path);
let _ = key.set_value("LockScreenImageStatus", &1u32);
}
if let Ok((key, _)) = hklm.create_subkey(r"SOFTWARE\Policies\Microsoft\Windows\CloudContent") {
let _ = key.set_value("DisableWindowsSpotlightFeatures", &1u32);
}
run_ps("RUNDLL32.EXE user32.dll,UpdatePerUserSystemParameters ,1 ,True");
}
fn apply_dark_mode() {
let hkcu = RegKey::predef(HKEY_CURRENT_USER);
if let Ok((key, _)) = hkcu.create_subkey(r"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize") {
let _ = key.set_value("AppsUseLightTheme", &0u32);
let _ = key.set_value("SystemUsesLightTheme", &0u32);
}
}
fn apply_classic_context_menu() {
let hkcu = RegKey::predef(HKEY_CURRENT_USER);
if let Ok((key, _)) = hkcu.create_subkey(r"Software\Classes\CLSID{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32") {
let _ = key.set_value("", &"");
}
}
fn apply_explorer_tweaks() {
let hkcu = RegKey::predef(HKEY_CURRENT_USER);
if let Ok((key, _)) = hkcu.create_subkey(r"Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced") {
let _ = key.set_value("HideFileExt", &0u32);
let _ = key.set_value("LaunchTo", &1u32);
}
let hkcr = RegKey::predef(HKEY_CLASSES_ROOT);
if let Ok((key, _)) = hkcr.create_subkey(r"AllFilesystemObjects\shellex\ContextMenuHandlers\Copy To") {
let _ = key.set_value("", &"{C2FBB630-2971-11D1-A18C-00C04FD75D13}");
}
if let Ok((key, _)) = hkcr.create_subkey(r"AllFilesystemObjects\shellex\ContextMenuHandlers\Move To") {
let _ = key.set_value("", &"{C2FBB631-2971-11D1-A18C-00C04FD75D13}");
}
}
fn disable_uac() {
let hklm = RegKey::predef(HKEY_LOCAL_MACHINE);
if let Ok((key, _)) = hklm.create_subkey(r"SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System") {
let _ = key.set_value("EnableLUA", &0u32);
let _ = key.set_value("ConsentPromptBehaviorAdmin", &0u32);
let _ = key.set_value("PromptOnSecureDesktop", &0u32);
}
}
fn apply_power_and_boot() {
let cmds = [
"powercfg /change standby-timeout-ac 0",
"powercfg /change standby-timeout-dc 0",
"powercfg /change monitor-timeout-ac 0",
"powercfg /change monitor-timeout-dc 0",
"powercfg /change disk-timeout-ac 0",
"powercfg /change disk-timeout-dc 0",
"powercfg /h off",
"bcdedit /timeout 3",
];
for c in cmds {
run_ps(c);
}
}
fn clean_search() {
let hkcu = RegKey::predef(HKEY_CURRENT_USER);
if let Ok((key, _)) = hkcu.create_subkey(r"Software\Policies\Microsoft\Windows\Explorer") {
let _ = key.set_value("DisableSearchBoxSuggestions", &1u32);
}
if let Ok((key, _)) = hkcu.create_subkey(r"Software\Microsoft\Windows\CurrentVersion\Search") {
let _ = key.set_value("BingSearchEnabled", &0u32);
let _ = key.set_value("CortanaConsent", &0u32);
}
}
fn fix_security_tray() {
let hklm = RegKey::predef(HKEY_LOCAL_MACHINE);
if let Ok((key, _)) = hklm.create_subkey(r"SOFTWARE\Microsoft\Windows\CurrentVersion\Run") {
let _ = key.set_value("SecurityHealth", &r"C:\Windows\System32\SecurityHealthSystray.exe");
}
}
fn debloat_windows(tx: &Sender) {
let hklm = RegKey::predef(HKEY_LOCAL_MACHINE);
if let Ok((key, _)) = hklm.create_subkey(r"SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot") {
let _ = key.set_value("TurnOffWindowsCopilot", &1u32);
}
if let Ok((key, _)) = hklm.create_subkey(r"SOFTWARE\Policies\Microsoft\Dsh") {
let _ = key.set_value("AllowNewsAndInterests", &0u32);
}
if let Ok((key, _)) = hklm.create_subkey(r"SOFTWARE\Policies\Microsoft\Windows\DataCollection") {
let _ = key.set_value("AllowTelemetry", &0u32);
}
log(tx, "  -> Rimozione pacchetti AppX preinstallati superflui...");
let apps = [
"MicrosoftTeams",
"BingNews",
"BingWeather",
"XboxApp",
"XboxGamingOverlay",
"GetHelp",
"SolitaireCollection",
"Clipchamp",
];
for app in apps {
run_ps(&format!("Get-AppxPackage -AllUsers '{}' | Remove-AppxPackage -ErrorAction SilentlyContinue", app));
}
}
fn restart_explorer() {
run_ps("Stop-Process -Name explorer -Force; Start-Process explorer");
}
fn install_choco_apps(tx: &Sender) {
log(tx, "  -> Installazione gestore pacchetti Chocolatey...");
let install_choco = "Set-ExecutionPolicy Bypass -Scope Process -Force; [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072; iex ((New-Object System.Net.WebClient).DownloadString('chocolatey.org'))";
run_ps(install_choco);
let packages = [
"googlechrome",
"firefox",
"vlc",
"k-litecodecpackmega",
"7zip",
"everything",
"teracopy",
"adobereader",
"hwinfo",
"javaruntime",
];
for pkg in packages {
log(tx, &format!("  -> Installazione {}...", pkg));
run_ps(&format!(r"C:\ProgramData\chocolatey\bin\choco.exe install {} -y --ignore-checksums", pkg));
}
}
fn install_office_2024(tx: &Sender) {
let url = "live.com";
let dest = r"C:\Windows\Temp\Office2024Setup.exe";
log(tx, "  -> Download installer ufficiale Microsoft Office 2024 (IT x64)...");
if let Ok(resp) = reqwest::blocking::get(url) {
if let Ok(bytes) = resp.bytes() {
if fs::write(dest, &bytes).is_ok() {
log(tx, "  -> Avvio setup Office 2024...");
let _ = Command::new(dest).spawn();
} else {
log(tx, "  -> Errore salvataggio file Office 2024.");
}
}
} else {
log(tx, "  -> Errore download Office 2024 (verifica connessione Internet).");
}
}
fn run_windows_update_cycle(tx: &Sender) {
let exe_path = env::current_exe().unwrap_or_else(|_| Path::new(r"C:\Windows\Temp\win_post_setup.exe").to_path_buf());
let exe_str = exe_path.to_str().unwrap_or("");
let create_task = format!(
r#"schtasks /Create /TN "SetupWindowsUpdate" /TR "'{}' --resume-update" /SC ONLOGON /RL HIGHEST /F"#,
exe_str
);
run_ps(&create_task);
log(tx, "  -> Configurazione PSWindowsUpdate...");
run_ps("Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force; Install-Module -Name PSWindowsUpdate -Force -Confirm:$false");
log(tx, "  -> Ricerca e installazione aggiornamenti Windows...");
let result = run_ps("Import-Module PSWindowsUpdate; $u = Get-WindowsUpdate -Install -AcceptAll -IgnoreReboot; $u.Count");
let count: i32 = result.trim().lines().last().unwrap_or("0").parse().unwrap_or(0);
let reboot_needed = run_ps("Import-Module PSWindowsUpdate; Get-WURebootStatus -Silent").trim().to_lowercase();
if count > 0 || reboot_needed.contains("true") {
log(tx, "  -> Aggiornamenti installati! Riavvio tra 10 secondi per proseguire...");
run_ps("shutdown /r /t 10");
} else {
log(tx, "  -> Nessun aggiornamento rimanente. Rimozione attività pianificata...");
run_ps(r#"schtasks /Delete /TN "SetupWindowsUpdate" /F"#);
}
}
fn main() -> eframe::Result<()> {
let resume_mode = env::args().any(|a| a == "--resume-update");
let options = eframe::NativeOptions {
viewport: egui::ViewportBuilder::default()
.with_inner_size([620.0, 560.0])
.with_title("Windows 10/11 Post-Setup Automator"),
..Default::default()
};
eframe::run_native(
"Windows 10/11 Post-Setup Automator",
options,
Box::new(move |_cc| Ok(Box::new(SetupApp::new(resume_mode)))),
)
}
RUST_EOF
echo "=== 6. Compilazione eseguibile nativo Windows (.exe) ==="
cargo build --release --target x86_64-pc-windows-gnu
echo ""
echo "=========================================================="
echo "COMPILAZIONE COMPLETATA CON SUCCESSO!"
echo "Il tuo eseguibile singolo si trova in:"
echo "$(pwd)/target/x86_64-pc-windows-gnu/release/win_post_setup.exe"
echo "=========================================================="
