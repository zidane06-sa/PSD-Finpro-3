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
  tb_lift_top.vhd     testbench (7 skenario: gerak, LOOK, pintu, emergency, overload, tahan pintu)
constraints/
  zybo_z7_10.xdc      pin Zybo Z7-10
```

## Kontrol di board

| Komponen  | Fungsi |
|-----------|--------|
| BTN0–BTN3 | Panggil / pilih lantai 1–4 |
| SW0       | **Emergency stop**: lift berhenti total, lanjut persis dari titik berhenti saat dilepas |
| SW1       | **Overload** (disimulasikan): lift dilarang berangkat, pintu dibuka dan ditahan |
| SW2       | **Tahan pintu**: pintu tetap terbuka selama switch naik |
| SW3       | Reset (naik = reset, **turunkan untuk menjalankan**) |
| LD0–LD3   | Posisi lift; berkedip antara lantai asal–tujuan saat bergerak |
| LED RGB   | Mati = idle, hijau = naik, biru = turun, putih = pintu terbuka, kuning = pintu menutup, **merah menyala = emergency, merah berkedip = overload** |

Aturan keselamatan:
- Emergency membekukan seluruh FSM. Tombol lantai yang ditekan saat emergency tetap tersimpan di antrean.
- Overload tidak menghentikan lift yang sedang bergerak (kelebihan beban terjadi saat pintu terbuka), tapi lift tidak akan berangkat dari lantai berikutnya sampai overload hilang.
- Emergency punya prioritas di atas overload dan tombol tahan pintu.

Timing default: pindah 1 lantai 2 detik, pintu terbuka 3 detik, pintu menutup 1 detik.
Ubah lewat generic di `lift_top.vhd`.

## Vivado

1. Buat project RTL, pilih part **xc7z010clg400-1**.
2. Tambahkan semua file di `src/` sebagai design source, `sim/tb_lift_top.vhd` sebagai simulation source,
   dan `constraints/zybo_z7_10.xdc` sebagai constraint.
3. Set `lift_top` sebagai top, lalu Generate Bitstream dan program board.
4. Simulasi: set `tb_lift_top` sebagai top simulasi, Run Behavioral Simulation, 
   Jalankan `run all` di Tcl console, hasilnya "SEMUA TES LULUS" (sekitar 20 µs).

## Simulasi dengan GHDL (opsional)

```
ghdl -a src/lift_pkg.vhd src/debouncer.vhd src/tick_gen.vhd src/request_reg.vhd \
        src/scheduler.vhd src/lift_fsm.vhd src/display_driver.vhd src/lift_top.vhd \
        sim/tb_lift_top.vhd
ghdl -e tb_lift_top
ghdl -r tb_lift_top --wave=tb.ghw
```
