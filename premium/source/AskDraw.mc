using Toybox.Graphics;

import Toybox.Lang;

// Voice mode's screens (#232; the mock-up mocks/voice-mode, 232.2 A and 232.8 A), over the pages, in
// shares of the screen's width: LISTENING with the microphone and a ring counting the listening down,
// the microphone the phone listens with under it; HEARD and the words the phone caught; the answer,
// its title green over its sentence, a ring counting its time down and the phone's speaker when the
// phone says it too; an error, its title red over two lines. Premium's (and Ferrata Demo's).
module AskDraw {

    // The mock-up's colours: the ring's track, the answer's ring, the answer's green, the error's red,
    // the microphone line's grey.
    const TRACK = 0x1f2426;
    const ANSWER_RING = 0x3a4245;
    const GREEN = 0x3fd77f;
    const RED = 0xff4b4b;
    const GREY = 0x7d8a8e;

    // The ring round the edge, its pen; the title's place and size; the text's middle, its sizes (more
    // than LINES lines take the smaller) and pitch, and the width it wraps in.
    const RING_R = 0.47;
    const RING_PEN = 0.022;
    const TITLE_Y = 0.24;
    const TITLE = 0.075;
    const TEXT_Y = 0.53;
    const TEXT = 0.074;
    const TEXT_SMALL = 0.066;
    const TEXT_SMALLEST = 0.058;
    const LINES = 4;
    const PITCH = 1.18;
    const WRAP = 0.8;

    function draw(d as Draw) as Void {
        var s = Ask.state;
        if (s == Ask.LISTENING) {
            ring(d, Ask.left(), Flow.VOICE);
            Symbols.mic(d, 0.5, 0.42, 0.14, Flow.VOICE);
            d.textCapCentre(0.5, 0.66, FlowDraw.font(d, true, FlowDraw.size(true, 0.085)), "LISTENING", Flow.WHITE);
            var m = Ask.mic;
            if (m != null) { d.textCapCentre(0.5, 0.78, FlowDraw.font(d, false, FlowDraw.size(false, 0.05)), m, GREY); }
            return;
        }
        if (s == Ask.HEARD) {
            Symbols.mic(d, 0.5, 0.12, 0.06, Flow.DIM);
            title(d, Flow.VOICE);
        } else if (s == Ask.ANSWER) {
            ring(d, Ask.left(), ANSWER_RING);
            if (Ask.spoken) { speaker(d, 0.5, 0.12, 0.05, GREEN); }
            title(d, GREEN);
        } else {
            title(d, RED);
        }
        text(d);
    }

    // The ring: the track all round, and the share left of it from twelve o'clock, clockwise.
    function ring(d as Draw, left as Float, c as Number) as Void {
        d.ring(0.5, 0.5, RING_R, TRACK, RING_PEN);
        d.arc(RING_R, 90, 90 - 360 * left, c, RING_PEN);
    }

    function title(d as Draw, c as Number) as Void {
        var k = FlowDraw.shrink(d, TITLE, Ask.title, FlowDraw.chord(TITLE_Y) * 0.85);
        d.textCapCentre(0.5, TITLE_Y, FlowDraw.font(d, true, k[0] as Number), k[1] as String, c);
    }

    // The error's two lines, or the words wrapped (once, kept in Ask.shown), centred on TEXT_Y.
    function text(d as Draw) as Void {
        var lines = Ask.lines, k = FlowDraw.size(false, TEXT);
        if (lines == null) {
            lines = Ask.shown;
            if (lines == null) {
                var sizes = [TEXT, TEXT_SMALL, TEXT_SMALLEST] as Array<Float>;
                for (var i = 0; i < sizes.size(); i++) {
                    k = FlowDraw.size(false, sizes[i]);
                    lines = wrap(d, Ask.text, FlowDraw.font(d, false, k), WRAP);
                    if (lines.size() <= LINES + i) { break; }
                }
                Ask.shown = lines;
                Ask.shownFont = k;
            }
            k = Ask.shownFont;
        }
        var f = FlowDraw.font(d, false, k), n = (lines as Array<String>).size(), lh = FontSizes.SEMI[k] * PITCH;
        for (var i = 0; i < n; i++) {
            d.textCapCentre(0.5, TEXT_Y + (i - (n - 1) / 2.0) * lh, f, (lines as Array<String>)[i], Flow.WHITE);
        }
    }

    // Words in lines no wider than max (a share of the width), a word too long for one on its own.
    function wrap(d as Draw, s as String, f as Graphics.FontType, max as Float) as Array<String> {
        var out = [] as Array<String>, line = "", rest = s;
        while (rest.length() > 0) {
            var sp = rest.find(" "), word = sp != null ? rest.substring(0, sp) as String : rest;
            rest = sp != null ? rest.substring(sp + 1, rest.length()) as String : "";
            if (word.length() == 0) { continue; }
            var tried = line.length() > 0 ? line + " " + word : word;
            if (line.length() > 0 && d.width(f, tried) > max) {
                out.add(line);
                line = word;
            } else {
                line = tried;
            }
        }
        if (line.length() > 0) { out.add(line); }
        return out;
    }

    // The phone's speaker (the mock-up's): its body, and a sound wave, in a box of size k on (cx, cy).
    function speaker(d as Draw, cx as Float, cy as Float, k as Float, c as Number) as Void {
        var x0 = cx - k * 0.7, y0 = cy - k * 0.25;
        d.poly([[x0, y0], [x0 + k * 0.35, y0], [x0 + k * 0.8, y0 - k * 0.4], [x0 + k * 0.8, y0 + k * 0.9],
            [x0 + k * 0.35, y0 + k * 0.5], [x0, y0 + k * 0.5]] as Array<Array<Float> >, c);
        d.ink(c);
        var pen = d.s(k * 0.12);
        d.dc.setPenWidth(pen < 1 ? 1 : pen);
        d.dc.drawArc(d.s(cx + k * 0.3), d.s(cy), d.s(k * 0.35), Graphics.ARC_COUNTER_CLOCKWISE, 270, 90);
    }
}
