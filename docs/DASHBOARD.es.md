# Panel nativo

El panel nativo de Phone Dock añade una superficie de información en iOS/iPadOS junto a las pestañas Dock y Controls. No sustituye la conexión actual ni incrusta el panel web de Android de PhoneBox.

## Tarjetas disponibles en este incremento

- Estado y detalle de conexión.
- Aplicación activa reportada por el ordenador emparejado.
- Volumen actual y acción para silenciar/activar sonido.
- Brillo cuando el ordenador informa un valor.
- Hasta tres aplicaciones recientes, con acciones para abrirlas.
- Accesos rápidos para copiar, pegar, minimizar y pantalla completa.

El panel está construido con SwiftUI y utiliza el protocolo autenticado v3 de Phone Dock. No añade un segundo sistema de emparejamiento, dependencia de WebView, servicios en la nube ni permisos nuevos. La visibilidad y el orden de los widgets se guardan localmente en iPhone/iPad.

## Límites actuales de los datos

El estado compartido ahora incluye un objeto opcional `telemetry` dentro de la respuesta autenticada v3. Los clientes anteriores pueden ignorar los campos JSON adicionales y el nuevo modelo iOS sigue decodificando estados antiguos que no incluyan telemetría. Los recolectores actuales informan uso de CPU, memoria física y volumen del directorio personal en macOS; Windows informa CPU, memoria física, unidad del sistema y tráfico agregado de red. El porcentaje de CPU requiere una segunda muestra. El uso de GPU y las temperaturas se marcan explícitamente como no disponibles en ambas plataformas; macOS recopila tasas de red a partir de contadores de interfaces activas que no sean loopback; la primera muestra establece la referencia y no presenta una tasa. Los datos ausentes permanecen como `null`, sin inventar valores. El panel marca como desactualizadas las muestras de más de 15 segundos.

El brillo es opcional porque algunos equipos o pantallas no reportan un valor controlable. Las apps recientes solo están disponibles cuando el companion de escritorio las devuelve.

## Siguientes incrementos técnicos

1. **Implementado:** objeto de telemetría opcional en las respuestas de estado autenticadas del protocolo v3; los payloads antiguos siguen decodificándose y los clientes anteriores pueden ignorar los campos añadidos.
2. **Recolectores iniciales implementados:** CPU, memoria física y almacenamiento del volumen personal en macOS; CPU, memoria física, unidad del sistema y tasas agregadas de red en Windows.
3. **Implementado:** el panel iOS conserva en memoria una ventana móvil de hasta 60 muestras del host y dibuja gráficas compactas de CPU, memoria, almacenamiento y red. El historial no se persiste. **Siguiente:** muestreo configurable, metadatos de origen, política de vigencia y privacidad.
4. **Siguiente:** adaptadores de GPU (incluido AMD cuando sea compatible) y sensores de temperatura; no mostrar valores hasta disponer de un proveedor fiable.
5. **Implementado:** tráfico de red en macOS mediante contadores de interfaces activas que no sean loopback. **Siguiente:** gráficas nativas, alertas, frecuencia configurable y acciones de Atajos/App Intents.
6. **Implementado en este incremento:** etiquetas EN/ES y pruebas de compatibilidad para estados antiguos y campos opcionales de telemetría.

## Estado de validación

CI pasó en una revisión anterior para XcodeGen, pruebas macOS, builds iOS/macOS Release, Windows e interoperabilidad. La ejecución para la revisión actual de telemetría está en cola/en progreso; no se afirma que estos cambios hayan compilado hasta que termine. No hay validación en iPhone/iPad físico ni prueba integral con hosts macOS/Windows. Este incremento no debe considerarse listo para TestFlight.


## Integración nativa de iOS más allá del cliente Android

La app de iOS ahora expone un App Shortcut y una frase de Siri para abrir el panel nativo. El intent solo cambia la pantalla de destino al abrir la app; no envía comandos remotos ni evita el emparejamiento. Phone Dock consume la solicitud al volver a primer plano y selecciona la pestaña Panel.

Oportunidades específicas de iOS para evaluar cuando exista telemetría:

- App Intents para acciones remotas seguras (silenciar, abrir una acción guardada o cambiar de perfil), siempre verificando el emparejamiento.
- Widgets de pantalla de inicio y bloqueo con último estado conocido, indicador de antigüedad y enlaces profundos; no deben aparentar actualizaciones en vivo cuando iOS suspende la app.
- Automatizaciones de Atajos para eventos de conexión, perfiles y macros confirmadas por el usuario.
- Filtros de Concentración para cambiar diseños según trabajo, juegos, streaming o reuniones.
- Gráficas nativas, hápticos, acciones de accesibilidad y resúmenes de VoiceOver.
- Historial local del portapapeles con activación voluntaria, retención limitada y exclusiones por app.
- Espacios de trabajo con varios ordenadores y diagnóstico de calidad de conexión.

