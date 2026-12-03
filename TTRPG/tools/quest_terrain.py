"""Read client terrain area IDs for SQL spawn coordinates."""

from functools import lru_cache
import struct

STARTER_AREAS = {9: 9, 23: 9, 24: 9, 59: 9, 132: 132, 154: 154, 363: 363}


def terrain_locator(dbc_dir, maps_dir, read_dbc):
    area_rows, _ = read_dbc(dbc_dir / "AreaTable.dbc")
    parents = {row[0]: row[2] for row in area_rows}
    map_rows, _ = read_dbc(dbc_dir / "Map.dbc")
    linked = {row[0]: row[22] for row in map_rows}

    @lru_cache(maxsize=None)
    def grid_areas(map_id, gx, gy):
        path = maps_dir / f"{map_id:03d}{gx:02d}{gy:02d}.map"
        if not path.is_file():
            return ()
        with path.open("rb") as stream:
            offset, length = struct.unpack_from("<II", stream.read(20), 12)
            if not offset or not length:
                return ()
            stream.seek(offset)
            magic, flags, area = struct.unpack("<4sHH", stream.read(8))
            if magic != b"AREA":
                raise ValueError(f"Invalid area header in {path}")
            return (area,) if flags & 1 else struct.unpack("<256H", stream.read(512))

    def locate(row):
        map_id = row["map"]
        x = 32 - row["position_x"] / (1600 / 3)
        y = 32 - row["position_y"] / (1600 / 3)
        grid = grid_areas(map_id, int(x), int(y))
        tile_area = grid[(int(x * 16) & 15) * 16 + (int(y * 16) & 15)] if len(grid) > 1 else next(iter(grid), 0)
        area = row.get("areaId", 0) or tile_area
        return STARTER_AREAS.get(area) or row.get("zoneId", 0) or parents.get(area) or area or linked.get(map_id, 0)

    return locate
