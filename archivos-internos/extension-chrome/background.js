// Segundo plano de QuietRadianes-Extensión:
// 1) notificación de Windows cuando Cloudflare pide verificar (silenciosa: el sonido lo pone el panel);
// 2) aviso de versiones nuevas en GitHub (solo si se instaló sin tienda y la persona no lo apagó).

const REPO = 'Quiet115/QuietRadianes-Extension'; // usuario/repositorio de GitHub donde se publican las versiones
const ID_ALARMA = 'radian-verificar';
const ID_ACTUALIZACION = 'radian-actualizacion';
const CLAVE_ACTUALIZACION = 'radianActualizacion'; // { revisado, version, avisada }
const CLAVE_AVISAR = 'radianAvisarActualizaciones'; // false = la persona apagó el aviso
const REVISAR_CADA_MS = 24 * 60 * 60 * 1000;
const URL_VERSIONES = `https://github.com/${REPO}/releases/latest`;
let pestana = null; // { tabId, windowId } de la página que pidió la alarma
const esFirefox = chrome.runtime.getURL('').startsWith('moz-extension:');

// ---------- Versiones ----------
const versionValida = (v) => /^v?\d+(\.\d+){0,3}$/.test(String(v));
const aNumeros = (v) => String(v).replace(/^v/i, '').split('.').map((n) => parseInt(n, 10) || 0);
function esMayor(a, b) {
  const x = aNumeros(a);
  const y = aNumeros(b);
  for (let i = 0; i < Math.max(x.length, y.length); i++) {
    if ((x[i] || 0) !== (y[i] || 0)) return (x[i] || 0) > (y[i] || 0);
  }
  return false;
}

// Las instalaciones desde la tienda ya se actualizan solas: el aviso solo sirve para "cargar sin empaquetar".
async function instaladaSinTienda() {
  try {
    return (await chrome.management.getSelf()).installType === 'development';
  } catch {
    // Sin la API: las instaladas desde la tienda traen update_url en el manifiesto; las sin empaquetar no.
    return !chrome.runtime.getManifest().update_url;
  }
}

// Versión que hay ahora en la carpeta (cambia cuando Actualizar.bat reemplaza los archivos).
async function versionEnDisco() {
  try {
    const r = await fetch(chrome.runtime.getURL('manifest.json'), { cache: 'no-store' });
    return (await r.json()).version;
  } catch {
    return null;
  }
}

async function ultimaVersionPublicada() {
  try {
    const r = await fetch(`https://api.github.com/repos/${REPO}/releases/latest`, {
      headers: { Accept: 'application/vnd.github+json' },
      cache: 'no-store',
    });
    if (!r.ok) return null; // 404 si aún no hay versiones publicadas
    const tag = (await r.json()).tag_name;
    return versionValida(tag) ? String(tag).replace(/^v/i, '') : null;
  } catch {
    return null; // sin conexión: se reintenta mañana
  }
}

// Devuelve lo que el panel necesita mostrar. Consulta GitHub como máximo una vez al día.
async function revisarActualizaciones() {
  const actual = chrome.runtime.getManifest().version;
  const resultado = { actual, nueva: null, enDisco: null, url: URL_VERSIONES };

  const enDisco = await versionEnDisco();
  if (enDisco && esMayor(enDisco, actual)) resultado.enDisco = enDisco;

  const datos = await chrome.storage.local.get([CLAVE_ACTUALIZACION, CLAVE_AVISAR]);
  if (datos[CLAVE_AVISAR] === false || !(await instaladaSinTienda())) return resultado;

  const guardado = datos[CLAVE_ACTUALIZACION] || {};
  if (Date.now() - (guardado.revisado || 0) >= REVISAR_CADA_MS) {
    guardado.revisado = Date.now(); // también si falla, para no insistir
    const publicada = await ultimaVersionPublicada();
    if (publicada) guardado.version = publicada;
    await chrome.storage.local.set({ [CLAVE_ACTUALIZACION]: guardado });
  }

  const hayNueva = guardado.version && esMayor(guardado.version, resultado.enDisco || actual);
  if (hayNueva) {
    resultado.nueva = guardado.version;
    if (guardado.avisada !== guardado.version) {
      guardado.avisada = guardado.version;
      await chrome.storage.local.set({ [CLAVE_ACTUALIZACION]: guardado });
      chrome.notifications.create(ID_ACTUALIZACION, {
        type: 'basic',
        iconUrl: 'icono128.png',
        title: 'QuietRadianes-Extensión: hay una versión nueva',
        message: `Ya está la versión ${guardado.version} (tienes la ${actual}). Haz clic para ver cómo actualizar.`,
      });
    }
  }
  return resultado;
}

