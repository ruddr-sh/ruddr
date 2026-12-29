#!/usr/bin/env python3
"""What a person does in a day with Ruddr on their iPhone, away from their PC.

  day_look.py <part…> <folder>

A part is first, work, away, line, ended, held, iphone, newer or timed, in that
order, `all` for each. The phone is a simulator on a Mac, with no window, reached by SSH and
touched by the hand (day_hand/); the PC is a server, hc's core and a stand-in
agent of the walk's own (day_pc.py), on this machine; the road between them is
day_road.py's. day_look.sh starts them, and names what this reads:

  DAY_DEVICE   the simulator's id
  DAY_PC       the PC's folder, by pc.sh, with DAY_PORT its first port
  DAY_ROAD     the road's own port; DAY_AT the port the phone finds the PC at
  DAY_NOW      the build that's walked, on the Mac; DAY_BEFORE the older one
               that 7.2 to 7.5 update from

<folder> gets report.md, a line for each step by its number, which is the walk on
Android's where both take the step; a picture for each, and what each screen
says to VoiceOver, in shown.txt.
"""
import pathlib
import re
import socket
import sys
import time
import traceback
import os

from day_pc import Pc
from day_phone import APP, BOARD, CantRead, NotShown, Phone, until

PARTS_ASKED, OUT = sys.argv[1:-1], pathlib.Path(sys.argv[-1])
OUT.mkdir(parents=True, exist_ok=True)
AT = int(os.environ["DAY_AT"])
phone = Phone(os.environ["DAY_DEVICE"])
pc = Pc(os.environ["DAY_PC"], int(os.environ["DAY_PORT"]), OUT)
done = {}
last = ""


def write(name, words):
    with open(OUT / name, "a", encoding="utf-8") as to:
        to.write(f"{words}\n")


def picture(name):
    """The screen, and what it says to VoiceOver."""
    global last  # pylint: disable=global-statement
    last = f"{re.sub('[^A-Za-z0-9.-]+', '-', name)}.png"
    phone.picture(OUT / last)
    write("shown.txt", f"== {last}")
    for each in phone.shown():
        write("shown.txt", str(each))


def picture_only(name):
    """The screen, by simctl alone, while the hand can't answer."""
    global last  # pylint: disable=global-statement
    last = f"{name}.png"
    phone.picture(OUT / last)


def step(number, words, does, needs=None):
    """One line of the report: whether `does` held, or why it can't be said."""
    if needs and not done.get(needs):
        write("report.md", f"- not shown {number}: {words} (it stands on {needs}, which failed)")
        return
    global last  # pylint: disable=global-statement
    last = ""
    began, why = time.monotonic(), ""
    try:
        how = "held" if does() else "failed"
    except NotShown as lacks:
        how, why = "not shown", f"{lacks}"
    except CantRead as lacks:
        how, why = "can't read", f"{lacks}"
    except Exception as failed:  # pylint: disable=broad-except
        how, why = "failed", f"{type(failed).__name__}: {failed}"
        write("errors.log", f"{number} {words}\n{traceback.format_exc()}")
    took = time.monotonic() - began
    if how != "held":
        try:
            picture(f"{number}-{how}")
        except CantRead:
            pass
    more = ", ".join(filter(None, (f"{took:.0f} s", last, why)))
    print(f"{time.strftime('%H:%M:%S')} {how} {number}: {words} ({more})", flush=True)
    write("report.md", f"- {how} {number}: {words} ({more})")
    done[number] = how == "held"


def note(words):
    write("report.md", f"  - {words}")


def once(words):
    """Words no message had yet, so that a second walk counts its own alone."""
    return f"{words} {time.strftime('%H%M%S')}"


def road(words):
    with socket.create_connection(("127.0.0.1", int(os.environ["DAY_ROAD"])), 5) as to:
        to.sendall(words.encode() + b"\n")
        return to.recv(4096).decode().strip()


# What more than one part does.

def opens():
    """Ruddr from its start, on Home or on Pair with your PC."""
    phone.sim("terminate", APP)
    time.sleep(0.6)
    began = time.monotonic()
    phone.sim("launch", APP)
    # The hand reads no app that it didn't bring to the front itself.
    phone.asks("open", app=APP)
    if not until(30, lambda: phone.find("^Find$|^Type it instead$|^Close$", kind="button"), 0.2):
        raise NotShown("Ruddr didn't start")
    took = time.monotonic() - began
    news = phone.find("^Close$", kind="button")
    if news:
        phone.tap(news, rest=1)
    return took


