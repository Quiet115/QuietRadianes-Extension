// Menú de QuietRadianes-Extensión: instalar, actualizar, abrir la carpeta y desinstalar.
// El trabajo lo hacen los guiones de archivos-internos (van dentro de este .exe), los mismos que usan los .bat.
// Los argumentos extra se pasan tal cual a los guiones (sirve para pruebas: -SinNavegador -SinPausa).
#![windows_subsystem = "windows"]

mod ventana;

use std::os::windows::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{SystemTime, UNIX_EPOCH};
use std::{env, fs};

include!(concat!(env!("OUT_DIR"), "/archivos.rs"));

const CONSOLA_NUEVA: u32 = 0x0000_0010; // CREATE_NEW_CONSOLE
const SIN_VENTANA: u32 = 0x0800_0000; // CREATE_NO_WINDOW

const INSTALAR: i32 = 101;
const ACTUALIZAR: i32 = 102;
const ABRIR: i32 = 103;
const DESINSTALAR: i32 = 104;
const AUTOMATICA: i32 = 105;

/// "1.3.1" -> [1, 3, 1], para comparar versiones.
fn numeros(version: &str) -> Vec<u32> {
    version.split('.').map(|n| n.parse().unwrap_or(0)).collect()
}

/// El valor de "version" en un manifest.json ("manifest_version" no coincide).
fn version_de(manifiesto: &str) -> Option<String> {
    let resto = &manifiesto[manifiesto.find("\"version\"")? + 9..];
    let valor = &resto[resto.find('"')? + 1..];
    Some(valor[..valor.find('"')?].to_string())
}

fn version_incluida() -> String {
    ARCHIVOS
        .iter()
        .find(|(n, _)| *n == "extension-chrome/manifest.json")
        .and_then(|(_, datos)| version_de(&String::from_utf8_lossy(datos)))
        .unwrap_or_else(|| "0".into())
}

fn version_instalada(destino: &Path) -> Option<String> {
    version_de(&fs::read_to_string(destino.join("extension\\manifest.json")).ok()?)
}

/// Saca los guiones a una carpeta temporal recién creada (create_dir falla si ya existe).
fn sacar() -> std::io::Result<PathBuf> {
    let instante = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_nanos()).unwrap_or(0);
    let carpeta = env::temp_dir().join(format!("quietradianes-extension-{}-{instante}", std::process::id()));
    fs::create_dir(&carpeta)?;
    for (nombre, datos) in ARCHIVOS {
        let archivo = carpeta.join(nombre.replace('/', "\\"));
        if let Some(padre) = archivo.parent() {
            fs::create_dir_all(padre)?;
        }
        fs::write(archivo, datos)?;
    }
    Ok(carpeta)
}

fn powershell(guion: &Path, destino: &Path) -> Command {
    let windows = env::var_os("SystemRoot").unwrap_or_else(|| "C:\\Windows".into());
    let mut orden = Command::new(PathBuf::from(windows).join("System32\\WindowsPowerShell\\v1.0\\powershell.exe"));
    orden
        .args(["-NoProfile", "-ExecutionPolicy", "Bypass", "-File"])
        .arg(guion)
        .arg("-Destino")
        .arg(destino)
        .current_dir(env::temp_dir()) // nunca dentro de la carpeta que se puede borrar
        .creation_flags(CONSOLA_NUEVA);
    orden
}

/// Si lo instalado es más nuevo que lo que trae este .exe (porque se actualizó después), usa los
/// guiones instalados: así un archivo viejo nunca pisa una versión posterior. Para instalar la misma
/// versión usa los suyos, y así repara archivos borrados.
fn ejecutar(nombre: &str, destino: &Path, extra: &[String], esperar: bool, oculto: bool) -> Result<(), String> {
    let instalados = destino.join("interno");
    let al_dia = version_instalada(destino).is_some_and(|v| {
        let (suya, mia) = (numeros(&v), numeros(&version_incluida()));
        suya > mia || (suya == mia && nombre != "Instalar.ps1")
    }) && instalados.join(nombre).exists();
    let temporal = if al_dia {
        None
    } else {
        Some(sacar().map_err(|e| format!("No pude preparar los archivos: {e}"))?)
    };
    let mut orden = powershell(&temporal.as_ref().unwrap_or(&instalados).join(nombre), destino);
    if nombre == "Instalar.ps1" {
        let yo = env::current_exe().map_err(|e| e.to_string())?;
        orden.arg("-App").arg(yo);
    }
    orden.args(extra);
    if oculto {
        orden.creation_flags(SIN_VENTANA);
    }
    let mut hijo = orden.spawn().map_err(|e| format!("No pude abrir Windows PowerShell: {e}"))?;
    if esperar {
        // El propio guion explica en su ventana lo que pase.
        let estado = hijo.wait();
        if let Some(t) = temporal {
            let _ = fs::remove_dir_all(t);
        }
        if oculto && !estado.is_ok_and(|e| e.success()) {
            return Err("No se pudo hacer el cambio.".into());
        }
    }
    Ok(())
}

