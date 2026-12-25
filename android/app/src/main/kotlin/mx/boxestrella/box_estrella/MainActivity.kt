package mx.boxestrella.box_estrella

import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val canal = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "box_estrella/segundo_plano",
        )
        // Los botones de la notificación se le avisan al timer.
        ServicioTimer.alAccion = { accion -> canal.invokeMethod("accion", accion) }
        canal.setMethodCallHandler { llamada, resultado ->
            try {
                when (llamada.method) {
                    "mostrar" -> {
                        mostrar(
                            EstadoTimer(
                                titulo = llamada.argument<String>("titulo") ?: "",
                                texto = llamada.argument<String>("texto") ?: "",
                                corriendo = llamada.argument<Boolean>("corriendo") ?: false,
                                duracion = llamada.argument<Int>("duracion")?.toLong() ?: 0L,
                                posicion = llamada.argument<Int>("posicion")?.toLong() ?: 0L,
                            ),
                        )
                        resultado.success(null)
                    }
                    "detener" -> {
                        stopService(Intent(this, ServicioTimer::class.java))
                        resultado.success(null)
                    }
                    else -> resultado.notImplemented()
                }
            } catch (e: Exception) {
                resultado.error("segundo_plano", e.message, null)
            }
        }
    }

    private fun mostrar(estado: EstadoTimer) {
        ServicioTimer.estado = estado
        val activo = ServicioTimer.activo
        if (activo != null) {
            activo.actualizar()
            return
        }
        val servicio = Intent(this, ServicioTimer::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(servicio)
        } else {
            startService(servicio)
        }
    }

    override fun onDestroy() {
        ServicioTimer.alAccion = null
        stopService(Intent(this, ServicioTimer::class.java))
        super.onDestroy()
    }
}
