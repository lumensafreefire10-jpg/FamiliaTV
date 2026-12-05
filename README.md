# Familia TV

App Flutter para Android y Windows. Inicia sesión con el usuario familiar, valida el acceso mediante `validar_acceso` en Supabase y carga canales, películas y series desde la lista Xtream asignada. El backend y el panel web no forman parte de este proyecto.

La pestaña **Inicio** muestra películas y episodios a medias. **Biblioteca** permite alternar entre películas y series, ordenar por proveedor, nombre, calificación o fecha, cambiar entre cuadrícula y lista y ajustar el tamaño de los pósteres. Las categorías se muestran con el botón **Categorías** y se pueden volver a ocultar; el botón indica la categoría seleccionada. Solo en **Mi cuenta** se muestran y cambian las listas, como **Lista 1**, **Lista 2**, etc., sin nombre interno ni datos del proveedor. Allí el cliente también puede agregar o quitar listas Xtream personales. Esas listas se guardan cifradas por cuenta solo en este equipo; no se sincronizan. No se necesita cambiar la base de datos para usarlas así.

El avance de películas y episodios se guarda en el dispositivo para el mismo usuario y la misma lista; no se sincroniza entre equipos. Al abrir de nuevo el video, el reproductor espera a que cargue y vuelve al minuto guardado. También guarda al pausar y al salir. Las credenciales Xtream no se guardan en el historial.

En pantallas con barra inferior, esta se oculta al deslizar el catálogo hacia abajo y reaparece al deslizar hacia arriba. La cabecera de Biblioteca también se desplaza para dejar más espacio a los pósteres.

Durante una película o episodio, los botones centrales **−10 s**, **pausa/reproducción** y **+10 s** aparecen al tocar la pantalla o mover el ratón y se ocultan durante la reproducción. Abajo se muestra el progreso y se puede cambiar la posición. En Windows y Android TV también funcionan las flechas izquierda y derecha para saltar 10 segundos y la tecla central o Enter para pausar o reanudar. La interfaz usa navegación lateral en pantallas grandes y en televisores con control remoto; el APK también aparece en el lanzador de Android TV.

## Preparación

1. Instala Flutter y ejecuta `flutter doctor`.
2. En Android, instala las herramientas de línea de comandos del SDK y acepta sus licencias con `flutter doctor --android-licenses`.
3. Para Windows, instala Visual Studio con **Desktop development with C++**, CMake y Windows SDK. Activa el modo de desarrollador de Windows si Flutter pide compatibilidad con enlaces simbólicos.
4. En esta carpeta, ejecuta `flutter pub get`.

Antes de compilar, crea `config.local.json` en la raíz del proyecto con esta estructura. Git lo excluye del repositorio:

```json
{
  "SUPABASE_URL": "https://TU-PROYECTO.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "TU-CLAVE-PUBLICABLE",
  "DOMINIO_LOGIN": "familiatv.app"
}
```

Las credenciales Xtream asignadas por el administrador se reciben de la función `validar_acceso` y se mantienen solo en memoria. Las credenciales de listas personales se guardan en el almacén seguro del dispositivo. Nunca agregues una clave `service_role` a la app. El URL y la clave publicable de Supabase estarán en el binario y se pueden descubrir inspeccionándolo; revisa las políticas RLS antes de distribuirlo. El número de WhatsApp también puede aparecer en la app; usa datos comerciales para el contacto.

## Avisos de actualización

La app consulta [updates.json](updates.json) desde la rama `main` de este repositorio público al entrar y, como máximo, cada 15 minutos. Si hay una versión nueva para Android o Windows, muestra un aviso con enlace de descarga. El aviso no instala nada automáticamente.

1. Compila una nueva versión con un número `version` y `build` mayor en `pubspec.yaml`.
2. Publica el APK y el ZIP de Windows en un GitHub Release de este repositorio.
3. Actualiza `updates.json` con la nueva `version`, `build`, `url` y `mensaje` para cada plataforma y súbelo a `main`. Los enlaces deben ser HTTPS y accesibles sin iniciar sesión.

La versión 1.1.4 y las anteriores no consultan este archivo de GitHub; necesitarán recibir una vez la versión 1.1.5 por el canal que ya uses con tus clientes. Después podrás cambiar el JSON sin recompilar la app. La URL pública del repositorio es visible al inspeccionar la app o abrir el enlace de descarga.

El nombre del contacto no se muestra en la interfaz. El número de WhatsApp y cualquier texto personalizado en `mensaje_bloqueo` sí pueden revelar datos del titular; usa un contacto y un mensaje comerciales si deseas mantener tu identidad separada.

## Verificar

```powershell
flutter analyze
flutter test
```

## Generar APK

Para una versión destinada a clientes, compila una copia **física** del código en una ruta neutra como `C:\tmp\FamiliaTV-build`. Flutter puede incluir rutas de archivos fuente en el binario; una unidad virtual `subst` no evita esa exposición. Copia solo los archivos fuente, sin `build/`, `.dart_tool/`, `.git/` ni instaladores anteriores. Los símbolos de depuración deben permanecer privados.

```powershell
flutter build apk --release --dart-define-from-file=config.local.json --obfuscate --split-debug-info=private-symbols/android --extra-gen-snapshot-options=--strip
```

El archivo queda en `build/app/outputs/flutter-apk/app-release.apk`. Guarda los archivos de `private-symbols` fuera del repositorio para poder investigar fallos; no los compartas con clientes. Los APK 1.1.4 y 1.1.5 se firmaron con la misma clave de depuración local. Guarda una copia segura de `$env:USERPROFILE\.android\debug.keystore`: las siguientes versiones deben usar esa misma clave para instalarse como actualización. Si se pierde o se cambia, los clientes tendrán que desinstalar la app antes de instalar un APK nuevo.

## Generar Windows

```powershell
flutter build windows --release --dart-define-from-file=config.local.json --obfuscate --split-debug-info=private-symbols/windows
```

Comparte **toda** la carpeta `build/windows/x64/runner/Release/` en un ZIP, no solo el ejecutable. Dentro se abre `familia_tv.exe`.

```powershell
Compress-Archive -Path '.\build\windows\x64\runner\Release\*' -DestinationPath '.\FamiliaTV-Windows.zip' -Force
```

Opcionalmente, con Inno Setup instalado, compila `installer/FamiliaTV.iss` después de generar Windows. El instalador aparecerá en `installer/Output/`.

## Ícono

El PNG base está en `assets/icono.png`. Para recrearlo y actualizar los íconos nativos:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\generate_icon.ps1
flutter pub run flutter_launcher_icons
```
