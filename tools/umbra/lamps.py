"""Works out which of Umbra's shadow-casting lamps can be seen from where, and writes src/shared/Guns/UmbraLamps.lua.

A lamp counts as seen from a block of the map when anything it lights can be seen from anywhere in that block or a few studs around
it. Breakable walls, hatches, windows and doors count as open. MapLook switches the other lamps off on each player's screen, which
changes nothing they can see and saves redrawing those lamps' shadows. Run it again whenever walls, floors or lamps change:

    pip install numpy scipy lz4 embreex
    lune run tools/umbra/lamps.luau /tmp/lamps.json && python tools/umbra/lamps.py /tmp/lamps.json      (about 4 minutes on 4 cores)
"""
import base64, json, pathlib, sys
from multiprocessing import Pool
import lz4.block, numpy as np
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh
from scipy.ndimage import maximum_filter

TARGETS = 240   # lit spots kept for each lamp
# (corner, block size, blocks along x y z, rounds of 8 rays, rounds of 48 rays): the building, then the grounds around it
GRIDS = [((-104, -14, -92), (8, 5, 8), (27, 9, 22), 130, 60), ((-232, -14, -232), (16, 15, 16), (30, 3, 30), 60, 60)]
MARGIN = np.array([4, 2.5, 4])  # studs around a block that count as part of it
FACES = {'Front': (0, 0, -1), 'Back': (0, 0, 1), 'Top': (0, 1, 0), 'Bottom': (0, -1, 0), 'Right': (1, 0, 0), 'Left': (-1, 0, 0)}
BOX = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)])
BLOCK = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]
WEDGE = [(0, 1, 3), (4, 5, 7), (0, 4, 5), (0, 5, 1), (1, 5, 7), (1, 7, 3), (0, 3, 7), (0, 7, 4)]

data = json.load(open(sys.argv[1]))
lamps = data['lamps']; NL = len(lamps)

def triangles():
    out = []
    for p in data['parts']:
        if not p['solid']: continue
        v = (BOX * p['size']) @ np.array(p['cf'][3:]).reshape(3, 3).T + np.array(p['cf'][:3])
        out += [v[list(f)] for f in (WEDGE if p['wedge'] else BLOCK)]
    return np.array(out, np.float32)

scene = rtcore_scene.EmbreeScene(); mesh = TriangleMesh(scene, triangles())

def reach(start, way):  # how far a ray gets
    return scene.run(start.reshape(-1, 3).astype(np.float32), way.reshape(-1, 3).astype(np.float32), query='DISTANCE').reshape(start.shape[:-1])

def lit(seed, count):  # spots in the light of each lamp: most on what it hits, the rest in the air on the way
    rng = np.random.default_rng(seed); out = []
    for l in lamps:
        u = rng.normal(size=(9000, 3)); u /= np.linalg.norm(u, axis=1)[:, None]
        if l.get('angle'):
            axis = np.array(l['cf'][3:]).reshape(3, 3) @ np.array(FACES[l['face']])
            u = u[u @ axis > np.cos(np.radians(l['angle'] / 2 + 2))]
        u = u[rng.integers(0, len(u), count)]
        at = np.array(l['cf'][:3])
        far = np.minimum(reach(at + u * .02, u), l['range'])
        out.append(at + u * (far * np.where(rng.random(count) < .6, .97, .97 * rng.random(count) ** .5))[:, None])
    return np.array(out)

spots = lit(1, TARGETS)

def seen(corner, size, lamp, rng, rays):  # for each pair of a block and a lamp: does one of these rays get through?
    eye = corner[:, None] - MARGIN + rng.random((len(lamp), rays, 3)) * (size + 2 * MARGIN)
    way = spots[lamp[:, None], rng.integers(0, TARGETS, (len(lamp), rays))] - eye
    length = np.linalg.norm(way, axis=2) + 1e-6
    return (reach(eye, way / length[..., None]) >= length - .05).any(1)

def search(job):
    corner, size, lamp, seed, rounds, rays = job
    rng = np.random.default_rng(seed); hit = np.zeros(len(lamp), bool)
    for _ in range(rounds):
        i = np.nonzero(~hit)[0]
        hit[i[seen(corner[i], size, lamp[i], rng, rays)]] = True
    return hit

