package com.agrovida.agrovida_movil

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Build
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.AdvertisingOptions
import com.google.android.gms.nearby.connection.ConnectionInfo
import com.google.android.gms.nearby.connection.ConnectionLifecycleCallback
import com.google.android.gms.nearby.connection.ConnectionOptions
import com.google.android.gms.nearby.connection.ConnectionResolution
import com.google.android.gms.nearby.connection.ConnectionsStatusCodes
import com.google.android.gms.nearby.connection.DiscoveredEndpointInfo
import com.google.android.gms.nearby.connection.DiscoveryOptions
import com.google.android.gms.nearby.connection.EndpointDiscoveryCallback
import com.google.android.gms.nearby.connection.Payload
import com.google.android.gms.nearby.connection.PayloadCallback
import com.google.android.gms.nearby.connection.PayloadTransferUpdate
import com.google.android.gms.nearby.connection.Strategy
import com.google.android.gms.tasks.Task
import com.google.android.gms.tasks.Tasks
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

internal class ChatCercanoBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : EventChannel.StreamHandler {
    private val metodos = MethodChannel(messenger, "agrovida/chat_cercano")
    private val eventos = EventChannel(messenger, "agrovida/chat_cercano/eventos")
    private val cliente by lazy { Nearby.getConnectionsClient(activity) }
    private var sink: EventChannel.EventSink? = null
    private var activa: Sesion? = null
    private var permisoPendiente: Pair<Sesion, MethodChannel.Result>? = null

    init {
        metodos.setMethodCallHandler(::manejar)
        eventos.setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
        detener()
    }

    fun cerrar() {
        detener()
        metodos.setMethodCallHandler(null)
        eventos.setStreamHandler(null)
        sink = null
    }

    private fun manejar(llamada: MethodCall, resultado: MethodChannel.Result) {
        val id = llamada.argument<String>("sesion")
        when (llamada.method) {
            "iniciar" -> {
                val etiqueta = llamada.argument<String>("etiqueta")
                val recibir = llamada.argument<Boolean>("recibir")
                val integrantes = llamada.argument<List<String>>("integrantes")?.toSet()
                if (id == null || etiqueta == null ||
                    (recibir == null && integrantes.isNullOrEmpty())
                ) {
                    resultado.error("argumentos", "Faltan datos de la conversación.", null)
                } else {
                    iniciar(Sesion(id, etiqueta, recibir == true, integrantes), resultado)
                }
            }
            "detener" -> {
                if (activa?.id == id || permisoPendiente?.first?.id == id) detener()
                resultado.success(null)
            }
            "cerrarEnlace" -> {
                val sesion = activa
                val endpoint = llamada.argument<String>("endpoint")
                if (sesion != null && sesion.id == id && endpoint != null) {
                    sesion.enlaces.remove(endpoint)?.let { enlace ->
                        if (enlace.porVerificar) cliente.rejectConnection(endpoint)
                        else cliente.disconnectFromEndpoint(endpoint)
                    }
                }
                resultado.success(null)
            }
            "verificar", "enviar" -> {
                val sesion = activa
                val endpoint = llamada.argument<String>("endpoint")
                    ?: sesion?.takeUnless { it.esGrupo }?.enlaces?.keys?.singleOrNull()
                val enlace = endpoint?.let { sesion?.enlaces?.get(it) }
                if (sesion == null || sesion.id != id || endpoint == null || enlace == null) {
                    resultado.error("desconectado", "La conexión cercana terminó.", null)
                    return
                }
                if (llamada.method == "verificar") {
                    val aceptar = llamada.argument<Boolean>("aceptar")
                    if (aceptar == null || !enlace.porVerificar) {
                        resultado.error("verificacion", "No hay una conexión por verificar.", null)
                        return
                    }
                    enlace.porVerificar = false
                    responder(
                        if (aceptar) cliente.acceptConnection(endpoint, receptor(sesion))
                        else cliente.rejectConnection(endpoint),
                        resultado,
                    )
                } else {
                    val datos = llamada.argument<ByteArray>("datos")
                    if (datos == null || datos.size > maximoDatos || !enlace.conectada) {
                        resultado.error("datos", "No se pudo enviar el mensaje por cercanía.", null)
                        return
                    }
                    responder(cliente.sendPayload(endpoint, Payload.fromBytes(datos)), resultado)
                }
            }
            else -> resultado.notImplemented()
        }
    }

    private fun iniciar(sesion: Sesion, resultado: MethodChannel.Result) {
        if (permisoPendiente != null || activa != null) {
            resultado.error("ocupado", "Ya hay una conexión cercana en curso.", null)
            return
        }
        if (GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(activity)
            != ConnectionResult.SUCCESS
        ) {
            resultado.error("nearby", "La conexión cercana requiere los servicios de Google Play.", null)
            return
        }
        val faltantes = permisosFaltantes()
        if (faltantes.isNotEmpty()) {
            permisoPendiente = sesion to resultado
            val solicitud = if (Manifest.permission.ACCESS_FINE_LOCATION in faltantes) {
                (faltantes + Manifest.permission.ACCESS_COARSE_LOCATION).distinct()
            } else {
                faltantes
            }
            activity.requestPermissions(solicitud.toTypedArray(), solicitudPermisos)
        } else {
            abrir(sesion, resultado)
        }
    }

