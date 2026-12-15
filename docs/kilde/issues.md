# Issues Kilde

RQ oficial: `Kilde_App_Ventas.pdf` (oct. 2026), matriz R-01…R-18. Cada fila es un par API + front. Cerrar el par entrega esa pieza.

El alcance de noviembre (`alcance_mvp.md`) ponía las metas en el MVP. El deck (R-13) las deja en Etapa 2. Aquí se sigue el PDF.

No implementar front hasta que el issue de API esté cerrado y las rutas estén en `api/openapi.filtered.yaml`. Trabajo en `dev`.

## Cortes

| Corte | Qué entrega | API | App |
| --- | --- | --- | --- |
| **MVP** | Producto para vender | [#130](https://github.com/Smart-Hydro/nereus_api/issues/130) | [#20](https://github.com/Smart-Hydro/nereus_app/issues/20) |
| **Etapa 2** | Metas, conformidad, campañas | [#139](https://github.com/Smart-Hydro/nereus_api/issues/139) | [#27](https://github.com/Smart-Hydro/nereus_app/issues/27) |
| **Evolución** | Agente, margen, indicadores a medida | [#140](https://github.com/Smart-Hydro/nereus_api/issues/140) | [#32](https://github.com/Smart-Hydro/nereus_app/issues/32) |

## MVP — orden de trabajo

Empieza el back en `nereus_api#132`. RFI traba el envío de cotización. Descuentos traban aprobar. Derivación mira OC + ficha + permiso de Líder.

| Orden | API | App | RQ |
| --- | --- | --- | --- |
| 1 | [#132](https://github.com/Smart-Hydro/nereus_api/issues/132) | [#22](https://github.com/Smart-Hydro/nereus_app/issues/22) | R-01 R-04 embudo y próxima acción |
| 2 | [#134](https://github.com/Smart-Hydro/nereus_api/issues/134) | [#23](https://github.com/Smart-Hydro/nereus_app/issues/23) | Prospectos |
| 3 | [#131](https://github.com/Smart-Hydro/nereus_api/issues/131) | [#30](https://github.com/Smart-Hydro/nereus_app/issues/30) | R-02 ficha ligada |
| 4 | [#133](https://github.com/Smart-Hydro/nereus_api/issues/133) | [#29](https://github.com/Smart-Hydro/nereus_app/issues/29) | R-03 RFI |
| 5 | [#137](https://github.com/Smart-Hydro/nereus_api/issues/137) | [#31](https://github.com/Smart-Hydro/nereus_app/issues/31) | R-06 R-07 cotización y OC |
| 6 | [#148](https://github.com/Smart-Hydro/nereus_api/issues/148) | [#41](https://github.com/Smart-Hydro/nereus_app/issues/41) | R-08 descuentos del Líder |
| 7 | [#136](https://github.com/Smart-Hydro/nereus_api/issues/136) | [#26](https://github.com/Smart-Hydro/nereus_app/issues/26) | R-05 motivos de pérdida |
| 8 | [#145](https://github.com/Smart-Hydro/nereus_api/issues/145) | [#39](https://github.com/Smart-Hydro/nereus_app/issues/39) | Reuniones del flujo |
| 9 | [#143](https://github.com/Smart-Hydro/nereus_api/issues/143) | [#33](https://github.com/Smart-Hydro/nereus_app/issues/33) | R-10 vista del equipo |
| 10 | [#135](https://github.com/Smart-Hydro/nereus_api/issues/135) | [#28](https://github.com/Smart-Hydro/nereus_app/issues/28) | R-11 R-12 permisos e indicadores |
| 11 | [#146](https://github.com/Smart-Hydro/nereus_api/issues/146) | [#43](https://github.com/Smart-Hydro/nereus_app/issues/43) | R-16 renovaciones |
| 12 | [#147](https://github.com/Smart-Hydro/nereus_api/issues/147) | [#42](https://github.com/Smart-Hydro/nereus_app/issues/42) | Ficha 360 (sin conformidad) |
| 13 | [#138](https://github.com/Smart-Hydro/nereus_api/issues/138) | [#21](https://github.com/Smart-Hydro/nereus_app/issues/21) | R-09 derivación a Strøm |

## Etapa 2

Después de cerrar el MVP.

| API | App | RQ |
| --- | --- | --- |
| [#144](https://github.com/Smart-Hydro/nereus_api/issues/144) | [#45](https://github.com/Smart-Hydro/nereus_app/issues/45) | R-13 metas por ejecutivo |
| [#141](https://github.com/Smart-Hydro/nereus_api/issues/141) | [#34](https://github.com/Smart-Hydro/nereus_app/issues/34) | R-14 conformidad por cliente |
| [#142](https://github.com/Smart-Hydro/nereus_api/issues/142) | [#36](https://github.com/Smart-Hydro/nereus_app/issues/36) | R-15 campañas |
| [#150](https://github.com/Smart-Hydro/nereus_api/issues/150) | [#46](https://github.com/Smart-Hydro/nereus_app/issues/46) | Tiempo RFI, conversión, % motivos |
| [#152](https://github.com/Smart-Hydro/nereus_api/issues/152) | [#35](https://github.com/Smart-Hydro/nereus_app/issues/35) | Valorizar tareas |

## Evolución

Sin plazo.

| API | App | RQ |
| --- | --- | --- |
| [#149](https://github.com/Smart-Hydro/nereus_api/issues/149) | [#44](https://github.com/Smart-Hydro/nereus_app/issues/44) | R-17 agente |
| [#151](https://github.com/Smart-Hydro/nereus_api/issues/151) | [#37](https://github.com/Smart-Hydro/nereus_app/issues/37) | R-18 margen e indicadores a medida |

## Fuera de Kilde

Instalación, puesta en marcha, entrega y capacitación Ikolu se ejecutan en Strøm. Medición y envíos DGA/SMA son telemetría. Facturación queda fuera.

El código de ventas sigue en `lib/features/crm/` (nombre de producto: Kilde). No se renombra en este corte.
