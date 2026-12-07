# Guía visual de la instalación: una flecha animada con un cartel señala dónde pulsar.
# Solo MIRA la ventana del navegador (para saber dónde está cada botón); nunca hace clic ni escribe.
# La flecha deja pasar el ratón, así que no estorba.

function Show-GuiaExtension($nav, [string]$Carpeta, [int]$Minutos = 10, [string]$Registro,
  [IntPtr]$VentanaNav = [IntPtr]::Zero, [IntPtr]$VentanaCarpeta = [IntPtr]::Zero, [string]$Perfil, [string]$PerfilDir) {
  $ErrorActionPreference = 'Continue'   # un fallo suelto al leer la ventana no debe cortar la guía
  # Cada hecho se anota una sola vez en el registro de instalación.
  $anotado = @{}
  function Add-Nota([string]$texto) {
    if (-not $Registro -or $anotado[$texto]) { return }
    $anotado[$texto] = $true
    try { Add-Content $Registro "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  guía: $texto" -Encoding UTF8 } catch { }
  }
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing, UIAutomationClient, UIAutomationTypes
  if (-not ('Radian.Guia' -as [type])) {
    Add-Type -Namespace Radian -Name Guia -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(System.IntPtr h, System.Text.StringBuilder s, int max);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(System.IntPtr h, System.Text.StringBuilder s, int max);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(System.IntPtr h, out uint pid);
[DllImport("user32.dll")] public static extern bool GetWindowRect(System.IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern int GetWindowLong(System.IntPtr h, int index);
[DllImport("user32.dll")] public static extern int SetWindowLong(System.IntPtr h, int index, int value);
[DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int cmd);
[DllImport("user32.dll")] public static extern bool SetWindowPos(System.IntPtr h, System.IntPtr after, int x, int y, int cx, int cy, uint flags);
[DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint action, uint p, ref bool value, uint ini);
[StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
[DllImport("user32.dll")] public static extern System.IntPtr WindowFromPoint(POINT p);
[DllImport("user32.dll")] public static extern System.IntPtr GetAncestor(System.IntPtr h, uint flags);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(System.IntPtr h);
[DllImport("user32.dll")] public static extern bool IsIconic(System.IntPtr h);
'@
  }
  [void][Radian.Guia]::SetProcessDPIAware()

  $proceso = [IO.Path]::GetFileNameWithoutExtension($nav.Ruta)
  if ($proceso -eq 'launcher') { $proceso = 'opera' }
  $rxModo = '(?i)^(developer mode|modo (de |para )?(desarrollador(es)?|programador))$'
  # Edge en español dice "Cargar desempaquetado"; Chrome, "Cargar descomprimida".
  $rxCargar = '(?i)^(load unpacked|cargar (extensi.n )?(descomprimid[oa]|desempaquetad[oa]|sin empaquetar)( extensi.n)?)$'

  # Con las animaciones de Windows apagadas, la flecha se queda quieta.
  $animar = $true
  [void][Radian.Guia]::SystemParametersInfo(0x1042, 0, [ref]$animar, 0)

  $estado = @{ paso = ''; texto = ''; detalle = ''; teclas = $false; punta = $null; cola = $null; cartel = $null; origen = $null; fase = 0.0 }
  $clave = [System.Drawing.Color]::FromArgb(1, 2, 3)
  $naranja = [System.Drawing.Color]::FromArgb(255, 109, 0)
  $oscuro = [System.Drawing.Color]::FromArgb(29, 39, 51)
  $fTitulo = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold)
  $fDetalle = New-Object System.Drawing.Font('Segoe UI', 11)
  $fTecla = New-Object System.Drawing.Font('Segoe UI', 17, [System.Drawing.FontStyle]::Bold)

  $form = New-Object System.Windows.Forms.Form
  $form.FormBorderStyle = 'None'
  $form.ShowInTaskbar = $false
  $form.StartPosition = 'Manual'
  $form.BackColor = $clave
  $form.TransparencyKey = $clave
  $form.GetType().GetProperty('DoubleBuffered', [Reflection.BindingFlags]'Instance,NonPublic').SetValue($form, $true, $null)

  $form.Add_Paint({
    param($origen, $e)
    if (-not $estado.cartel) { return }
    Add-Nota "flecha dibujada en $($estado.cartel.X),$($estado.cartel.Y)"
    $g = $e.Graphics
    $g.SmoothingMode = 'AntiAlias'
    $g.TextRenderingHint = 'AntiAliasGridFit'
    $o = $estado.origen
    $c = $estado.cartel
    $r = New-Object System.Drawing.Rectangle(($c.X - $o.X), ($c.Y - $o.Y), $c.Width, $c.Height)
    $fondo = New-Object System.Drawing.SolidBrush($oscuro)
    $borde = New-Object System.Drawing.Pen($naranja, 5)
    $g.FillRectangle($fondo, $r)
    $g.DrawRectangle($borde, $r)
    $g.DrawString($estado.texto, $fTitulo, [System.Drawing.Brushes]::White, [single]($r.X + 16), [single]($r.Y + 12))
    if ($estado.teclas) {
      $x = $r.X + 18
      foreach ($t in 'Ctrl', '+', 'V') {
        $ancho = [int]$g.MeasureString($t, $fTecla).Width + 22
        if ($t -ne '+') { $g.FillRectangle([System.Drawing.Brushes]::White, $x, $r.Y + 56, $ancho, 48) }
        $pincel = if ($t -eq '+') { [System.Drawing.Brushes]::White } else { $fondo }
        $g.DrawString($t, $fTecla, $pincel, [single]($x + 10), [single]($r.Y + 63))
        $x += $ancho + 8
      }
      $g.DrawString($estado.detalle, $fDetalle, [System.Drawing.Brushes]::White, [single]($r.X + 16), [single]($r.Y + 116))
    } else {
      $g.DrawString($estado.detalle, $fDetalle, [System.Drawing.Brushes]::White, [single]($r.X + 16), [single]($r.Y + 54))
    }

    if ($estado.punta) {
      # La flecha avanza y retrocede en bucle sobre la línea que va del cartel al botón.
      $dx = $estado.punta.X - $estado.cola.X
      $dy = $estado.punta.Y - $estado.cola.Y
      $largo = [Math]::Max(1.0, [Math]::Sqrt($dx * $dx + $dy * $dy))
      $ux = $dx / $largo
      $uy = $dy / $largo
      $salto = if ($animar) { (([Math]::Sin($estado.fase) - 1) / 2) * 26 } else { 0 }
      $px = $estado.punta.X - $o.X + $ux * $salto
      $py = $estado.punta.Y - $o.Y + $uy * $salto
      $bx = $px - $ux * 34
      $by = $py - $uy * 34
      $qx = $estado.cola.X - $o.X + $ux * $salto
      $qy = $estado.cola.Y - $o.Y + $uy * $salto
      foreach ($capa in @(@{ color = [System.Drawing.Color]::White; extra = 6 }, @{ color = $naranja; extra = 0 })) {
        $lapiz = New-Object System.Drawing.Pen($capa.color, [single](12 + $capa.extra))
        $lapiz.StartCap = 'Round'
        $g.DrawLine($lapiz, [single]$qx, [single]$qy, [single]$bx, [single]$by)
        $m = 20 + $capa.extra
        $cabeza = [System.Drawing.PointF[]]@(
          (New-Object System.Drawing.PointF([single]($px + $ux * $capa.extra), [single]($py + $uy * $capa.extra))),
          (New-Object System.Drawing.PointF([single]($bx - $uy * $m), [single]($by + $ux * $m))),
          (New-Object System.Drawing.PointF([single]($bx + $uy * $m), [single]($by - $ux * $m)))
        )
        $relleno = New-Object System.Drawing.SolidBrush($capa.color)
        $g.FillPolygon($relleno, $cabeza)
        $relleno.Dispose()
        $lapiz.Dispose()
      }
    }
    $fondo.Dispose()
    $borde.Dispose()
  })

  $h = $form.Handle
  # Transparente al ratón, sin robar el foco y fuera de la barra de tareas.
  $ex = [Radian.Guia]::GetWindowLong($h, -20)
  [void][Radian.Guia]::SetWindowLong($h, -20, ($ex -bor 0x80000 -bor 0x20 -bor 0x08000000 -bor 0x80))

  function Get-Texto($hwnd, [switch]$Clase) {
    $s = New-Object System.Text.StringBuilder 256
    if ($Clase) { [void][Radian.Guia]::GetClassName($hwnd, $s, 256) } else { [void][Radian.Guia]::GetWindowText($hwnd, $s, 256) }
    $s.ToString()
  }
  function Get-Elementos($hwnd) {
    try {
      [System.Windows.Automation.AutomationElement]::FromHandle($hwnd).FindAll(
        [System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
    } catch { @() }
  }
  # Primer elemento visible cuyo nombre encaja; los que no son texto suelto tienen preferencia.
  function Find-Elemento($elementos, [string]$patron) {
    $texto = $null
    foreach ($el in $elementos) {
      try {
        $c = $el.Current
        if ($c.Name -notmatch $patron -or $c.IsOffscreen -or $c.BoundingRectangle.Width -le 0) { continue }
        if ($c.ControlType -ne [System.Windows.Automation.ControlType]::Text) { return $c }
        if (-not $texto) { $texto = $c }
      } catch { }
    }
    $texto
  }
  function Get-Rect($c) {
    $b = $c.BoundingRectangle
    New-Object System.Drawing.Rectangle([int]$b.X, [int]$b.Y, [int]$b.Width, [int]$b.Height)
  }
  # ¿Se ve ese punto, o hay otra ventana encima? (la propia flecha deja pasar y no cuenta)
  function Test-AlaVista($rect, [IntPtr]$ventana) {
    $p = New-Object Radian.Guia+POINT
    $p.X = $rect.X + [int]($rect.Width / 2)
    $p.Y = $rect.Y + [int]($rect.Height / 2)
    [Radian.Guia]::GetAncestor([Radian.Guia]::WindowFromPoint($p), 2) -eq $ventana
  }
  # ¿El modo de desarrollador ya está activado? Se lee del propio interruptor, en cualquier idioma del botón.
  function Test-ModoActivado($elementos) {
    foreach ($el in $elementos) {
      try {
        $p = $null
        if ($el.Current.Name -match $rxModo -and $el.TryGetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern, [ref]$p)) {
          return $p.Current.ToggleState -eq 'On'
        }
      } catch { }
    }
    $false
  }
  # La ventana de extensiones del navegador, aunque no sea la que está delante.
  function Find-Pagina {
    $candidatas = @($VentanaNav) + @(Get-Process -Name $proceso -ErrorAction SilentlyContinue | ForEach-Object { $_.MainWindowHandle })
    foreach ($c in $candidatas) {
      if ($c -ne [IntPtr]::Zero -and [Radian.Guia]::IsWindowVisible($c) -and -not [Radian.Guia]::IsIconic($c) -and (Get-Texto $c) -match '(?i)extens') { return $c }
    }
    [IntPtr]::Zero
  }
  # El icono de la carpeta 'extension' en la ventana de archivos, si está a la vista.
  function Find-CarpetaEnPantalla {
    if ($VentanaCarpeta -eq [IntPtr]::Zero -or -not [Radian.Guia]::IsWindowVisible($VentanaCarpeta) -or [Radian.Guia]::IsIconic($VentanaCarpeta)) { return $null }
    $nombre = Split-Path $Carpeta -Leaf
    foreach ($el in (Get-Elementos $VentanaCarpeta)) {
      try {
        $c = $el.Current
        if ($c.ControlType -ne [System.Windows.Automation.ControlType]::ListItem -or $c.Name -ne $nombre -or $c.IsOffscreen) { continue }
        $r = Get-Rect $c
        # El elemento es una fila ancha: se señala su principio, donde está el icono.
        $r.Width = [Math]::Min($r.Width, $r.Height * 4)
        if (Test-AlaVista $r $VentanaCarpeta) { return $r }
      } catch { }
    }
    $null
  }

  # Coloca el cartel hacia el centro de la ventana y la flecha entre el cartel y el botón.
  function Set-Senal($destino, $ventana, [string]$texto, [string]$detalle, [bool]$teclas) {
    if ($Perfil) { $texto = "$texto  ($($Perfil -replace ':.*', ''))" }
    $anchoTexto = [Math]::Max(
      [System.Windows.Forms.TextRenderer]::MeasureText($texto, $fTitulo).Width,
      [System.Windows.Forms.TextRenderer]::MeasureText($detalle, $fDetalle).Width)
    $ancho = [Math]::Max(300, $anchoTexto + 40)
    $alto = if ($teclas) { 154 } else { 94 }
    $cx = $destino.X + $destino.Width / 2
    $cy = $destino.Y + $destino.Height / 2
    $dx = ($ventana.X + $ventana.Width / 2) - $cx
    $dy = ($ventana.Y + $ventana.Height / 2) - $cy
    $largo = [Math]::Sqrt($dx * $dx + $dy * $dy)
    if ($largo -lt 1) { $dx = 0; $dy = 1; $largo = 1 }
    $ux = $dx / $largo
    $uy = $dy / $largo
    $punta = New-Object System.Drawing.Point([int]($cx + $ux * 30), [int]($cy + $uy * 30))
    $cola = New-Object System.Drawing.Point([int]($cx + $ux * 170), [int]($cy + $uy * 170))
    $x = [int]($cola.X + $ux * ($ancho / 2) - $ancho / 2)
    $y = if ($uy -ge 0) { $cola.Y + 6 } else { $cola.Y - $alto - 6 }
    $zona = [System.Windows.Forms.Screen]::FromPoint($punta).WorkingArea
    $x = [Math]::Min([Math]::Max($x, $zona.X + 8), $zona.Right - $ancho - 8)
    $y = [Math]::Min([Math]::Max($y, $zona.Y + 8), $zona.Bottom - $alto - 8)
    $cartel = New-Object System.Drawing.Rectangle($x, [int]$y, $ancho, $alto)
    $marco = [System.Drawing.Rectangle]::Union($cartel, (New-Object System.Drawing.Rectangle(
          ([Math]::Min($punta.X, $cola.X)), ([Math]::Min($punta.Y, $cola.Y)),
          ([Math]::Abs($punta.X - $cola.X) + 1), ([Math]::Abs($punta.Y - $cola.Y) + 1))))
    $marco.Inflate(60, 60)
    $estado.texto = $texto; $estado.detalle = $detalle; $estado.teclas = $teclas
    $estado.punta = $punta; $estado.cola = $cola; $estado.cartel = $cartel; $estado.origen = $marco.Location
    # -1 = siempre encima; 0x0010 = sin activar; 0x0040 = mostrar
    [void][Radian.Guia]::SetWindowPos($h, [IntPtr](-1), $marco.X, $marco.Y, $marco.Width, $marco.Height, 0x0050)
  }
  function Hide-Senal { [void][Radian.Guia]::ShowWindow($h, 0); $estado.cartel = $null }

  # Cartel fijo, sin flecha, para cuando no se reconoce la página: así siempre se ve qué hacer.
  function Set-CartelFijo {
    $texto = "En $($nav.Nombre) abre $($nav.Url)"
    $detalle = '1. Modo desarrollador   2. Arrastra la carpeta "extension" a la página'
    $ancho = [Math]::Max(360, 40 + [Math]::Max(
        [System.Windows.Forms.TextRenderer]::MeasureText($texto, $fTitulo).Width,
        [System.Windows.Forms.TextRenderer]::MeasureText($detalle, $fDetalle).Width))
    $zona = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $cartel = New-Object System.Drawing.Rectangle(($zona.Right - $ancho - 24), ($zona.Bottom - 94 - 24), $ancho, 94)
    $marco = $cartel
    $marco.Inflate(8, 8)
    $estado.texto = $texto; $estado.detalle = $detalle; $estado.teclas = $false
    $estado.punta = $null; $estado.cartel = $cartel; $estado.origen = $marco.Location
    [void][Radian.Guia]::SetWindowPos($h, [IntPtr](-1), $marco.X, $marco.Y, $marco.Width, $marco.Height, 0x0050)
    Add-Nota "cartel fijo en $($cartel.X),$($cartel.Y) $($cartel.Width)x$($cartel.Height)"
  }

  Add-Nota "en marcha; pantalla $([System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Width)x$([System.Windows.Forms.Screen]::PrimaryScreen.Bounds.Height), $([System.Windows.Forms.Screen]::AllScreens.Count) monitor(es)"
  $inicio = Get-Date
  $reconocida = $false
  $fin = (Get-Date).AddMinutes($Minutos)
  $revisar = [DateTime]::MinValue
  $sinPistas = $null
  $primera = $true
  # Además de mirar la pantalla, se consulta cada pocos segundos si el navegador ya anotó la extensión.
  $comprobar = [bool](Get-Command Test-Cargada -ErrorAction SilentlyContinue) -and -not (Test-Cargada $nav $Carpeta $PerfilDir)
  $ajustes = (Get-Date).AddSeconds(3)
  try {
    while ((Get-Date) -lt $fin) {
      if ($comprobar -and (Get-Date) -ge $ajustes) {
        $ajustes = (Get-Date).AddSeconds(3)
        if (Test-Cargada $nav $Carpeta $PerfilDir) { Add-Nota 'el navegador ya la anotó en sus ajustes'; return 'listo' }
      }
      # Enter en la ventana del instalador quita la guía.
      try { if ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Enter') { Add-Nota "quitada con Enter a los $([int]((Get-Date) - $inicio).TotalSeconds) s"; return 'saltada' } } catch { }

      if ((Get-Date) -ge $revisar) {
        $revisar = (Get-Date).AddMilliseconds(600)
        $frente = [Radian.Guia]::GetForegroundWindow()
        $procId = [uint32]0
        [void][Radian.Guia]::GetWindowThreadProcessId($frente, [ref]$procId)
        $delante = (Get-Process -Id $procId -ErrorAction SilentlyContinue).ProcessName
        $suyo = $delante -eq $proceso
        # Con la ventana de la carpeta o la del instalador delante, el navegador sigue a la vista detrás:
        # la flecha tiene que salir igual (antes se escondía hasta hacer clic en el navegador).
        $detras = $false
        if (-not $suyo -and $delante -in 'explorer', 'powershell', 'WindowsTerminal', 'conhost', 'OpenConsole') {
          $pagina = Find-Pagina
          if ($pagina -ne [IntPtr]::Zero) { $frente = $pagina; $suyo = $true; $detras = $true }
        }
        $rc = New-Object Radian.Guia+RECT
        [void][Radian.Guia]::GetWindowRect($frente, [ref]$rc)
        $ventana = New-Object System.Drawing.Rectangle($rc.Left, $rc.Top, ($rc.Right - $rc.Left), ($rc.Bottom - $rc.Top))

        if ($suyo -and (Get-Texto $frente -Clase) -eq '#32770') {
          $reconocida = $true; Add-Nota 'ventana de elegir carpeta reconocida'
          # Ventana de elegir carpeta: la ruta vuelve al portapapeles y se señala el campo.
          if ($estado.paso -ne 'carpeta') { try { Set-Clipboard -Value $Carpeta } catch { }; $estado.paso = 'carpeta' }
          # El campo "Carpeta" de esa ventana tiene el identificador 1152 en cualquier idioma.
          $campo = $null
          foreach ($el in (Get-Elementos $frente)) {
            try {
              $c = $el.Current
              if ($c.AutomationId -eq '1152' -and -not $c.IsOffscreen) { $campo = $c; break }
            } catch { }
          }
          $destino = if ($campo) { Get-Rect $campo } else {
            New-Object System.Drawing.Rectangle(($ventana.X + [int]($ventana.Width * 0.45)), ($ventana.Bottom - 90), 10, 10) }
          Set-Senal $destino $ventana 'Pega aquí la ruta' 'Después pulsa "Seleccionar carpeta".' $true
        }
        elseif ($suyo -and (Get-Texto $frente) -match '(?i)extens') {
          $reconocida = $true; Add-Nota 'página de extensiones reconocida'
          $elementos = Get-Elementos $frente
          # Si se eligió otra carpeta (Descargas, por ejemplo), el navegador lo dice: se explica cómo repetir.
          if (Find-Elemento $elementos '(?i)(archivo de manifiesto|manifest file|load manifest)') {
            Add-Nota 'el navegador no encontró el manifiesto: se eligió otra carpeta'
            if ($estado.paso -ne 'error') { try { Set-Clipboard -Value $Carpeta } catch { }; $estado.paso = 'error' }
            $primera = $false
            $cancelar = Find-Elemento $elementos '^(Cancelar|Cancel)$'
            $destino = if ($cancelar) { Get-Rect $cancelar } else {
              New-Object System.Drawing.Rectangle(($ventana.X + [int]($ventana.Width * 0.55)), ($ventana.Y + [int]($ventana.Height * 0.6)), 10, 10) }
            Set-Senal $destino $ventana 'Esa no es la carpeta: pulsa Cancelar' 'Después arrastra la carpeta "extension" hasta esta página.' $false
          }
          elseif ($tarjeta = Find-Elemento $elementos '^(QuietRadianes-Extensión|Descarga RADIAN DIAN)$') {
            if ($primera) { return 'ya' }
            Set-Senal (Get-Rect $tarjeta) $ventana '¡Listo! Ya está instalada' 'La ventana del instalador se cierra sola.' $false
            $estado.paso = 'listo'
            $hasta = (Get-Date).AddSeconds(3)
            while ((Get-Date) -lt $hasta) { $estado.fase += 0.25; $form.Invalidate(); [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 30 }
            return 'listo'
          }
          $primera = $false
          $boton = Find-Elemento $elementos $rxCargar
          $interruptor = Find-Elemento $elementos $rxModo
          # Con el modo ya activado nunca se pide pulsar el interruptor: se apagaría.
          $activado = Test-ModoActivado $elementos
          if ($boton -or $activado) {
            Add-Nota $(if ($boton) { 'botón Cargar localizado' } else { 'modo activado; no reconozco el botón Cargar' })
            $estado.paso = 'cargar'
            $icono = Find-CarpetaEnPantalla
            if ($icono) {
              Add-Nota 'flecha en la carpeta para arrastrarla'
              $zona = [System.Windows.Forms.Screen]::FromHandle($VentanaCarpeta).WorkingArea
              Set-Senal $icono $zona 'Arrastra esta carpeta al navegador' 'Suéltala sobre la página de extensiones.' $false
            } elseif ($boton -and (-not $detras -or (Test-AlaVista (Get-Rect $boton) $frente))) {
              Set-Senal (Get-Rect $boton) $ventana 'Arrastra aquí la carpeta "extension"' "O pulsa `"$($boton.Name)`" y pega con Ctrl + V." $false
            } elseif (-not $boton) {
              $medio = New-Object System.Drawing.Rectangle(($ventana.X + [int]($ventana.Width * 0.5)), ($ventana.Y + [int]($ventana.Height * 0.4)), 10, 10)
              Set-Senal $medio $ventana 'Arrastra aquí la carpeta "extension"' 'Suéltala sobre esta página.' $false
            } else { Hide-Senal }
          } elseif ($interruptor) {
            Add-Nota 'interruptor de desarrollador localizado'
            $estado.paso = 'modo'
            if (-not $detras -or (Test-AlaVista (Get-Rect $interruptor) $frente)) {
              Set-Senal (Get-Rect $interruptor) $ventana 'Activa el modo desarrollador' 'Haz clic en este interruptor.' $false
            } else { Hide-Senal }
          } else {
            # Si el navegador no deja leer la página, se señala el sitio habitual.
            if (-not $sinPistas) { $sinPistas = Get-Date }
            if (((Get-Date) - $sinPistas).TotalSeconds -gt 4) {
              if ($nav.Id -eq 'edge') {
                # En ventanas estrechas, Edge guarda el interruptor en el menú de las tres rayas.
                $g = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $escala = $g.DpiX / 96; $g.Dispose()
                $destino = New-Object System.Drawing.Rectangle(($ventana.X + [int](28 * $escala)), ($ventana.Y + [int](96 * $escala)), 10, 10)
                Set-Senal $destino $ventana 'Abre este menú y activa el modo desarrollador' 'Está abajo, en el menú de las tres rayas.' $false
              } else {
                $destino = New-Object System.Drawing.Rectangle(($ventana.Right - 70), ($ventana.Y + 130), 10, 10)
                Set-Senal $destino $ventana 'Activa el modo desarrollador' 'Después arrastra la carpeta "extension" a esta página.' $false
              }
            }
          }
        }
        elseif (-not $reconocida -and ((Get-Date) - $inicio).TotalSeconds -gt 8) {
          Add-Nota "ventana delante sin reconocer: proceso '$((Get-Process -Id $procId -ErrorAction SilentlyContinue).ProcessName)', título '$(Get-Texto $frente)'; se esperaba '$proceso'"
          Set-CartelFijo
        }
        else { Hide-Senal }
      }

      $estado.fase += 0.2
      if ($estado.cartel) { $form.Invalidate() }
      [System.Windows.Forms.Application]::DoEvents()
      Start-Sleep -Milliseconds 30
    }
    return 'tiempo'
  } finally {
    $form.Dispose()
    $fTitulo.Dispose(); $fDetalle.Dispose(); $fTecla.Dispose()
  }
}
