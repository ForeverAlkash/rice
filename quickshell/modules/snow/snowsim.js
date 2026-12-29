// Port of shellhyprsnow's sim.rs (MIT, github.com/spinualexandru/hyprsnow) —
// the math only: wind, flakes, piles. State lives in the calling QML item.
.pragma library

var BIN = 16.0;
var MARGIN = 80.0;
var REPOSE = 0.7;           // steepest slope snow can hold before it slides
var GROWTH = 0.1;           // pile growth at intensity 3, px per second
var LEDGE_CHANCE = 0.12;    // chance a flake is at the right depth to land on a ledge
var GROUND_CHANCE = 0.6;    // …on the floor
var CLUMP_AREA = 16.0;      // square px of pile that become one falling clump
var SETTLE_TIME = 1.8;      // seconds a landed flake stays visible while it sinks

function lerp(a, b, t) { return a + (b - a) * t; }

function _lat(x, y, z) {
    var h = Math.imul(x, 0x8da6b343) ^ Math.imul(y, 0xd8163841) ^ Math.imul(z, 0xcb1ab31f);
    h ^= h >>> 13;
    h = Math.imul(h, 0x5bd1e995);
    h ^= h >>> 15;
    return (h & 0x00ffffff) / 8388607.5 - 1.0;
}

// Smooth value noise in [-1, 1] — the texture of every motion the snow makes.
function noise3(x, y, z) {
    var xf = Math.floor(x), yf = Math.floor(y), zf = Math.floor(z);
    var xi = xf | 0, yi = yf | 0, zi = zf | 0;
    var u = (function (t) { t *= 1; return t * t * (3 - 2 * t); })(x - xf);
    var v = (function (t) { t *= 1; return t * t * (3 - 2 * t); })(y - yf);
    var w = (function (t) { t *= 1; return t * t * (3 - 2 * t); })(z - zf);
    function plane(zz) {
        var a = lerp(_lat(xi, yi, zz), _lat(xi + 1, yi, zz), u);
        var b = lerp(_lat(xi, yi + 1, zz), _lat(xi + 1, yi + 1, zz), u);
        return lerp(a, b, v);
    }
    return lerp(plane(zi), plane(zi + 1), w);
}

var _wc = {};
var _wcT = -1;

// The air: steady breeze, slow gusts that sweep across the screen, small eddies.
// Sampled in global coordinates so gusts line up across monitors. The field is
// smooth, so samples are cached per 200 px cell per tick — the JS port cannot
// afford noise3 per flake per frame like the compiled original.
function windAt(base, gusts, turbulence, x, y, t) {
    x = +x; y = +y; t = +t;
    var key = ((x / 200) | 0) + "_" + ((y / 200) | 0);
    if (_wcT === t) {
        var hit = _wc[key];
        if (hit)
            return hit;
    } else {
        _wc = {};
        _wcT = t;
    }
    var wx = base, wy = 0;
    if (gusts > 0) {
        var g = noise3(t * 0.11, x * 0.0005 - t * 0.07, 3.7);
        g = g * Math.abs(g);
        var swell = noise3(t * 0.031, 9.1, 4.3);
        wx += (g * 90 + swell * 18) * gusts;
        wy -= Math.abs(g) * 12 * gusts;
    }
    if (turbulence > 0) {
        var sx = x / 260, sy = y / 260, st = t * 0.22;
        wx += noise3(sx, sy, st) * 26 * turbulence;
        wy += noise3(sx + 31.7, sy + 11.3, st + 5) * 16 * turbulence;
    }
    var res = [wx, wy];
    _wc[key] = res;
    return res;
}

