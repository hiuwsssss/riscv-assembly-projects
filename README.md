# RISC-V Assembly Projects (IT3280E)

Course projects for **IT3280E – Assembly Language and Computer Architecture Lab** (HUST), implemented in **RISC-V (RV32IM)** and tested on **RARS 1.6**.

- **Student:** Bùi Thành Hiếu (`202516988`)
- **Class:** `171251`

---

## Repository Structure

```text
.
├── sorting-algorithms-benchmark/   # Topic 4: Sorting Algorithm Benchmark
│   └── BuiThanhHieu_Bai4.asm
├── mini-cad/                       # Topic 20: Mini CAD (MMIO + Bitmap Display)
│   └── BuiThanhHieu_Bai20.asm
└── *.pdf                           # Project Report
```

---

## 1. Sorting Algorithm Benchmark (`BuiThanhHieu_Bai4.asm`)

Benchmarks 5 sorting algorithms on up to `10,000` signed 32-bit integers loaded from a text file.

### Highlights
- **Algorithms:** Bubble Sort, Selection Sort, Insertion Sort, Quick Sort (Hoare), Merge Sort.
- **Core Techniques:** Jump table dispatch (`sort_table` + `jalr`), 4 KiB buffered file I/O (`ecall 63/64`), millisecond timing (`ecall 30`), and post-sort verification (`verify_sorted`).

### Run
Open `BuiThanhHieu_Bai4.asm` in RARS 1.6, or run via CLI:
```bash
java -jar rars1_6.jar nc sorting-algorithms-benchmark/BuiThanhHieu_Bai4.asm
```

### Benchmark Results (ms, RARS 1.6)

| Algorithm      | `n = 100` | `n = 1,000` | `n = 10,000` | Verified |
| -------------- | :-------: | :---------: | :----------: | :------: |
| Bubble Sort    | 15        | 1,682       | 160,907      | `OK`     |
| Selection Sort | 11        | 1,192       | 120,246      | `OK`     |
| Insertion Sort | 10        | 767         | 77,520       | `OK`     |
| Quick Sort     | 3         | 41          | 528          | `OK`     |
| Merge Sort     | 6         | 99          | 1,249        | `OK`     |

---

## 2. Mini CAD (`BuiThanhHieu_Bai20.asm`)

Interactive command-line 2D drawing program using RARS **Keyboard and Display MMIO Simulator** and **Bitmap Display** (`128×128` logical grid).

### Highlights
- **I/O & Parser:** Polling MMIO (`0xFFFF0000`–`0xFFFF000C`), 3 parallel command dispatch tables (`cmd_name_table`, `cmd_argc_table`, `cmd_func_table`).
- **Graphics:** Bresenham's Line, Midpoint Circle (8-way symmetry), and Iterative DFS Flood Fill with Paint-on-Push and 16-bit coordinate packing (`32 KiB` static stack).

### RARS Tool Setup
1. **Tools → Keyboard and Display MMIO Simulator:** Click **Connect to Program**.
2. **Tools → Bitmap Display:**
   - Unit Width / Height: `4` × `4`
   - Display Width / Height: `512` × `512`
   - Base address: `0x10040000 (heap)`
   - Click **Connect to Program** *(after setting `512×512`)*.
3. Assemble and Run `BuiThanhHieu_Bai20.asm`.

### Supported Commands

| Command                    | Description |
| -------------------------- | ----------- |
| `line x1 y1 x2 y2`         | Draw a line from `(x1, y1)` to `(x2, y2)` |
| `rectangle x1 y1 x2 y2`    | Draw a rectangle with opposite corners `(x1, y1)` and `(x2, y2)` |
| `circle x y r`             | Draw a circle centered at `(x, y)` with radius `r` |
| `color n`                  | Set active color (`0`: Black, `1`: White, `2`: Red, `3`: Green, `4`: Blue, `5`: Yellow, `6`: Cyan, `7`: Magenta) |
| `fill x y`                 | Flood fill the region starting at `(x, y)` |
| `clear`                    | Clear the entire canvas to black |