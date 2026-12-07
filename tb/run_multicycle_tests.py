from pathlib import Path
import importlib.util
import itertools
import os
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
REFERENCE = Path(os.environ.get('ECE552_REFERENCE_ROOT', ROOT.parent / 'project4-and-5'))
spec = importlib.util.spec_from_file_location('rv32_reference', REFERENCE / 'tb/run_pipeline_tests.py')
model = importlib.util.module_from_spec(spec)
spec.loader.exec_module(model)
RTL_SOURCES = [ROOT / name for name in (ROOT / 'rtl/files.f').read_text().split()]
CONFIGURATIONS = ((2, 1, 2, 1), (4, 2, 4, 2), (9, 5, 3, 2),
                  (2, 1, 13, 5), (0, 1, 0, 1), (0, 1, 9, 3), (5, 3, 0, 2))


def run(command):
    result = subprocess.run([str(value) for value in command], text=True, capture_output=True, timeout=60)
    if result.returncode:
        raise AssertionError(' '.join(map(str, command)) + '\n' + result.stdout + result.stderr)
    return result.stdout


def cases(read_ahead=False):
    yield from model.cases()
    yield 'wb-operand-survives-stall', [model.ri(1, 0, 7), model.ri(2, 0, 0, 2, 3),
                                       model.rr(3, 1, 1), model.HALT], 0, 0
    yield 'blocked-branch', [model.ri(1, 0, 7), model.store(1, 0),
                             model.branch(1, 0, 12, 1), model.store(0, 0, 4),
                             0xFFFFFFFF, model.HALT], 0, 0
    yield 'halt-behind-load', [model.ri(1, 0, 0, 2, 3), model.HALT,
                              model.store(0, 0, 4)], 0, 0
    yield 'newest-forwarding-wins', [model.ri(1, 0, 7), model.ri(1, 0, 9),
                                    model.rr(2, 1, 1), model.HALT], 0, 0
    for reset_after in (3, 7, 19):
        yield 'reset-request-%d' % reset_after, [model.ri(1, 0, 0, 2, 3),
                                               model.rr(2, 1, 1), model.HALT], 0, reset_after
    yield 'cache-store-before-halt', [model.ri(1, 0, 93), model.store(1, 0), model.HALT], 0, 0
    stores = [model.ri(1, 0, 93), model.ri(2, 0, 3)]
    stores += [model.store(1, 0, offset) for offset in (0, 4, 8, 12, 0, 4, 8, 12)]
    stores += [model.ri(2, 2, -1), model.branch(2, 0, -36, 1), model.HALT]
    yield 'cache-buffered-stores-before-halt', stores, 0, 0
    yield 'cache-warm-load-forwarding', [model.ri(1, 0, 93), model.store(1, 0),
            model.ri(2, 0, 0, 2, 3), model.rr(3, 2, 2), model.store(3, 0, 4),
            model.ri(4, 0, 4, 2, 3), model.rr(5, 4, 3), model.HALT], 0, 0
    if read_ahead:
        # Warm both sets, then put adjacent stores and loads in a hot loop.
        yield 'read-ahead-same-set-collisions', [
            model.ri(1, 0, 0x100), model.ri(2, 0, 0x123),
            model.ri(3, 0, 4), model.store(2, 0), model.store(2, 1),
            model.store(2, 1, 1, 0), model.ri(4, 1, 0, 2, 3),
            model.store(4, 0, 2, 1), model.ri(5, 0, 0, 2, 3),
            model.rr(2, 4, 5), model.ri(3, 3, -1),
            model.branch(3, 0, -24, 1), model.HALT], 0, 0
    redirect = [model.ri(1, 0, 1), model.NOP, model.ri(2, 0, 0, 2, 3),
                model.branch(1, 1, 52), model.store(1, 0), 0xFFFFFFFF]
    redirect += [model.NOP] * (16-len(redirect))
    redirect += [model.ri(3, 0, 77), model.HALT]
    yield 'cache-redirect-during-refill', redirect, 0, 0
    conflicts = [model.upper(2, 0x12345), model.ri(2, 2, 0x678)]
    for address in (0, 512, 1024, 1536, 0, 512):
        conflicts += [model.ri(1, 0, address), model.store(2, 1),
                      model.ri(3, 0, 0xAB), model.store(3, 1, 1, 0),
                      model.ri(4, 1, 0, 2, 3), model.rr(5, 4, 2)]
    for address in (1536, 1024, 512, 0):
        conflicts += [model.ri(1, 0, address), model.ri(6, 1, 0, 2, 3)]
    yield 'cache-data-conflicts-and-masks', conflicts + [model.HALT], 0, 0
    instructions = [model.NOP] * 259
    instructions[0] = model.ri(1, 0, 3)
    instructions[1] = model.jump(0, 512-4)
    instructions[128] = model.ri(2, 2, 1)
    instructions[129] = model.jump(0, 1024-516)
    instructions[256] = model.ri(1, 1, -1)
    instructions[257] = model.branch(1, 0, 4-1028, 1)
    instructions[258] = model.HALT
    yield 'cache-instruction-conflicts', instructions, 0, 0
    for path in sorted((ROOT / 'tests/asm').glob('*.hex')):
        data = path.read_bytes()
        yield 'official-' + path.stem, [int.from_bytes(data[index:index + 4], 'little')
                                       for index in range(0, len(data), 4)], 0, 0


