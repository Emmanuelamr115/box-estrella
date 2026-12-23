# Club de Box Estrella

## 1. Instalar Flutter (una sola vez)

```bash
sudo apt install -y git curl unzip xz-utils zip
cd ~
git clone https://github.com/flutter/flutter.git -b stable
echo 'export PATH="$HOME/flutter/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
flutter doctor
```

En VS Code instala la extensión **Flutter**.

## 2. Preparar el proyecto (una sola vez)

Descomprime el zip, abre la carpeta `box_estrella` en VS Code y en su terminal:

```bash
bash preparar.sh
```

## 3. Probar en la laptop

```bash
flutter run -d web-server --web-port 8080
```

Abre http://localhost:8080 en tu navegador. Para salir: tecla `q`.

## 4. Probar en un celular Android

1. En el celular activa las *Opciones de desarrollador* y la *Depuración por USB*.
2. Conéctalo por USB y acepta el aviso en el celular.
3. Si `flutter doctor` pide licencias: `flutter doctor --android-licenses`
4. `flutter run`

## Cómo funciona

- **Datos:** se guardan solos en el teléfono. No hay servidor.
- **Respaldo:** Ajustes > Guardar respaldo.
- **Mensualidad:** un mes corrido. Cada día de clase marcado como "no hay clase"
  agrega el siguiente día de clase al final.
- **Pagos:** se abonan primero a lo más antiguo; lo que sobra es el cambio.
- **Temporizador:** deja la app abierta en pantalla. En segundo plano los
  sonidos pueden no sonar.

## Importante

No subas respaldos (`respaldo-*.json`) ni llaves de firma a GitHub.