    private fun permisosFaltantes(): List<String> = buildList {
        if (Build.VERSION.SDK_INT >= 31) {
            add(Manifest.permission.BLUETOOTH_ADVERTISE)
            add(Manifest.permission.BLUETOOTH_CONNECT)
            add(Manifest.permission.BLUETOOTH_SCAN)
        }
        if (Build.VERSION.SDK_INT >= 33) {
            add(Manifest.permission.NEARBY_WIFI_DEVICES)
        } else {
            add(Manifest.permission.ACCESS_COARSE_LOCATION)
            if (Build.VERSION.SDK_INT >= 29) add(Manifest.permission.ACCESS_FINE_LOCATION)
        }
    }.filter { activity.checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED }

    fun procesarPermisos(codigo: Int) {
        if (codigo != solicitudPermisos) return
        val (sesion, resultado) = permisoPendiente ?: return
        permisoPendiente = null
        val faltantes = permisosFaltantes()
        if (faltantes.isEmpty()) {
            abrir(sesion, resultado)
        } else {
            val (ubicacion, cercanos) = faltantes.partition {
                it == Manifest.permission.ACCESS_FINE_LOCATION ||
                    it == Manifest.permission.ACCESS_COARSE_LOCATION
            }
            val mensaje = when {
                ubicacion.isNotEmpty() && cercanos.isNotEmpty() ->
                    "Permite Ubicación y Dispositivos cercanos en los ajustes de AgroVida."
                ubicacion.isNotEmpty() -> permisoUbicacion
                else -> permisoCercanos
            }
            resultado.error("permisos", mensaje, null)
        }
    }

    private fun abrir(sesion: Sesion, resultado: MethodChannel.Result) {
        activa = sesion
        val ciclo = ciclo(sesion)
        val estrategia = if (sesion.esGrupo) Strategy.P2P_CLUSTER else Strategy.P2P_POINT_TO_POINT
        val tarea = if (sesion.recibir || sesion.esGrupo) {
            cliente.startAdvertising(
                sesion.contexto, servicio, ciclo,
                AdvertisingOptions.Builder().setStrategy(estrategia).build(),
            ).onSuccessTask {
                if (sesion.esGrupo && activa === sesion) descubrir(sesion, ciclo, estrategia)
                else Tasks.forResult<Void>(null)
            }
        } else {
            descubrir(sesion, ciclo, estrategia)
        }
        responder(tarea, resultado)
    }

    private fun descubrir(
        sesion: Sesion,
        ciclo: ConnectionLifecycleCallback,
        estrategia: Strategy,
    ): Task<Void> = cliente.startDiscovery(
        servicio,
        object : EndpointDiscoveryCallback() {
            override fun onEndpointFound(endpoint: String, info: DiscoveredEndpointInfo) =
                activity.runOnUiThread {
                    val etiqueta = info.endpointInfo.toString(Charsets.UTF_8)
                    // Para cada par del grupo, solo el menor inicia el enlace.
                    if (activa !== sesion || sesion.enlaces.containsKey(endpoint) ||
                        (sesion.esGrupo && sesion.etiqueta >= etiqueta) ||
                        sesion.reservar(endpoint, etiqueta) == null
                    ) return@runOnUiThread
                    cliente.requestConnection(
                        sesion.contexto, endpoint, ciclo, ConnectionOptions.Builder().build(),
                    ).addOnFailureListener {
                        sesion.enlaces.remove(endpoint)
                        emitir(sesion, "error", "endpoint" to endpoint,
                            "mensaje" to "No se pudo conectar con el otro teléfono.")
                    }
                }

            override fun onEndpointLost(endpoint: String) = Unit
        },
        DiscoveryOptions.Builder().setStrategy(estrategia).build(),
    )

