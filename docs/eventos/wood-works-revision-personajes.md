# Revisión de Wood Works con Tails, Knuckles y Super Formas (A623)

Revisión por simulación de los dos actos (`wood_works_1.tscn` y `wood_works_2.tscn`) con Sonic, Tails, Knuckles, Super Sonic, Super Tails y Super Knuckles. No se modificó `port/levels/wood_works/`: Sonic conserva el comportamiento exacto tick a tick.

## Hallazgos y estado

| Sitio | Personaje | Qué pasa | Estado / Propuesta |
|---|---|---|---|
| Acto 1 — Lamp Posts `id=746 (5603,1837)`, `id=337 (7383,683)`, `id=322 (13833,666)` | Sonic, Tails, Knuckles | Activan checkpoint, mueren y reaparecen de pie (`grounded=true`), sin colisión en cabeza ni centro, vivos tras 60 ticks, agua en su nivel de zona y puertas reiniciadas. | Correcto (cubierto en `test_a623`). |
| Acto 2 — Lamp Posts `id=222 (11190,623)`, `id=586 (12829,1850)` | Sonic, Tails, Knuckles | Mismo resultado: reaparición segura de pie, agua y puertas restauradas. | Correcto (cubierto en `test_a623`). |
| Acto 2 — Lamp Post `id=372 (14540,1157)` | Sonic, Tails, Knuckles | Resto del original inalcanzable: 870 px pasada la cápsula (`Active 44` en `13670,1770`), sin suelo ni decorado (cae de `y=1141` a `y=2094` en 120 ticks), junto a `Boss_MechaSonic` sin uso (`15220,1279`). | Propuesta: dejar como resto muerto del original (no hay suelo que restaurar). |
| Acto 2 — Corriente 1 `(5164,1321) -> (5654,1554)` | Todos (6) | Se deslizan (`59..109` ticks) y salen sin daño ni atasco. | Correcto (cubierto en `test_a623`). |
| Acto 2 — Corriente 2 `(9362,1674) -> (9688,1825)` | Todos (6) | Se deslizan (`36..38` ticks). Tails y Super Tails frenan en la pendiente `(9733,2362)` (`ang=230`) sin atravesar ni atascarse. | Correcto (cubierto en `test_a623`). |
| Acto 2 — `liftchamber (10329,2404)` tras corriente 2 | Super Sonic | Tras recorrer la corriente a alta velocidad y subir en el ascensor, muere aplastado contra el techo en `(10377,2373)` (`head=true`, `lift_y=2404`, `water=2402`). | Comportamiento esperado de S3K (las Super Formas mueren por aplastamiento). No requiere cambio. |
| Acto 2 — Corriente 3 `(10517,1832) -> (10998,2064)` | Todos (6) | Se deslizan (`53..55` ticks) y salen limpiamente en `x=11231..11252`. | Correcto (cubierto en `test_a623`). |
| Acto 1 — Giro `(5026,878)` | Todos (6) | Llegando de un salto (con anillos), los 6 recorren el giro boca abajo (`angle` en `64..192`), cambian a `layer=1` y salen sin daño ni atasco (`x=5429..5451` normal, `5737..5817` Super). Sin anillos, los enemigos `worm`/`wheelbotR` (`5110..5340, 663..668`) a la salida pueden matar al jugador. | Correcto (cubierto en `test_a623`). |
| Agarres móviles (`Start Hang Down 50 Cos / 100 Sin`) | Todos (6) | Se cuelgan (`hang_bar`), acompañan el recorrido (`moved_dy=16`) y se sueltan al saltar. | Correcto (cubierto en `test_a623`). |
| Ruedas (`spinwheelright`), chorro (`Active 55`), cinta (`ConveyerRight`) | Sonic, Tails, Knuckles (+ Super Sonic en chorro) | Respuesta idéntica en lanzamiento (`xsp=1280, ysp=-2048`), elevación (`ysp=-1280, float_spin=true`) y arrastre (`40 px` en 20 ticks). | Correcto. |
| Sierras (`razorleft`) | Todos (6) | Sonic, Tails y Knuckles reciben daño; las 3 Super Formas son inmunes. | Correcto (cubierto en `test_a623`). |
| Puertas (`door`), plataforma inclinable (`specialplatform`), ascensor (`liftchamber`) | Sonic, Tails, Knuckles | Las puertas bloquean cerradas y se reinician al reaparecer; la plataforma se inclina hasta `89,9°`; el ascensor sube `60 px` con los tres encima y `view_rise=60`. | Correcto (puertas y ascensor cubiertos en `test_a623`). |
| Tubos curvos (`curved_tube`) | Todos (6) | Ruedan hacia arriba (`min_y=571`), invierten marcha (`saw_rev=true`) y vuelven apoyados en el suelo. | Correcto (cubierto en `test_a623`). |
| Escena del puente de Eggman (`cutscebe`) | Todos (6) | Se activa, termina (`done=true`), libera el control (`control_locked=false`, `pose=0`) y no hiere. | Correcto (cubierto en `test_a623`). |
| Jefes (`Active 64` A1/A2, `Active 98` Fang solo Knuckles) | Tails, Knuckles | Registrados correctamente con sus condiciones de fin de acto (`Active 64` termina ambos actos; `Active 98` solo aparece con Knuckles). | Correcto. No se detectó fallo propio de la zona. |

## Pruebas

- Suite nueva: `port/engine/tests/test_a623_wood_works_personajes.gd`.
- No se alteran físicas ni archivos de `port/levels/wood_works/`.