// A flake. cfg: {depth, sizeMin, sizeMax, speedMin, speedMax, drift}
function newFlake(cfg) {
    var depth = Math.pow(Math.random(), 1 + 0.7 * cfg.depth);
    var bokeh = Math.random() < 0.025 * cfg.depth;
    var radius = lerp(cfg.sizeMin, cfg.sizeMax, depth);
    var alpha = lerp(lerp(1, 0.45, cfg.depth), 1, depth) * (0.8 + Math.random() * 0.2);
    var fall = lerp(cfg.speedMin, cfg.speedMax, Math.min(1, depth * 0.75 + Math.random() * 0.25));
    if (bokeh) {
        radius = cfg.sizeMax * (1.8 + Math.random() * 1.4);
        alpha = 0.14 + Math.random() * 0.12;
        fall = cfg.speedMax * (1.15 + Math.random() * 0.35);
    }
    return {
        x: 0, y: 0, vx: 0, vy: fall,
        radius: radius,
        bokeh: bokeh,
        depth: bokeh ? 2 : depth,
        alpha: alpha,
        fade: 1,
        fall: fall,
        sway: cfg.drift * (0.3 + Math.random() * 0.7),
        swayRate: (0.7 + Math.random() * 1.2) * lerp(1.3, 0.8, depth),
        phase: Math.random() * 6.283185,
        inertia: lerp(0.25, 0.7, depth),
        parallax: lerp(1 - 0.4 * cfg.depth, 1 + 0.3 * cfg.depth, depth),
        landed: false,
        offset: 0,
        age: 0
    };
}

// A flake swings like a falling leaf: the wind is the air, the sway is the leaf.
// `cursor` (optional, {x,y,vx,vy,radius}, local coords) pushes flakes around
// and drags the air along with a moving hand.
function advance(f, dt, t, cfg, ox, oy, cursor) {
    var w = windAt(cfg.wind, cfg.gusts, cfg.turbulence, ox + f.x, oy + f.y, t);
    var swing = f.phase + t * f.swayRate;
    var flutter = f.sway * (Math.sin(swing) + 0.4 * Math.sin(2.3 * swing + 1.3));
    var tvx = w[0] * f.parallax + flutter;
    var tvy = f.fall * (1 - 0.15 * Math.cos(2 * swing)) + w[1] * f.parallax;
    var follow = 1 - Math.exp(-dt / f.inertia);
    f.vx += (tvx - f.vx) * follow;
    f.vy += (tvy - f.vy) * follow;

    if (cursor) {
        var dx = f.x - cursor.x, dy = f.y - cursor.y;
        var dSq = dx * dx + dy * dy;
        var r = cursor.radius;
        if (dSq < r * r) {
            var dist = Math.sqrt(dSq) || 1;
            var near = Math.pow(1 - dist / r, 2);
            f.vx += dx / dist * 700 * near * dt;
            f.vy += dy / dist * 700 * near * dt;
            // a moving cursor drags the air along with it
            var speed = Math.sqrt(cursor.vx * cursor.vx + cursor.vy * cursor.vy);
            var drag = Math.min(1, near * 10 * dt) * Math.min(1, speed / 200);
            f.vx += (cursor.vx * 0.6 - f.vx) * drag;
            f.vy += (cursor.vy * 0.6 - f.vy) * drag;
        }
    }

    f.x += f.vx * dt;
    f.y += f.vy * dt;
}

function enterFromTop(f, width) {
    f.x = -MARGIN + Math.random() * (width + 2 * MARGIN);
    f.y = -f.radius * 2 - Math.random() * 40;
    f.vx = 0;
    f.vy = f.fall;
    f.phase = Math.random() * 6.283185;
    f.landed = false;
    f.fade = 1;
}

// Opacity before the user's max_opacity: landed flakes sink, falling twinkle.
function opacityOf(f, t) {
    var o = f.alpha * Math.max(0, Math.min(1, f.fade));
    if (f.landed)
        o *= 1 - Math.max(0, Math.min(1, f.age / SETTLE_TIME));
    else
        o *= 0.88 + 0.12 * Math.sin(t * 1.2 * 2 + f.phase);
    return o;
}

// Snow resting on a ledge: a row of column heights, BIN px each.
function newPile(x, y, width, maxHeight, walled) {
    var count = Math.max(1, Math.ceil(width / BIN));
    return {
        x: x, y: y, width: width, maxHeight: maxHeight, walled: !!walled,
        bins: new Array(count).fill(0),
        open: new Array(count).fill(true),
        shed: 0
    };
}