    private fun ciclo(sesion: Sesion) = object : ConnectionLifecycleCallback() {
        @Suppress("DEPRECATION") // Coincide con el token corto que expone el SDK de iOS.
        override fun onConnectionInitiated(endpoint: String, info: ConnectionInfo) =
            activity.runOnUiThread {
                if (activa !== sesion) return@runOnUiThread
                val etiqueta = info.endpointInfo.toString(Charsets.UTF_8)
                val enlace = sesion.reservar(endpoint, etiqueta)
                if (enlace == null) {
                    cliente.rejectConnection(endpoint)
                    return@runOnUiThread
                }
                enlace.porVerificar = true
                emitir(sesion, "verificar", "endpoint" to endpoint,
                    "etiqueta" to etiqueta, "codigo" to info.authenticationToken)
            }

        override fun onConnectionResult(endpoint: String, result: ConnectionResolution) =
            activity.runOnUiThread {
                if (activa !== sesion) return@runOnUiThread
                val enlace = sesion.enlaces[endpoint] ?: return@runOnUiThread
                if (result.status.isSuccess && !enlace.porVerificar) {
                    enlace.conectada = true
                    if (!sesion.esGrupo) {
                        cliente.stopAdvertising()
                        cliente.stopDiscovery()
                    }
                    emitir(sesion, "conectado", "endpoint" to endpoint)
                } else {
                    sesion.enlaces.remove(endpoint)
                    emitir(sesion, "desconectado", "endpoint" to endpoint)
                }
            }

        override fun onDisconnected(endpoint: String) = activity.runOnUiThread {
            if (sesion.enlaces.remove(endpoint) != null) {
                emitir(sesion, "desconectado", "endpoint" to endpoint)
            }
        }
    }

    private fun receptor(sesion: Sesion) = object : PayloadCallback() {
        override fun onPayloadReceived(endpoint: String, payload: Payload) =
            activity.runOnUiThread {
                val datos = payload.asBytes()
                if (sesion.enlaces[endpoint]?.conectada == true &&
                    datos != null && datos.size <= maximoDatos
                ) emitir(sesion, "datos", "endpoint" to endpoint, "datos" to datos)
            }

        override fun onPayloadTransferUpdate(endpoint: String, update: PayloadTransferUpdate) = Unit
    }

    private fun detener() {
        permisoPendiente?.second?.error("cancelado", "Se canceló la conexión cercana.", null)
        permisoPendiente = null
        if (activa == null) return
        activa = null
        cliente.stopAdvertising()
        cliente.stopDiscovery()
        cliente.stopAllEndpoints()
    }

    private fun emitir(sesion: Sesion, tipo: String, vararg campos: Pair<String, Any?>) {
        if (activa === sesion) sink?.success(mapOf("sesion" to sesion.id, "tipo" to tipo, *campos))
    }

    private fun responder(tarea: Task<Void>, resultado: MethodChannel.Result) {
        tarea.addOnSuccessListener { resultado.success(null) }
            .addOnFailureListener { error ->
                val codigo = (error as? ApiException)?.statusCode
                when (codigo) {
                    ConnectionsStatusCodes.MISSING_PERMISSION_ACCESS_COARSE_LOCATION,
                    ConnectionsStatusCodes.MISSING_PERMISSION_ACCESS_FINE_LOCATION ->
                        resultado.error("permisos", permisoUbicacion, codigo)
                    ConnectionsStatusCodes.MISSING_PERMISSION_BLUETOOTH_SCAN,
                    ConnectionsStatusCodes.MISSING_PERMISSION_BLUETOOTH_CONNECT,
                    ConnectionsStatusCodes.MISSING_PERMISSION_BLUETOOTH_ADVERTISE,
                    ConnectionsStatusCodes.MISSING_PERMISSION_NEARBY_WIFI_DEVICES ->
                        resultado.error("permisos", permisoCercanos, codigo)
                    ConnectionsStatusCodes.STATUS_RADIO_ERROR -> resultado.error(
                        "nearby", "Android no pudo usar la conexión cercana. Revisa que Bluetooth y Wi-Fi estén encendidos.", codigo,
                    )
                    null -> resultado.error("nearby", "No se pudo usar la conexión cercana.", null)
                    else -> resultado.error("nearby", "No se pudo usar la conexión cercana (código $codigo).", codigo)
                }
            }
    }

    private class Sesion(
        val id: String,
        val etiqueta: String,
        val recibir: Boolean,
        private val integrantes: Set<String>?,
    ) {
        val esGrupo get() = integrantes != null
        val contexto = etiqueta.toByteArray(Charsets.UTF_8)
        val enlaces = mutableMapOf<String, Enlace>()

        fun reservar(endpoint: String, remoto: String): Enlace? {
            enlaces[endpoint]?.let { return it.takeIf { enlace -> enlace.etiqueta == remoto } }
            if (esGrupo) {
                if (remoto !in integrantes.orEmpty() || enlaces.values.any { it.etiqueta == remoto }) {
                    return null
                }
            } else if (remoto != etiqueta || enlaces.isNotEmpty()) {
                return null
            }
            return Enlace(remoto).also { enlaces[endpoint] = it }
        }
    }

    private class Enlace(val etiqueta: String) {
        var porVerificar = false
        var conectada = false
    }

    private companion object {
        const val servicio = "com.agrovida.chat.cercano.v1"
        const val solicitudPermisos = 0x6A13
        const val maximoDatos = 16_384
        const val permisoUbicacion = "Permite Ubicación mientras usas AgroVida. Activa Ubicación precisa si aparece."
        const val permisoCercanos = "Permite Dispositivos cercanos en los ajustes de AgroVida."
    }
}
