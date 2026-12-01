/* [Shape] */
length = 60; // tip to tip
width = 30; // max width
flat_length = 10; // length at max width (0 for fully curved)
tip_radius = 2; // roundedness

/* [Chamber] */
height = 25;
wall = 1.5; // thickness
floor_thickness = 0;

/* [Tilt] */
tilt_angle = 20; // deg, + outward, - inward
tilt_start = 0; // height where tilt begins
tilt_end = 15; // height where tilt stops

/* [Brim] */
// im using this for cement
outer_brim = 3.5; // 0 to disable
inner_brim = 0; // 0 to disable
brim_thickness = 2;
brim_rim = 1; // brim edge
hole_size = 3;
bar_width = 0.5;
hatch_angle = 45;

$fn = 128;

ts = min(max(tilt_start, 0), height);
te = min(max(tilt_end, ts), height);
fl = min(max(flat_length, 0), length);
n = ceil($fn / 4);
m = ceil($fn / 8);

function arc(cx, cy, r, a0, a1, k) = [for (i = [0:k]) [cx + r * cos(a0 + (a1 - a0) * i / k), cy + r * sin(a0 + (a1 - a0) * i / k)]];
function drop_last(p) = [for (i = [0:len(p) - 2]) p[i]];
function drop_first(p) = [for (i = [1:len(p) - 1]) p[i]];

// always returns 2n+m+1 points
function end_cap(d) =
    let(
        h = width / 2,
        c = (length - fl) / 2
    )
    c <= 0
        ? [for (i = [0:2 * n + m]) [d, (h + d) * (1 - 2 * i / (2 * n + m))]]
    : c < h
        ? let(
            rr = (c * c + h * h) / (2 * c),
            cx = c - rr,
            a0 = fl > 0 ? asin((h + d) / (rr + d)) : acos(-cx / (rr + d))
        )
        arc(cx, 0, rr + d, a0, -a0, 2 * n + m)
    : let(
        t = max(0, min(tip_radius, h - 0.01, c - 0.01)),
        r = ((c - t) * (c - t) + h * h - t * t) / (2 * (h - t)),
        x0 = c - t,
        phi = atan2(r - h, x0),
        q = t + d
    )
    q > 0
        ? concat(drop_last(arc(0, h - r, r + d, 90, phi, n)), drop_last(arc(x0, 0, q, phi, -phi, m)), arc(0, r - h, r + d, -phi, -90, n))
        : let(
            xt = sqrt(pow(r + d, 2) - pow(h - r, 2)),
            psi = atan2(r - h, xt),
            k1 = n + floor(m / 2),
            k2 = 2 * n + m - k1
        )
        concat(drop_last(arc(0, h - r, r + d, 90, psi, k1)), [[xt, 0]], drop_first(arc(0, r - h, r + d, -psi, -90, k2)));

function loop(d) =
    let(
        cap = end_cap(d),
        right = [for (p = cap) [p[0] + fl / 2, p[1]]],
        left = [for (i = [len(cap) - 1:-1:0]) [-cap[i][0] - fl / 2, cap[i][1]]],
        shared = fl == 0,
        full = concat(right, shared ? drop_first(drop_last(left)) : left)
    )
    [for (i = [len(full) - 1:-1:0]) full[i]];

function lean(z) = tan(tilt_angle) * (min(max(z, ts), te) - ts);

module outline() {
    polygon(loop(0));
}

module cavity() {
    polygon(loop(-wall));
}

module walls() {
    levels = concat([0], ts > 0 && ts < height ? [ts] : [], te > ts && te < height ? [te] : [], [height]);
    nl = len(levels);
    pn = len(loop(0));
    pts = concat(
        [for (k = [0:nl - 1]) for (p = loop(lean(levels[k]))) [p[0], p[1], levels[k]]],
        [for (k = [0:nl - 1]) for (p = loop(lean(levels[k]) - wall)) [p[0], p[1], levels[k]]]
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

module hatch(size) {
    p = hole_size + bar_width;
    k = ceil(size / p);
    rotate(hatch_angle)
        for (i = [-k:k], j = [-k:k])
            translate([i * p, j * p]) square(hole_size, center = true);
}

module outer_brim_2d() {
    difference() {
        offset(r = outer_brim) outline();
        offset(delta = -wall / 2) outline();
        intersection() {
            hatch(length + 2 * outer_brim);
            difference() {
                offset(r = outer_brim - brim_rim) outline();
                outline();
            }
        }
    }
}

module inner_brim_2d() {
    difference() {
        offset(delta = wall / 2) cavity();
        offset(delta = -inner_brim) cavity();
        intersection() {
            hatch(length);
            difference() {
                cavity();
                offset(delta = -(inner_brim - brim_rim)) cavity();
            }
        }
    }
}

walls();
if (floor_thickness > 0)
    linear_extrude(floor_thickness)
        polygon(loop(min(lean(0), lean(floor_thickness)) - wall / 2));
if (outer_brim > 0) linear_extrude(brim_thickness) outer_brim_2d();
if (inner_brim > 0) linear_extrude(brim_thickness) inner_brim_2d();