function pileResize(p, width) {
    var count = Math.max(1, Math.ceil(width / BIN));
    while (p.bins.length < count) { p.bins.push(0); p.open.push(true); }
    p.bins.length = count; p.open.length = count;
    p.width = width;
}

function _binAt(p, x) {
    var i = Math.floor((x - p.x) / BIN);
    return (i >= 0 && i < p.bins.length) ? i : -1;
}

// The ground ends at screen edges, which hold the snow like walls; a ledge
// ends in a drop.
function pileHeightAt(p, x) {
    var pos = (x - p.x) / BIN - 0.5;
    var i = Math.floor(pos);
    var t = pos - i;
    var last = p.bins.length - 1;
    function sample(i2) {
        if (p.walled)
            return p.bins[Math.max(0, Math.min(last, i2 | 0))];
        if (i2 < 0)
            return 0;
        return (i2 | 0) < p.bins.length ? p.bins[i2 | 0] : 0;
    }
    return lerp(sample(i), sample(i + 1), t);
}

// The visible surface line, smoothed exactly like render.rs draw_pile:
// 3-tap average (0.25 before / 0.5 at / 0.25 after) — per-flake bumps
// disappear, the layer reads as one clean snow sheet. Walls extend their
// edge bin, open ledges fall to nothing.
function pileSmoothHeightAt(p, x) {
    var c = _binAt(p, x);
    if (c < 0)
        return 0;
    var at = function (i) {
        if (i < 0 || i >= p.bins.length)
            return p.walled ? p.bins[p.bins.length - 1] : 0;
        return p.bins[i];
    };
    var before = c > 0 ? at(c - 1) : at(c);
    var after = c + 1 < p.bins.length ? at(c + 1) : at(c);
    return 0.25 * before + 0.5 * p.bins[c] + 0.25 * after;
}

// Resize a pile to a new ledge width, PRESERVING the snow: bins grow/shrink
// in place (Rust Pile::resize). New bins start empty.
function pileResize(p, width) {
    var count = Math.max(1, Math.ceil(width / BIN));
    while (p.bins.length < count) {
        p.bins.push(0);
        p.open.push(true);
    }
    if (p.bins.length > count) {
        p.bins.length = count;
        p.open.length = count;
    }
    p.width = width;
}

// Adds `area` square pixels of snow around `x`, spread by a soft kernel.
var _KERNEL = [0.06, 0.12, 0.2, 0.24, 0.2, 0.12, 0.06];
var _KERNEL_PX = [-12, -8, -4, 0, 4, 8, 12];
function pileDeposit(p, x, area) {
    if (p.maxHeight <= 0)
        return;
    for (var k = 0; k < _KERNEL.length; k++) {
        var i = _binAt(p, x + _KERNEL_PX[k]);
        if (i < 0 || i >= p.bins.length || !p.open[i])
            continue;
        var room = Math.max(0, 1 - p.bins[i] / p.maxHeight);
        p.bins[i] = Math.min(p.maxHeight, p.bins[i] + area * _KERNEL[k] / BIN * room);
    }
}