def at_home():
    return phone.find("^Projects$", kind="button") and phone.find("^Chats$", kind="button")


def opens_chat(words):
    opens()
    phone.tap(words, rest=1)


def box():
    fields = [each for each in phone.nodes() if each.kind in ("field", "area") and each.box[1] > 300]
    if not fields:
        raise NotShown("the chat has no box")
    return fields[-1]


def sends(words):
    phone.touch(*box().at, rest=0.6)
    phone.types(words)
    phone.tap("^Send$", kind="button", rest=0)


def picks(taken=""):
    """Taps, in iOS's own picker, the first picture whose words hold `taken`: the simulator's own HEIC is of 2018."""
    phone.tap("^Attach an image$", kind="button", rest=1)
    found = until(15, lambda: [each for each in phone.shown() if each.kind == "image" and taken in each.words])
    # The picker is another app's, which now and then tells the hand of no picture, with all of them in sight: the
    # second in its first line then.
    phone.touch(*(found[0].at if found else (200, 378)))


def types_in(number, words):
    """Types in the screen's field of that number, over what it holds."""
    field = [each for each in phone.nodes() if each.kind in ("field", "area")][number]
    phone.touch(*field.at, rest=0.6)
    if field.value:
        phone.types("\b" * len(field.value))
    phone.types(words)


def pairs():
    if not phone.find("^Address$"):
        phone.tap("^Type it instead$", rest=1)
    code = pc.shows_a_code()["code"].replace("-", "")
    types_in(0, f"127.0.0.1:{AT}")
    if not phone.says("Its key is", 10):
        raise NotShown("the PC's key never showed")
    types_in(1, code)
    phone.tap("^Pair$", kind="button", rest=0)
    return until(20, at_home)


def allows_notices():
    """Allows what iOS asks once, over the app, as a phone it was just put in is paired."""
    asked = until(10, lambda: phone.find("^Allow$", kind="button", app=BOARD))
    if asked:
        phone.touch(*asked.at, rest=1)
    return asked


# 1. The first start.

def first():
    def starts():
        opens()
        picture("1.1-first")
        return phone.find("Pair with your PC") and phone.find("ruddr dot sh")

    def demo():
        phone.tap("^Try a demo$", rest=2.5)
        picture("1.2-demo")
        return at_home() and phone.find("demo with made-up data")

    def chats():
        # Each row is a button of the screen's whole width (A595).
        rows = [each.at for each in phone.shown()
                if each.kind == "button" and each.size[0] > 390 and each.size[1] < 80]
        for number, row in enumerate(rows):
            phone.touch(*row, rest=1.2)
            picture(f"1.3-{number}")
            if not phone.find("^Back$", kind="button"):
                return False
            phone.back()
        return rows

    def reads_home():
        """What Home says to VoiceOver after the way back."""
        picture("1.3-home-again")
        return at_home()

    def leaves():
        phone.touch(361, 807, rest=2)
        picture("1.4-left")
        return phone.find("^Scan the code$")

    def nobody():
        phone.tap("^Type it instead$", rest=1)
        types_in(0, "127.0.0.1:9")
        said = phone.says("Nothing answers at", 20)
        picture("1.5-nobody")
        return said

    def wrong():
        pc.shows_a_code()
        types_in(0, f"127.0.0.1:{AT}")
        phone.says("Its key is", 10)
        types_in(1, "ZZZZZZ")
        phone.tap("^Pair$", kind="button", rest=2.5)
        picture("1.6-wrong")
        return phone.find("That code (is wrong|doesn't pair)")

    def typed():
        shown = pairs()
        asked = allows_notices()
        picture("1.7-paired")
        return shown and asked

    step("1.1", "a phone that has never paired opens on Pair with your PC, which says where Ruddr is", starts)
    step("1.2", "the demo opens on its chats, and says it's a demo", demo)
    step("1.3", "each of the demo's chats opens, and a swipe from the edge comes home", chats, "1.2")
    step("8.1", "Home still speaks to VoiceOver after the way back", reads_home, "1.3")
    step("1.4", "Leave goes back to Pair with your PC", leaves, "1.2")
    step("1.5", "an address where no PC is says nothing answers there", nobody)
    step("1.6", "a wrong code pairs nothing, and says why", wrong)
    step("1.7", "the typed address and its code pair the phone", typed)
    step("1.8", "the first list has the PC's chats", lambda: phone.find("hello from the PC"), "1.7")


# 2. Work.

