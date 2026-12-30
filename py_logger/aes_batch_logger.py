import argparse
import csv
import serial
import statistics
import time

CLOCK_HZ = 100_000_000
EXPECTED_CIPHERTEXT = "69C4E0D86A7B0430D8CDB78070B4C55A"

def run_trial(port, blocks):
    port.reset_input_buffer()
    port.write(b"B")
    response = port.readline().decode("ascii", errors="replace").strip()
    fields = response.split(",")
    if len(fields) != 3 or fields[0] != "DONE":
        raise RuntimeError(f"Unexpected FPGA response: {response!r}")
    cycles = int(fields[1], 16)
    ciphertext = fields[2].upper()
    seconds = cycles / CLOCK_HZ
    return {
        "blocks": blocks,
        "cycles": cycles,
        "ciphertext": ciphertext,
        "correct": ciphertext == EXPECTED_CIPHERTEXT,
        "total_time_us": seconds * 1_000_000,
        "throughput_blocks_per_sec": blocks / seconds if seconds else 0,
        "cycles_per_block": cycles / blocks if blocks else 0,
    }

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("port", help="Serial port, for example COM5")
    parser.add_argument("--blocks", type=int, default=100)
    parser.add_argument("--trials", type=int, default=5)
    parser.add_argument("--output", default="aes_pipelined_batch_results.csv")
    args = parser.parse_args()

    results = []
    with serial.Serial(args.port, 115200, timeout=5) as port:
        time.sleep(0.2)
        port.reset_input_buffer()
        for trial in range(1, args.trials + 1):
            result = run_trial(port, args.blocks)
            result["trial"] = trial
            results.append(result)
            print(f"Trial {trial}: {result['cycles']} cycles total, \
{result['cycles_per_block']:.3f} cycles/block, \
{result['throughput_blocks_per_sec']:.2f} blocks/sec, correct={result['correct']}")

    with open(args.output, "w", newline="") as csv_file:
        fields = ["trial", "blocks", "cycles", "cycles_per_block", "total_time_us", "throughput_blocks_per_sec", "ciphertext", "correct"]
        writer = csv.DictWriter(csv_file, fieldnames=fields)
        writer.writeheader()
        writer.writerows(results)

    cycle_values = [r["cycles"] for r in results]
    print(f"Saved {len(results)} trials to {args.output}")
    print(f"Mean total cycles: {statistics.mean(cycle_values):.2f}")
    if len(cycle_values) > 1:
        print(f"Cycle standard deviation: {statistics.stdev(cycle_values):.2f}")

if __name__ == "__main__":
    main()

