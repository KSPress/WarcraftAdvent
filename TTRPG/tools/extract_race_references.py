"""Separate character examples from the supplied transparent reference sheets."""

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

PROJECT = Path(__file__).resolve().parents[1]
SOURCE = PROJECT / "assets" / "race-reference"
DESTINATION = PROJECT / "assets" / "race-portraits"
PAGES = [*range(1, 15), 16]
GUIDE_SIZE = (480, 270)

# Most figures are separate opaque regions. The guides follow the visible edges
# on pages where the supplied illustrations touch or cover one another.
SPLITS = {
    1: {0: [
        [(0, 107), (92, 107), (111, 124), (124, 154), (124, 270), (0, 270)],
        [(60, 0), (182, 0), (182, 91), (143, 105), (136, 128), (119, 155), (111, 125), (75, 113)],
        [(155, 83), (275, 83), (275, 270), (119, 270), (119, 160), (134, 117)],
    ]},
    3: {0: [
        [(0, 132), (56, 132), (57, 162), (51, 173), (46, 183), (46, 195), (43, 209), (39, 222), (30, 242), (26, 270), (0, 270)],
        [(56, 132), (115, 132), (112, 155), (106, 174), (101, 196), (97, 215), (87, 239), (88, 270), (33, 270), (38, 238), (42, 216), (47, 195), (48, 182), (52, 173), (57, 162)],
        [(115, 132), (206, 132), (206, 270), (88, 270), (87, 239), (97, 215), (101, 196), (106, 174), (112, 155)],
    ]},
    4: {4: [
        [(362, 0), (480, 0), (480, 134), (407, 136), (363, 129)],
        [(255, 125), (364, 127), (408, 136), (480, 134), (480, 270), (255, 270)],
    ]},
    5: {
        0: [
            [(0, 0), (132, 0), (119, 126), (82, 147), (0, 153)],
            [(132, 0), (245, 0), (246, 165), (216, 178), (177, 149), (157, 132), (132, 130)],
            [(0, 151), (86, 145), (116, 120), (146, 130), (177, 147), (214, 174), (242, 170), (242, 270), (0, 270)],
        ],
        2: [
            [(252, 0), (383, 0), (383, 86), (357, 97), (352, 153), (357, 195), (259, 195)],
            [(378, 70), (480, 70), (480, 270), (349, 270), (347, 216), (353, 153), (359, 99)],
        ],
    },
    7: {0: [
        [(0, 0), (139, 0), (139, 103), (114, 116), (87, 124), (64, 142), (46, 177), (0, 176)],
        [(43, 170), (64, 142), (89, 122), (115, 116), (142, 102), (230, 104), (230, 270), (30, 270)],
    ]},
    11: {
        0: [
            [(0, 0), (140, 0), (140, 92), (119, 105), (110, 128), (97, 151), (94, 169), (0, 169)],
            [(89, 151), (111, 126), (120, 105), (136, 96), (231, 96), (236, 270), (42, 270), (42, 174)],
        ],
        1: [
            [(215, 32), (357, 32), (365, 105), (356, 144), (340, 164), (333, 209), (214, 215)],
            [(356, 142), (365, 107), (356, 75), (480, 73), (480, 270), (315, 270), (332, 205), (339, 160)],
        ],
    },
    13: {3: [
        [(250, 40), (381, 40), (395, 98), (370, 121), (357, 145), (355, 183), (251, 212)],
        [(380, 112), (395, 95), (480, 95), (480, 270), (348, 270), (349, 193), (357, 148)],
    ]},
}


def regions(alpha):
    """Group each sheet's silhouettes at guide resolution."""
    width, height = GUIDE_SIZE
    pixels = bytearray(alpha.resize(GUIDE_SIZE, Image.Resampling.NEAREST).tobytes())
    silhouettes = []
    for start, level in enumerate(pixels):
        if level <= 20:
            continue
        pixels[start] = 0
        region = [start]
        for index in region:
            x, y = index % width, index // width
            neighbours = (
                index - 1 if x else index,
                index + 1 if x < width - 1 else index,
                index - width if y else index,
                index + width if y < height - 1 else index,
            )
            for neighbour in neighbours:
                if pixels[neighbour] > 20:
                    pixels[neighbour] = 0
                    region.append(neighbour)
        if len(region) > 300:
            silhouettes.append(region)
    return sorted(silhouettes, key=lambda region: min(i % width for i in region))


def silhouette_mask(region):
    data = bytearray(GUIDE_SIZE[0] * GUIDE_SIZE[1])
    for pixel in region:
        data[pixel] = 255
    return Image.frombytes("L", GUIDE_SIZE, bytes(data)).filter(ImageFilter.MaxFilter(5))


def extract(page):
    source = Image.open(SOURCE / f"{page}.png").convert("RGBA")
    alpha = source.getchannel("A")
    count = 0
    for index, region in enumerate(regions(alpha)):
        region_mask = silhouette_mask(region)
        for outline in SPLITS.get(page, {}).get(index, [None]):
            mask = region_mask
            if outline:
                partition = Image.new("L", GUIDE_SIZE)
                ImageDraw.Draw(partition).polygon(outline, fill=255)
                mask = ImageChops.multiply(region_mask, partition)
            isolated_alpha = ImageChops.multiply(alpha, mask.resize(source.size, Image.Resampling.BILINEAR))
            if outline:
                fragments = regions(isolated_alpha)
                if fragments:
                    # Remove detached pieces of adjacent figures at an overlap.
                    main_shape = silhouette_mask(max(fragments, key=len))
                    isolated_alpha = ImageChops.multiply(isolated_alpha, main_shape.resize(source.size, Image.Resampling.BILINEAR))
            bounds = isolated_alpha.getbbox()
            if not bounds:
                raise ValueError(f"Empty example on page {page}, region {index}")
            example = source.crop(bounds)
            example.putalpha(isolated_alpha.crop(bounds))
            count += 1
            example.save(DESTINATION / f"{page}-{count}.png", optimize=True)
    if count < 2:
        raise ValueError(f"Page {page} needs two or more examples")
    return count


if __name__ == "__main__":
    DESTINATION.mkdir(exist_ok=True)
    for page in PAGES:
        print(f"Page {page}: {extract(page)} examples")
