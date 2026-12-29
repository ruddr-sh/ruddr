#!/usr/bin/env python3
"""The road between the iPhone of day_look.py and its PC: it carries what they
say, unread (it's TLS), and is what a phone's network is on a bad day.

  day_road.py <listens at> <the server's port> <its own port> <log>

A line in on its own port, a line out:

  open              carries all, as a good Wi-Fi does
  lost              carries nothing and says nothing, as a lift does: what's
                    sent stands still, and a new call gets no answer
  shut              ends each call and refuses the next, as a PC that's off
  slow <s> <b/s>    each way <s> seconds later, at <b/s> bytes a second
  told              bytes to the PC, to the phone, the calls open and made
"""
import asyncio
import sys
import time

AT, TO, OWN = map(int, sys.argv[1:4])
LOG = open(sys.argv[4], "a", encoding="utf-8")


def log(words):
    LOG.write(f"{time.strftime('%H:%M:%S')}.{int(time.time() * 1000) % 1000:03d} {words}\n")
    LOG.flush()


class Road:
    def __init__(self):
        self.way = "open"
        self.delay, self.rate = 0.0, 0.0
        self.up = self.down = self.made = 0
        self.calls = set()
        self.listens = None
        self.goes = asyncio.Event()
        self.goes.set()

    async def opens(self):
        if not self.listens:
            self.listens = await asyncio.start_server(self.call, "127.0.0.1", AT)

    async def turns(self, words):
        what = words.split()
        if what[0] == "told":
            return f"{self.up} {self.down} {len(self.calls)} {self.made}"
        log(f"== {words}")
        self.way = what[0]
        self.delay, self.rate = (float(what[1]), float(what[2])) if what[0] == "slow" else (0.0, 0.0)
        if self.way == "lost":
            self.goes.clear()
        else:
            self.goes.set()
        if self.way == "shut":
            if self.listens:
                self.listens.close()
                self.listens = None
            for each in list(self.calls):
                each.transport.abort()
        else:
            await self.opens()
        return self.way

    async def call(self, phone_in, phone_out):
        self.made += 1
        mine = self.made
        self.calls.add(phone_out)
        log(f"call {mine} opens, {len(self.calls)} open")
        pc_out = None
        try:
            await self.goes.wait()
            pc_in, pc_out = await asyncio.open_connection("127.0.0.1", TO)
            both = [asyncio.create_task(self.carries(phone_in, pc_out, True)),
                    asyncio.create_task(self.carries(pc_in, phone_out, False))]
            await asyncio.wait(both, return_when=asyncio.FIRST_COMPLETED)
            for each in both:
                each.cancel()
        except OSError as why:
            log(f"call {mine}: {why}")
        finally:
            self.calls.discard(phone_out)
            for out in filter(None, (phone_out, pc_out)):
                try:
                    out.close()
                except OSError:
                    pass
            log(f"call {mine} ends, {len(self.calls)} open")

    async def carries(self, given, out, up):
        """Hands on each piece in its turn, `delay` after it came."""
        waits = asyncio.Queue(64)

        async def hands_on():
            while True:
                due, piece = await waits.get()
                await asyncio.sleep(max(0.0, due - time.monotonic()))
                await self.goes.wait()
                if not piece or self.way == "shut":
                    return
                if self.rate:
                    await asyncio.sleep(len(piece) / self.rate)
                out.write(piece)
                await out.drain()

        async def takes():
            while True:
                piece = await given.read(4096 if self.rate else 65536)
                if up:
                    self.up += len(piece)
                else:
                    self.down += len(piece)
                await waits.put((time.monotonic() + self.delay, piece))
                if not piece:
                    return

        taking = asyncio.create_task(takes())
        try:
            await hands_on()
        except OSError:
            pass
        finally:
            taking.cancel()


async def main():
    road = Road()
    await road.opens()

    async def asked(given, out):
        while line := (await given.readline()).decode().strip():
            out.write(f"{await road.turns(line)}\n".encode())
            await out.drain()
        out.close()

    own = await asyncio.start_server(asked, "127.0.0.1", OWN)
    log(f"road at {AT}, to {TO}")

    async def counts():
        """What went each way, each minute that it did."""
        before = (0, 0, 0)
        while True:
            await asyncio.sleep(60)
            now = (road.up, road.down, road.made)
            if now != before:
                log(f"minute: {now[0] - before[0]} up, {now[1] - before[1]} down, {now[2] - before[2]} calls")
            before = now

    counting = asyncio.create_task(counts())
    async with own:
        await own.serve_forever()
    counting.cancel()


asyncio.run(main())