// ---------- ¿Llegó el archivo? ----------
// La DIAN a veces entrega un archivo "error" de 1 byte en lugar del ZIP, y para el navegador eso también es
// una descarga "hecha". Se mira el historial de descargas, solo desde el momento del clic.
async function estadoDescarga(cufe, desde) {
  const lista = await chrome.downloads.search({ startedAfter: new Date(desde - 1000).toISOString() });
  const nombre = (d) => (d.filename || '').split(/[\\/]/).pop().toLowerCase();
  const deEste = (d) => nombre(d).startsWith(cufe) || `${d.url} ${d.finalUrl || ''} ${d.referrer || ''}`.includes('dian.gov.co');
  if (lista.some((d) => deEste(d) && nombre(d).endsWith('.zip') && d.state === 'complete' && d.fileSize > 100)) return 'ok';
  const fallo = (d) =>
    /^error( \(\d+\))?(\.[a-z]+)?$/.test(nombre(d)) ||
    (deEste(d) && (d.state === 'interrupted' || (d.state === 'complete' && d.fileSize <= 100)));
  if (lista.some(fallo)) return 'fallo';
  return lista.some((d) => deEste(d) && d.state === 'in_progress') ? 'bajando' : 'nada';
}

// ---------- Mensajes ----------
chrome.runtime.onMessage.addListener((msg, sender, responder) => {
  if (msg.tipo === 'descarga') {
    estadoDescarga(msg.cufe, msg.desde).then(responder, () => responder(null));
    return true; // respuesta asíncrona
  } else if (msg.tipo === 'alarma' && sender.tab) {
    pestana = { tabId: sender.tab.id, windowId: sender.tab.windowId };
    const revisar = msg.motivo === 'revisar';
    chrome.notifications.clear(ID_ALARMA); // para que, al repetirse, vuelva a mostrarse y a sonar
    chrome.notifications.create(ID_ALARMA, {
      type: 'basic',
      iconUrl: 'icono128.png',
      title: `QuietRadianes-Extensión: ${revisar ? 'revisa la descarga' : 'verifica Cloudflare'}`,
      message: revisar
        ? `${msg.texto || 'La descarga se detuvo.'} Haz clic aquí para ir a la pestaña.`
        : 'La DIAN pide marcar la casilla de Cloudflare. Haz clic aquí para ir a la pestaña.',
      ...(esFirefox ? {} : { requireInteraction: true, silent: !msg.sonar }), // Firefox rechaza estas opciones
    });
  } else if (msg.tipo === 'resuelto') {
    chrome.notifications.clear(ID_ALARMA);
  } else if (msg.tipo === 'buscar-actualizacion') {
    revisarActualizaciones().then(responder, () => responder(null));
    return true; // respuesta asíncrona
  } else if (msg.tipo === 'recargar') {
    chrome.runtime.reload(); // aplica los archivos nuevos que dejó Actualizar.bat
  }
});

chrome.notifications.onClicked.addListener((id) => {
  if (id === ID_ALARMA && pestana) {
    chrome.tabs.update(pestana.tabId, { active: true });
    chrome.windows.update(pestana.windowId, { focused: true });
    chrome.notifications.clear(ID_ALARMA);
  } else if (id === ID_ACTUALIZACION) {
    chrome.tabs.create({ url: URL_VERSIONES });
    chrome.notifications.clear(ID_ACTUALIZACION);
  }
});
