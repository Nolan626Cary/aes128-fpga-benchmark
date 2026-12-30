import argparse
import csv
import statistics
import time

import serial


CLOCK_HZ = 100_000_000
EXPECTED_CIPHERTEXT = "69C4E0D86A7B0430D8CDB78070B4C55A"
DEFAULT_BATCH_SIZES = [1, 2, 4, 8, 16, 32, 64, 100, 256, 512, 1000]


def run_trial(port, blocks):
    """Run one variable-size FPGA batch and decode its UART response."""
    if not 1 <= blocks <= 0xFFFF:
        raise ValueError("Batch size must be between 1 and 65535 blocks")

    # The RTL expects B followed by four hexadecimal digits and a newline.
    command = f"B{blocks:04X}\n".encode("ascii")
    port.reset_input_buffer()
    port.write(command)
    port.flush()

    response = port.readline().decode("ascii", errors="replace").strip()
    fields = response.split(",")

    if len(fields) != 3 or fields[0] != "DONE":
        raise RuntimeError(
            f"Unexpected FPGA response for {blocks} blocks: {response!r}"
        )

    try:
        cycles = int(fields[1], 16)
    except ValueError as exc:
        raise RuntimeError(f"Invalid cycle count in FPGA response: {response!r}") from exc

    ciphertext = fields[2].upper()
    seconds = cycles / CLOCK_HZ

    return {
        "blocks": blocks,
        "cycles": cycles,
        "cycles_per_block": cycles / blocks,
        "total_time_us": seconds * 1_000_000,
        "throughput_blocks_per_sec": blocks / seconds if seconds else 0.0,
        "ciphertext": ciphertext,
        "correct": ciphertext == EXPECTED_CIPHERTEXT,
    }


def main():
    parser = argparse.ArgumentParser(
        description="Sweep AES FPGA batch sizes and save UART benchmark results."
    )
    parser.add_argument("port", help="Serial port, for example COM5")
    parser.add_argument("--trials", type=int, default=5)
    parser.add_argument(
        "--design",
        choices=["iterative", "pipelined"],
        required=True,
        help="Design currently programmed on the FPGA",
    )
    parser.add_argument(
        "--output",
        default=None,
        help="CSV output filename; defaults based on --design",
    )
    parser.add_argument(
        "--sizes",
        nargs="+",
        type=int,
        default=DEFAULT_BATCH_SIZES,
        help="Batch sizes to test; defaults to the complete sweep",
    )
    parser.add_argument("--baud", type=int, default=115200)
    args = parser.parse_args()

    if args.trials < 1:
        parser.error("--trials must be at least 1")

    for blocks in args.sizes:
        if not 1 <= blocks <= 0xFFFF:
            parser.error(f"Invalid batch size {blocks}; use 1 through 65535")

    output = args.output or f"aes_{args.design}_sweep_results.csv"
    results = []

    with serial.Serial(args.port, args.baud, timeout=15) as port:
        time.sleep(0.2)
        port.reset_input_buffer()

        for blocks in args.sizes:
            print(f"\nTesting {blocks} blocks...")
            cycle_values = []

            for trial in range(1, args.trials + 1):
                result = run_trial(port, blocks)
                result["design"] = args.design
                result["trial"] = trial
                results.append(result)
                cycle_values.append(result["cycles"])

                print(
                    f"Trial {trial}: "
                    f"{result['cycles']} cycles, "
                    f"{result['cycles_per_block']:.4f} cycles/block, "
                    f"{result['throughput_blocks_per_sec']:.2f} blocks/sec, "
                    f"correct={result['correct']}"
                )

            mean_cycles = statistics.mean(cycle_values)
            stdev_cycles = statistics.stdev(cycle_values) if len(cycle_values) > 1 else 0.0
            print(
                f"Mean: {mean_cycles:.2f} cycles, "
                f"standard deviation: {stdev_cycles:.2f}"
            )

    fields = [
        "design",
        "blocks",
        "trial",
        "cycles",
        "cycles_per_block",
        "total_time_us",
        "throughput_blocks_per_sec",
        "ciphertext",
        "correct",
    ]

    with open(output, "w", newline="") as csv_file:
        writer = csv.DictWriter(csv_file, fieldnames=fields)
        writer.writeheader()
        writer.writerows(results)

    print(f"\nSaved {len(results)} measurements to {output}")


if __name__ == "__main__":
    main()