def work():
    def new_chat():
        opens()
        phone.tap("^New chat$", kind="button", rest=1.5)
        sends("hello from the phone")
        answered = pc.agent_read("hello from the phone", 60) and phone.says("This reached me, 20", 20)
        picture("2.1-answered")
        return answered

    def as_written():
        opens_chat("hello from the PC")
        sends("steps 5 of the tide")
        came = [phone.says(f"Step {n} of 5", 15) for n in range(1, 6)]
        picture("2.2-steps")
        return all(came) and phone.says("All 5 steps are said", 15)

    def photo():
        """A photo as an iPhone's camera keeps it: Apple's own, in the simulator."""
        before = road("told").split()
        picks("2018")
        phone.tap("^Done$", kind="button", rest=1)
        phone.says("^Remove image 1$", 20, kind="button")
        sends("what is on this picture")
        read = pc.agent_read("4032 by 3024", 60)
        time.sleep(5)
        after = road("told").split()
        note(f"One photo of 2.8 MB: {(int(after[0]) - int(before[0])) / 1e6:.1f} MB went up and "
             f"{(int(after[1]) - int(before[1])) / 1e6:.1f} MB came down.")
        picture("2.3-photo")
        return read and int(after[0]) - int(before[0]) < 6e6

    def asked(answer, then):
        def does():
            opens_chat("harbor")
            sends(f"ask me, {then}")
            phone.tap(f"^{answer}$", 40, kind="button")
            said = phone.says(f"{then} ?`?", 30)
            picture(f"2.4-{answer}")
            return said
        return does

    def decision():
        sends("run sh ~/day/decision.sh")
        phone.tap("^Open decision$", 40, kind="button", last=True, rest=1.2)
        phone.tap("^B\nBy name", kind="button", rest=1.2)
        phone.touch(*phone.find("Add a note to your answer").at)
        phone.types("The book is what they know")
        picture("2.6-noted")
        phone.tap("^Answer B$", kind="button")
        return until(20, lambda: any("The book is what they know" in line for line in pc.log()))

    def page(which, words):
        def does():
            opens_chat("harbor")
            sends(f"run sh ~/day/{which}.sh")
            phone.tap("^Open page$", 40, kind="button", last=True, rest=2.5)
            picture(f"2.7-{which}")
            return phone.find(words)
        return does

    def noted():
        """A long press on a passage, which notes it (docs.md)."""
        phone.touch(*phone.find("The list leads").at, held=0.9, rest=1.5)
        picture("2.8-held")
        return phone.find("On “|Write a note", kind="field") or phone.find("Add note")

    def review():
        opens_chat("harbor")
        sends("run sh ~/day/review.sh")
        phone.tap("^Code", 40, kind="button", rest=2)
        phone.tap("asks you to check", rest=2)
        phone.tap("tides.dart", rest=2)
        phone.drag((250, 700), (250, 200), speed=2000, rest=2)
        line = next(each for each in phone.shown() if re.match(r"\d+\n", each.label) and each.box[1] > 300)
        phone.touch(*line.at, held=0.8, rest=1.5)
        picture("2.9-held")
        return phone.find("On “tides.dart")

    pairs() if phone.find("^Type it instead$") else None
    step("2.1", "a new chat goes to an agent, and its answer comes", new_chat)
    step("2.2", "an answer comes as it's written", as_written)
    step("2.3", "an iPhone's photo reaches the agent whole, for what it weighs", photo)
    step("2.4", "an Allow? allowed goes on", asked("Allow", "Made"))
    step("2.5", "one denied is left", asked("Deny", "I left it"))
    step("2.6", "a decision answered with a note reaches the agent", decision)
    step("2.7", "a page opens and reads", page("page", "The piers, one by one"))
    step("2.7b", "a drawn page opens and reads", page("drawn", "The harbour"))
    step("2.8", "a long press on a page begins a note", noted, "2.7b")
    step("2.9", "a review of a long file opens, scrolls, and takes a hold on a line", review)


# 3. Away from it.

