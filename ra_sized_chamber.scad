/* [Shape] */
length = 12.5; 
small_end = 6; // width across the small end
large_end = 12; // width across the large end,
mid_width = 8;
mid_position = 20; // %, 0 at small end

/* [Bottom curve] */
curve_start = 60;
curve1_angle = 35; 
curve2_start = 60; 
curve2_angle = 35;

/* [Chamber] */
height = 8; 
wall = 1.5; // thickness
floor_thickness = 0;

/* [Tilt] */
tilt_angle = 25; // deg, + outward, - inward
tilt_start = 0; // height where tilt begins
tilt_end = height; // height where tilt stops

/* [Brim] */
// im using this for cement
outer_brim = 0; // 0 to disable
inner_brim = 0.75; // 0 to disable, prev. 1.5
brim_thickness = 1;
brim_rim = 0.5; // brim edge
hole_size = 0; // circle diameter; prev 0.75
bar_width = 1.2; // gap between circles
hatch_angle = 45; // old hatch pattern only

/* [Wall mounts] */
mount_positions = [50]; // %, one tab on each side per pos
end_mount = true; // tab on the large end
mount_width = 5; // along the wall
mount_length = 5; // how far the tab sticks out past the wall
mount_thickness = 2;
screw_hole = 2.2; // 2.2 clears M2, about 1.7 to tap M2

$fn = 128;

L = length;
N = $fn;
ts = min(max(tilt_start, 0), height);
te = min(max(tilt_end, ts), height);

x1 = L * min(max(mid_position, 1), 99) / 100;
s0 = (mid_width - small_end) / x1;
s1 = (large_end - mid_width) / (L - x1);
function end_slope(h0, h1, a, b) =
    let(d = ((2 * h0 + h1) * a - h0 * b) / (h0 + h1))
    d * a <= 0 ? 0 : (a * b <= 0 && abs(d) > 3 * abs(a)) ? 3 * a : d;
d0 = end_slope(x1, L - x1, s0, s1);
d1 = s0 * s1 <= 0 ? 0 : 3 * L / ((2 * (L - x1) + x1) / s0 + ((L - x1) + 2 * x1) / s1);
d2 = end_slope(L - x1, x1, s1, s0);
function hermite(t, h, ya, yb, da, db) =
    (2 * pow(t, 3) - 3 * t * t + 1) * ya + (pow(t, 3) - 2 * t * t + t) * h * da + (-2 * pow(t, 3) + 3 * t * t) * yb + (pow(t, 3) - t * t) * h * db;
function hw(x) =
    let(xc = min(max(x, 0), L))
    (xc <= x1 ? hermite(xc / x1, x1, small_end, mid_width, d0, d1) : hermite((xc - x1) / (L - x1), L - x1, mid_width, large_end, d1, d2)) / 2;

// height of the bottom along the length, x from the small end
c1 = L * min(max(curve_start, 0), 100) / 100;
c2 = min(L * min(max(curve2_start, 0), 100) / 100, c1);
a1 = min(max(curve1_angle, -89), 89);
a2 = min(max(curve2_angle, -89), 89);
function rise(u, t0, t1, len) =
    let(a = t0 + (t1 - t0) * u / len)
    abs(t1 - t0) < 1e-6 ? tan(t0) * u : len * 180 / (PI * (t1 - t0)) * (ln(cos(t0)) - ln(cos(a)));
// curves down toward the large end, positions in % from the large end
function drop(x) =
    let(u = c1 - (L - min(max(x, 0), L)), l1 = c1 - c2)
    u <= 0 ? 0
    : u <= l1 ? rise(u, 0, a1, l1)
    : (l1 > 0 ? rise(l1, 0, a1, l1) : 0) + rise(u - l1, a1, a2, c2);
z_low = max([for (i = [0:N]) drop(L * i / N)]);
function zb(x) = z_low - drop(x);

if (max(zb(0), zb(L)) >= height) echo("WARNING: bottom curve reaches above height");

// outline grown by d (negative shrinks), counterclockwise, same point count for any d
base = concat(
    [for (i = [0:N]) [L * i / N - L / 2, -hw(L * i / N)]],
    [for (i = [N:-1:0]) [L * i / N - L / 2, hw(L * i / N)]]
);
function nrm(e) = [e[1], -e[0]] / norm(e);
// ds is the offset of the small end edge, which does not tilt
function vtx(i, d, ds) =
    let(
        k = len(base), a = base[(i + k - 1) % k], b = base[i], c = base[(i + 1) % k],
        n1 = nrm(b - a), n2 = nrm(c - b), c12 = n1 * n2,
        d1 = i == 0 ? ds : d, d2 = i == k - 1 ? ds : d
    )
    d1 == d2 ? b + (n1 + n2) * d1 / (1 + c12) : b + (d1 * (n1 - c12 * n2) + d2 * (n2 - c12 * n1)) / (1 - c12 * c12);
