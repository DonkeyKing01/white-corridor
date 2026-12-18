"""Delay real UDP datagrams between local ENet peers (Python 3.9+).

Example: python tools/tests/wan_relay.py --delay 60 --jitter 15 --loss 2
         --blackout 40:2 --duration 90 --report checks/wan.json

Time zero is READY. "up" means guest to host. Jitter is uniform per
datagram, so substantial jitter can reorder datagrams. A blackout drops
packets both on arrival and at their scheduled delivery time. Delay
measurements cover residence inside this relay, excluding the endpoints.
"""
import argparse
import ctypes
import heapq
import ipaddress
import json
import math
import os
from pathlib import Path
import random
import selectors
import socket
from time import perf_counter


def endpoint(value):
    ip, sep, port = value.partition(":")
    addr = ipaddress.IPv4Address(ip)
    if not sep or not 1 <= int(port) <= 65535:
        raise ValueError("Expected IPv4:port")
    if not any(addr in block for block in PRIVATE):
        raise ValueError("Use loopback or a specific local private address")
    return ip, int(port)


PRIVATE = [ipaddress.ip_network(s) for s in
           ("127.0.0.0/8", "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "100.64.0.0/10")]


def nonnegative(s):
    n = float(s)
    if n < 0 or not math.isfinite(n):
        raise ValueError("Expected finite nonnegative number")
    return n


def blackout(s):
    start, duration = map(nonnegative, s.split(":"))
    return start, start + duration


def parse():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--listen", type=endpoint, default="127.0.0.2:32445")
    p.add_argument("--upstream", type=endpoint, default="127.0.0.1:32445")
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--blackout", type=blackout, action="append", default=[], metavar="START:DURATION")
    p.add_argument("--duration", type=nonnegative, default=0, help="seconds; 0 runs until interrupted")
    p.add_argument("--report", type=Path, help="cumulative JSON, refreshed each second")
    for name in ("delay", "jitter", "loss"):
        unit = "percent" if name == "loss" else "milliseconds"
        p.add_argument("--" + name, type=nonnegative, default=0, help=unit + ", per direction")
        for side in ("up", "down"):
            p.add_argument("--" + side + "-" + name, type=nonnegative, help=unit + ", override")
    a = p.parse_args()
    if a.listen == a.upstream:
        p.error("use distinct endpoints")
    for k, v in vars(a).items():
        if k.endswith("loss") and v is not None and v > 100:
            p.error("loss must be a percentage in [0,100]")
    return a


class Direction:
    def __init__(self, args, side):
        def get(name):
            override = getattr(args, side + "_" + name)
            return getattr(args, name) if override is None else override
        self.delay, self.jitter, self.loss = map(get, ("delay", "jitter", "loss"))
        self.rng = random.Random(f"{args.seed}:{side}")
        self.packets = self.bytes = self.sent = self.sent_bytes = 0
        self.random_drop = self.blackout_drop = self.overflow = self.errors = 0
        self.sum_ms = self.max_ms = self.max_late_ms = 0.0
        self.histogram = {}

    def delivered(self, n, received, due, now):
        self.sent += 1
        self.sent_bytes += n
        delay = (now - received) * 1000
        self.sum_ms += delay
        self.max_ms = max(self.max_ms, delay)
        self.max_late_ms = max(self.max_late_ms, (now - due) * 1000)
        bucket = round(delay)
        self.histogram[bucket] = self.histogram.get(bucket, 0) + 1

    def summary(self):
        def pct(q):
            n = math.ceil(q * self.sent)
            for delay in sorted(self.histogram):
                n -= self.histogram[delay]
                if n <= 0:
                    return delay
            return None
        return dict(delay_ms=self.delay, jitter_ms=self.jitter, loss_pct=self.loss,
                    packets=self.packets, bytes=self.bytes, sent=self.sent, sent_bytes=self.sent_bytes,
                    dropped=self.random_drop + self.blackout_drop + self.overflow + self.errors,
                    random_drop=self.random_drop, blackout_drop=self.blackout_drop,
                    overflow=self.overflow, errors=self.errors,
                    mean_ms=round(self.sum_ms / self.sent, 3) if self.sent else None,
                    p50_ms=pct(.5), p95_ms=pct(.95), p99_ms=pct(.99),
                    max_ms=round(self.max_ms, 3), max_late_ms=round(self.max_late_ms, 3))


def relay(args, poll, listener):
    peers = {}
    queue = []
    high_water = 0
    up, down = Direction(args, "up"), Direction(args, "down")
    start = perf_counter()
    stop = start + args.duration if args.duration else math.inf
    tick = start + 1

    def outage(now):
        return any(a <= now - start < b for a, b in args.blackout)

    def report(final):
        data = dict(elapsed_s=round(perf_counter() - start, 3), final=final, seed=args.seed,
                    peers=len(peers), queued=len(queue), max_queue=high_water,
                    up=up.summary(), down=down.summary())
        if args.report:
            tmp = args.report.with_name(args.report.name + ".tmp")
            tmp.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
            try:
                tmp.replace(args.report)
            except PermissionError:
                # Windows readers may briefly prevent a periodic replacement.
                if final:
                    raise
        if final:
            print(json.dumps(data), flush=True)

    poll.register(listener, selectors.EVENT_READ, None)
    report(False)
    print("READY", flush=True)
    try:
        while True:
            now = perf_counter()
            while queue and queue[0][0] <= now:
                due, _, received, side, dst, address, payload = heapq.heappop(queue)
                if outage(now):
                    side.blackout_drop += 1
                else:
                    try:
                        if address is None:
                            dst.send(payload)
                        else:
                            dst.sendto(payload, address)
                        side.delivered(len(payload), received, due, perf_counter())
                    except OSError:
                        side.errors += 1
                now = perf_counter()
            if now >= stop:
                break
            if now >= tick:
                report(False)
                tick += 1
            wake = min(tick, stop, queue[0][0] if queue else math.inf)
            for key, _ in poll.select(max(0.0, min(0.25, wake - perf_counter()))):
                try:
                    payload, source = key.fileobj.recvfrom(65535)
                except (BlockingIOError, ConnectionResetError, ConnectionRefusedError):
                    continue
                received = perf_counter()
                if key.data is None:
                    side, address = up, None
                    if source not in peers and len(peers) < 32:
                        # One source port per guest, including fresh sockets on reconnect.
                        dst = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                        dst.connect(args.upstream)
                        dst.setblocking(False)
                        peers[source] = dst
                        poll.register(dst, selectors.EVENT_READ, source)
                    dst = peers.get(source)
                else:
                    side, address, dst = down, key.data, listener
                side.packets += 1
                side.bytes += len(payload)
                if dst is None or len(queue) >= 4096:
                    side.overflow += 1
                elif outage(received):
                    side.blackout_drop += 1
                elif side.rng.random() * 100 < side.loss:
                    side.random_drop += 1
                else:
                    wait = side.delay + side.rng.uniform(-side.jitter, side.jitter)
                    due = received + max(0.0, wait) / 1000
                    heapq.heappush(queue, (due, up.packets + down.packets, received,
                                           side, dst, address, payload))
                    high_water = max(high_water, len(queue))
    except KeyboardInterrupt:
        pass
    finally:
        for peer in peers.values():
            peer.close()
        report(True)


def main():
    args = parse()
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
    with selectors.DefaultSelector() as poll, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as listener:
        listener.bind(args.listen)
        listener.setblocking(False)
        precise = os.name == "nt" and ctypes.windll.winmm.timeBeginPeriod(1) == 0
        try:
            relay(args, poll, listener)
        finally:
            if precise:
                ctypes.windll.winmm.timeEndPeriod(1)


if __name__ == "__main__":
    main()