def away():
    def a_minute():
        opens_chat("harbor")
        phone.asks("home")
        time.sleep(3)
        pc.ask("say", chat=1, words="said while it was away")
        time.sleep(57)
        phone.asks("open", app=APP)
        there = phone.says("22 characters: said while it was away", 10)
        picture("3.1-back")
        return there

    def called(ended):
        """A push as the app's own extension leaves it: a simulator runs none."""
        def does():
            opens_chat("harbor")
            pc.ask("say", chat=1, words=f"ask me, Made by a push {ended}")
            if not phone.says("^Allow$", 30, kind="button"):
                raise NotShown("the agent asked nothing")
            # On its list as it's left, which has neither the Allow? nor a chat's box: the tap alone leads to them.
            if opens() and not at_home():
                raise NotShown("Ruddr isn't on its list")
            if ended:
                phone.sim("terminate", APP)
            else:
                phone.asks("home")
            time.sleep(1.2)
            kept, number = pc.asked_last()
            phone.push("New chat \u00b7 harbor \u00b7 Allow?", "touch notes.txt", kept, number)
            banner = until(5, lambda: phone.find("Allow\\?, touch notes", app=BOARD))
            # By simctl alone: an app that ended has no tree to read.
            picture_only(f"3.4-banner-{ended}")
            if not banner:
                raise NotShown("no notification showed")
            phone.touch(*banner.at, rest=4 if ended else 1)
            # The hand reads no app that it didn't bring to the front itself. Had the tap opened nothing, Ruddr would
            # stand on its list still.
            phone.asks("open", app=APP)
            allow = phone.says("^Allow$", 15, kind="button")
            if not allow:
                return False
            phone.tap(allow)
            box()
            made = phone.says(f"by a push {ended}", 20)
            picture(f"3.4-allowed-{ended}")
            return made
        return does

    step("3.1", "put away a minute, it shows what came meanwhile", a_minute)
    step("3.4", "a tap on a call opens its Allow?, which is answered there", called(0))
    step("3.4b", "so does one that finds the app ended", called(1))


# 4. A bad connection.

def line():
    def goes(words, way, stays, says_so):
        words = once(words)

        def does():
            opens_chat("harbor")
            road(way)
            try:
                time.sleep(0.5)
                sends(words)
                said = phone.says("Can't reach your server", stays) if says_so else time.sleep(stays) or True
                picture(f"4-{way.split()[0]}")
            finally:
                road("open")
            came = pc.agent_read(words, 25) and phone.says(f"characters: {words}", 10)
            return said and came and pc.times_read(words) == 1
        return does

    def slow():
        opens_chat("harbor")
        road("slow 0.6 12000")
        words = once("over a slow road")
        try:
            sends(words)
            return phone.says(f"characters: {words}", 40)
        finally:
            road("open")

    def restarted(how):
        def does():
            opens_chat("harbor")
            words = once("sent as it restarts" if how == ("stop",) else "after its update")
            pc.sh("server", *how)
            if how == ("stop",):
                sends(words)
                pc.sh("server", "start")
                return pc.agent_read(words, 30)
            time.sleep(3)
            sends(words)
            return phone.says(f"characters: {words}", 20)
        return does

    step("4.1", "a message sent to a PC that's off waits, and goes once by itself", goes("with the way shut", "shut", 6, True))
    step("4.2", "a slow network sends and answers", slow)
    step("4.4", "a message sent as the PC's server restarts goes by itself", restarted(("stop",)))
    step("4.5", "the server's update leaves the chat open and at work", restarted(("update", "next")))
    step("4.9", "one sent into a network that answers nothing goes too", goes("sent into nothing", "lost", 9, False))
    step("4.9b", "such a network is said within a minute", goes("said to nobody", "lost", 60, True))


# 5. Ended by the system.

def ended():
    def ends():
        phone.sim("terminate", APP)
        time.sleep(0.8)

    def begun():
        opens_chat("harbor")
        phone.touch(*box().at, rest=0.6)
        phone.types("words begun and left")
        picks()
        phone.tap("^Done$|^Add$", kind="button", rest=3)
        ends()
        opens_chat("harbor")
        picture("5.1-begun")
        kept = "words begun and left" in box().value and phone.find("^Remove image 1$")
        phone.touch(*box().at, rest=0.6)
        phone.types("\b" * 30)
        return kept

    def on_its_way():
        words = once("ended on its way")
        opens_chat("harbor")
        road("shut")
        try:
            time.sleep(0.5)
            sends(words)
            time.sleep(1.5)
            ends()
        finally:
            road("open")
        opens_chat("harbor")
        came = pc.agent_read(words, 20)
        picture("5.2-came")
        return came and pc.times_read(words) == 1

    def asked():
        opens_chat("harbor")
        sends("ask me, Made after the end")
        phone.says("^Allow$", 30, kind="button")
        ends()
        opens_chat("harbor")
        phone.tap("^Allow$", 20, kind="button")
        return phone.says("Made", 20)

    step("5.1", "words begun and a picture picked are there again", begun)
    step("5.2", "a message on its way goes at the next start, once", on_its_way)
    step("5.5", "an Allow? that showed is there again, and answered", asked)


