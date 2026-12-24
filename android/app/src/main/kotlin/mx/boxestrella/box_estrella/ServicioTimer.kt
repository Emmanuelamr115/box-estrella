package mx.boxestrella.box_estrella

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/** Mientras corre el timer evita que Android duerma la app al apagar la pantalla. */
class ServicioTimer : Service() {
    private var candado: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val aviso = crearAviso()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(1, aviso, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(1, aviso)
        }
        if (candado == null) {
            val energia = getSystemService(Context.POWER_SERVICE) as PowerManager
            candado = energia.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "BoxEstrella:timer")
                .apply { acquire(4 * 60 * 60 * 1000L) }
        }
        return START_NOT_STICKY
    }

    private fun crearAviso(): Notification {
        val base = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val canal = NotificationChannel("timer", "Timer", NotificationManager.IMPORTANCE_LOW)
            getSystemService(NotificationManager::class.java).createNotificationChannel(canal)
            Notification.Builder(this, "timer")
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val abrir = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return base
            .setContentTitle("Box Estrella")
            .setContentText("Timer en marcha")
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setContentIntent(abrir)
            .setOngoing(true)
            .build()
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        stopSelf()
    }

    override fun onDestroy() {
        candado?.let { if (it.isHeld) it.release() }
        candado = null
        super.onDestroy()
    }
}
