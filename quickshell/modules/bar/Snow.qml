import QtQuick
import QtQuick.Shapes
import qs.common
import qs.services
import "../snow/snowsim.js" as SnowSim

// Snow inside the bar: flakes drift down the strip and the snowbank builds on
// the pills' bottom edges. The bank is ONE Qt Quick Shape per ledge: a smooth
// curve through the physics surface points (curveStep px between points),
// filled down to the ledge — no visible columns, beads or rectangles. The
// math is a port of shellhyprsnow's sim (modules/snow/snowsim.js); the ledges
// are the live pill geometry passed in by Bar.qml. A moving cursor shovels
// the banks and pushes falling flakes.
//
// !!! VERY IMPORTANT: SEASONAL — hide/remove by 2027-03-01
// (rice issue "Remove or hide the hyprsnow overlay"): set Config.user.hyprsnow
// default to false, or drop this file + the Settings row + the snow IPC.
Item {
    id: snow

    anchors.fill: parent
    clip: true
    // the toggle fully stops the simulation: off = every item destroyed and
    // all state wiped; on = a fresh bare build (the ramp starts over).
    // visible is bound by the owner (Bar.qml / SnowScreen.qml)
    onVisibleChanged: visible ? build() : shutdown()

    // surfaces that catch snow: live {x, w, walled} in this item's
    // coordinates — passed in by Bar.qml (its pill ids are not in this scope)
    property var ledges: []
    // rebuild when the geometry is actually known: at creation the bindings
    // may still be 0-sized (a fullscreen window reports height later), and a
    // pile built against height 0 lives above the screen, forever invisible
    onLedgesChanged: rebuild.restart()
    onWidthChanged: rebuild.restart()
    onHeightChanged: rebuild.restart()
    onDbgChanged: rebuild.restart()
    Timer {
        id: rebuild
        interval: 120
        onTriggered: {
            if (!snow.visible || snow.width <= 0 || snow.height <= 0)
                return;
            // same ledge count: re-lay in place (accumulation survives);
            // different: a real relayout of the window set — full rebuild
            if (piles.length === ledges.length && piles.length > 0)
                relayout();
            else
                build();
        }
    }

    readonly property real groundY: height
    // snowbank rendering: ONE Qt Quick Shape per ledge — a smooth curve
    // through the physics surface (curveStep px between points), filled down
    // to the ledge; the sim surface is 3-tap smoothed, so the line is clean
    readonly property int curveStep: 8
    readonly property real cfgWind: 12
    readonly property real cfgGusts: 1
    readonly property real cfgTurbulence: 1
    readonly property real cfgDepth: 1
    readonly property real cfgSizeMin: 2
    readonly property real cfgSizeMax: 5
    readonly property real cfgSpeedMin: 30
    readonly property real cfgSpeedMax: 80
    readonly property real cfgDrift: 20
    // window origin in global coords — maps the global cursor into this item
    property real winX: 0
    property real winY: 0
    readonly property real cfgGrowth: 0.167 // px/s per bin at intensity 5
    readonly property real cfgMelt: 90

    // debug mode: ledge guides, HUD, blinking beat, and physics that piles up
    // in seconds instead of minutes. Toggle: `qs ipc call snow debug`
    readonly property bool dbg: SnowCtl.debug
    // flakes per this-many pixels of ledge width: higher divisor = fewer flakes
    property real density: 22
    // simulation tick period; the big fullscreen window runs slower to save CPU
    property int tickMs: 40
    // fill the solid bank below the line (false = line only)
    property bool fillBanks: true

    property var flakes: []   // sim flakes, each with .el (the drawn Rectangle)
    property var piles: []    // SnowSim piles (pill ledges)
    property var banks: []    // per ledge: {shape, sp, move, curves: [], x, w, walled}
    property var smoothArrs: [] // per pile: 3-tap smoothed heights, synced each tick
    property var guides: []   // debug ledge lines
    property var debris: []   // clumps knocked loose by the cursor
    property real last: 0
    property real t: 0
    property int beats: 0
    property int tickN: 0
    // seconds the snow has been continuously on — ramps every pile in, so
    // enabling the snow starts with bare flakes and the banks build after
    property real onTime: 0

    // PROBE (debug): Snow instantiated and dbg reaches it
    Rectangle {
        visible: snow.dbg
        anchors.fill: parent
        color: "transparent"
        border.color: "lime"
        border.width: 2
        z: 10
    }
    // PROBE (debug): blinks only while the tick loop is alive
    Rectangle {
        visible: snow.dbg && snow.beats % 2 === 0
        x: 210
        y: 6
        width: 30
        height: 8
        color: "yellow"
        z: 10
    }
    // HUD (debug): plain items, render reliably
    Rectangle {
        visible: snow.dbg
        x: 4
        y: 4
        width: 200
        height: 18
        color: Qt.rgba(0, 0, 0, 0.6)
        radius: 3
        z: 10
        Text {
            anchors.centerIn: parent
            color: "#fff"
            font.pixelSize: 11
            font.family: "monospace"
            text: "flakes " + snow.flakes.length + " · ledges " + snow.ledges.length + " · t " + Math.round(snow.t) + "s · ramp " + Math.round(Math.min(1, snow.onTime / 150) * 100) + "%" + (SnowCtl.cursorValid ? " · c " + Math.round(SnowCtl.cx) + "," + Math.round(SnowCtl.cy) : "")
        }
    }

    Component {
        id: flakeComp

        Rectangle {
            color: "white"
            radius: width / 2
        }
    }

    Component {
        id: guideComp

        Rectangle {
            color: Qt.rgba(1, 0.47, 0.47, 0.9)
            height: 2
        }
    }

    Component {
        id: debrisComp

        Rectangle {
            color: "white"
            radius: width / 2
        }
    }

    // the snowbank shape: one ShapePath, filled white; the path is
    // move → curve through surface points → close along the ledge
    Component {
        id: bankComp

        Shape {
            anchors.fill: parent
            opacity: 0
            ShapePath {
                strokeWidth: -1
                fillColor: "white"
                PathMove {
                    x: 0
                    y: 0
                }
            }
        }
    }

    Component {
        id: curveComp

        PathCurve {
            x: 0
            y: 0
        }
    }

    Component {
        id: cornerComp

        // closes the fill along the ledge line: without it the polygon
        // closes diagonally from the last surface point back to the move
        // point, and the fill tapers to nothing toward the ledge's right end
        PathLine {
            x: 0
            y: 0
        }
    }

    Timer {
        interval: snow.tickMs
        repeat: true
        running: snow.visible
        onTriggered: snow.tick()
    }

    function build() {
        console.warn("[snow] build: ledges", ledges.length, "w", width, "h", height);
        for (let i = 0; i < flakes.length; i++)
            flakes[i].el.destroy();
        flakes = [];
        for (let arr of banks) {
            arr.shape.destroy();
            for (let c of arr.curves)
                c.destroy();
        }
        banks = [];
        for (let g of guides)
            g.destroy();
        guides = [];
        for (let d of debris)
            d.el.destroy();
        debris = [];
        piles = ledges.map(l => SnowSim.newPile(l.x, l.y !== undefined ? l.y : groundY, l.w, l.walled ? 18 : 12, l.walled));
        smoothArrs = piles.map(p => new Array(p.bins.length).fill(0));

        // the snowbank: one Shape per ledge, PathCurve points every curveStep
        banks = ledges.map(l => {
            const n = Math.floor(l.w / curveStep) + 1;
            const shape = bankComp.createObject(snow);
            const sp = shape.data[0];
            const move = sp.pathElements[0];
            move.x = l.x;
            move.y = groundY + 4;
            const curves = [];
            for (let b = 0; b < n; b++)
                curves.push(curveComp.createObject(sp));
            const corner = cornerComp.createObject(sp);
            corner.x = l.x + l.w;
            corner.y = groundY + 4;
            // dynamic path children are not auto-attached in this build:
            // assign the element list explicitly or the path stays empty
            sp.pathElements = [move].concat(curves, [corner]);
            return {
                shape,
                sp,
                move,
                curves,
                n,
                x: l.x,
                w: l.w,
                walled: !!l.walled
            };
        });

        const totalW = ledges.reduce((a, l) => a + l.w, 0);
        const n = Math.round(totalW / density);
        for (let i = 0; i < n; i++) {
            const f = SnowSim.newFlake(cfg());
            f.el = flakeComp.createObject(snow);
            f.el.width = f.el.height = f.radius * 2;
            f.el.z = 4 + f.depth * 4;
            SnowSim.enterFromTop(f, width);
            flakes.push(f);
        }
        last = Date.now();
        console.warn("[snow] build done");
    }

    // re-lay the snow for a new ledge geometry WITHOUT touching the snow
    // state: piles resize in place (bins preserved — accumulation survives),
    // shapes are recreated (cheap visual items, the next sync refills them)
    function relayout() {
        if (piles.length !== ledges.length || smoothArrs.length !== ledges.length)
            return;
        for (let li = 0; li < piles.length; li++) {
            const l = ledges[li], p = piles[li];
            const dx = l.x - p.x, dy = (l.y !== undefined ? l.y : groundY) - p.y;
            // the ledge moved out from under the snow: avalanche — the pile
            // flies as clumps, landed flakes fall too (Rust place_pile)
            if (Math.abs(dx) > 1.5 || Math.abs(dy) > 1.5)
                avalanchePile(li, dx, dy);
            else {
                SnowSim.pileResize(p, l.w);
                p.x = l.x;
                if (l.y !== undefined)
                    p.y = l.y;
                smoothArrs[li] = new Array(p.bins.length).fill(0);
            }
        }
        for (let arr of banks) {
            arr.shape.destroy();
            for (let c of arr.curves)
                c.destroy();
        }
        banks = ledges.map(l => {
            const n = Math.floor(l.w / curveStep) + 1;
            const shape = bankComp.createObject(snow);
            const sp = shape.data[0];
            const move = sp.pathElements[0];
            move.x = l.x;
            move.y = groundY + 4;
            const curves = [];
            for (let b = 0; b < n; b++)
                curves.push(curveComp.createObject(sp));
            const corner = cornerComp.createObject(sp);
            corner.x = l.x + l.w;
            corner.y = groundY + 4;
            // dynamic path children are not auto-attached in this build:
            // assign the element list explicitly or the path stays empty
            sp.pathElements = [move].concat(curves, [corner]);
            return {
                shape,
                sp,
                move,
                curves,
                n,
                x: l.x,
                w: l.w,
                walled: !!l.walled
            };
        });
        for (let g of guides)
            g.destroy();
        guides = ledges.map(l => guideComp.createObject(snow, {
            x: l.x,
            y: groundY + 2,
            width: l.w,
            visible: dbg
        }));
    }

    // full stop: destroy every drawn item and wipe all simulation state
    function shutdown() {
        console.warn("[snow] shutdown: flakes", flakes.length, "piles", piles.length, "banks", banks.length);
        for (let i = 0; i < flakes.length; i++)
            flakes[i].el.destroy();
        flakes = [];
        for (let arr of banks) {
            arr.shape.destroy();
            for (let c of arr.curves)
                c.destroy();
        }
        banks = [];
        for (let g of guides)
            g.destroy();
        guides = [];
        for (let d of debris)
            d.el.destroy();
        debris = [];
        piles = [];
        smoothArrs = [];
        onTime = 0;
    }

    function cfg() {
        return {
            depth: cfgDepth,
            sizeMin: cfgSizeMin,
            sizeMax: cfgSizeMax,
            speedMin: cfgSpeedMin,
            speedMax: cfgSpeedMax,
            drift: cfgDrift,
            wind: cfgWind,
            gusts: cfgGusts,
            turbulence: cfgTurbulence
        };
    }

    function tick() {
        beats++;
        const now = Date.now();
        let dt = Math.min(0.05, (now - last) / 1000);
        if (dbg)
            dt *= 3; // fast-forward: piles build in seconds
        last = now;
        t += dt;
        // seconds the snow has been continuously on — ramps every pile in
        onTime = snow.visible ? onTime + dt : 0;

        const c = cfg();
        // every pile ramps in over ~2.5 minutes of continuous snow: enabling
        // the snow starts with bare flakes — pills, floor, all build after
        const ramp = Math.min(1, onTime / 150);
        const rampGrowth = cfgGrowth * ramp;

        // piles: grow, melt, slump; keep the 3-tap smoothed surface ready
        for (let li = 0; li < piles.length; li++) {
            const p = piles[li], sm = smoothArrs[li], b = p.bins;
            SnowSim.pileUpdate(p, dt, t, rampGrowth, cfgMelt);
            for (let i = 0; i < sm.length; i++) {
                const bef = i > 0 ? b[i - 1] : (p.walled ? b[0] : 0);
                const aft = i + 1 < b.length ? b[i + 1] : (p.walled ? b[b.length - 1] : 0);
                sm[i] = 0.25 * bef + 0.5 * b[i] + 0.25 * aft;
            }
        }

        // cursor in this item's coordinates (global minus window origin)
        let cursor = null;
        let cursorSpeed = 0;
        if (SnowCtl.cursorValid && SnowCtl.cx > winX - 90 && SnowCtl.cx < winX + width + 90 && SnowCtl.cy > winY - 90 && SnowCtl.cy < winY + height + 90) {
            cursor = {
                x: SnowCtl.cx - winX,
                y: SnowCtl.cy - winY,
                vx: SnowCtl.cvx,
                vy: SnowCtl.cvy,
                radius: 80
            };
            cursorSpeed = Math.sqrt(cursor.vx * cursor.vx + cursor.vy * cursor.vy);
        }

        // a moving cursor shovels the banks it crosses: snow is dug from under
        // it and pushed to the sides, clumps fly
        if (cursor && cursorSpeed > 30) {
            const strength = Math.min(1, cursorSpeed / 250 + 0.15) * dt * 6;
            for (let li = 0; li < piles.length; li++) {
                const p = piles[li];
                if (cursor.x < p.x - 40 || cursor.x > p.x + p.width + 40)
                    continue;
                const surface = p.y - SnowSim.pileHeightAt(p, cursor.x);
                if (Math.abs(cursor.y - surface) < 30 && SnowSim.pileSum(p) > 4) {
                    const removed = SnowSim.pileScoop(p, cursor.x, 34, strength);
                    if (removed > 0.3)
                        spawnDebris(cursor.x, surface, cursor.vx >= 0 ? 1 : -1);
                }
            }
        }

        // flakes
        for (let i = 0; i < flakes.length; i++) {
            const f = flakes[i];
            if (f.landed) {
                f.age += dt;
                const pile = piles[f.pileIdx];
                if (f.age > SnowSim.SETTLE_TIME || !pile) {
                    SnowSim.enterFromTop(f, width);
                } else {
                    f.x = pile.x + f.offset;
                    f.y = pile.y - SnowSim.pileHeightAt(pile, f.x) - f.radius * 0.35;
                }
            } else {
                const footBefore = f.y + f.radius * 0.5;
                SnowSim.advance(f, dt, t, c, 0, 0, cursor);
                const foot = f.y + f.radius * 0.5;
                const land = SnowSim.tryLand(piles, f, footBefore, foot);
                if (land !== null) {
                    f.landed = true;
                    f.pileIdx = land[0];
                    f.offset = land[1];
                    f.age = 0;
                } else if (f.y > height + 40 || f.x < -SnowSim.MARGIN - 10 || f.x > width + SnowSim.MARGIN + 10) {
                    SnowSim.enterFromTop(f, width);
                }
            }
            const o = SnowSim.opacityOf(f, t);
            f.el.x = f.x - f.radius;
            f.el.y = f.y - f.radius;
            f.el.opacity = Math.max(0, Math.min(1, o));
        }

        // debris: fly, fall, fade
        for (let i = debris.length - 1; i >= 0; i--) {
            const d = debris[i];
            d.life -= dt;
            d.vy += 500 * dt;
            d.x += d.vx * dt;
            d.y += d.vy * dt;
            d.el.x = d.x - d.el.width / 2;
            d.el.y = d.y - d.el.height / 2;
            d.el.opacity = Math.max(0, Math.min(1, d.life / 0.5));
            if (d.life <= 0 || d.y > height + 4) {
                d.el.destroy();
                debris.splice(i, 1);
            }
        }

        // the snowbank shapes: retessellate at ~12 Hz (the retessellation is
        // not free) — curve points ride the smoothed surface, opacity = ramp
        tickN++;
        if (tickN % 2 === 0) {
            for (let li = 0; li < banks.length; li++) {
                const bnk = banks[li], p = piles[li], sm = smoothArrs[li];
                if (!p || !sm)
                    continue;
                bnk.shape.opacity = 1;
                for (let b = 0; b < bnk.curves.length; b++) {
                    const x = bnk.x + b * curveStep;
                    const bin = Math.max(0, Math.min(sm.length - 1, Math.floor((x - p.x) / SnowSim.BIN)));
                    // envelope: the line rides the TOPMOST points of the
                    // smoothed surface (a rolling max), dips fill up to it —
                    // one solid sheet, no per-ball bumps
                    let env = 0;
                    for (let d = -3; d <= 3; d++) {
                        const i = Math.max(0, Math.min(sm.length - 1, bin + d));
                        env = Math.max(env, sm[i]);
                    }
                    bnk.curves[b].x = x;
                    bnk.curves[b].y = groundY - env - 1;
                }
            }
    }

        // TEMP probe: the Shape's live state
        if (beats % 90 === 0 && banks.length) {
            const bnk = banks[0];
            const mid = bnk.curves[Math.floor(bnk.curves.length / 2)];
            console.warn("[snow-probe] curves", bnk.curves.length,
                "pathEls", bnk.sp.pathElements.length,
                "spParent", bnk.sp.parent === bnk.shape ? "shape" : "other",
                "shapeOp", bnk.shape.opacity.toFixed(2), "shapeVis", bnk.shape.visible,
                "mid", mid ? mid.x.toFixed(0) + "," + mid.y.toFixed(1) : "?");
        }
    }

    // Rust avalanche: the pile turns into falling clumps thrown in the
    // direction the ledge moved; landed flakes let go and fall too
    function avalanchePile(li, dx, dy) {
        const p = piles[li];
        if (!p)
            return;
        const throwX = Math.max(-160, Math.min(160, dx * 3));
        const throwY = Math.max(-120, Math.min(60, dy * 2));
        let carried = 0;
        for (let i = 0; i < p.bins.length; i++) {
            carried += p.bins[i] * SnowSim.BIN;
            const top = p.y - p.bins[i];
            p.bins[i] = 0;
            while (carried >= SnowSim.CLUMP_AREA && debris.length < 700) {
                carried -= SnowSim.CLUMP_AREA;
                const el = debrisComp.createObject(snow);
                const w = 1.6 + Math.random() * 1.6;
                el.width = el.height = w;
                debris.push({
                    el,
                    x: p.x + (i + Math.random()) * SnowSim.BIN,
                    y: top + Math.random() * (p.y - top),
                    vx: throwX + (Math.random() * 70 - 35),
                    vy: throwY + (Math.random() * 70 - 40),
                    life: 2 + Math.random() * 1.2
                });
            }
        }
        // landed flakes on this pile let go
        for (let i = 0; i < flakes.length; i++)
            if (flakes[i].landed && flakes[i].pileIdx === li)
                SnowSim.enterFromTop(flakes[i], width);
        p.bins.fill(0);
    }

    // clumps knocked loose by a cursor sweep: fly outward, fall, fade
    function spawnDebris(x, y, away) {
        const n = 2 + Math.round(Math.random() * 2);
        for (let i = 0; i < n; i++) {
            const el = debrisComp.createObject(snow);
            const w = 1.6 + Math.random() * 1.6;
            el.width = el.height = w;
            debris.push({
                el,
                x,
                y,
                vx: away * (50 + Math.random() * 130),
                vy: -(30 + Math.random() * 90),
                life: 0.7 + Math.random() * 0.6
            });
        }
    }
}
