import Toybox.Lang;
import Toybox.Test;

// Voice mode in Lite (#232; #255's picks, #295; the playbook's reference/editions.md): the pause menu's
// Ask row (#320) is there, as Premium's, tagged Premium and inert: Start on it does nothing, and the
// Ask list never opens. None of voice mode's code is in Lite (its files are under premium/source, and
// the Ask list's FlowMenus.askMenu is Premium's). Functions of the file's own, as EditionTest's.
(:test, :lite)
function liteAskRowIsTaggedAndInert(logger as Logger) as Boolean {
    var f = FlowTest.flow();
    f.feed.start(:head);
    f.press(:start);
    var m = f.menu as FlowMenu;
    Test.assertMessage(FlowTest.rows(m, [:continue, :calibrate, :end, :askChoice, :discard] as Array<Symbol>),
        "Ask before Discard, as Premium's: " + FlowTest.ids(m));
    var ask = m.items[3];
    Test.assertMessage(ask.premium, "Ask tagged Premium");
    Test.assertEqualMessage(ask.colour, Flow.VOICE, "in the voice's orange, not dimmed");
    for (var i = 0; i < m.items.size(); i++) {
        Test.assertMessage(i == 3 || !m.items[i].premium, m.items[i].label + " not tagged");
    }
    m.sel = 3;
    f.press(:start);
    Test.assertMessage(f.menu == m && m.sel == 3, "inert");
    Test.assertMessage(f.feed.paused(), "the climb not resumed");
    Test.assertMessage(!f.voiceUp(), "no voice screen");
    Test.assertMessage(FlowDraw.draw(PagesTest.draw(), f), "drawn, tagged");
    f.press(:back);
    Test.assertMessage(f.menu == null, "Back closes the pause menu");
    f.feed.discard();
    return true;
}