def solve(pool, corner, size, dims, wide, deep):
    corners = np.stack(np.meshgrid(*map(np.arange, dims), indexing='ij'), -1).reshape(-1, 3) * np.array(size) + np.array(corner, float)
    size = np.array(size, float); see = np.zeros((len(corners), NL), bool)
    def go(pairs, seed, rounds, rays):
        order = np.random.default_rng(seed).permutation(len(pairs[0])); jobs = np.array_split(order, 64)
        found = pool.map(search, [(corners[pairs[0][j]], size, pairs[1][j], seed * 100 + n, rounds, rays) for n, j in enumerate(jobs)], chunksize=1)
        for j, f in zip(jobs, found): see[pairs[0][j][f], pairs[1][j][f]] = True
    go(np.nonzero(~see), 1, wide, 8)
    for again in range(3):  # look much harder where the block next door does see it: thin gaps
        near = np.stack([maximum_filter(see[:, i].reshape(dims), size=3).ravel() for i in range(NL)], 1)
        go(np.nonzero(near & ~see), 2 + again, deep, 48)
    return see

def check(job):  # fresh eyes and fresh lit spots: how much of a switched-off lamp's light could be seen after all?
    seed, grids = job; rng = np.random.default_rng(seed); fresh = lit(seed, 1500); off, bad = 0, []
    for n in range(260):
        (corner, size, dims, *_), see = grids[n % 2]
        eye = np.array(corner) + rng.random(3) * np.array(size) * dims
        if n % 2: eye[1] = 1.5 + rng.random() * 20
        block = np.floor((eye - corner) / size).astype(int)
        dark = np.nonzero(~see[np.ravel_multi_index(block, dims)])[0]; off += len(dark)
        way = fresh[dark] - eye; length = np.linalg.norm(way, axis=2)
        part = (reach(np.broadcast_to(eye, way.shape), way / length[..., None]) >= length - .05).mean(1)
        bad += [float(p) for p in part if p > 0]
    return off, bad

def text(see, dims):  # one bit for each lamp and block, lamps' bytes together, each block told as the change from the one before it in z
    bits = np.packbits(see, axis=1, bitorder='little').reshape(*dims, -1)
    bits[..., 1:, :] ^= bits[..., :-1, :].copy()
    raw = np.ascontiguousarray(bits.transpose(3, 1, 0, 2)).tobytes()
    return base64.b64encode(lz4.block.compress(raw, mode='high_compression', compression=12, store_size=False)).decode()

if __name__ == '__main__':
    with Pool() as pool:
        grids = [(g, solve(pool, *g)) for g in GRIDS]
        for g, see in grids: print('blocks', g[2], 'lamps seen from one, on average', round(see.sum(1).mean(), 1), 'of', NL)
        got = pool.map(check, [(s, grids) for s in (11, 12, 13, 14)])
    bad = sorted((b for g in got for b in g[1]), reverse=True)
    print(f'check: {len(bad)} of {sum(g[0] for g in got)} switched-off lamps show at all; the most that shows of one is {bad[0]:.1%} of its light')
    out = ['-- Which of Umbra\'s shadow-casting lamps can be seen from where. Made by tools/umbra/lamps.py: don\'t edit it, run that again.',
           '-- MapLook reads it. bits: base64 of an LZ4 block; one bit for each lamp and block, as lamps.py\'s text() writes them.', 'return {',
           '\topaque = {' + ', '.join(f'"{n}"' for n in data['names']) + f'}}, parts = {len(data["parts"])}, -- to tell that it\'s still the same map',
           '\tlamps = {' + ', '.join('"%d %d %d"' % tuple(np.floor(np.array(l['cf'][:3]) * 4 + .5)) for l in lamps) + '}, -- places, in quarter studs',
           '\tgrids = {']
    for (corner, size, dims, *_), see in grids:
        out.append('\t\t{corner = Vector3.new(%g, %g, %g), size = Vector3.new(%g, %g, %g), dims = {%d, %d, %d}, bits = "%s"},' % (*corner, *size, *dims, text(see, dims)))
    out += ['\t},', '}', '']
    path = pathlib.Path(__file__).parents[2] / 'src/shared/Guns/UmbraLamps.lua'
    path.write_text('\n'.join(out)); print(path, path.stat().st_size, 'bytes')
