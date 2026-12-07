from pathlib import Path
import itertools
import random
import re
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
CONFIGURATIONS = ((2, 1, 0), (4, 2, 0), (9, 3, 0), (17, 5, 1), (0, 1, 0), (0, 1, 1))
SIZE = 65536


def run(command, **kwargs):
    result = subprocess.run([str(value) for value in command], text=True, capture_output=True,
                            timeout=90, **kwargs)
    if result.returncode:
        raise AssertionError(' '.join(map(str, command)) + '\n' + result.stdout + result.stderr)
    return result.stdout


def word(memory, address):
    return int.from_bytes(memory[address:address+4], 'little')


def write(memory, address, mask, data):
    for lane in range(4):
        if mask & (1 << lane):
            memory[address+lane] = (data >> (lane * 8)) & 255


def transactions(initial, victim_enabled=False):
    memory = bytearray(initial)
    # An ordered list models true LRU independently of the RTL's way bits.
    resident = [[] for _ in range(32)]
    records = []
    victims = [None] * 8
    replace = 0

    def access(address, data=None, mask=15):
        nonlocal replace
        index, tag = (address >> 4) & 31, address >> 9
        key = address >> 4
        ways = resident[index]
        main_hit = tag in ways
        victim_slot = victims.index(key) if victim_enabled and key in victims else None
        miss = not main_hit and victim_slot is None
        evicted = ways[0] if len(ways) == 2 and not main_hit else None
        if main_hit:
            ways.remove(tag)
        elif len(ways) == 2:
            ways.pop(0)
        if victim_slot is not None:
            victims[victim_slot] = None if evicted is None else (evicted << 5) | index
        elif victim_enabled and evicted is not None:
            slot = victims.index(None) if None in victims else replace
            victims[slot] = (evicted << 5) | index
            replace = (slot + 1) % 8
        ways.append(tag)
        command = int(data is not None)
        if data is not None:
            write(memory, address, mask, data)
        records.append((command | (mask << 4), address, data or 0,
                        word(memory, address), 4 if miss else 0))

    # Fill both ways of every set before checking every resident word.
    for index in range(32):
        for tag in (0, 1):
            access((tag << 9) | (index << 4))
    for index in range(32):
        for tag in (0, 1):
            for offset in (0, 4, 8, 12):
                access((tag << 9) | (index << 4) | offset)

    # A write hit must count as recent use when choosing the next victim.
    for index in range(32):
        access(index << 4)
        access((1 << 9) | (index << 4), 0x12345678)
        access((2 << 9) | (index << 4))
        access((1 << 9) | (index << 4))
        access(index << 4)

    # All 16 byte masks at all four word offsets, on hits and allocation.
    for mask in range(16):
        for offset in (0, 4, 8, 12):
            for tag in (3, 4):
                address = (tag << 9) | (mask << 4) | offset
                access(address, 0xCAFE8123 ^ (mask << 20) ^ offset, mask)
                access(address)

    rng = random.Random(0x552CA7E)
    for _ in range(1500):
        tag = rng.randrange(4 if rng.random() < .7 else 128)
        address = (tag << 9) | (rng.randrange(32) << 4) | (rng.randrange(4) << 2)
        access(address, rng.getrandbits(32) if rng.random() < .45 else None, rng.randrange(16))

    # Reset after an accepted read, with varied progress through the refill.
    for delay in (1, 2, 5, 11):
        records.append((2, 0, 0, 0, 0))
        resident = [[] for _ in range(32)]
        victims[:] = [None] * 8
        replace = 0
        address = 0x3F00
        records.append((3 | (15 << 4), address, delay, 0, 4))
        resident = [[] for _ in range(32)]
        victims[:] = [None] * 8
        replace = 0
        access(address)
        access(address + 12)
    return records, memory


