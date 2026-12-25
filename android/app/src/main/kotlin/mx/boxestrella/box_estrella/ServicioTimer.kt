package mx.boxestrella.box_estrella

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Bundle
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock

/** Lo que muestra la notificación. Los tiempos van en milisegundos. */
data class EstadoTimer(
    val titulo: String,
    val texto: String,
    val corriendo: Boolean,
    val duracion: Long,
    val posicion: Long,
)

/**
 * Mientras hay un entrenamiento evita que Android duerma la app y muestra los
 * controles del timer como si fuera un reproductor de música.
 */
class ServicioTimer : Service() {
    companion object {
        var estado = EstadoTimer("Box Estrella", "Timer", false, 0L, 0L)
        var activo: ServicioTimer? = null
        var alAccion: ((String) -> Unit)? = null
    }

    private var candado: PowerManager.WakeLock? = null
    private var sesion: MediaSession? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        sesion = MediaSession(this, "BoxEstrella").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() = pedir("reanudar")
                override fun onPause() = pedir("pausar")
                override fun onSkipToNext() = pedir("siguiente")
                override fun onSkipToPrevious() = pedir("anterior")
                override fun onCustomAction(action: String, extras: Bundle?) = pedir(action)
            })
            isActive = true
        }
        activo = this
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val accion = intent?.action
        if (accion != null) {
            // Se tocó un botón de la notificación.
            pedir(accion)
            return START_NOT_STICKY
        }
        val aviso = preparar()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(1, aviso, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(1, aviso)
        }
        return START_NOT_STICKY
    }

    fun actualizar() {
        getSystemService(NotificationManager::class.java).notify(1, preparar())
    }

    private fun pedir(accion: String) {
        val avisar = alAccion
        if (avisar == null) stopSelf() else avisar(accion)
    }

    /** Deja la sesión y el candado según [estado] y arma la notificación. */
    private fun preparar(): Notification {
        val e = estado
        despierto(e.corriendo)

        val logo = BitmapFactory.decodeResource(resources, R.mipmap.ic_launcher)
        val datos = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, e.titulo)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, e.texto)
            .putLong(MediaMetadata.METADATA_KEY_DURATION, e.duracion)
        if (logo != null) datos.putBitmap(MediaMetadata.METADATA_KEY_ART, logo)
        sesion?.setMetadata(datos.build())
        sesion?.setPlaybackState(
            PlaybackState.Builder()
                .setActions(
                    PlaybackState.ACTION_PLAY or
                        PlaybackState.ACTION_PAUSE or
                        PlaybackState.ACTION_PLAY_PAUSE or
                        PlaybackState.ACTION_SKIP_TO_NEXT or
                        PlaybackState.ACTION_SKIP_TO_PREVIOUS,
                )
                .addCustomAction(
                    PlaybackState.CustomAction
                        .Builder("reiniciar", "Reiniciar", R.drawable.ic_box_reiniciar)
                        .build(),
                )
                .setState(
                    if (e.corriendo) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                    e.posicion,
                    if (e.corriendo) 1f else 0f,
                    SystemClock.elapsedRealtime(),
                )
                .build(),
        )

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
        val estilo = Notification.MediaStyle().setShowActionsInCompactView(0, 1, 2)
        sesion?.let { estilo.setMediaSession(it.sessionToken) }
        base
            .setContentTitle(e.titulo)
            .setContentText(e.texto)
            .setSmallIcon(R.drawable.ic_box_timer)
            .setContentIntent(abrir)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOnlyAlertOnce(true)
            .setOngoing(true)
            .addAction(boton(1, "anterior", "Anterior", R.drawable.ic_box_anterior))
            .addAction(
                if (e.corriendo) {
                    boton(2, "pausar", "Pausar", R.drawable.ic_box_pausa)
                } else {
                    boton(3, "reanudar", "Reanudar", R.drawable.ic_box_play)
                },
            )
            .addAction(boton(4, "siguiente", "Siguiente", R.drawable.ic_box_siguiente))
            .addAction(boton(5, "reiniciar", "Reiniciar", R.drawable.ic_box_reiniciar))
            .setStyle(estilo)
        if (logo != null) base.setLargeIcon(logo)
        return base.build()
    }

    private fun boton(numero: Int, accion: String, titulo: String, icono: Int): Notification.Action {
        val intent = PendingIntent.getService(
            this,
            numero,
            Intent(this, ServicioTimer::class.java).setAction(accion),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return Notification.Action
            .Builder(Icon.createWithResource(this, icono), titulo, intent)
            .build()
    }

    /** Solo mientras el tiempo corre hace falta que el teléfono no se duerma. */
    private fun despierto(si: Boolean) {
        if (si && candado == null) {
            val energia = getSystemService(Context.POWER_SERVICE) as PowerManager
            candado = energia.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "BoxEstrella:timer")
                .apply { acquire(4 * 60 * 60 * 1000L) }
        } else if (!si) {
            candado?.let { if (it.isHeld) it.release() }
            candado = null
        }
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        stopSelf()
    }

    override fun onDestroy() {
        despierto(false)
        sesion?.release()
        sesion = null
        if (activo === this) activo = null
        super.onDestroy()
    }
}
