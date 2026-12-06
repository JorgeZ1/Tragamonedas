# Tragamonedas

Aplicación Flutter de tragamonedas con créditos virtuales locales.

## Supabase y acceso con Google

### Estado actual: pendiente

La conexión con Supabase y la pantalla de acceso ya están preparadas, pero la
configuración de Google OAuth queda pendiente. No se guardan aquí el Client
Secret ni ninguna credencial privada.

Mientras esta configuración siga pendiente, la app puede compilarse y
ejecutarse en modo local sin parámetros Supabase. En ese modo la partida usa
SQLite y no inicia sesión ni sincroniza datos en la nube.

El backend creado para este proyecto es `tragamonedas` en Supabase. La app
solo ofrece inicio de sesión con Google; no se habilitan contraseña, magic
link ni cuentas anónimas.

En Supabase, activa **Authentication > Providers > Google** y configura las
credenciales OAuth de Google. Usa como callback del proveedor:

```text
https://hqlefvauqfthxwrgtahp.supabase.co/auth/v1/callback
```

En la configuración de URLs de Auth añade también este callback móvil:

```text
com.jorge.tragamonedas://login-callback/
```

Para ejecutar la app conectada al backend:

```text
flutter run --dart-define=SUPABASE_URL=https://hqlefvauqfthxwrgtahp.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLISHABLE
```

La clave publishable puede distribuirse dentro de una app móvil; nunca uses
una clave secret o `service_role` en Flutter.

La base remota contiene perfiles, carteras, tiradas, ajustes, reclamaciones
de recompensas y configuración remota. Todas las tablas tienen RLS activo.

## Carcasa de anuncios

La app incluye `AdService`, `NoOpAdService` y `AdSlot`. Actualmente solo se
reserva el espacio visual; no se carga ningún SDK ni se muestran anuncios
reales. Los placements preparados son banner principal, interstitial después
de una tirada y recompensa por anuncio.

## Política de privacidad

La política de privacidad de la versión actual está publicada en:

https://tragamonedas-privacy.pages.dev/

Proyecto Cloudflare Pages: `tragamonedas-privacy`.

## Preparar un release para Google Play

La versión release exige una clave de firma propia; no se utiliza la clave de
debug. Guarda el archivo de clave fuera del control de versiones, por ejemplo
en `android/upload-keystore.jks`.

Copia `android/key.properties.example` como `android/key.properties` y
completa sus cuatro valores. Ambos archivos están excluidos en `.gitignore`.

Verifica el proyecto y genera el paquete con:

```text
flutter analyze
flutter test
flutter build appbundle --release
```

El AAB resultante queda en `build/app/outputs/bundle/release/app-release.aab`.

### Release actual y rollback

- Versión visible actual: `1.0.0`.
- Código de versión actual: `2`.
- Paquete inmutable: `com.jorge.tragamonedas.tragamonedas`.
- El siguiente release debe incrementar únicamente el código de versión, por
  ejemplo `1.0.0+3`.
- Conserva una copia del AAB publicado y del keystore en un almacenamiento
  seguro. Nunca copies las contraseñas a documentación, tickets o chats.

Para compilar una variante conectada a Supabase, usa un archivo local de
defines que no esté en Git y ejecútalo solo cuando Google OAuth y las políticas
RLS estén probadas:

```text
flutter build appbundle --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
```

La variante de publicación actual sigue operando en modo local si esos valores
no se proporcionan.

Antes de publicar, completa en Play Console la ficha, clasificación de
contenido, privacidad y la declaración de que los créditos no tienen valor
monetario ni pueden retirarse. Si se incorporan apuestas con dinero real,
premios monetarios o canjeables, las reglas de Google Play cambian y se
requiere la licencia y aprobación correspondientes.

### Estado de publicación rápida

- [x] Proyecto Flutter compila.
- [x] Pruebas automatizadas pasan.
- [x] Firma release configurada para usar una clave propia.
- [x] AAB release generado y verificado.
- [x] Carcasa de anuncios sin SDK real.
- [ ] Configurar Google OAuth.
- [ ] Probar inicio de sesión Google.
- [ ] Conectar sincronización real de cartera e historial.
- [ ] Completar ficha y declaraciones de Play Console.

## Datos iniciales de Google Play Console

Usar estos valores al crear la aplicación:

| Campo | Valor |
|---|---|
| Nombre de la app | `Tragamonedas - Super Classic` |
| Nombre del paquete | `com.jorge.tragamonedas.tragamonedas` |
| Idioma predeterminado | Español (Latinoamérica), `es-419` |
| Tipo | Juego |
| Precio | Gratis |

El nombre del paquete coincide con `applicationId` en
`android/app/build.gradle.kts` y no debe cambiarse después de crear la app.

En las declaraciones, confirma el cumplimiento de las políticas y las leyes
de exportación solo después de revisar que la información sea correcta para tu
cuenta y jurisdicción. Esta versión usa créditos virtuales sin valor
monetario, no permite retiros y no integra apuestas con dinero real.
