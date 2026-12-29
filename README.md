# RISC-V Assembly Projects (IT3280E)

Course projects for **IT3280E – Assembly Language and Computer Architecture Lab** (HUST), written in **RISC-V (RV32IM)** and run on **RARS 1.6**.

- **Student:** Bùi Thành Hiếu (`202516988`)
- **Class:** `171251`

## Structure

```text
.
├── sorting-algorithms-benchmark/   # Topic 4: Sorting Algorithm Benchmark
├── mini-cad/                       # Topic 20: Mini CAD
└── *.pdf                           # Project Report
```

## Projects

### 1. Sorting Algorithm Benchmark
Benchmarks 5 sorting algorithms (Bubble, Selection, Insertion, Quick, Merge) on integer arrays loaded from a text file, measures execution time in milliseconds, and writes the sorted output to a file.

- **Run:** Open `sorting-algorithms-benchmark/BuiThanhHieu_Bai4.asm` in **RARS 1.6**, assemble, and run.

### 2. Mini CAD
A 2D command-line drawing program on a `128×128` grid using RARS **Keyboard and Display MMIO Simulator** and **Bitmap Display**.

- **RARS Setup:**
  1. Open **Tools → Keyboard and Display MMIO Simulator** → **Connect to Program**.
  2. Open **Tools → Bitmap Display** → set Unit `4×4`, Display `512×512`, Base address `0x10040000 (heap)` → **Connect to Program**.
  3. Assemble and run `mini-cad/BuiThanhHieu_Bai20.asm`.
- **Commands:**
  - `line x1 y1 x2 y2`
  - `rectangle x1 y1 x2 y2`
  - `circle x y r`
  - `color n` (`0`–`7`: Black, White, Red, Green, Blue, Yellow, Cyan, Magenta)
  - `fill x y`
  - `clear`