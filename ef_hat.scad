$fn = 300;

side   = 950;   // square part
curve  = 100;   // bulge depth
t      = 60;   // wall thickness
h      = 500;   // wall height
lip    = 100;   // inward hook length

windows = true;
win_w   = 100;
win_h   = 100;
win_z   = 50;   // from bottom
win_d   = 50;   // depth into wall
win_gap = 100;

c  = max(curve, 0.001);
R  = (pow(side/2, 2) + pow(c, 2)) / (2*c);
cx = side + c - R;
a  = asin((side/2) / R);

module outer() {
    translate([0, -side/2]) square([side, side]);
    intersection() {
        translate([cx, 0]) circle(R);
        translate([side, -side/2]) square([c + 1, side]);
    }
}

module wall2d() {
    difference() {
        outer();
        offset(delta = -t) outer();
        translate([-1, -side/2 + t + lip]) square([t + 2, side - 2*(t + lip)]);
    }
}

module cutters() {
    p  = win_w + win_gap;
    Ls = side - t;
    ns = floor((Ls + win_gap) / p);
    s0 = t + (Ls - (ns*p - win_gap)) / 2;
    for (i = [0:ns-1])
        translate([s0 + i*p, -side, win_z]) cube([win_w, 2*side, win_h]);

    La = 2 * a * PI/180 * R;
    na = floor((La + win_gap) / p);
    intersection() {
        translate([side, -side, -1]) cube([2*c + 2*win_d, 2*side, h + 2]);
        for (i = [0:na-1])
            translate([cx, 0, win_z])
                rotate((i - (na-1)/2) * p / R * 180/PI)
                    translate([0, -win_w/2, 0]) cube([R + 2*win_d, win_w, win_h]);
    }
}

difference() {
    linear_extrude(h) wall2d();
    if (windows)
        intersection() {
            linear_extrude(h) difference() { outer(); offset(delta = -win_d) outer(); }
            cutters();
        }
}