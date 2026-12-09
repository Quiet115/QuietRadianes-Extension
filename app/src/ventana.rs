// El menú es el cuadro de diálogo estándar de Windows con botones grandes (TaskDialog): se maneja
// con teclado y lector de pantalla sin trabajo extra. Necesita los controles modernos (comctl32 v6),
// que se activan aquí con un manifiesto temporal.
use std::ffi::c_void;
use std::{env, fs, mem, ptr};

#[repr(C, packed)]
struct Boton {
    id: i32,
    texto: *const u16,
}

#[repr(C, packed)]
struct Dialogo {
    tamano: u32,
    padre: isize,
    instancia: isize,
    opciones: u32,
    botones_comunes: u32,
    titulo: *const u16,
    icono: isize,
    instruccion: *const u16,
    contenido: *const u16,
    cuantos: u32,
    botones: *const Boton,
    predeterminado: i32,
    cuantos_radio: u32,
    radios: *const Boton,
    radio_predeterminado: i32,
    casilla: *const u16,
    detalle: *const u16,
    ocultar: *const u16,
    mostrar: *const u16,
    icono_pie: isize,
    pie: *const u16,
    retorno: *const c_void,
    dato: isize,
    ancho: u32,
}

#[repr(C)]
struct Contexto {
    tamano: u32,
    opciones: u32,
    origen: *const u16,
    arquitectura: u16,
    idioma: u16,
    carpeta: *const u16,
    recurso: *const u16,
    aplicacion: *const u16,
    modulo: isize,
}

type MostrarDialogo = unsafe extern "system" fn(*const Dialogo, *mut i32, *mut i32, *mut i32) -> i32;

#[link(name = "user32")]
extern "system" {
    fn SetProcessDPIAware() -> i32;
    fn LoadIconW(instancia: isize, nombre: *const u16) -> isize;
    fn MessageBoxW(ventana: isize, texto: *const u16, titulo: *const u16, tipo: u32) -> i32;
    fn FindWindowW(clase: *const u16, titulo: *const u16) -> isize;
    fn SetForegroundWindow(ventana: isize) -> i32;
    fn IsIconic(ventana: isize) -> i32;
    fn ShowWindow(ventana: isize, orden: i32) -> i32;
}

#[link(name = "kernel32")]
extern "system" {
    fn GetModuleHandleW(nombre: *const u16) -> isize;
    fn CreateMutexW(seguridad: *const c_void, mia: i32, nombre: *const u16) -> isize;
    fn GetLastError() -> u32;
    fn LoadLibraryW(nombre: *const u16) -> isize;
    fn GetProcAddress(modulo: isize, nombre: *const u8) -> *const c_void;
    fn CreateActCtxW(contexto: *const Contexto) -> isize;
    fn ActivateActCtx(contexto: isize, cookie: *mut usize) -> i32;
}

const TITULO: &str = "QuietRadianes-Extensión";

fn ancho(s: &str) -> Vec<u16> {
    s.encode_utf16().chain([0]).collect()
}

pub fn preparar() {
    unsafe { SetProcessDPIAware() };
    let manifiesto = env::temp_dir().join(format!("quietradianes-extension-{}.manifest", std::process::id()));
    let texto = r#"<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<assembly xmlns="urn:schemas-microsoft-com:asm.v1" manifestVersion="1.0">
  <dependency><dependentAssembly>
    <assemblyIdentity type="win32" name="Microsoft.Windows.Common-Controls" version="6.0.0.0"
      processorArchitecture="*" publicKeyToken="6595b64144ccf1df" language="*"/>
  </dependentAssembly></dependency>
</assembly>
"#;
    if fs::write(&manifiesto, texto).is_err() {
        return;
    }
    let origen = ancho(&manifiesto.to_string_lossy());
    let mut contexto: Contexto = unsafe { mem::zeroed() };
    contexto.tamano = mem::size_of::<Contexto>() as u32;
    contexto.origen = origen.as_ptr();
    unsafe {
        let h = CreateActCtxW(&contexto);
        if h != -1 {
            let mut cookie = 0usize;
            ActivateActCtx(h, &mut cookie); // queda activo mientras dure el programa
        }
    }
    let _ = fs::remove_file(manifiesto);
}

/// El título que los guiones ponen a su ventana de PowerShell mientras trabajan.
const TITULO_TRABAJANDO: &str = "QuietRadianes-Extensión: trabajando";