Son candidatos de la hoja de ruta, no funciones ya publicadas. La telemetría en segundo plano y las notificaciones remotas requieren un diseño separado: iOS no permite que una app normal mantenga un socket LAN permanente mientras está suspendida.

## Hoja de ruta de paridad con PhoneBox

El panel Android original cubre bastante más que la monitorización. Este inventario define el alcance objetivo; ninguna de estas filas debe interpretarse como una función ya implementada en el primer incremento nativo.

| Área de PhoneBox | Capacidad objetivo en iOS/iPadOS | Estado |
|---|---|---|
| Monitorización del PC | CPU, GPU, memoria, discos, tráfico de red, latencia/ping, gráficas, detalles de GPU y control de procesos | Planeado; requiere recolectores de escritorio y contrato de telemetría versionado |
| Cuotas de IA | Uso por proveedor, reinicios de cuota y estimaciones de consumo | Planeado; auditar disponibilidad de proveedores y credenciales locales |
| Sesiones de IA | Claude Code, Codex, OpenCode, Cursor y otras sesiones locales compatibles; modelo, tokens y tiempos | Planeado; requiere adaptadores en el host |
| Interacción con IA | Solicitudes de permiso, aprobar/rechazar, preguntas y respuestas al finalizar turnos | Planeado; revisión de seguridad y confirmación explícita |
| Flujo de desarrollo | Reviews/CI de GitHub y estado de routers LLM locales | Planeado; integraciones opcionales, sin cuentas obligatorias |
| Control Deck | Abrir apps/URLs, combinaciones de teclas, macros, audio por app, micrófono, multimedia, OBS y controles del sistema | Solapamiento parcial con acciones actuales de Phone Dock; ampliar mediante capacidades tipadas |
| Herramientas diarias | Now Playing, radio, reloj, clima, calendario, notas, listas, Pomodoro y temporizadores | Planeado; priorizar equivalentes nativos de iOS |
| Automatización | Valores/notificaciones webhook, MQTT, Home Assistant y reglas por actividad del host | Planeado; requiere seguridad y listas permitidas de red local |
| Páginas y plantillas | Varios paneles, editor visual de cuadrícula, redimensionamiento, plantillas guardadas y widgets apilados | Planeado; el primer incremento solo permite mostrar/ocultar y ordenar tarjetas |

## Reglas de compatibilidad y optimización

- Extender el protocolo mediante negociación explícita de capacidades y payloads opcionales versionados; no cambiar silenciosamente el significado de mensajes v3.
- Mantener nativo el panel de iOS. Compartir contratos de datos e identificadores de capacidades, no vistas Android ni APIs del bridge Android.
- Usar muestreo adaptativo: actualizaciones rápidas para controles en primer plano, muestreo más lento para sensores costosos y ningún historial ilimitado.
- Cada métrica necesita origen, unidad, marca temporal de muestra y estado de disponibilidad. Mostrar obsoleto/no disponible en vez de inventar datos o conservar valores engañosos.
- Los sensores específicos de hardware deben usar adaptadores. AMD, NVIDIA, Intel y Apple Silicon no exponen la misma telemetría.
- Terminar procesos, aprobar solicitudes de IA, ejecutar macros y otras acciones sensibles requieren confirmación clara y una lista permitida acotada.
- Las integraciones opcionales deben activarse voluntariamente; guardar tokens en el almacén seguro de cada plataforma y nunca exponer secretos al contenido web del teléfono.
- Probar reconexión LAN, varios hosts, suspensión/reactivación de iOS, consumo de batería, límites de memoria e interoperabilidad en ambas plataformas de escritorio.

El panel sigue disponible en ambas orientaciones del iPad. La vista Quick Dock de pantalla completa en horizontal se conserva solo para iPhone, para que al girar la tablet no desaparezca el panel.

## Proyecto de referencia

La investigación de funciones toma como referencia el repositorio público [PhoneBox](https://github.com/ersinkoc/phonebox). Esta implementación de Phone Dock es nativa en SwiftUI y reutiliza el protocolo, agentes, identidad visual y modelo de seguridad propios de Phone Dock; no incrusta ni copia los assets del panel Android de PhoneBox.

En iPhone, Quick Dock horizontal sigue siendo la vista predeterminada. Si el Panel ya está seleccionado (o se abre mediante Siri), el panel nativo permanece visible al girar el dispositivo.
