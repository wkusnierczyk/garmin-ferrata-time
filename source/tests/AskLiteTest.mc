import Toybox.Lang;
import Toybox.Test;

// Voice mode in Lite (#232; #255's picks, #295; the playbook's reference/editions.md): holding Up opens
// the same Ask list as Premium's, Speak and the questions, every row tagged Premium and inert: Start
// on one does nothing. None of voice mode's code is in Lite (its files are under premium/source), nor
// pages 20 and 21 with their GRADES menu and its Ask row (#295). Functions of the file's own, as EditionTest's.
(:test, :lite)
function liteAskListIsTaggedAndInert(logger as Logger) as Boolean {
    var f = FlowTest.flow();
    f.feed.start(:head);
    Test.assertMessage(f.openAsk(), "during the climb");
    var m = f.menu as FlowMenu;
    Test.assertEqualMessage(m.id, :ask, "the Ask list");
    Test.assertEqualMessage(FlowTest.ids(m), "Speak, Next, Exit, Time left, Grade, Where, Last ride, Battery, About", "Premium's rows, then About");
    Test.assertMessage(!m.items[m.items.size() - 1].premium, "About not tagged");
    for (var i = 0; i < m.items.size() - 1; i++) {
        Test.assertMessage(m.items[i].premium, m.items[i].label + " tagged Premium");
        m.sel = i;
        f.press(:start);
        Test.assertMessage(f.menu == m && m.sel == i, m.items[i].label + " inert");
        Test.assertMessage(!f.voiceUp(), "no voice screen");
    }
    Test.assertMessage(!f.feed.paused(), "the climb goes on");
    f.press(:back);
    Test.assertMessage(f.menu == null, "Back closes it");
    f.feed.discard();
    return true;
}
