# QuietRadianes-Extensión (no oficial, para la DIAN)

Extensión para Chrome, Edge, Brave, Opera y Opera GX (Firefox, en camino) que descarga en serie los ZIP (PDF + XML) de los **documentos recibidos** en el catálogo de facturación electrónica de la DIAN, a partir de una lista de CUFE/CUDE.

> **Proyecto independiente.** No está afiliado, avalado ni patrocinado por la DIAN ni por Cloudflare. Funciona solo con **tu propia sesión** y tus propios documentos. Úsala respetando los términos de uso de la DIAN.

## Dónde se instala cada cosa

Son **dos programas que trabajan en pareja**, y normalmente van en equipos distintos:

| Programa | Qué hace | Dónde se instala |
|---|---|---|
| **QuietRadianes-Extensión** (este repositorio) | Descarga de la DIAN los radianes: los ZIP con el PDF y el XML de cada factura | En el equipo donde **descargan los radianes** |
| [**QuietRadianes**](https://github.com/Quiet115/QuietRadianes/releases/latest) | Sube esos radianes a Ingesis (EmpreSis) y envía a la DIAN los eventos 030, 032 y 033 | En el equipo donde **está abierta la aplicación de Ingesis** |

El orden es: descargar con la extensión, copiar los ZIP a la carpeta de radianes del equipo de Ingesis y enviarlos con QuietRadianes. Si un mismo equipo hace las dos cosas, instala los dos.

## ¿Usas otro programa contable?

Para subir radianes, hoy solo funciona con Ingesis (EmpreSis). Se reciben sugerencias para otros programas, pero cada uno necesita adaptación y soporte especializado, así que primero hay que hablarlo conmigo: **[escríbeme aquí](https://github.com/Quiet115/QuietRadianes-Extension/issues/new?template=otro-programa.md)**.

Se necesita una cuenta gratuita de GitHub. El mensaje es público: no pongas facturas, NIT, claves ni capturas con datos de tu empresa.

## Qué hace

Para cada CUFE de tu lista: lo escribe en "Código único", pulsa Buscar, espera la verificación de Cloudflare y pulsa el botón de descarga de la fila. Deja 3 segundos entre una descarga y otra.

Lo que te ahorra: copiar y pegar cada código, buscar el ícono de descarga y repetirlo decenas de veces.

## Cloudflare: cómo se maneja

La DIAN protege cada descarga con una verificación de Cloudflare. En un navegador normal casi siempre pasa sola. Si Cloudflare pide marcar la casilla, la extensión **se detiene y te avisa** (panel amarillo, título de la pestaña parpadeando, campanita suave y notificación). Tú la marcas y la extensión sigue.

**La extensión nunca marca la casilla ni intenta saltarse la verificación.** Tampoco funciona con navegadores controlados por programas (Selenium, Playwright…): Cloudflare los bloquea.

## Requisitos

- Chrome, Edge, Brave, Opera u Opera GX. El instalador es para Windows; en macOS o Linux se carga a mano. Firefox está pendiente de la firma de Mozilla.
- Una cuenta de la DIAN con acceso a **Documentos recibidos** (persona natural o empresa).
- Tu lista de CUFE, por ejemplo la columna **CUFE/CUDE** del Excel que exporta la propia DIAN en Histórico → Documentos recibidos.

## Instalación (sin tienda)

Chrome no deja instalar extensiones de fuera de su tienda sin que la persona dé los últimos clics. El instalador deja todo listo para que sean solo tres.

**Con la aplicación (Windows, recomendado)**

1. Descarga `QuietRadianes-Extension.exe` de la [última versión](https://github.com/Quiet115/QuietRadianes-Extension/releases/latest) y ábrelo. Si Windows muestra *Windows protegió su PC*, pulsa **Más información** y **Ejecutar de todas formas** (sale porque no está firmado).
2. Pulsa **Instalar** (no pide permisos de administrador) y **elige tu navegador** en la lista. Enter elige el predeterminado.
3. El instalador copia la extensión a `%LOCALAPPDATA%\DescargaRadian\extension`, la registra en **Configuración → Aplicaciones** y abre la página de extensiones. No toques el teclado esos segundos.
4. Sigue la **flecha naranja**, que señala cada paso: activar el modo desarrollador (si ya está activado, se lo salta) y **arrastrar la carpeta `extension`**, que el instalador deja abierta, hasta la página de extensiones. Otra forma es pulsar **Cargar descomprimida** y pegar la ruta con **Ctrl+V** antes de **Seleccionar carpeta**. Cuando detecta la extensión, avisa de que ya está. El inicio de sesión en la DIAN se hace a mano, como siempre; después, el panel aparece en Documentos recibidos.

La flecha solo mira la ventana del navegador para saber dónde está cada botón: no hace clic ni escribe. Si no reconoce la página, deja un cartel fijo con los pasos. Para quitarla, pulsa Enter en la ventana del instalador. Lo ocurrido queda anotado en `instalacion.log` dentro de `%LOCALAPPDATA%\DescargaRadian\interno`, útil si algo falla (no se envía a ningún sitio). Para usar la extensión en otro navegador, abre **QuietRadianes-Extensión** y elige **Instalar en otro navegador**.

Puedes borrar la descarga: queda instalada en su carpeta, con el icono **QuietRadianes-Extensión** en el escritorio para actualizar, reparar o desinstalar.

Si el antivirus no deja usar el `.exe`: descarga el ZIP `QuietRadianes-Extension-x.y.z.zip` de la última versión, descomprime todo y abre `Instalar.bat`. En ese caso se actualiza con `Actualizar.bat` y se quita con `Desinstalar.bat`.

**En Firefox** (disponible cuando Mozilla firme el complemento) no hay modo desarrollador ni carpetas: al elegirlo, la aplicación abre el complemento firmado por Mozilla y solo hay que pulsar **Añadir**. Firefox 140 o posterior; se actualiza solo.

**A mano (macOS, Linux o sin instalador)**

1. Descomprime el ZIP en una carpeta que no vayas a borrar ni mover.
2. Abre `chrome://extensions` (en Edge, `edge://extensions`) y activa **Modo de desarrollador**.
3. **Cargar extensión sin empaquetar** y elige la carpeta **`archivos-internos/extension-chrome`**.

Chrome puede mostrar un aviso de "extensiones en modo de desarrollador" al abrir; es normal con este tipo de instalación.

## Uso

1. Entra a la DIAN: `catalogo-vpfe.dian.gov.co` → tu tipo de cuenta → inicia sesión con el enlace que te llega al correo.
2. Ve a Histórico → **Documentos recibidos**.
3. Abajo a la izquierda aparece el panel **QuietRadianes-Extensión**.
4. Pega la lista de CUFE (una por línea; sirve la columna completa del Excel, con título incluido) y pulsa **Cargar lista**.
5. Pulsa **▶ Descargar todos**. Con **⏸ Pausar** se detiene al terminar el documento en curso.
6. La primera vez, Chrome puede preguntar si el sitio puede **descargar varios archivos**: responde Permitir.
7. Los ZIP quedan en tu carpeta de Descargas con el nombre `CUFE.zip`, igual que al bajarlos a mano.

Otros botones: **Solo este** (un documento), **Anterior**, **Saltar**, **Nueva lista** y, en **Resumen**, copiar los CUFE sin descargar, reintentar los que no bajaron y olvidar el historial.

### Qué pasa si algo no sale

| Situación | Qué hace la extensión | Qué hacer |
|---|---|---|
| Cloudflare pide la casilla | Se detiene y te avisa | Márcala; sigue sola |
| Un CUFE no aparece en tus recibidos | Lo marca "no aparece" y sigue | Revísalo en el Resumen |
| 3 CUFE seguidos no aparecen | Pausa y los deja pendientes | Suele ser sesión cerrada: entra de nuevo y pulsa Descargar todos |
| La DIAN no responde a la búsqueda | Reintenta sola y, si sigue igual, recarga la página y continúa | Nada |
| La DIAN entrega un archivo de error en vez del ZIP | Vuelve a descargarlo; si falla dos veces, lo anota como error | En el Resumen, reintentar los que no bajaron |
| La página se recarga en plena descarga | Marca ese documento como "revisar" | Comprueba si bajó y reintenta |
| Cierras Chrome a la mitad | Recuerda el avance | Vuelve a abrir la página y pulsa Descargar todos |

**Alarma:** si la descarga se detiene y necesita que la mires (o termina con documentos sin bajar), suena una campanita suave cada 20 segundos, parpadea el título de la pestaña y sale una notificación. Se apaga al hacer clic en la página.

## Varios perfiles

Con Chrome, Edge o Brave, si hay más de un perfil el instalador pregunta en cuáles instalar (Enter = todos los que faltan) y repite la guía en cada uno. Todos cargan la misma carpeta, así que **se actualiza una sola vez para todos**: cada perfil toma la versión nueva al abrirlo.

## Actualizar

**Actualización automática (con la aplicación):** viene activada. Una vez al día baja la última versión publicada, sin ventanas. Se desactiva desde el menú del programa y se quita al desinstalar.

Sin ella, te avisa:

- Una vez al día, al abrir la página de Documentos recibidos, la extensión pregunta a GitHub cuál es la última versión publicada. Si hay una nueva, aparece un aviso azul en el panel y una notificación de Windows. Se puede apagar en **Resumen → Avisarme si hay una versión nueva**.
- Para instalarla, abre **QuietRadianes-Extensión** y pulsa **Actualizar** (con la instalación por ZIP: `Actualizar.bat`). Te pide confirmar, descarga la versión de este repositorio, comprueba que sea esta extensión y reemplaza los archivos. Vale para todos los navegadores: los que cargan la carpeta instalada la comparten, y si alguno la cargó desde otra carpeta, esa copia también se actualiza. La versión anterior queda en `extension.anterior`.
- La extensión **se recarga sola** al abrir Documentos recibidos (o al reiniciar el navegador). Si no lo hace, usa el botón **Aplicar ahora** del panel.
- En un equipo donde **todavía no está instalada**, `Actualizar.bat` la descarga y la instala. Basta pasar `Actualizar.bat` junto con la carpeta `archivos-internos`.
- Sin internet: `archivos-internos\Actualizar.ps1 -ZipLocal C:\ruta\archivo.zip` usa un ZIP ya descargado.

Si instalaste a mano, descarga el ZIP nuevo, reemplaza el contenido de tu carpeta y recarga la extensión.

## Desinstalar

- **Configuración → Aplicaciones → "QuietRadianes-Extensión" → Desinstalar**, o abre **QuietRadianes-Extensión** y pulsa **Desinstalar** (con la instalación por ZIP: `Desinstalar.bat`). Borra la carpeta y la entrada de Aplicaciones, y abre la página de extensiones.
- Último paso, en el navegador: en la tarjeta de la extensión pulsa **Quitar**. Chrome no permite que otro programa lo haga por ti. Tu lista de CUFE guardada se va con la extensión.
- Tus ZIP descargados no se tocan.

## Privacidad

Todo ocurre en tu navegador. Los CUFE y el avance se guardan solo en tu equipo y no se envían a ningún servidor. La única conexión externa es la consulta diaria de versiones a GitHub (sin ningún dato tuyo; se puede apagar). Detalle en [PRIVACIDAD.md](PRIVACIDAD.md).

## Permisos que pide

- **Acceso a `catalogo-vpfe.dian.gov.co/Document/Received*`**: es la única página donde actúa.
- **storage**: guardar tu lista y el avance.
- **notifications**: el aviso cuando Cloudflare pide verificar y cuando hay una versión nueva.
- **downloads**: comprobar que el ZIP de cada documento llegó de verdad.

## Limitaciones

- Si la DIAN cambia el diseño de la página, puede dejar de funcionar hasta que se actualice `content.js`.
- Comprueba que el navegador haya recibido el ZIP, no el contenido que trae dentro.
- Solo baja lo que tu cuenta ya puede descargar a mano.

## Licencia

Pendiente de definir por el autor antes de publicar.