def check_memory(traces, accesses, observed):
    assert len(observed) == len(traces), 'missing retirement memory metadata'
    memory = bytearray(4096)
    access_index = 0
    for trace, fields in zip(traces, observed):
        pc, instruction, trap = trace[:3]
        observed_pc, read_enable, write_enable = [int(value, 16) for value in fields[:3]]
        assert observed_pc == pc
        if trap or instruction & 127 not in (3, 0x23):
            assert (read_enable, write_enable) == (0, 0)
            continue
        wanted = accesses[access_index]
        access_index += 1
        address, mask = int(fields[3], 16), int(fields[4], 16)
        assert (read_enable, write_enable, address, mask) == wanted[:4]
        for lane in range(4):
            if not mask & (1 << lane):
                continue
            first = (3 - lane) * 2
            if write_enable:
                wanted_byte = (wanted[4] >> (lane * 8)) & 255
                assert int(fields[5][first:first + 2], 16) == wanted_byte
                memory[address + lane] = wanted_byte
            else:
                assert int(fields[6][first:first + 2], 16) == memory[address + lane]
    assert access_index == len(accesses)


def main():
    total = retired = 0
    sources = RTL_SOURCES
    read_ahead = int(os.environ.get('P8_DCACHE_READ_AHEAD', '0'))
    cache_configurations = [(0, 1), (1, 1)]
    if read_ahead:
        cache_configurations.append((1, 0))
    with tempfile.TemporaryDirectory(prefix='ece552-multicycle-') as temporary:
        directory = Path(temporary)
        for (cache_enabled, assoc), configuration in itertools.product(cache_configurations, CONFIGURATIONS):
            binaries = {}
            count = 0
            for name, program, reset_address, reset_after in cases(read_ahead):
                context = 'cache=%d ways=%d %s %s' % (cache_enabled, 4 if assoc else 2, configuration, name)
                if reset_address not in binaries:
                    binary = directory / ('simulation-%d-%s-%d' % (cache_enabled, '-'.join(map(str, configuration)), reset_address))
                    parameters = dict(zip(('I_LATENCY', 'I_INTERVAL', 'D_LATENCY', 'D_INTERVAL'), configuration))
                    parameters['RESET_ADDR'] = reset_address
                    parameters['CACHE_EN'] = cache_enabled
                    parameters['ASSOC_EN'] = assoc
                    parameters['DCACHE_READ_AHEAD'] = read_ahead
                    run(['iverilog', '-g2012', '-s', 'multicycle_tb', '-o', binary,
                         *['-Pmulticycle_tb.%s=%d' % pair for pair in parameters.items()],
                         *sources, ROOT / 'tb/tb_memory.v', ROOT / 'tb/multicycle_tb.sv'])
                    binaries[reset_address] = binary
                words = [model.NOP] * (reset_address // 4) + program
                words += [model.NOP] * (4096 - len(words))
                expected, expected_bus, registers = model.reference(words, reset_address)
                program_path = directory / 'program.mem'
                final_path = directory / 'final.mem'
                data = b''.join(word.to_bytes(4, 'little') for word in words)
                program_path.write_text('\n'.join('%02x' % byte for byte in data) + '\n')
                output = run(['vvp', binaries[reset_address], '+PROGRAM=' + str(program_path),
                              '+RESET_AFTER=%d' % reset_after, '+FINAL=' + str(final_path)])
                actual, bus, memory_records, backing = [], [], [], []
                for line in output.splitlines():
                    fields = line.split()
                    if not fields:
                        continue
                    if fields[0] == 'RET':
                        actual.append(tuple(model.parse_word(value) for value in fields[2:]))
                    elif fields[0] == 'BUS':
                        bus.append(tuple(model.parse_word(value) for value in fields[1:]))
                    elif fields[0] == 'RET_MEM':
                        memory_records.append(fields[1:])
                    elif fields[0] == 'BACKING':
                        backing.append(tuple(model.parse_word(value) for value in fields[1:]))
                assert 'DONE ' in output, context + ': did not drain'
                assert len(actual) == len(expected), (context, len(actual), len(expected))
                for index, (observed, wanted) in enumerate(zip(actual, expected)):
                    for field, (got, want) in enumerate(zip(observed, wanted)):
                        assert want is None or got == want, (context, index, field, got, want)
                assert len(bus) == len(expected_bus), (context, 'duplicate or missing requests')
                for observed, wanted in zip(bus, expected_bus):
                    assert observed[:4] == wanted[:4], (context, observed, wanted)
                    if wanted[1]:
                        mask = sum(255 << (8 * lane) for lane in range(4) if wanted[3] & (1 << lane))
                        assert observed[4] & mask == wanted[4] & mask, context
                try:
                    check_memory(expected, expected_bus, memory_records)
                except (AssertionError, ValueError) as error:
                    raise AssertionError(context + ': memory retirement mismatch') from error
                memory = bytearray(4096)
                expected_writes = []
                for ren, wen, address, mask, data in expected_bus:
                    if wen:
                        for lane in range(4):
                            if mask & (1 << lane):
                                memory[address+lane] = (data >> (8*lane)) & 255
                        expected_writes.append((address, int.from_bytes(memory[address:address+4], 'little')))
                dumped = bytes(int(line, 16) for line in final_path.read_text().splitlines()
                               if line.strip() and not line.startswith('//'))
                assert dumped == memory, context + ': backing memory differs from committed stores'
                if cache_enabled:
                    observed_writes = [(entry[2], entry[4]) for entry in backing if entry[1]]
                    assert observed_writes == expected_writes, context + ': write-through store mismatch'
                if name.startswith('assembly-') or name.startswith('official-') and name[9:11].isdigit():
                    assert registers[10] == 1, context + ': assembly fail path'
                if name == 'official-factorial_2':
                    assert registers[10] == 2, context
                if name == 'official-factorial_5':
                    assert registers[10] == 120, context
                total += 1
                count += 1
                retired += len(actual)
            print('PASS: cache=%d ways=%d latencies/intervals %s: %d programs' %
                  (cache_enabled, 4 if assoc else 2, configuration, count), flush=True)
    print('PASS: %d runs, %d retired instructions; requests and retirement matched the reference' % (total, retired))


if __name__ == '__main__':
    main()
