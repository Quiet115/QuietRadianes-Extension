// QuietRadianes-Extensión: recorre una lista de CUFE en "Documentos recibidos",
// busca cada uno y pulsa el botón de descarga de su fila.
// No toca la verificación de Cloudflare: espera a que la página tenga su respuesta y,
// si Cloudflare pide marcar la casilla, se detiene y avisa a la persona.
(() => {
  if (document.getElementById('radian-panel')) return;

  const CLAVE = 'radianEstado';
  const RX_CUFE = /\b[0-9a-f]{96}\b/gi;
  const PAUSA_ENTRE_DESCARGAS_MS = 3000; // ritmo tranquilo para no saturar a la DIAN
  const ESPERA_ANTES_DE_ALARMA_MS = 8000; // si la verificación tarda más, Cloudflare está pidiendo la casilla
  const ESPERA_MAXIMA_VERIFICACION_MS = 15 * 60 * 1000;
  const MAX_NO_ENCONTRADOS_SEGUIDOS = 3; // más seguidos suele ser sesión cerrada
  const ESPERA_BUSQUEDA_MS = 45_000; // cuánto esperar la respuesta de la DIAN antes de reintentar
  const ESPERA_ARCHIVO_MS = 60_000; // cuánto esperar a que aparezca el ZIP
  const ESPERA_ENTRE_INTENTOS_MS = 5000;
  const MAX_SIN_ARCHIVO_SEGUIDOS = 3; // más seguidos: la DIAN o el navegador están fallando
  const TEXTO = {
    ok: 'descargado',
    'no-encontrado': 'no aparece',
    error: 'error',
    saltado: 'saltado',
    revisar: 'revisar',
  };

  let estado = { cufes: [], idx: 0, resultados: {}, pendiente: null, mini: false };
  let ocupado = false; // hay un documento en proceso
  let corriendo = false; // modo "Descargar todos" activo
  let pedirPausa = false;

  const dormir = (ms) => new Promise((r) => setTimeout(r, ms));
  async function esperar(condicion, ms, paso = 250) {
    const fin = Date.now() + ms;
    while (Date.now() < fin) {
      const v = condicion();
      if (v) return v;
      if (pedirPausa) return null;
      await dormir(paso);
    }
    return null;
  }
  const guardar = () => chrome.storage.local.set({ [CLAVE]: estado });
  const el = (tag, props = {}, ...hijos) => {
    const n = Object.assign(document.createElement(tag), props);
    hijos.forEach((h) => n.append(h));
    return n;
  };
  const tokenCloudflare = () => document.querySelector('input[name="cf-turnstile-response"]')?.value;

  // ---------- Interfaz ----------
  const panel = el('section', { id: 'radian-panel', role: 'region', ariaLabel: 'QuietRadianes-Extensión' });
  const botonMini = el('button', { type: 'button', title: 'Minimizar o mostrar el panel' });
  const titulo = el('h2', {}, el('span', { textContent: 'QuietRadianes-Extensión' }), botonMini);
  const cuerpo = el('div', { className: 'cuerpo' });

  const zonaLista = el('div');
  const areaLista = el('textarea', {
    id: 'radian-lista',
    placeholder: 'Pega aquí la columna CUFE/CUDE del Excel (uno por línea).',
  });
  const botonCargar = el('button', { type: 'button', textContent: 'Cargar lista' });
  zonaLista.append(el('label', { htmlFor: 'radian-lista', textContent: 'Lista de CUFE' }), areaLista, botonCargar);

  const zonaAvance = el('div');
  const textoAvance = el('div');
  const barra = el('div', { className: 'barra' }, el('div'));
  const actual = el('div', { className: 'actual' });
  const botonTodos = el('button', { type: 'button', className: 'principal' });
  const botonUno = el('button', { type: 'button', textContent: 'Solo este' });
  const estadoTxt = el('div', { className: 'estado', role: 'status', ariaLive: 'polite' });
  const botonAnterior = el('button', { type: 'button', textContent: '◀ Anterior' });
  const botonSaltar = el('button', { type: 'button', textContent: 'Saltar ▶' });
  const botonNueva = el('button', { type: 'button', textContent: 'Nueva lista' });
  const resumen = el('div');
  const botonCopiar = el('button', { type: 'button', textContent: 'Copiar CUFE sin descargar' });
  const botonReintentar = el('button', { type: 'button', textContent: 'Reintentar los que no bajaron' });
  const botonOlvidar = el('button', { type: 'button', textContent: 'Olvidar historial' });
  const detalles = el(
    'details', {}, el('summary', { textContent: 'Resumen' }), resumen, botonCopiar, botonReintentar, botonOlvidar
  );
  const casillaAviso = el('input', { type: 'checkbox', id: 'radian-avisar', checked: true });
  const etiquetaAviso = el(
    'label', { className: 'opcion', htmlFor: 'radian-avisar' }, casillaAviso, ' Avisarme si hay una versión nueva'
  );
  detalles.append(el('div', {}, etiquetaAviso));
  zonaAvance.append(
    textoAvance, barra, actual, botonTodos, estadoTxt, botonUno, botonAnterior, botonSaltar, botonNueva, detalles
  );

  // Aviso de versión nueva (solo se muestra si hay algo que contar).
  const avisoActualizacion = el('div', { className: 'aviso-act', role: 'status' });
  avisoActualizacion.hidden = true;

  cuerpo.append(avisoActualizacion, zonaLista, zonaAvance);
  panel.append(titulo, cuerpo);
  document.body.append(panel);

  function avisar(texto, tipo = '') {
    estadoTxt.textContent = texto;
    estadoTxt.className = 'estado ' + tipo;
  }

  // ---------- Alarma de verificación ----------
  const tituloOriginal = document.title;
  const REPETIR_SONIDO_MS = 20_000;
  let parpadeo = null;
  let repetirSonido = null;
  let audio = null;

  // Se crea al pulsar un botón del panel, porque Chrome solo deja sonar audio tras un clic.
  function prepararAudio() {
    try {
      audio = audio || new AudioContext();
      if (audio.state === 'suspended') audio.resume();
    } catch {
      audio = null;
    }
  }

  // Campanita suave de dos tonos (Mi y La), volumen bajo y apagado gradual.
  function sonarCampanita() {
    if (!audio) return;
    const ahora = audio.currentTime;
    [[659.25, 0], [880, 0.22]].forEach(([frecuencia, retraso]) => {
      const osc = audio.createOscillator();
      const vol = audio.createGain();
      osc.type = 'sine';
      osc.frequency.value = frecuencia;
      vol.gain.setValueAtTime(0.0001, ahora + retraso);
      vol.gain.exponentialRampToValueAtTime(0.12, ahora + retraso + 0.02);
      vol.gain.exponentialRampToValueAtTime(0.0001, ahora + retraso + 0.9);
      osc.connect(vol).connect(audio.destination);
      osc.start(ahora + retraso);
      osc.stop(ahora + retraso + 1);
    });
  }

  function alarmaOn() {
    if (parpadeo) return;
    panel.classList.add('alerta');
    avisar('Cloudflare pide verificar: marca la casilla abajo a la derecha. Después sigo solo.', 'alerta');
    let alterno = false;
    parpadeo = setInterval(() => {
      alterno = !alterno;
      document.title = alterno ? '⚠ VERIFICA CLOUDFLARE' : tituloOriginal;
    }, 1000);
    sonarCampanita();
    repetirSonido = setInterval(sonarCampanita, REPETIR_SONIDO_MS);
    chrome.runtime.sendMessage({ tipo: 'alarma' }).catch(() => {});
  }
  function alarmaOff() {
    if (!parpadeo) return;
    clearInterval(parpadeo);
    clearInterval(repetirSonido);
    parpadeo = null;
    repetirSonido = null;
    document.title = tituloOriginal;
    panel.classList.remove('alerta');
    chrome.runtime.sendMessage({ tipo: 'resuelto' }).catch(() => {});
  }

  // ---------- Alarma de "revisa esto" ----------
  // Suena cuando la descarga se detiene y hace falta una persona; se apaga al tocar la página.
  let revision = null;
  const audioListo = () => audio?.state === 'running';
  const avisarRevision = () =>
    // Si la página no puede sonar (por ejemplo, tras recargarse sola), suena la notificación de Windows.
    chrome.runtime.sendMessage({ tipo: 'alarma', motivo: 'revisar', texto: estadoTxt.textContent, sonar: !audioListo() }).catch(() => {});

  function revisarOn() {
    revisarOff();
    panel.classList.add('alerta');
    let vueltas = 0;
    revision = setInterval(() => {
      vueltas++;
      document.title = vueltas % 2 ? '⚠ REVISA LA DESCARGA' : tituloOriginal;
      if (vueltas % (REPETIR_SONIDO_MS / 1000) === 0) {
        if (audioListo()) sonarCampanita();
        else avisarRevision();
      }
    }, 1000);
    sonarCampanita();
    avisarRevision();
    for (const tipo of ['pointerdown', 'keydown']) document.addEventListener(tipo, revisarOff, true);
  }
  function revisarOff() {
    if (!revision) return;
    clearInterval(revision);
    revision = null;
    document.title = tituloOriginal;
    panel.classList.remove('alerta');
    for (const tipo of ['pointerdown', 'keydown']) document.removeEventListener(tipo, revisarOff, true);
    chrome.runtime.sendMessage({ tipo: 'resuelto' }).catch(() => {});
  }

  async function esperarVerificacion() {
    if (tokenCloudflare()) return true;
    avisar('Esperando la verificación de Cloudflare…');
    if (await esperar(tokenCloudflare, ESPERA_ANTES_DE_ALARMA_MS)) return true;
    if (pedirPausa) return false;
    alarmaOn();
    const ok = await esperar(tokenCloudflare, ESPERA_MAXIMA_VERIFICACION_MS);
    alarmaOff();
    return !!ok;
  }

  // ---------- Estado y pintado ----------
  function contar() {
    const c = { ok: 0, 'no-encontrado': 0, error: 0, saltado: 0, revisar: 0, pendientes: 0 };
    for (const cufe of estado.cufes) {
      const r = estado.resultados[cufe];
      if (r) c[r]++;
      else c.pendientes++;
    }
    return c;
  }

  function pintar() {
    panel.classList.toggle('mini', !!estado.mini);
    botonMini.textContent = estado.mini ? 'Mostrar' : '–';
    const hayLista = estado.cufes.length > 0;
    zonaLista.hidden = hayLista;
    zonaAvance.hidden = !hayLista;
    if (!hayLista) return;

    const total = estado.cufes.length;
    const terminado = estado.idx >= total;
    const c = contar();
    textoAvance.textContent = terminado
      ? `Terminado: ${c.ok} de ${total} descargados.`
      : `Documento ${estado.idx + 1} de ${total} · descargados ${c.ok}`;
    barra.firstChild.style.width = `${Math.round((Math.min(estado.idx, total) / total) * 100)}%`;
    const cufe = estado.cufes[estado.idx];
    actual.textContent = terminado ? '' : `CUFE ${cufe.slice(0, 24)}…${cufe.slice(-8)}` +
      (estado.resultados[cufe] ? ` (antes: ${TEXTO[estado.resultados[cufe]]})` : '');

    botonTodos.textContent = corriendo ? (pedirPausa ? 'Pausando…' : '⏸ Pausar') : '▶ Descargar todos';
    botonTodos.disabled = terminado || (corriendo && pedirPausa) || (!corriendo && ocupado);
    const quieto = !corriendo && !ocupado;
    botonUno.disabled = !quieto || terminado;
    botonSaltar.disabled = !quieto || terminado;
    botonAnterior.disabled = !quieto || estado.idx === 0;
    botonNueva.disabled = !quieto;
    botonReintentar.disabled = !quieto;
    botonOlvidar.disabled = !quieto;
    resumen.textContent =
      `Descargados: ${c.ok} · No aparecen: ${c['no-encontrado']} · Errores: ${c.error + c.revisar} · ` +
      `Saltados: ${c.saltado} · Pendientes: ${c.pendientes}`;
  }

  // Siguiente que aún no esté descargado.
  function avanzar() {
    let i = estado.idx + 1;
    while (i < estado.cufes.length && estado.resultados[estado.cufes[i]] === 'ok') i++;
    estado.idx = i;
  }

  function buscarFila(cufe) {
    for (const fila of document.querySelectorAll('#tableDocuments tbody tr')) {
      if ((fila.getAttribute('data-id') || '').toLowerCase() === cufe) return fila;
      const boton = fila.querySelector('button[id]');
      if (boton && boton.id.toLowerCase() === cufe) return fila;
    }
    return null;
  }

  const preguntarArchivo = (cufe, desde) =>
    chrome.runtime.sendMessage({ tipo: 'descarga', cufe, desde }).catch(() => null);

  // Espera a que el navegador tenga de verdad el ZIP. Devuelve 'ok', 'fallo' o 'nada'.
  async function esperarArchivo(cufe, desde) {
    const fin = Date.now() + ESPERA_ARCHIVO_MS;
    let r = 'nada';
    // 'bajando' alarga la espera (por ejemplo, si el navegador pregunta dónde guardar).
    while (Date.now() < fin || (r === 'bajando' && Date.now() < fin + 4 * ESPERA_ARCHIVO_MS)) {
      await dormir(1000);
      r = await preguntarArchivo(cufe, desde);
      if (!r) return 'ok'; // sin respuesta (extensión a medio actualizar): como antes
      if (r === 'ok' || r === 'fallo') return r;
    }
    return 'nada';
  }

  function anotarDescargado(cufe) {
    estado.pendiente = null;
    estado.resultados[cufe] = 'ok';
    avanzar();
    avisar('Descargado.', 'ok');
    return guardar();
  }

  // Escribe el CUFE, pulsa Buscar y espera; si la DIAN no contesta, lo intenta otra vez.
  // Devuelve 'ok', 'sin-respuesta' o 'sin-campo'.
  async function buscarEnDian(cufe) {
    for (let vez = 1; vez <= 2; vez++) {
      if (vez === 2) {
        avisar('La DIAN no respondió. Reintento la búsqueda…', 'error');
        await dormir(ESPERA_ENTRE_INTENTOS_MS);
      }
      if (pedirPausa) break;
      // El campo y el botón se localizan cada vez: la página puede cambiarlos por otros.
      const campo = document.getElementById('DocumentKey');
      const buscar = document.querySelector('.btn-search');
      if (!campo || !buscar) return 'sin-campo';
      if (buscar.disabled && vez === 2) break; // sigue atascado: pulsarlo no sirve

      avisar('Buscando en la DIAN…');
      campo.value = cufe;
      campo.dispatchEvent(new Event('input', { bubbles: true }));
      campo.dispatchEvent(new Event('change', { bubbles: true }));
      buscar.click();
      await dormir(400);
      const libre = () => document.querySelector('.btn-search')?.disabled === false;
      if ((await esperar(libre, ESPERA_BUSQUEDA_MS)) || buscarFila(cufe)) {
        await dormir(300);
        return 'ok';
      }
    }
    return 'sin-respuesta';
  }

  // Ni reintentando: se recarga la página y se sigue solo (una vez por documento).
  async function sinRespuesta(cufe, motivo) {
    if (pedirPausa) return 'detener';
    if (corriendo && estado.recargado !== cufe) {
      estado.recargado = cufe;
      estado.seguir = Date.now();
      await guardar();
      avisar('La DIAN no respondió. Recargo la página y sigo solo…', 'error');
      location.reload();
    } else {
      avisar(motivo === 'sin-campo'
        ? 'No encuentro el campo "Código único". Recarga la página de Documentos recibidos.'
        : 'La DIAN no respondió a la búsqueda. Recarga la página (F5) y pulsa "Descargar todos".', 'error');
    }
    return 'detener';
  }

  // Procesa el documento actual. Devuelve 'ok', 'no-encontrado', 'sin-boton', 'sin-archivo' o 'detener'.
  async function procesar() {
    const cufe = estado.cufes[estado.idx];
    let desde = 0;
    for (let intento = 1; intento <= 2; intento++) {
      if (intento === 2) {
        avisar('La DIAN no entregó el archivo. Lo intento otra vez…', 'error');
        await dormir(ESPERA_ENTRE_INTENTOS_MS);
        if (pedirPausa) return 'detener';
        // Por si el primero llegó tarde: así no se baja dos veces.
        if ((await preguntarArchivo(cufe, desde)) === 'ok') {
          await anotarDescargado(cufe);
          return 'ok';
        }
      }
      let respuesta = await buscarEnDian(cufe);
      if (respuesta !== 'ok') return sinRespuesta(cufe, respuesta);

      let fila = buscarFila(cufe);
      if (!fila) {
        // Puede ser un tropiezo de la DIAN: se busca otra vez antes de darlo por perdido.
        avisar('No apareció. Busco otra vez…');
        await dormir(ESPERA_ENTRE_INTENTOS_MS);
        if (pedirPausa) return 'detener';
        respuesta = await buscarEnDian(cufe);
        if (respuesta !== 'ok') return sinRespuesta(cufe, respuesta);
        fila = buscarFila(cufe);
      }
      if (!fila) {
        estado.resultados[cufe] = 'no-encontrado';
        avanzar();
        await guardar();
        avisar('Ese CUFE no aparece en Documentos recibidos.', 'error');
        return 'no-encontrado';
      }
      const descargar = fila.querySelector('td.no-navigate button, button[class*="download"]');
      if (!descargar) {
        estado.resultados[cufe] = 'error';
        avanzar();
        await guardar();
        avisar('La fila no tiene botón de descarga (la DIAN no deja bajar ese documento).', 'error');
        return 'sin-boton';
      }

      if (!(await esperarVerificacion())) {
        if (!pedirPausa) avisar('La verificación de Cloudflare no se completó. Pulsa para reintentar.', 'error');
        return 'detener';
      }

      // Si la página se recarga durante la descarga, al volver se sabrá cuál quedó a medias.
      estado.pendiente = cufe;
      await guardar();
      desde = Date.now();
      descargar.click();
      avisar('Esperando el archivo…');
      const llego = await esperarArchivo(cufe, desde);
      if (llego === 'ok') {
        await anotarDescargado(cufe);
        return 'ok';
      }
      estado.pendiente = null;
      await guardar();
    }
    estado.resultados[cufe] = 'error';
    avanzar();
    await guardar();
    avisar('La DIAN no entregó el archivo, ni al segundo intento. Quedó anotado como error.', 'error');
    return 'sin-archivo';
  }

  function mensajeFinal() {
    const c = contar();
    avisar(`Lista terminada. Descargados: ${c.ok}. Sin descargar: ${estado.cufes.length - c.ok} (ver Resumen).`, 'ok');
  }

  async function descargarTodos() {
    corriendo = true;
    pedirPausa = false;
    pintar();
    let noEncontradosSeguidos = 0;
    let sinArchivoSeguidos = 0;
    let revisar = false;
    try {
      while (estado.idx < estado.cufes.length && !pedirPausa) {
        ocupado = true;
        pintar();
        const r = await procesar();
        ocupado = false;
        if (r === 'detener') {
          revisar = !pedirPausa && !estado.seguir; // si va a recargarse sola, no hace falta nadie
          break;
        }
        noEncontradosSeguidos = r === 'no-encontrado' ? noEncontradosSeguidos + 1 : 0;
        if (noEncontradosSeguidos >= MAX_NO_ENCONTRADOS_SEGUIDOS) {
          await deshacer('no-encontrado', MAX_NO_ENCONTRADOS_SEGUIDOS);
          avisar(
            `${MAX_NO_ENCONTRADOS_SEGUIDOS} CUFE seguidos no aparecen. Puede que la DIAN haya cerrado la sesión: ` +
            'recarga la página, entra de nuevo si hace falta y pulsa "Descargar todos" para seguir.',
            'error'
          );
          revisar = true;
          break;
        }
        sinArchivoSeguidos = r === 'sin-archivo' ? sinArchivoSeguidos + 1 : 0;
        if (sinArchivoSeguidos >= MAX_SIN_ARCHIVO_SEGUIDOS) {
          await deshacer('error', MAX_SIN_ARCHIVO_SEGUIDOS);
          avisar(
            `${MAX_SIN_ARCHIVO_SEGUIDOS} documentos seguidos sin archivo. Recarga la página (F5), revisa que el ` +
            'navegador no esté bloqueando las descargas y pulsa "Descargar todos".',
            'error'
          );
          revisar = true;
          break;
        }
        pintar();
        if (estado.idx < estado.cufes.length && !pedirPausa) await esperar(() => pedirPausa, PAUSA_ENTRE_DESCARGAS_MS);
      }
      if (estado.idx >= estado.cufes.length) {
        mensajeFinal();
        const c = contar();
        revisar = c.error + c.revisar + c['no-encontrado'] > 0;
      } else if (pedirPausa) avisar('En pausa. Pulsa "Descargar todos" para seguir.');
    } catch (e) {
      avisar('Error inesperado: ' + e.message, 'error');
      revisar = true;
    } finally {
      alarmaOff();
      ocupado = false;
      corriendo = false;
      pedirPausa = false;
      pintar();
      botonTodos.focus();
      if (revisar) revisarOn();
    }
  }

  // Vuelve a dejar pendientes los últimos N con ese resultado y se ubica en el primero de ellos.
  async function deshacer(resultado, n) {
    let quitados = 0;
    let i = estado.idx - 1;
    while (i >= 0 && quitados < n) {
      const cufe = estado.cufes[i];
      if (estado.resultados[cufe] === resultado) {
        delete estado.resultados[cufe];
        quitados++;
      }
      i--;
    }
    estado.idx = i + 1;
    await guardar();
  }

  // ---------- Eventos ----------
  botonMini.addEventListener('click', () => {
    estado.mini = !estado.mini;
    guardar();
    pintar();
  });

  botonCargar.addEventListener('click', async () => {
    const vistos = new Set();
    const cufes = (areaLista.value.match(RX_CUFE) || [])
      .map((c) => c.toLowerCase())
      .filter((c) => !vistos.has(c) && vistos.add(c));
    if (!cufes.length) {
      alert('No encontré ningún CUFE (códigos de 96 caracteres) en lo que pegaste.');
      return;
    }
    estado.cufes = cufes;
    estado.idx = -1;
    avanzar(); // salta los que ya se descargaron en otra ocasión
    estado.pendiente = null;
    await guardar();
    const ya = cufes.filter((c) => estado.resultados[c] === 'ok').length;
    pintar();
    avisar(`${cufes.length} CUFE cargados${ya ? `; ${ya} ya estaban descargados y los salto` : ''}.`);
    botonTodos.focus();
  });

  botonTodos.addEventListener('click', () => {
    prepararAudio();
    if (corriendo) {
      pedirPausa = true;
      pintar();
    } else if (!ocupado) {
      estado.recargado = null; // cada vez que la persona arranca, vuelve a haber reintentos
      descargarTodos();
    }
  });

  botonUno.addEventListener('click', async () => {
    prepararAudio();
    if (ocupado || corriendo) return;
    ocupado = true;
    pintar();
    try {
      await procesar();
      if (estado.idx >= estado.cufes.length) mensajeFinal();
    } catch (e) {
      avisar('Error inesperado: ' + e.message, 'error');
    } finally {
      alarmaOff();
      ocupado = false;
      pintar();
    }
  });

  botonSaltar.addEventListener('click', async () => {
    const cufe = estado.cufes[estado.idx];
    if (!estado.resultados[cufe]) estado.resultados[cufe] = 'saltado';
    avanzar();
    await guardar();
    avisar('');
    pintar();
  });

  botonAnterior.addEventListener('click', async () => {
    estado.idx = Math.max(0, estado.idx - 1);
    await guardar();
    avisar('');
    pintar();
  });

  botonNueva.addEventListener('click', async () => {
    estado.cufes = [];
    estado.idx = 0;
    await guardar();
    areaLista.value = '';
    avisar('');
    pintar();
    areaLista.focus();
  });

  botonCopiar.addEventListener('click', async () => {
    const faltan = estado.cufes.filter((c) => estado.resultados[c] !== 'ok');
    await navigator.clipboard.writeText(faltan.join('\n'));
    avisar(`Copiados ${faltan.length} CUFE sin descargar.`, 'ok');
  });

  botonReintentar.addEventListener('click', async () => {
    let n = 0;
    for (const cufe of estado.cufes) {
      if (estado.resultados[cufe] && estado.resultados[cufe] !== 'ok') {
        delete estado.resultados[cufe];
        n++;
      }
    }
    estado.idx = -1;
    avanzar();
    await guardar();
    pintar();
    avisar(n ? `${n} documentos vuelven a quedar pendientes.` : 'No hay documentos para reintentar.');
  });

  botonOlvidar.addEventListener('click', async () => {
    if (!confirm('¿Olvidar qué documentos ya se descargaron? La lista actual se mantiene.')) return;
    estado.resultados = {};
    estado.idx = 0;
    await guardar();
    avisar('');
    pintar();
  });

  // ---------- Versiones nuevas ----------
  const CLAVE_AVISAR = 'radianAvisarActualizaciones';

  function mostrarAviso(info) {
    avisoActualizacion.replaceChildren();
    // Los archivos nuevos ya están en la carpeta (Actualizar.bat): se aplican solos, una vez por versión
    // y solo si no hay una descarga en marcha.
    if (info.enDisco && !corriendo && !ocupado && sessionStorage.getItem('radianAplicada') !== info.enDisco) {
      sessionStorage.setItem('radianAplicada', info.enDisco);
      avisoActualizacion.textContent = `Actualizando a la versión ${info.enDisco}…`;
      avisoActualizacion.hidden = false;
      chrome.runtime.sendMessage({ tipo: 'recargar' }).catch(() => {});
      setTimeout(() => location.reload(), 2000);
      return;
    }
    if (info.enDisco) {
      // La recarga automática no bastó o hay una descarga en marcha: queda el botón.
      const aplicar = el('button', { type: 'button', textContent: 'Aplicar ahora' });
      aplicar.addEventListener('click', () => {
        avisoActualizacion.replaceChildren('Extensión recargada. Pulsa F5 en esta página para empezar con la versión nueva.');
        chrome.runtime.sendMessage({ tipo: 'recargar' }).catch(() => {});
      });
      avisoActualizacion.append(
        el('div', { textContent: `Ya está instalada la versión ${info.enDisco} en tu equipo (aquí corre la ${info.actual}).` }),
        aplicar
      );
    } else if (info.nueva) {
      avisoActualizacion.append(
        el('div', { textContent: `Hay una versión nueva: ${info.nueva} (tienes la ${info.actual}). ` }),
        el('div', { textContent: 'Abre "QuietRadianes-Extensión" en el escritorio y pulsa Actualizar (o ejecuta Actualizar.bat). Más en ' }, el('a', {
          href: info.url, target: '_blank', rel: 'noopener noreferrer', textContent: 'la página de versiones',
        }), '.')
      );
    } else {
      avisoActualizacion.hidden = true;
      return;
    }
    avisoActualizacion.hidden = false;
  }

  casillaAviso.addEventListener('change', () => {
    chrome.storage.local.set({ [CLAVE_AVISAR]: casillaAviso.checked });
    if (!casillaAviso.checked) avisoActualizacion.hidden = true;
    else buscarActualizacion();
  });

  function buscarActualizacion() {
    chrome.runtime.sendMessage({ tipo: 'buscar-actualizacion' }).then((info) => {
      if (info) mostrarAviso(info);
    }).catch(() => {});
  }

  // Una pestaña que ya estaba abierta se entera de la versión nueva al volver a ella.
  document.addEventListener('visibilitychange', () => {
    if (!document.hidden && !corriendo && !ocupado) buscarActualizacion();
  });

  // ---------- Arranque ----------
  chrome.storage.local.get(CLAVE_AVISAR).then((d) => { casillaAviso.checked = d[CLAVE_AVISAR] !== false; });
  buscarActualizacion();
  chrome.storage.local.get(CLAVE).then((datos) => {
    if (datos[CLAVE]) estado = Object.assign(estado, datos[CLAVE]);
    if (estado.pendiente) {
      // La página se recargó en plena descarga: puede que no haya bajado.
      estado.resultados[estado.pendiente] = 'revisar';
      const i = estado.cufes.indexOf(estado.pendiente);
      if (i >= 0) estado.idx = i;
      estado.pendiente = null;
      guardar();
      avisar('La página se recargó durante la última descarga. Revisa si bajó; si no, pulsa "Descargar todos" para seguir desde ahí.', 'error');
      revisarOn();
    }
    // La recargó la propia extensión porque la DIAN no respondía: sigue sola (solo si fue hace un momento).
    const seguir = estado.seguir && Date.now() - estado.seguir < 120_000;
    if (estado.seguir) {
      estado.seguir = null;
      guardar();
    }
    pintar();
    if (seguir) {
      avisar('Página recargada. Sigo en 3 segundos…');
      setTimeout(() => { if (!corriendo && !ocupado) descargarTodos(); }, 3000);
    }
  });
})();
