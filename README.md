# Destapa (Flutter)

Versión en Flutter del juego Destapa: tablero de 5 × 5, pistas de suma y bombas por fila y columna, 8 niveles, notas y opción de retirarse. Al perder se muestran todas las bombas en rojo.

## Estructura

```
lib/
  main.dart              App y temas claro / oscuro
  game_logic.dart        Reglas del juego (sin interfaz)
  game_screen.dart       Pantalla principal
  palette.dart           Colores
  widgets/
    flip_tile.dart       Casilla con animación de volteo
    hint_box.dart        Pista de fila / columna
    bomb_painter.dart    Bomba dibujada con CustomPainter
test/
  widget_test.dart       Pruebas de la lógica
```

## Cómo probarlo en tu celular (Android)

1. Descomprime la carpeta y entra a ella en una terminal.
2. Genera las carpetas de Android e iOS (no reemplaza los archivos que ya existen):

   ```
   flutter create . --project-name destapa --org com.carloslopez --platforms android,ios
   ```

3. Abre `android/app/src/main/AndroidManifest.xml` y agrega este permiso justo antes de `<application`. Las fuentes (Bungee y Figtree) se descargan de Google Fonts la primera vez, y en la versión release de Android hace falta este permiso:

   ```xml
   <uses-permission android:name="android.permission.INTERNET"/>
   ```

4. Instala dependencias y corre las pruebas:

   ```
   flutter pub get
   flutter test
   ```

5. Activa las **Opciones de desarrollador** y la **Depuración USB** en el celular, conéctalo por USB y ejecuta:

   ```
   flutter run
   ```

   Para instalarlo sin cable, genera el APK y pásalo al celular:

   ```
   flutter build apk --release
   ```

   El archivo queda en `build/app/outputs/flutter-apk/app-release.apk`.

En iPhone necesitas una Mac con Xcode: `flutter run` con el iPhone conectado y tu cuenta de Apple configurada en Xcode para firmar la app.

## Controles

- Tocar una casilla la voltea.
- Mantener presionada una casilla pone o quita la marca seleccionada, aunque las notas estén apagadas.
- Con "Notas: activadas", tocar una casilla la marca en lugar de voltearla.
- El nivel y las monedas totales se guardan en el teléfono.