// side points leaning past the small end are clipped back to its corners
function loop(d, ds = undef) =
    let(e = ds == undef ? d : ds, k = len(base), c0 = vtx(0, d, e), ck = vtx(k - 1, d, e))
    [for (i = [0:k - 1]) let(p = vtx(i, d, e)) p[0] < -L / 2 - e - 1e-9 ? (p[1] < 0 ? c0 : ck) : p];

function lean(z) = tan(tilt_angle) * (min(max(z, ts), te) - ts);

module walls() {
    levels = concat([0], ts > 0 && ts < height ? [ts] : [], te > ts && te < height ? [te] : [], [height]);
    nl = len(levels);
    pn = len(loop(0));
    pts = concat(
        [for (k = [0:nl - 1]) for (p = loop(lean(levels[k]), 0)) [p[0], p[1], levels[k]]],
        [for (k = [0:nl - 1]) for (p = loop(lean(levels[k]) - wall, -wall)) [p[0], p[1], levels[k]]]
    );
    function o(k, i) = k * pn + i % pn;
    function inn(k, i) = (nl + k) * pn + i % pn;
    faces = concat(
        [for (k = [0:nl - 2], i = [0:pn - 1], f = [[o(k, i), o(k + 1, i), o(k + 1, i + 1)], [o(k, i), o(k + 1, i + 1), o(k, i + 1)]]) f],
        [for (k = [0:nl - 2], i = [0:pn - 1], f = [[inn(k, i), inn(k, i + 1), inn(k + 1, i + 1)], [inn(k, i), inn(k + 1, i + 1), inn(k + 1, i)]]) f],
        [for (i = [0:pn - 1], f = [[o(nl - 1, i), inn(nl - 1, i), inn(nl - 1, i + 1)], [o(nl - 1, i), inn(nl - 1, i + 1), o(nl - 1, i + 1)]]) f],
        [for (i = [0:pn - 1], f = [[o(0, i), o(0, i + 1), inn(0, i + 1)], [o(0, i), inn(0, i + 1), inn(0, i)]]) f]
    );
    polyhedron(pts, faces);
}

// everything below the curved bottom
module under() {
    m = height * abs(tan(tilt_angle)) + outer_brim + 10;
    rotate([90, 0, 0])
        linear_extrude(4 * L + 100, center = true)
            polygon(concat([[-L / 2 - m, -1], [-L / 2 - m, zb(0) - 0.01]], [for (i = [0:N]) [L * i / N - L / 2, zb(L * i / N) - 0.01]], [[L / 2 + m, zb(L) - 0.01], [L / 2 + m, -1]]));
}

module band(d, t, z0 = 0) {
    function zat(x, dz) = zb(x + L / 2) + z0 + dz;
    function lz(x, z) =
        let(lo = zat(x, -z0), hi = zat(x, t + z0), zc = min(max(z, lo), hi))
        lean(zc) + (z - zc) * (z < lo ? lean(lo + 0.01) - lean(lo) : z > hi ? lean(hi) - lean(hi - 0.01) : 0) / 0.01;
    function ends(z) = [-L / 2 - d, L / 2 + d + lz(L / 2, zb(L) + z)];
    // offset square to the side wall, not straight across
    function w(x, dz) = let(xc = min(max(x + L / 2, 0.01), L - 0.01), sl = (hw(xc + 0.01) - hw(xc - 0.01)) / 0.02) hw(x + L / 2) + (d + lz(x, zat(x, dz))) * sqrt(1 + sl * sl);
    // trim to where the band has width
    function span(e, dz) =
        let(ok = [for (i = [0:N]) let(x = e[0] + (e[1] - e[0]) * i / N) if (w(x, dz) > 0.05) x])
        len(ok) < 2 ? undef : [ok[0], ok[len(ok) - 1]];
    eb = span(ends(z0), 0);
    et = span(ends(z0 + t), t);
    function sec(e, i, dz) =
        let(x = e[0] + (e[1] - e[0]) * i / N, z = zat(x, dz), y = max(0.01, w(x, dz)))
        [[x, -y, z], [x, y, z]];
    function v(i, j) = 4 * i + j % 4;
    if (eb != undef && et != undef) {
        pts = [for (i = [0:N]) let(lo = sec(eb, i, 0), hi = sec(et, i, t)) each [lo[0], lo[1], hi[1], hi[0]]];
        faces = concat(
            [for (i = [0:N - 1], j = [0:3], f = [[v(i, j), v(i + 1, j), v(i + 1, j + 1)], [v(i, j), v(i + 1, j + 1), v(i, j + 1)]]) f],
            [[v(0, 0), v(0, 1), v(0, 2), v(0, 3)], [v(N, 3), v(N, 2), v(N, 1), v(N, 0)]]
        );
        polyhedron(pts, faces);
    }
}

module hatch(size) {
    p = hole_size + bar_width;
    k = ceil(size / p);
    rotate(hatch_angle)
        for (i = [-k:k], j = [-k:k])
            translate([i * p, j * p]) square(hole_size, center = true);
}

module hatch_3d() {
    translate([0, 0, -5]) linear_extrude(height + 10) hatch(L + 2 * outer_brim + 20);
}

