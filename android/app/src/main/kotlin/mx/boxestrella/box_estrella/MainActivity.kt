package mx.boxestrella.box_estrella

import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "box_estrella/segundo_plano")
            .setMethodCallHandler { llamada, resultado ->
                val servicio = Intent(this, ServicioTimer::class.java)
                try {
                    when (llamada.method) {
                        "iniciar" -> {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(servicio)
                            } else {
                                startService(servicio)
                            }
                            resultado.success(null)
                        }
                        "detener" -> {
                            stopService(servicio)
                            resultado.success(null)
                        }
                        else -> resultado.notImplemented()
                    }
                } catch (e: Exception) {
                    resultado.error("segundo_plano", e.message, null)
                }
            }
    }

    override fun onDestroy() {
        stopService(Intent(this, ServicioTimer::class.java))
        super.onDestroy()
    }
}