# 6. The phone in the hand.

def held():
    def turned():
        opens_chat("harbor")
        phone.drag((200, 250), (200, 600), speed=1500, rest=1.5)
        at_top = lambda: next((each.label for each in phone.shown() if each.label and each.box[1] > 200), None)
        before = at_top()
        if not before:
            raise NotShown("the thread says nothing to stand by")
        phone.asks("turn", to=3)
        time.sleep(1.5)
        picture("6.1-side")
        on_its_side = phone.wide(OUT / last)
        phone.asks("turn", to=1)
        time.sleep(1.5)
        picture("6.1-upright")
        if not on_its_side or phone.wide(OUT / last):
            raise NotShown("the phone didn't turn on its side and back")
        return at_top() == before

    def largest():
        phone.sim("ui", "content_size", "accessibility-extra-extra-extra-large")
        try:
            opens()
            picture("6.3-home")
            tabs, finds = phone.find("^Projects$", kind="button"), phone.find("^Find$", kind="button")
            return tabs.box[2] <= finds.box[0]
        finally:
            phone.sim("ui", "content_size", "large")

    def dark():
        opens()
        phone.sim("ui", "appearance", "dark")
        try:
            time.sleep(2)
            picture("6.4-dark")
            return phone.brightest(OUT / last, (45, 15, 110, 45)) > 150
        finally:
            phone.sim("ui", "appearance", "light")
            time.sleep(1)

    def keyboard():
        opens_chat("harbor")
        phone.touch(*box().at, rest=1)
        for does in (lambda: phone.touch(385, 300, rest=1),
                     lambda: phone.drag((200, 300), (200, 720), speed=500, rest=1)):
            does()
            if not any(each.kind == "keyboard" for each in phone.nodes()):
                return True
        picture("6.5-keys")
        return False

    def back():
        """From each screen a chat opens, by the chat's doors, which stand over it alone; then from the chat."""
        in_chat = lambda: phone.find("^Pages$", kind="button")
        opens_chat("harbor")
        sends("run sh ~/day/review.sh")
        phone.says("^Code$", 40, kind="button")
        sends("run sh ~/day/drawn.sh")
        if not phone.says("^Open page$", 40, kind="button") or not until(10, in_chat):
            raise NotShown("the chat has no page to open")
        for which, words in (("code", "^Code$"), ("page", "^Open page$"), ("thread", "^Reply in thread$")):
            phone.tap(words, kind="button", last=True, rest=1.6)
            if in_chat():
                raise NotShown(f"{words!r} opened nothing over the chat")
            picture(f"6.6-{which}")
            phone.back()
            if not until(3, in_chat):
                return False
        phone.back()
        return until(3, at_home)

    step("6.1", "on its side and back, the thread stands where it was", turned)
    step("6.3", "at the largest text, Home's head holds its words", largest)
    step("6.4", "as the phone turns dark, the time can still be read", dark)
    step("6.5", "a touch off the box puts the keyboard away", keyboard)
    step("6.6", "a swipe from the edge goes back from Code, a page, a thread and the chat", back)


# 8. What an iPhone does.

def iphone():
    def follows():
        opens_chat("harbor")
        phone.tap("^More$", kind="button", rest=1)
        top = phone.find("^Rename", kind="button|text").box[1]
        phone.drag((200, top - 90), (200, top + 20), speed=300, rest=1)
        stays = phone.find("^Rename")
        phone.drag((200, top - 90), (200, top + 400), speed=2000, rest=1)
        return stays and not phone.find("^Rename")

    def menu():
        opens_chat("harbor")
        words = next(each for each in reversed(phone.shown()) if "This reached me" in each.label)
        phone.touch(words.box[0] + 40, words.box[3] - 18, held=0.9, rest=1)
        picture("8.2-menu")
        shown = [each for each in phone.shown() if each.kind == "button" and each.label in ("Copy", "Select All", "Search")]
        if not shown:
            raise NotShown("no menu over the words")
        return max(each.box[2] for each in shown) <= 402

    def pastes():
        """Paste is Ruddr's own in every field, so iOS asks first, each time (A593). Its question stands over an app
        that waits for the answer, and the hand waits with it: only the app's end lets both go, so what an Allow Paste
        brings isn't shown."""
        phone.sim("pbcopy", given=b"words from another app", within=15)
        opens_chat("harbor")
        phone.touch(*box().at, rest=1)
        phone.touch(*box().at, held=0.9, rest=1)
        paste = phone.find("^Paste$")
        if not paste:
            raise NotShown("no Paste over the box")
        try:
            phone.asks("tap", within=8, x=paste.at[0], y=paste.at[1])
        except CantRead:
            picture_only("8.4-asks")
            asked = phone.blue(OUT / last, (90, 453, 310, 457))
            phone.sim("terminate", APP)
            time.sleep(3)
            if not asked:
                raise
            note("8.4: iOS asked first; what its Allow Paste brings isn't shown.")
            return True
        picture("8.4-pasted")
        return "words from another app" in box().value

    def to_the_top():
        opens_chat("tide")
        phone.touch(200, 20, rest=2)
        return phone.find("^To the latest$")

    step("8.2", "a sheet follows the finger, and closes when pulled down", follows)
    step("8.3", "the menu over words stands within the screen", menu)
    step("8.4", "Paste over the box brings another app's words, or iOS asks first", pastes)
    step("8.5", "a tap on the status bar goes up", to_the_top)


