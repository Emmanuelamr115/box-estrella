#!/usr/bin/env bash
# Se corre UNA vez, dentro de la carpeta box_estrella:  bash preparar.sh
set -e
cd "$(dirname "$0")"

flutter create --platforms=android,web --org mx.boxestrella --project-name box_estrella .

# Android: nombre visible y permiso para usar la voz del teléfono.
python3 - <<'PY'
p = 'android/app/src/main/AndroidManifest.xml'
s = open(p).read()
s = s.replace('android:label="box_estrella"', 'android:label="Box Estrella"')
if 'TTS_SERVICE' not in s:
    s = s.replace('</manifest>', '''    <queries>
        <intent>
            <action android:name="android.intent.action.TTS_SERVICE" />
        </intent>
    </queries>
</manifest>''')
open(p, 'w').write(s)

# Web / iPhone: nombre y colores.
import json
p = 'web/manifest.json'
m = json.load(open(p))
m.update(name='Club de Box Estrella', short_name='Box Estrella',
         background_color='#0B0B0C', theme_color='#0B0B0C')
json.dump(m, open(p, 'w'), indent=2)
p = 'web/index.html'
s = open(p).read().replace('content="box_estrella"', 'content="Box Estrella"')
s = s.replace('<title>box_estrella</title>', '<title>Box Estrella</title>')
open(p, 'w').write(s)
PY

# Íconos con el logo.
for d in mdpi hdpi xhdpi xxhdpi xxxhdpi; do
  cp "iconos/$d.png" "android/app/src/main/res/mipmap-$d/ic_launcher.png"
done
cp iconos/web192.png web/icons/Icon-192.png
cp iconos/web192.png web/icons/Icon-maskable-192.png
cp iconos/web512.png web/icons/Icon-512.png
cp iconos/web512.png web/icons/Icon-maskable-512.png
cp iconos/favicon.png web/favicon.png

flutter pub get
flutter analyze || true
flutter test
echo
echo "Listo. Para probar en el navegador:  flutter run -d web-server --web-port 8080"
