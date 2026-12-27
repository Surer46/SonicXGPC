"""Per-zone configuration shared by the layout, image, animation and collision exporters.

Every zone-specific value of those tools lives here; the tools take ``--zone`` and
default to Final Fall. File locations follow the zone id:

    tools/fusion/<id>_object_kinds.json
    tools/fusion/<id>_collision_objects.json
    port/assets/<id>/
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass, field
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]


@dataclass(frozen=True)
class Act:
    tag: str
    frame_index: int
    # Event that assigns the per-piece parallax constants.
    parallax_setup_event: int
    # Parallax pieces the setup event leaves without constants (their D..G stay null).
    parallax_unassigned: tuple[str, ...] = ()
    # Leading sentence of the layout "notes" field.
    note: str = ""
    # Objects placed outside the frame on purpose (not an original-game defect).
    intentional_out_of_bounds: tuple[str, ...] = ()
    # Decor object whose copies on two layers are reported as a defect.
    cross_layer_duplicate_object: str | None = None
    # Crop (x0, y0, x1, y1) for the extra collision review image.
    loop_crop: tuple[int, int, int, int] | None = None


@dataclass(frozen=True)
class Zone:
    id: str
    title: str
    acts: tuple[Act, ...] = field(default=())
    # Whether the layout export also writes gui.json (HUD instances).
    export_gui: bool = True

    @property
    def frame_indices(self) -> list[int]:
        return [act.frame_index for act in self.acts]

    @property
    def kinds_path(self) -> Path:
        return SCRIPT_DIR / f"{self.id}_object_kinds.json"

    @property
    def collision_cls_path(self) -> Path:
        return SCRIPT_DIR / f"{self.id}_collision_objects.json"

    @property
    def assets_dir(self) -> Path:
        return REPO_ROOT / "port" / "assets" / self.id

    def act_for_frame(self, frame_index: int) -> Act:
        for act in self.acts:
            if act.frame_index == frame_index:
                return act
        raise ValueError(f"Frame {frame_index} is not an act of zone {self.id!r}")


FINAL_FALL = Zone(
    id="final_fall",
    title="Final Fall",
    acts=(
        Act(
            tag="act1",
            frame_index=9,
            parallax_setup_event=236,
            note=(
                "Sonic y Tails inician en (381, -915) sobre el borde superior (caída inicial intencional hasta el suelo en y=1984); "
                "Knuckles inicia en (1451, 3059) mirando a la izquierda por 'Start the level facing left' en (1440, 2997) [E#2329]."
            ),
            # Sky drop intro: the start marker sits at (365, -931).
            intentional_out_of_bounds=("Player_StartingPointSonic",),
            cross_layer_duplicate_object="Active 75",
            loop_crop=(3350, 1920, 4150, 2620),
        ),
        Act(
            tag="act2",
            frame_index=10,
            parallax_setup_event=162,
            note=(
                "Orden de capas invertido respecto al Acto 1: GUI está en capa 4 (exported=false) y Object Composition Layer en capa 5 (exported=true). "
                "Los 3 personajes inician mirando a la izquierda por 'Start the level facing left' en (587, 774) [E#2284]."
            ),
        ),
    ),
)

PEAK_PANIC = Zone(
    id="peak_panic",
    title="Peak Panic",
    acts=(
        Act(tag="act1", frame_index=11, parallax_setup_event=273),
        Act(
            tag="act2",
            frame_index=12,
            parallax_setup_event=441,
            parallax_unassigned=("hp1.3",),
            note=(
                "Defecto del original: el evento #524 pone a Tails en el marcador de Knuckles (14878, 5094) "
                "en vez del de Sonic (13, 201); player_start lo refleja tal cual."
            ),
        ),
    ),
    export_gui=False,
)

WOOD_WORKS = Zone(
    id="wood_works",
    title="Wood Works",
    acts=(
        Act(tag="act1", frame_index=13, parallax_setup_event=228),
        Act(
            tag="act2",
            frame_index=14,
            parallax_setup_event=403,
            # 4 and 5 are set by event #402, which the exporter does not read; hp1.3 is never set.
            parallax_unassigned=("Level_Parallax_Piece 4", "Level_Parallax_Piece 5", "hp1.3"),
            note=(
                "Level_Parallax_Piece 4 y 5 reciben sus constantes en el evento #402 (4: D=0.96, E=1, G=-0.2; "
                "5: D=0.98, E=1, G=-0.1) y aquí quedan en null porque se lee un solo evento."
            ),
        ),
    ),
    export_gui=False,
)

ZONES: dict[str, Zone] = {zone.id: zone for zone in (FINAL_FALL, PEAK_PANIC, WOOD_WORKS)}
DEFAULT_ZONE_ID = FINAL_FALL.id


def get_zone(zone_id: str) -> Zone:
    try:
        return ZONES[zone_id]
    except KeyError:
        raise ValueError(f"Unknown zone {zone_id!r}; known: {', '.join(sorted(ZONES))}") from None


def add_zone_argument(parser: argparse.ArgumentParser) -> None:
    parser.add_argument(
        "--zone",
        choices=sorted(ZONES),
        default=DEFAULT_ZONE_ID,
        help=f"Zone to export (default: {DEFAULT_ZONE_ID})",
    )