# 7. The app's update.

def newer():
    before, now = os.environ["DAY_BEFORE"], os.environ["DAY_NOW"]

    def number():
        """The number of the build in the phone, by its own Info.plist."""
        code, said = phone.mac(f"at=$(xcrun simctl get_app_container {phone.device} {APP}) && "
                               "/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' \"$at/Info.plist\"")
        return None if code else said

    def puts_in(build):
        code, said = phone.mac(f"xcrun simctl install {phone.device} {build} 2>&1", 120)
        if code:
            raise NotShown(f"{build} didn't go in: {said}")
        return number()

    numbers = {}

    def older():
        """The build before this one in this one's place, with nothing on the phone but what iOS's keychain keeps of an
        app that's taken off, its pairing."""
        if phone.mac(f"test -d {before}")[0]:
            raise NotShown("no older build: day_look.sh build takes its source last")
        numbers["now"] = number()
        phone.sim("uninstall", APP)
        numbers["before"] = puts_in(before)
        if None in numbers.values() or numbers["before"] == numbers["now"]:
            raise NotShown(f"the two builds are numbered {numbers['before']} and {numbers['now']}")
        opens()
        paired = at_home() or pairs()
        allows_notices()
        picture("7.2-older")
        return paired

    def updated():
        opens_chat("harbor")
        phone.touch(*box().at, rest=0.6)
        phone.types("begun before the update")
        time.sleep(2)
        if puts_in(now) != numbers["now"]:
            raise NotShown("this build isn't the one in the phone")
        opens()
        picture("7.4-updated")
        note(f"Build {numbers['before']} updated to {numbers['now']}.")
        return at_home()

    def kept():
        phone.tap("harbor", rest=1.5)
        picture("7.5-words")
        return "begun before the update" in box().value

    step("7.2", "the build before this one opens on the PC's chats", older)
    step("7.4", "this one put in over it opens on them, paired still", updated, "7.2")
    step("7.5", "the words begun in the older one are in the chat's box", kept, "7.4")
    if numbers and not done.get("7.4"):
        # What comes after walks this build, whatever became of the older one.
        phone.mac(f"xcrun simctl install {phone.device} {now}", 120)


# Measured, three times each.

def timed():
    def chats():
        note("a cold start to the chats: " + ", ".join(f"{opens():.1f}" for _ in range(3)) + " s, a debug build")
        return True

    def long_chat():
        pc.grows("tide")
        took = []
        for _ in range(3):
            opens()
            time.sleep(1.5)
            row = phone.find("tide")
            began = time.monotonic()
            phone.touch(*row.at, rest=0)
            if not until(20, lambda: phone.find("^To the latest$|This reached me|ended with"), 0.1):
                return False
            took.append(f"{time.monotonic() - began:.2f}")
        note(f"a chat of 3,000 messages opened: {', '.join(took)} s, a debug build")
        return True

    step("M1", "a cold start", chats)
    step("M2", "a long chat opened", long_chat)


PARTS = {"first": first, "work": work, "away": away, "line": line, "ended": ended, "held": held, "iphone": iphone,
         "newer": newer, "timed": timed}

if os.environ.get("DAY_FILLS"):
    pc.fills()
for part in PARTS if PARTS_ASKED == ["all"] else PARTS_ASKED:
    write("report.md", f"\n## {part}\n")
    PARTS[part]()
pc.gets_up()