def official_expected(initial):
    memory = bytearray(initial)
    operations = []
    resident = [[] for _ in range(32)]
    expanded_mask = 0xFFFFFFFF

    def touch(address):
        ways = resident[(address >> 4) & 31]
        tag = address >> 9
        classification = 'HIT' if tag in ways else 'MISS'
        if tag in ways:
            ways.remove(tag)
        elif len(ways) == 2:
            ways.pop(0)
        ways.append(tag)
        return classification

    def load(address, mask=15):
        nonlocal expanded_mask
        expanded_mask = sum(255 << (8*lane) for lane in range(4) if mask & (1 << lane))
        operations.append(('Read', touch(address), address, word(memory, address) & expanded_mask, mask))

    def store(address, mask, data):
        classification = touch(address)
        write(memory, address, mask, data)
        # The supplied testbench's write display uses the mask expansion
        # left by its last read. Match the unchanged display as well as data.
        operations.append(('Write', classification, address, data & expanded_mask, mask))

    for index in range(32):
        first, second, third = index << 4, (1 << 9) | (index << 4), (2 << 9) | (index << 4)
        load(first)
        load(first)
        load(first, 3)
        load(first + 8)
        store(second, 15, 0xDEADBEEF)
        store(second, 15, 0xBEEFCAFE)
        load(second)
        store(third, 15, 0xCAFEBEEF)
        store(second, 12, 0xBEEF0000)
        load(second)
        store(second, 3, 0x0000CAFE)
        load(second)
    resident = [[] for _ in range(32)]
    for tag in (1, 2):
        for offset in range(4):
            store((tag << 9) + 4*offset, 15, (4*(tag-1) + offset) * 0x11111111)
    for tag in (1, 2):
        for offset in range(4):
            load((tag << 9) + 4*offset)
    return operations


def main():
    rng = random.Random(0x552)
    initial = bytes(rng.randrange(256) for _ in range(SIZE))
    sources = [ROOT / 'rtl/cache.v', ROOT / 'tb/tb_memory.v']
    with tempfile.TemporaryDirectory(prefix='ece552-cache-') as temporary:
        directory = Path(temporary)
        initial_path, final_path, vector_path = [directory / name for name in ('program.mem', 'final.mem', 'vectors.mem')]
        for path, data in ((initial_path, initial),):
            path.write_text('\n'.join('%02x' % byte for byte in data) + '\n')
        for enabled, (latency, interval, randomized) in itertools.product((0, 1), CONFIGURATIONS):
            vectors, final = transactions(initial, enabled)
            final_path.write_text('\n'.join('%02x' % byte for byte in final) + '\n')
            vector_path.write_text('\n'.join(''.join('%08x' % value for value in record) for record in vectors) + '\n')
            binary = directory / 'regression'
            run(['iverilog', '-g2012', '-s', 'cache_regression_tb', '-o', binary,
                 '-Pcache_regression_tb.VICTIM_EN=%d' % enabled,
                 '-Pcache_regression_tb.LATENCY=%d' % latency,
                 '-Pcache_regression_tb.INTERVAL=%d' % interval,
                 '-Pcache_regression_tb.RANDOM_READY=%d' % randomized,
                 *sources, ROOT / 'tb/cache_regression_tb.sv'])
            output = run(['vvp', binary, '+INITIAL=' + str(initial_path), '+FINAL=' + str(final_path),
                          '+VECTORS=' + str(vector_path), '+COUNT=%d' % len(vectors)])
            assert 'PASS:' in output, output
            summary = next(line[6:] for line in output.splitlines() if line.startswith('PASS: '))
            print('PASS: victim=%d latency=%d interval=%d randomized-ready=%d: %s' %
                  (enabled, latency, interval, randomized, summary), flush=True)

        if len(sys.argv) > 1:
            official_binary = Path(sys.argv[1]).resolve()
        else:
            official_binary = directory / 'official'
            run(['iverilog', '-g2012', '-s', 'cache_tb', '-o', official_binary,
                 *sources, ROOT / 'tb/cache_tb.sv'])
        output = run(['vvp', official_binary], cwd=directory)
        observed = [(operation, classification, int(address, 16), int(data, 16), int(mask, 2))
                    for operation, classification, address, data, mask in re.findall(
                        r'(Read|Write) (HIT|MISS):\s+addr=([0-9a-f]+) data=([0-9a-f]+) mask=([01]+)', output)]
        expected = official_expected(initial)
        assert observed == expected, ('official operation/HIT-MISS trace mismatch', next(
            ((index, got, want) for index, (got, want) in enumerate(zip(observed, expected)) if got != want),
            (len(observed), len(expected))))
        assert 'x' not in ''.join(line for line in output.splitlines() if line.startswith('Read ')), output
        print('PASS: unchanged official cache testbench: all %d operations and HIT/MISS labels matched' % len(expected))
    print('PASS: %d checked cache operations across %d timing configurations' %
          (len(vectors) * len(CONFIGURATIONS) * 2, len(CONFIGURATIONS) * 2))


if __name__ == '__main__':
    main()