/// ¿Está activada la actualización automática? Viene activada: solo se apaga si la persona lo pide.
fn automatica_activada() -> bool {
    let salida = Command::new("reg.exe")
        .args(["query", "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\DescargaRadianDIAN", "/v", "ActualizarSola"])
        .creation_flags(SIN_VENTANA)
        .output();
    match salida {
        Ok(s) => !String::from_utf8_lossy(&s.stdout).contains("0x0"),
        Err(_) => true,
    }
}

fn cambiar_automatica(destino: &Path) -> Result<(), String> {
    let activa = automatica_activada();
    ejecutar("Actualizar.ps1", destino, &["-Automatica".to_string(), if activa { "No" } else { "Si" }.to_string()], true, true)?;
    ventana::informar(if activa {
        "La actualización automática quedó desactivada.\n\nPara actualizar, abre este programa y pulsa Actualizar."
    } else {
        "La actualización automática quedó activada: cada día busca sola la versión nueva, sin ventanas."
    });
    Ok(())
}

/// La tarea diaria de Windows: actualiza sin mostrar nada. Si algo falla, se intenta al día siguiente.
fn actualizar_solo(destino: &Path) {
    let guion = destino.join("interno\\Actualizar.ps1");
    if guion.exists() {
        let mut orden = powershell(&guion, destino);
        orden.args(["-Si", "-SinPausa", "-Automatico"]).creation_flags(SIN_VENTANA);
        let _ = orden.status();
    }
}

fn main() {
    let mut argumentos: Vec<String> = env::args().skip(1).collect();
    let mut destino = env::var_os("LOCALAPPDATA").map(PathBuf::from).unwrap_or_default().join("DescargaRadian");
    if argumentos.len() >= 2 && argumentos[0] == "--destino" {
        destino = PathBuf::from(&argumentos[1]);
        argumentos.drain(..2);
    }
    if argumentos.first().is_some_and(|a| a == "--actualizar-solo") {
        actualizar_solo(&destino);
        return;
    }
    ventana::preparar();
    if !ventana::es_la_unica() {
        return;
    }
    let instalada = version_instalada(&destino);
    let incluida = version_incluida();
    let estado = match &instalada {
        Some(v) => format!("En este equipo está la versión {v}."),
        None => format!("Todavía no está instalada en este equipo. Este archivo trae la versión {incluida}."),
    };
    let mut opciones: Vec<(i32, String)> = Vec::new();
    match &instalada {
        None => opciones.push((INSTALAR, "Instalar\nCopia la extensión y te guía paso a paso en el navegador".into())),
        Some(v) => {
            opciones.push((ACTUALIZAR, "Actualizar\nBusca en internet si hay una versión más nueva".into()));
            let nueva = if numeros(&incluida) > numeros(v) {
                format!("Instalar la versión {incluida}\nLa que trae este archivo")
            } else if numeros(&incluida) == numeros(v) {
                "Instalar en otro navegador o reparar\nRepite la guía paso a paso".into()
            } else {
                "Instalar en otro navegador\nRepite la guía paso a paso".into()
            };
            opciones.push((INSTALAR, nueva));
            opciones.push((ABRIR, "Abrir la carpeta".into()));
            opciones.push((
                AUTOMATICA,
                if automatica_activada() {
                    "Actualización automática: activada\nPulsa para desactivarla".into()
                } else {
                    "Actualización automática: desactivada\nPulsa para activarla".into()
                },
            ));
            opciones.push((DESINSTALAR, "Desinstalar\nQuita la extensión de este equipo".into()));
        }
    }
    // Cada acción cierra el menú: al terminar PowerShell no vuelve a aparecer otra ventana.
    let resultado = match ventana::menu(&estado, &opciones) {
        Ok(INSTALAR) => ejecutar("Instalar.ps1", &destino, &argumentos, true, false),
        Ok(ACTUALIZAR) => ejecutar("Actualizar.ps1", &destino, &argumentos, true, false),
        Ok(AUTOMATICA) => cambiar_automatica(&destino),
        // La carpeta que contiene 'extension', con ella marcada, lista para arrastrarla al navegador.
        Ok(ABRIR) => Command::new("explorer.exe")
            .raw_arg(format!("/select,\"{}\"", destino.join("extension").display()))
            .spawn()
            .map(|_| ())
            .map_err(|e| e.to_string()),
        // Sin esperar, para que el desinstalador pueda borrar también este .exe.
        Ok(DESINSTALAR) => ejecutar("Desinstalar.ps1", &destino, &argumentos, false, false),
        Ok(_) => Ok(()), // Esc o la X
        Err(motivo) => Err(motivo),
    };
    if let Err(motivo) = resultado {
        ventana::avisar(&motivo);
    }
}
