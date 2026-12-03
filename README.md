# Sistem Kendali dan Penjadwalan Lift Cerdas Berbasis FPGA

Kendali lift 4 lantai untuk Zybo Z7-10 (VHDL). Penjadwalan memakai algoritma LOOK:
lift mempertahankan arah selama masih ada permintaan di arah itu, baru berbalik arah.

## Struktur

```
src/
  lift_pkg.vhd        konstanta, tipe state, fungsi onehot
  debouncer.vhd       debounce tombol + pulsa 1 clock
  tick_gen.vhd        tick 100 ms dari clock 125 MHz
  request_reg.vhd     register permintaan lantai (1 bit per lantai)
  scheduler.vhd       cek request di lantai ini / di atas / di bawah
  lift_fsm.vhd        FSM utama (gerak + pintu)
  display_driver.vhd  LED posisi + LED RGB status
  lift_top.vhd        top-level
sim/
  tb_lift_top.vhd     testbench (4 skenario)
constraints/
  zybo_z7_10.xdc      pin Zybo Z7-10
```

## Kontrol di board

| Komponen  | Fungsi |
|-----------|--------|
| BTN0–BTN3 | Panggil / pilih lantai 1–4 |
| SW3       | Reset (naik = reset, **turunkan untuk menjalankan**) |
| SW0–SW2   | Disiapkan untuk tahap 2 (emergency, overload, tahan pintu) |
| LD0–LD3   | Posisi lift; berkedip antara lantai asal–tujuan saat bergerak |
| LED RGB   | Mati = idle, hijau = naik, biru = turun, putih = pintu terbuka, kuning = pintu menutup |

Timing default: pindah 1 lantai 2 detik, pintu terbuka 3 detik, pintu menutup 1 detik.
Ubah lewat generic di `lift_top.vhd`.

## Vivado

1. Buat project RTL, pilih part **xc7z010clg400-1**.
2. Tambahkan semua file di `src/` sebagai design source, `sim/tb_lift_top.vhd` sebagai simulation source,
   dan `constraints/zybo_z7_10.xdc` sebagai constraint.
3. Set `lift_top` sebagai top, lalu Generate Bitstream dan program board.
4. Simulasi: set `tb_lift_top` sebagai top simulasi, Run Behavioral Simulation, jalankan sekitar 7 µs.
   Hasilnya muncul di Tcl console ("SEMUA TES LULUS").

## Simulasi dengan GHDL (opsional)

```
ghdl -a src/lift_pkg.vhd src/debouncer.vhd src/tick_gen.vhd src/request_reg.vhd \
        src/scheduler.vhd src/lift_fsm.vhd src/display_driver.vhd src/lift_top.vhd \
        sim/tb_lift_top.vhd
ghdl -e tb_lift_top
ghdl -r tb_lift_top --wave=tb.ghw
```
