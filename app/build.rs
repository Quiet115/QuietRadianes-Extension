// Mete dentro del .exe todo lo que hay en archivos-internos, y le pone icono y datos de version.
// Necesita windres (MinGW), el que acompana a la cadena GNU de Rust.
use std::{env, fs, path::Path, path::PathBuf, process::Command};

fn ruta(p: &Path) -> String {
    p.display().to_string().replace('\\', "/")
}

fn listar(carpeta: &Path, raiz: &Path, lista: &mut Vec<(String, String)>) {
    println!("cargo:rerun-if-changed={}", carpeta.display());
    for entrada in fs::read_dir(carpeta).unwrap() {
        let p = entrada.unwrap().path();
        if p.is_dir() {
            listar(&p, raiz, lista);
        } else {
            println!("cargo:rerun-if-changed={}", p.display());
            let relativa = ruta(p.strip_prefix(raiz).unwrap());
            lista.push((relativa, ruta(&p)));
        }
    }
}

fn main() {
    let app = PathBuf::from(env::var("CARGO_MANIFEST_DIR").unwrap());
    let internos = app.parent().unwrap().join("archivos-internos");
    let salida = PathBuf::from(env::var("OUT_DIR").unwrap());

    let mut lista = Vec::new();
    listar(&internos, &internos, &mut lista);
    lista.sort();
    let filas: String = lista
        .iter()
        .map(|(nombre, completa)| format!("    (\"{nombre}\", include_bytes!(\"{completa}\")),\n"))
        .collect();
    fs::write(
        salida.join("archivos.rs"),
        format!("const ARCHIVOS: &[(&str, &[u8])] = &[\n{filas}];\n"),
    )
    .unwrap();

    let version = env::var("CARGO_PKG_VERSION").unwrap();
    let comas = format!("{},0", version.replace('.', ","));
    let rc = salida.join("recursos.rc");
    fs::write(
        &rc,
        format!(
            r#"#pragma code_page(65001)
1 ICON "{icono}"
1 VERSIONINFO
FILEVERSION {comas}
PRODUCTVERSION {comas}
BEGIN
  BLOCK "StringFileInfo"
  BEGIN
    BLOCK "040904B0"
    BEGIN
      VALUE "CompanyName", "Quiet115"
      VALUE "FileDescription", "Instalar y actualizar QuietRadianes-Extensión"
      VALUE "FileVersion", "{version}"
      VALUE "OriginalFilename", "QuietRadianes-Extension.exe"
      VALUE "ProductName", "QuietRadianes-Extensión"
      VALUE "ProductVersion", "{version}"
    END
  END
  BLOCK "VarFileInfo"
  BEGIN
    VALUE "Translation", 0x409, 1200
  END
END
"#,
            icono = ruta(&app.join("icono.ico")),
        ),
    )
    .unwrap();
    let objeto = salida.join("recursos.o");
    let estado = Command::new("windres")
        .arg(&rc)
        .arg(&objeto)
        .status()
        .expect("no encuentro windres");
    assert!(estado.success(), "windres fallo");
    println!("cargo:rustc-link-arg-bins={}", objeto.display());
    println!("cargo:rerun-if-changed=icono.ico");
}
