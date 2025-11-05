# MULTI-PATTERN STRING SEARCH WITH GPU

ระบบค้นหาตัวแบบขนานโดยใช้ CUDA สำหรับประมวลผลไฟล์ Text ขนาดใหญ่ ใช้ Trie-based DFS algorithm พร้อมกับ GPU acceleration เพื่อค้นหา pattern หลายแบบพร้อมกัน.

## Overview

ระบบนี้ใช้ Trie data structure สำหรับการค้นหา pattern หลายตัว และแสดงการเร่งความเร็วผ่าน CUDA parallelization.

## Project Features

- **Trie-based Pattern Matching**: โครงสร้างข้อมูลที่มีประสิทธิภาพสำหรับการจับคู่หลาย pattern
- **GPU Acceleration**: การใช้งาน CUDA พร้อม grid-stride loops
- **CPU Baseline**: การใช้งาน DFS แบบลำดับสำหรับเปรียบเทียบประสิทธิภาพ
- **Large-scale Processing**: เพิ่มประสิทธิภาพสำหรับไฟล์บันทึกขนาดใหญ่ (ทดสอบกับ NASA access logs)
- **Pattern Generation**: เครื่องมือสร้างตัวแบบอัตโนมัติสำหรับทดสอบ

## Project Structure

```
├── main_dfs.cu           # การใช้งาน CUDA หลัก พร้อมเปรียบเทียบ CPU/GPU
├── generate_pattern.py   # สคริปต์สร้างตัวแบบ
├── patterns.txt          # ตัวแบบที่สร้างขึ้น
├── access.log           # บันทึก NASA (200MB+)
└── README.md            # ไฟล์นี้
```

## Detail and Techniques    

### Algorithm Overview

#### Trie Construction
- **ความซับซ้อน**: O(total_pattern_length)
- **โครงสร้าง**: Trie 256 ทางสำหรับอักขระ ASCII

#### CPU DFS Pattern Matching
- **ความซับซ้อน**: O(n × m) โดยที่ n = ความยาวข้อความ, m = ความยาวตัวแบบ
- **วิธีการ**: DFS แบบ recursive จากทุกตำแหน่ง

#### GPU Pattern Matching
- **ความซับซ้อน**: O(n × m / parallelism)
- **วิธีการ**: DFS แบบ iterative ด้วย stack-based approach
- **การเพิ่มประสิทธิภาพ**: Grid-stride loop สำหรับ load balancing

### CUDA Implementation

```cuda
Grid Configuration:
- Block Size: 256 threads
- Grid Size: num_SMs × 4
- Total Threads: ~16,384+

Memory:
- Global Memory: ข้อมูลข้อความ, Trie nodes, ผลลัพธ์
- Atomic Operations: สำหรับการนับแบบ thread-safe
```

## Performance

### Time Complexity

| Algorithm | Time Complexity | Space Complexity |
|-----------|----------------|------------------|
| CPU DFS | O(n × m) | O(matches) |
| GPU DFS | O(n × m / parallelism) | O(matches) |
| Aho-Corasick* | O(n + patterns) | O(trie_size) |

### Expected Speedup
- **Small Files (<1MB)**: 5-20x speedup
- **Medium Files (1-50MB)**: 20-100x speedup
- **Large Files (>50MB)**: 100-500x speedup

## Requirements

### Software
- NVIDIA CUDA Toolkit (11.0+)
- C++ Compiler กับ C++11
- Python 3.x (สำหรับสร้างตัวแบบ)

### Hardware
- NVIDIA GPU กับ Compute Capability 3.0+
- แนะนำ: GPU memory 4GB+ สำหรับ dataset ขนาดใหญ่

## How to Run

### 1. create patterns

```bash
python generate_pattern.py
```

This creates `patterns.txt` with realistic patterns based on NASA log structure:
- URL patterns (40%)
- HTTP patterns (11%)
- Hostname patterns (10%)
- DateTime patterns (6%)
- Resource patterns (13%)
- Attack patterns (20%)

### 2. Download NASA Access Logs
Download the NASA access logs from [NASA HTTP Logs](http://ita.ee.lbl.gov/html/contrib/NASA-HTTP.html) and save it as `access.log` in the project directory.

### 3. compile

```bash
nvcc main_dfs.cu -o main_dfs.exe
```

### 4. Run

```bash
./main_dfs
```

### Expected Output

```
Loaded 1500 patterns
Built trie with 8234 nodes
Text size: 205123456 bytes

=== CPU ===
CPU execution time: 45230.5 ms
CPU total matches: 125847

=== GPU ===
--- Testing Pattern Search Kernel ---
Pattern Search: 287.3 ms, 125847 matches

=== Performance Summary ===
CPU DFS:              45230.5 ms (125847 matches)
GPU Pattern Search:   287.3 ms (125847 matches)

=== Speedup vs CPU ===
Pattern Search: 157.4x
```

## Techniques Used

1. **Grid-Stride Loop**: ทุก thread GPU ทำงานอย่างต่อเนื่อง
2. **Trie Data Structure**: จับคู่หลายตัวแบบในครั้งเดียว
3. **Iterative DFS**: หลีกเลี่ยง overhead ของ recursion บน GPU
4. **Atomic Operations**: การรวมผลลัพธ์แบบ thread-safe
5. **Dynamic SM Utilization**: ปรับให้เข้ากับฮาร์ดแวร์ GPU

## Examples of Patterns

จาก `patterns.txt`:
```
/shuttle/missions/
HTTP/1.0
.gif
GET
.aol.com
Aug/1995
NASA
' OR '1'='1
<script>
../../etc/passwd
```

## Compare Algorithms

| คุณสมบัติ | ปัจจุบัน (DFS) | Aho-Corasick |
|---------|---------------|--------------|
| แนวทาง | ลองจากทุกตำแหน่ง | Single pass ด้วย failure links |
| Restart | มี (จาก root ทุกครั้ง) | ไม่มี |
| ความซับซ้อน | O(n × m) | O(n + patterns) |
| GPU Friendly | ใช่ | น้อยกว่า |
| Implementation | ง่ายกว่า | ซับซ้อนกว่า

## อ้างอิง

- [Aho-Corasick Algorithm](https://en.wikipedia.org/wiki/Aho%E2%80%93Corasick_algorithm)
- [NASA Access Logs Dataset](http://ita.ee.lbl.gov/html/contrib/NASA-HTTP.html)