// Grows, melts and settles the pile. Returns x positions where a clump slid
// off an end (so the caller can throw a falling clump there).
function pileUpdate(p, dt, t, growth, meltTime) {
    var count = p.bins.length;
    // uneven growth: sample the noise every 4th bin, reuse between — the
    // per-bin noise3 call was the hottest loop in the JS port
    var lump = 0;
    for (var i = 0; i < count; i++) {
        if (!p.open[i]) {
            p.bins[i] *= Math.max(0, 1 - dt * 6);
            continue;
        }
        var h = p.bins[i];
        var grow = 0;
        if (p.maxHeight > 0 && growth > 0) {
            // Uneven growth keeps the surface from looking ruled.
            if ((i & 3) === 0)
                lump = noise3((p.x + i * BIN) / 70, t * 0.02, p.y * 0.1);
            grow = growth * (1 + 0.4 * lump) * Math.max(0, 1 - h / p.maxHeight);
        }
        p.bins[i] = Math.max(0, h + (grow - h / meltTime - 0.004) * dt);
    }

    var slid = [];
    var maxStep = REPOSE * BIN;
    var slide = Math.min(0.5, dt * 10);
    var smooth = Math.min(0.2, dt * 0.12);
    var before = 0;
    for (var i2 = 0; i2 < count; i2++) before += p.bins[i2];

    // An edge sits between column `edge - 1` and `edge`; edges outside the pile
    // are a drop: snow pushed there falls off, unless a wall holds it.
    function settle(edge) {
        var left = edge > 0 ? edge - 1 : -1;
        var right = edge < count ? edge : -1;
        var a = left >= 0 && p.open[left] ? left : -1;
        var b = right >= 0 && p.open[right] ? right : -1;
        if (a >= 0 && b >= 0) {
            var diff = p.bins[a] - p.bins[b];
            var flow = diff * smooth;
            if (Math.abs(diff) > maxStep)
                flow += (Math.abs(diff) - maxStep) * 0.5 * slide * Math.sign(diff);
            p.bins[a] -= flow;
            p.bins[b] += flow;
        } else if ((a >= 0 || b >= 0) && !p.walled) {
            var i3 = a >= 0 ? a : b;
            if (p.bins[i3] > maxStep) {
                var flow2 = (p.bins[i3] - maxStep) * 0.5 * slide;
                p.bins[i3] -= flow2;
                p.shed += flow2 * BIN;
                if (p.shed >= CLUMP_AREA) {
                    p.shed -= CLUMP_AREA;
                    slid.push(edge * BIN);
                }
            }
        }
    }
    for (var e1 = 0; e1 <= count; e1++) settle(e1);
    for (var e2 = count; e2 >= 0; e2--) settle(e2);

    return slid.map(function (offset) { return p.x + offset; });
}

// Where a falling flake came to rest, if it did: [pileIndex, offsetFromLeft].
function tryLand(piles, f, footBefore, foot, stickiness) {
    var stick = stickiness === undefined ? 1 : stickiness;
    for (var i = 0; i < piles.length; i++) {
        var pile = piles[i];
        if (f.x < pile.x || f.x >= pile.x + pile.width)
            continue;
        var surface = pile.y - pileHeightAt(pile, f.x);
        if (footBefore >= surface || foot < surface || !pile.open[_binAt(pile, f.x)])
            continue;
        var chance = pile.walled ? GROUND_CHANCE : LEDGE_CHANCE;
        if (Math.random() < chance * stick) {
            pileDeposit(pile, f.x, 3.14159 * f.radius * f.radius * 0.6);
            return [i, f.x - pile.x];
        }
    }
    return null;
}

// Total snow in a pile — the caller red-raws only when this drifted enough.
function pileSum(p) {
    var s = 0;
    for (var i = 0; i < p.bins.length; i++) s += p.bins[i];
    return s;
}

// A hand shovelling: digs a scoop into the pile around `x`, pushing the taken
// snow to the scoop's sides. `strength` scales how fast it digs. Returns the
// removed square px (the caller can throw debris for it).
function pileScoop(p, x, radiusPx, strength) {
    var c = _binAt(p, x);
    if (c < 0)
        return 0;
    var r = Math.max(2, Math.round(radiusPx / BIN));
    var removed = 0;
    for (var i = Math.max(0, c - r); i <= Math.min(p.bins.length - 1, c + r); i++) {
        var near = 1 - Math.abs(i - c) / (r + 1);
        var take = p.bins[i] * near * strength;
        if (take <= 0)
            continue;
        p.bins[i] -= take;
        removed += take;
        var out = i < c ? Math.max(0, c - r - 1) : Math.min(p.bins.length - 1, c + r + 1);
        p.bins[out] = Math.min(p.maxHeight, p.bins[out] + take * 0.8);
    }
    return removed;
}