fn candado(nombre: &str) -> bool {
    let nombre = ancho(nombre);
    // Queda tomado hasta que el programa termina.
    let (h, error) = unsafe { (CreateMutexW(ptr::null(), 0, nombre.as_ptr()), GetLastError()) };
    h == 0 || error != 183 // 183 = ya existía
}

fn al_frente(ventana: isize) {
    unsafe {
        if IsIconic(ventana) != 0 {
            ShowWindow(ventana, 9); // restaurar
        }
        SetForegroundWindow(ventana);
    }
}

/// Solo una a la vez: otro intento trae al frente lo que ya hay, sin apilar avisos.
pub fn es_la_unica() -> bool {
    if candado("Local\\QuietRadianes-Extension") {
        return true;
    }
    let menu = unsafe { FindWindowW(ancho("#32770").as_ptr(), ancho(TITULO).as_ptr()) };
    let trabajando = unsafe { FindWindowW(ptr::null(), ancho(TITULO_TRABAJANDO).as_ptr()) };
    if trabajando != 0 {
        al_frente(trabajando);
    } else if menu != 0 {
        al_frente(menu);
    } else if candado("Local\\QuietRadianes-Extension-aviso") {
        // como mucho un aviso, aunque se intente abrir muchas veces
        avisar("Ya hay una instalación o actualización en marcha.\n\nMira la ventana de PowerShell que está abierta.");
    }
    false
}

/// Un mensaje informativo (sin el triángulo de advertencia).
pub fn informar(texto: &str) {
    let (texto, titulo) = (ancho(texto), ancho(TITULO));
    // MB_ICONINFORMATION | MB_SETFOREGROUND
    unsafe { MessageBoxW(0, texto.as_ptr(), titulo.as_ptr(), 0x40 | 0x10000) };
}

pub fn avisar(texto: &str) {
    let (texto, titulo) = (ancho(texto), ancho(TITULO));
    // MB_ICONWARNING | MB_SETFOREGROUND
    unsafe { MessageBoxW(0, texto.as_ptr(), titulo.as_ptr(), 0x30 | 0x10000) };
}

/// Muestra las opciones ("Título\nexplicación") y devuelve el número elegido.
pub fn menu(estado: &str, opciones: &[(i32, String)]) -> Result<i32, String> {
    let sin_menu = "Windows no pudo mostrar el menú. Usa el ZIP e Instalar.bat.";
    let textos: Vec<Vec<u16>> = opciones.iter().map(|(_, t)| ancho(t)).collect();
    let botones: Vec<Boton> = opciones
        .iter()
        .zip(&textos)
        .map(|((id, _), t)| Boton { id: *id, texto: t.as_ptr() })
        .collect();
    let (titulo, instruccion, contenido) = (ancho(TITULO), ancho("¿Qué quieres hacer?"), ancho(estado));
    unsafe {
        let biblioteca = LoadLibraryW(ancho("comctl32.dll").as_ptr());
        let direccion = GetProcAddress(biblioteca, c"TaskDialogIndirect".as_ptr().cast());
        if direccion.is_null() {
            return Err(sin_menu.into());
        }
        let mostrar: MostrarDialogo = mem::transmute(direccion);
        let mut d: Dialogo = mem::zeroed();
        d.tamano = mem::size_of::<Dialogo>() as u32;
        // permitir cerrar con Esc | botones grandes | icono propio | se puede minimizar
        d.opciones = 0x0008 | 0x0010 | 0x0002 | 0x8000;
        // Sin botón "Cerrar" aparte (Windows lo pone en su idioma): se cierra con la X o Esc.
        d.titulo = titulo.as_ptr();
        d.icono = LoadIconW(GetModuleHandleW(ptr::null()), 1 as *const u16);
        d.instruccion = instruccion.as_ptr();
        d.contenido = contenido.as_ptr();
        d.cuantos = botones.len() as u32;
        d.botones = botones.as_ptr();
        d.predeterminado = opciones.first().map(|o| o.0).unwrap_or(0);
        d.ancho = 220;
        let mut elegido = 0;
        if mostrar(&d, &mut elegido, ptr::null_mut(), ptr::null_mut()) < 0 {
            return Err(sin_menu.into());
        }
        Ok(elegido)
    }
}