// line through the middle of a brim, d from the outline, following the tilt
function seg_dist(p, a, b) =
    let(ab = b - a, t = min(max((p - a) * ab / (ab * ab), 0), 1))
    norm(p - (a + ab * t));
function path(d) =
    let(k = len(base))
    [for (i = [0:k - 1]) let(b = base[i], dd = d + lean(zb(b[0] + L / 2) + brim_thickness / 2), p = vtx(i, dd, d))
        if (p[0] >= -L / 2 - d - 1e-6 && min([for (j = [0:k - 1]) seg_dist(p, base[j], base[(j + 1) % k])]) > min(abs(dd), abs(d)) * 0.98) p];

// single line of evenly spaced circles along the path
module hole_line(d) {
    p = path(d);
    sp = hole_size + bar_width;
    tries = [for (f = [0:20]) let(s = sp * (1 + f / 200), h = trim(walk(concat(p, [p[0]]), s), s)) [abs(norm(h[len(h) - 1] - h[0]) - s), h]];
    m = min([for (t = tries) t[0]]);
    best = [for (t = tries) if (t[0] == m) t[1]][0];
    n = len(best);
    for (i = [0:n - 1])
        let(
            c = best[i],
            mv = nrm(best[(i + 1) % n] - best[(i + n - 1) % n]),
            zc = zb(c[0] + L / 2) + brim_thickness / 2,
            kb = len(base),
            on_end = seg_dist(c, base[kb - 1], base[0]) <= min([for (j = [0:kb - 2]) seg_dist(c, base[j], base[j + 1])]),
            k = on_end ? 0 : (lean(zc + 0.01) - lean(zc - 0.01)) / 0.02
        )
        translate([c[0], c[1], zc])
            multmatrix([[1, 0, k * mv[0], 0], [0, 1, k * mv[1], 0], [0, 0, 1, 0]])
                cylinder(d = hole_size, h = brim_thickness + 4, center = true, $fn = 24);
}

// walks the path placing points exactly s apart in a straight line
function walk(p, s, i = 1, acc = undef) =
    let(a = acc == undef ? [p[0]] : acc, last = a[len(a) - 1])
    i >= len(p) ? a
    : norm(p[i] - last) < s ? walk(p, s, i + 1, a)
    : walk(p, s, i, concat(a, [hit(norm(p[i - 1] - last) < s ? p[i - 1] : last, p[i], last, s)]));

function hit(a, b, c, r) =
    let(e = b - a, f = a - c, qa = e * e, qb = 2 * f * e, qc = f * f - r * r)
    a + e * (-qb + sqrt(qb * qb - 4 * qa * qc)) / (2 * qa);

function trim(h, s) = len(h) > 2 && norm(h[len(h) - 1] - h[0]) < 0.9 * s ? [for (i = [0:len(h) - 2]) h[i]] : h;

module outer_brim_3d() {
    difference() {
        band(outer_brim, brim_thickness);
        band(-wall / 2, brim_thickness + 2, -1);
        hole_line(outer_brim / 2);
        // old hatch pattern
        // intersection() {
        //     hatch_3d();
        //     difference() {
        //         band(outer_brim - brim_rim, brim_thickness + 2, -1);
        //         band(0, brim_thickness + 4, -2);
        //     }
        // }
    }
}

module inner_brim_3d() {
    difference() {
        band(-wall / 2, brim_thickness);
        band(-wall - inner_brim, brim_thickness + 2, -1);
        hole_line(-wall - inner_brim / 2);
        // old hatch pattern
        // intersection() {
        //     hatch_3d();
        //     difference() {
        //         band(-wall, brim_thickness + 2, -1);
        //         band(-wall - inner_brim + brim_rim, brim_thickness + 4, -2);
        //     }
        // }
    }
}

// tabs on the top rim for screwing on walls later
module mounts() {
    lt = lean(height);
    for (p = mount_positions, s = [0, 1]) {
        x = L * min(max(p, 0), 100) / 100;
        a = atan((hw(x + 0.01) - hw(x - 0.01)) / 0.02);
        mirror([0, s, 0])
            translate([x - L / 2, hw(x), height - mount_thickness])
                rotate(a)
                    difference() {
                        translate([-mount_width / 2, lt - wall, 0]) cube([mount_width, wall + mount_length, mount_thickness]);
                        translate([0, lt + mount_length / 2, -1]) cylinder(d = screw_hole, h = mount_thickness + 2, $fn = 32);
                    }
    }
    if (end_mount)
        translate([L / 2, 0, height - mount_thickness])
            difference() {
                translate([lt - wall, -mount_width / 2, 0]) cube([wall + mount_length, mount_width, mount_thickness]);
                translate([lt + mount_length / 2, 0, -1]) cylinder(d = screw_hole, h = mount_thickness + 2, $fn = 32);
            }
}

difference() {
    walls();
    under();
}
if (floor_thickness > 0) band(-wall / 2, floor_thickness);
if (outer_brim > 0) outer_brim_3d();
if (inner_brim > 0) inner_brim_3d();
mounts();