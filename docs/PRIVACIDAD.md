# Política de privacidad: QuietRadianes-Extensión

Última actualización: 2026-12-06

## Resumen

La extensión **no recopila, no envía y no comparte** ningún dato personal. Todo se queda en tu navegador. La única conexión que hace es una consulta pública a GitHub para saber si hay una versión nueva (ver abajo).

## Qué datos maneja y dónde quedan

- **La lista de CUFE que pegas y el avance** (cuáles se descargaron, cuáles no aparecen). Se guardan en el almacenamiento local de la extensión en tu navegador (`chrome.storage.local`). Puedes borrarlos con "Nueva lista" y "Olvidar historial", o desinstalando la extensión.
- **La página de la DIAN que tienes abierta.** La extensión lee y rellena campos de la página de Documentos recibidos solo para buscar y pulsar la descarga, igual que lo harías a mano.

## Consulta de versiones (solo instalación sin tienda)

Si instalaste la extensión con "Cargar sin empaquetar", una vez al día (como máximo) pide a `api.github.com` la última versión publicada del proyecto. Es una petición pública sin cuenta ni datos tuyos; como en cualquier conexión a internet, GitHub ve tu dirección IP. La extensión guarda localmente la fecha de la última consulta y el número de versión. Puedes apagarla en **Resumen → Avisarme si hay una versión nueva**. Si algún día se publica en una tienda de extensiones, esa versión no hace esta consulta.

`Actualizar.bat`, solo cuando tú lo ejecutas, descarga la versión nueva desde `github.com`.

## Qué NO hace

- No envía datos tuyos a servidores del autor ni de terceros.
- No usa analítica, publicidad, rastreadores ni cookies propias.
- No lee contraseñas, correos, tokens de sesión ni datos de otras páginas.
- No guarda el contenido de los documentos descargados.
- No marca ni resuelve la verificación de Cloudflare.

## El actualizador

Al instalar o actualizar en Windows, el programa mira en los ajustes de Chrome, Edge, Brave y Opera de tu usuario **solo la carpeta desde la que cargaron esta extensión**, para poner al día esa copia. No lee historial, contraseñas ni cookies, y no envía nada.

Al instalar se leen además el nombre y la cuenta de cada perfil del navegador, solo para que elijas en cuáles instalar; no se guardan.

La actualización automática viene activada: una tarea de Windows de tu usuario consulta GitHub una vez al día y baja la versión nueva si la hay. Se desactiva desde el menú del programa y se quita al desinstalar.

## Permisos

- **Acceso a `https://catalogo-vpfe.dian.gov.co/Document/Received*`**: para mostrar el panel y operar el formulario de esa página.
- **storage**: para recordar tu lista y el avance entre sesiones.
- **notifications**: para avisarte cuando Cloudflare pide verificar y cuando hay una versión nueva.
- **downloads**: para comprobar que el ZIP de cada documento llegó de verdad (la DIAN a veces entrega un archivo de error). Solo mira las descargas hechas desde el momento en que pulsa el botón, y no envía nada fuera de tu equipo.

## Cambios y contacto

Si esta política cambia, se actualizará en este archivo con una nueva fecha. Para preguntas, abre un *issue* en el repositorio del proyecto.
