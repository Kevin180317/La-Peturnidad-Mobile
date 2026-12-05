# Recomendador de usuarios (2026-11-07)

## Investigación
- **Instagram / LinkedIn (PYMK):** el mejor predictor de "a quién seguir" es el *cierre triádico*: contactos en común. Después, cercanía (ubicación) e intereses compartidos.
- **ML (filtrado colaborativo, embeddings de grafo tipo node2vec / LightGCN):** exige miles de usuarios con seguimientos reales y una infraestructura de entrenamiento. Hoy hay pocos usuarios reales, así que un modelo aprendería ruido. Decisión: **heurística de puntaje en SQL**, con las señales ordenadas igual que las usaría un modelo.
- Cuando haya datos reales (>10 000 seguimientos), se puede entrenar un modelo con las mismas señales como features (regresión logística o LightGBM, etiqueta = "lo siguió tras la sugerencia") y reemplazar solo el cálculo de `score`.

## Heurística implementada (`suggested_users(limit_n)`)
| Señal | Puntos |
|---|---|
| Contactos en común (a quienes sigo y lo siguen), tope 5 | 3 c/u |
| Te sigue | 2 |
| Mismo código postal | 2 |
| Misma ciudad | 1 |
| Grupos compartidos, tope 2 | 2 c/u |
| Tipo de mascota en común | 1 |
| Popularidad `ln(1 + seguidores)` | 0.5 × |

Excluye: yo, a quienes ya sigo y bloqueos en cualquier sentido. Desempate: más seguidores. Devuelve también un `reason` legible ("2 contactos en común", "Vive en tu colonia"...). Máximo 50 por llamada.

## Privacidad
`user_profiles.is_private`: sus publicaciones y mascotas solo las ven el dueño, sus seguidores y moderación (RLS vía `can_view_user`). Nombre, foto y ciudad siguen visibles (buscador y sugerencias). Seguir NO requiere aprobación.

## Datos de prueba
Plan original: 1000 usuarios. Por ahora (2026-12-05) son **100**, con `supabase/seed/seed_100_users.sql`: usuarios `seed1@seed.invalid` a `seed100@seed.invalid` en 10 colonias de Tijuana (10 por colonia), 20 % privados, 0-3 mascotas (150 en total) y 5-25 seguimientos cada uno (~1500 en total, ~50 % dentro de su colonia y el resto a los "populares", usuarios 1-20). Solo se siguen entre ellos: las cuentas reales no reciben seguimientos ni avisos. La contraseña de cada uno es aleatoria, así que nadie puede iniciar sesión con ellos. Correrlo de nuevo no duplica nada.

Se corre en el SQL editor de Supabase: plan free, sin ramas, así que va directo al proyecto real. Para borrarlos: `supabase/seed/delete_seed_users.sql` (borra primero seguimientos, solicitudes, sugerencias descartadas, mascotas y perfiles, y al final `auth.users`). Ambos scripts se probaron en un Postgres 16 local con un esquema mínimo; no incluía los triggers ni las políticas que se aplicaron desde el panel.
