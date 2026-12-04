# Plan de aceptación física de Phone Dock

**[English](TESTING.md) · Español**

CI es necesario pero no suficiente: Phone Dock depende de dispositivos físicos, permisos, red local, hardware de audio/pantalla y firma de AltStore.

## iPhone/iPad + Mac

- Instala la misma revisión de `main` en móvil y Mac.
- Valida discovery Bonjour y fallback manual host/puerto.
- Empareja con código de seis dígitos y confirma reconexión aunque cambie IP/nombre de servicio, manteniendo la misma identidad de host.
- Prueba PIN incorrecto/lockout, replay, rotación de claves, olvidar/revocar y errores de versión de protocolo.
- Prueba acciones de apps, Shortcuts, web, texto y clipboard.
- Valida volumen, mute, brillo donde esté soportado, ventanas, copy/paste, gestos Quick Dock, landscape, personalización e idioma EN/ES/Sistema.
- Revoca Accessibility y confirma que sólo fallen las acciones que dependen de ese permiso.

## Windows 11 x64

- Ejecuta el paquete self-contained como usuario estándar.
- Valida discovery/IP manual, pairing e identidad persistente.
- Prueba activación/lanzamiento de apps, restauración de ventanas, volumen/mute y brillo.
- Valida WMI en pantalla integrada y DDC/CI en monitor externo compatible por separado.
- Confirma que rutas de brillo no soportadas se deshabiliten sin fingir éxito.
- Prueba UI WPF, paletas, personalización, EN/ES/Sistema y persistencia tras reinicio.

## AltStore Classic

- Instala la IPA de release mediante la fuente del repositorio en un dispositivo físico.
- Confirma que AltStore la vuelve a firmar con la cuenta del usuario y que abre normalmente.
- Valida permiso de red local, pairing y el comportamiento de renovación correspondiente a la cuenta usada.

## Evidencia

Registra dispositivo, OS, revisión/build y resultado por ruta dependiente de hardware. No marques una release como validada físicamente usando sólo simulador o CI.

## Aceptación del panel nativo

- En iPhone vertical, comprueba que las pestañas Dock, Panel, Controls, Devices y Settings sigan accesibles.
- Gira el iPhone a horizontal y confirma que continúa apareciendo el Quick Dock horizontal existente.
- En iPad, confirma que el Panel sigue disponible en vertical y horizontal.
- Empareja con una Mac y verifica conexión, app activa, audio, brillo, apps recientes y acciones rápidas.
- Empareja con hosts macOS y Windows y verifica CPU, memoria y almacenamiento del volumen del sistema; comprueba el tráfico de red en ambos después de una segunda muestra.
- Confirma que la primera muestra de CPU/red aparezca como no disponible, no como cero, y que reinicios de contadores o cambios de interfaz no generen tasas negativas.
- Mantén abierto el panel durante más de 60 actualizaciones; verifica que las gráficas se desplacen dentro de una ventana limitada y que el historial se reinicie al recrear la vista.
- Espera más de 15 segundos sin una muestra nueva y confirma que aparezca el indicador de datos desactualizados.
- Desconecta y confirma que los valores de ejemplo no se presenten como volumen/brillo en vivo y que las acciones remotas queden deshabilitadas.
- Activa/desactiva cada widget, confirma que siempre quede al menos uno, cambia el orden y reinicia para verificar persistencia local.
- Prueba silenciar/activar sonido, pasos de brillo, abrir apps recientes, copy/paste, minimizar y pantalla completa.
- Prueba la frase App Shortcut con Siri y la app Atajos, tanto con la app cerrada como abierta; debe navegar al Panel sin enviar comandos remotos ni evitar el pairing.
- Cambia entre English, Español y Seguir sistema; valida textos y etiquetas de accesibilidad.
- Revisa Dynamic Type, VoiceOver, alturas compactas de iPhone, anchos redimensionables de iPad y apariencia clara/oscura.

- Selecciona Panel en vertical, gira el iPhone a horizontal y confirma que el Panel permanece visible; selecciona Dock y confirma que vuelve el Quick Dock horizontal.
