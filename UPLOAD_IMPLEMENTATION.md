# Upload de Imagen - Endpoint `/analyze/photo`

## Implementación completada

### Archivos modificados/creados

1. **`lib/services/api_client.dart`**
   - Añadido método `uploadFile()` para multipart/form-data
   - Soporta archivos con http.MultipartRequest

2. **`lib/services/analyze_service.dart`** (nuevo)
   - Servicio dedicado para análisis de imágenes
   - Método `uploadPhoto(imagePath)` que llama a `POST /analyze/photo`

3. **`lib/views/scan/scan_view.dart`**
   - Integrado upload automático al seleccionar/capturar imagen
   - Indicadores visuales de carga, éxito y error
   - SnackBars informativos

### Flujo de uso

1. Usuario toca "Cámara" o "Galería"
2. Selecciona/captura una imagen
3. **Automáticamente** se sube al servidor a `POST /analyze/photo`
4. Muestra:
   - Spinner durante la subida
   - Banner verde con mensaje de éxito
   - Banner rojo si hay error (400, red, etc.)

### Formato de request

```
POST https://lookappapi.onrender.com/analyze/photo
Content-Type: multipart/form-data

Campo: image (file)
Formato: JPG o PNG
Tamaño máx: 5 MB
```

### Respuesta esperada

**Éxito (200):**
```json
{
  "message": "Foto recibida correctamente",
  "fileName": "foto_prueba.png"
}
```

**Error (400):**
```json
{
  "message": "Falta la foto o tipo no permitido (Solo JPG o PNG)."
}
```

### Prueba manual

```powershell
# Corre la app
flutter run

# O en modo debug
flutter run -d chrome  # para web
flutter run -d windows # para desktop
```

1. Navega a la pantalla Scan
2. Toca "Cámara" o "Galería"
3. Selecciona una imagen JPG o PNG
4. Observa:
   - Consola de debug: verás `[AnalyzeService] Uploading photo: ...` y `[AnalyzeService] Response: ...`
   - UI: spinner → banner verde/rojo
   - SnackBar con el mensaje del servidor

### Próximos pasos sugeridos

- [ ] Añadir validación de tamaño de archivo (5 MB) antes de subir
- [ ] Comprimir imagen si excede tamaño
- [ ] Persistir historial de fotos subidas
- [ ] Añadir botón manual "Subir" si se quiere deshabilitar auto-upload
- [ ] Integrar con siguiente endpoint cuando esté listo
