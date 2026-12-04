-- ============================================================================
-- tb_lift_top.vhd
-- Testbench untuk lift_top. Timing diperkecil lewat generic supaya cepat:
--   1 tick = 10 clock (80 ns), pindah lantai = 5 tick, pintu buka = 6 tick.
--
-- Skenario yang diuji:
--   T1. Tombol lantai sekarang ditekan -> pintu langsung terbuka
--   T2. Algoritma LOOK: lift naik ke lantai 4, di tengah jalan ada request
--       lantai 2 -> lift berhenti di lantai 2 dulu, baru lanjut ke lantai 4
--   T3. Turun dengan dua request (lantai 3 dan 1) -> berhenti di 3 lalu 1
--   T4. Pintu sedang menutup lalu tombol ditekan -> pintu terbuka lagi
--   T5. Emergency stop saat lift bergerak -> lift diam, lanjut setelah dilepas
--   T6. Overload -> lift tidak berangkat, pintu terbuka; berangkat setelah normal
--   T7. Tahan pintu -> pintu tetap terbuka selama SW2 aktif
--
-- Selain pengecekan di stimulus, ada proses monitor yang langsung menggagalkan
-- simulasi kalau LED RGB hijau/biru (lift bergerak) muncul saat lift
-- seharusnya diam (T5 dan T6).
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity tb_lift_top is
end entity tb_lift_top;

architecture sim of tb_lift_top is
    constant CLK_PERIOD : time := 8 ns;   -- 125 MHz

    constant C_OFF    : std_logic_vector(2 downto 0) := "000";
    constant C_RED    : std_logic_vector(2 downto 0) := "100";  -- emergency / overload
    constant C_GREEN  : std_logic_vector(2 downto 0) := "010";  -- naik
    constant C_BLUE   : std_logic_vector(2 downto 0) := "001";  -- turun
    constant C_WHITE  : std_logic_vector(2 downto 0) := "111";  -- pintu terbuka
    constant C_YELLOW : std_logic_vector(2 downto 0) := "110";  -- pintu menutup

    signal sysclk : std_logic := '0';
    signal btn    : std_logic_vector(3 downto 0) := (others => '0');
    signal sw     : std_logic_vector(3 downto 0) := (others => '0');
    signal led    : std_logic_vector(3 downto 0);
    signal led6_r, led6_g, led6_b : std_logic;
    signal rgb    : std_logic_vector(2 downto 0);
    signal done   : boolean := false;

    -- Saat true, lift TIDAK boleh bergerak (RGB hijau/biru dilarang muncul)
    signal must_stay : boolean := false;
begin
    dut : entity work.lift_top
        generic map (
            DEBOUNCE_CYCLES  => 4,
            TICK_CYCLES      => 10,
            MOVE_TICKS       => 5,
            DOOR_OPEN_TICKS  => 6,
            DOOR_CLOSE_TICKS => 3,
            BLINK_TICKS      => 1,
            RGB_DUTY         => 256   -- PWM nyala penuh supaya mudah dicek
        )
        port map (
            sysclk => sysclk, btn => btn, sw => sw, led => led,
            led6_r => led6_r, led6_g => led6_g, led6_b => led6_b
        );

    sysclk <= not sysclk after CLK_PERIOD / 2 when not done else '0';
    rgb    <= led6_r & led6_g & led6_b;

    -- Monitor: gagalkan simulasi kalau lift bergerak saat must_stay aktif
    monitor : process (rgb)
    begin
        if must_stay then
            assert rgb /= C_GREEN and rgb /= C_BLUE
                report "GAGAL: lift bergerak padahal harus diam" severity failure;
        end if;
    end process;

    stimulus : process
        variable snapshot : std_logic_vector(3 downto 0);

        -- Tekan tombol lantai (indeks 0..3 = lantai 1..4)
        procedure press(i : natural) is
        begin
            btn(i) <= '1';
            wait for 20 * CLK_PERIOD;
            btn(i) <= '0';
            wait for 10 * CLK_PERIOD;
        end procedure;

        -- Tunggu sampai LED RGB menunjukkan warna c, gagal jika timeout
        procedure wait_rgb(c : std_logic_vector(2 downto 0); timeout : time; msg : string) is
        begin
            if rgb /= c then
                wait until rgb = c for timeout;
            end if;
            assert rgb = c
                report "GAGAL: " & msg severity failure;
        end procedure;

        -- Tunggu sampai warna c berakhir
        procedure wait_not_rgb(c : std_logic_vector(2 downto 0); timeout : time) is
        begin
            if rgb = c then
                wait until rgb /= c for timeout;
            end if;
        end procedure;

        -- Ubah vektor jadi teks, untuk pesan error (kompatibel VHDL-93)
        function img(v : std_logic_vector) return string is
            variable s : string(1 to v'length);
            variable k : positive := 1;
        begin
            for i in v'range loop
                if v(i) = '1' then s(k) := '1'; else s(k) := '0'; end if;
                k := k + 1;
            end loop;
            return s;
        end function;

        procedure expect_floor(expected : std_logic_vector(3 downto 0); msg : string) is
        begin
            assert led = expected
                report "GAGAL: " & msg & " (diharapkan " & img(expected) &
                       ", LED=" & img(led) & ")" severity failure;
        end procedure;
    begin
        -- Reset
        sw(3) <= '1';
        wait for 10 * CLK_PERIOD;
        sw(3) <= '0';
        wait for 10 * CLK_PERIOD;
        expect_floor("0001", "setelah reset lift harus di lantai 1");

        -- T1 ------------------------------------------------------------------
        report "T1: tekan lantai 1 saat lift di lantai 1";
        press(0);
        wait_rgb(C_WHITE, 1 us, "T1 pintu tidak terbuka");
        expect_floor("0001", "T1 lantai salah");
        wait_rgb(C_OFF, 3 us, "T1 lift tidak kembali idle");
        report "T1 OK";

        -- T2 ------------------------------------------------------------------
        report "T2: LOOK - request lantai 4, lalu lantai 2 di tengah jalan";
        press(3);
        wait_rgb(C_GREEN, 500 ns, "T2 lift tidak bergerak naik");
        press(1);                                   -- lift masih di antara lantai 1-2
        wait_rgb(C_WHITE, 3 us, "T2 lift tidak berhenti");
        expect_floor("0010", "T2 harus berhenti di lantai 2 dulu");
        report "T2: berhenti di lantai 2 (benar)";
        wait_rgb(C_GREEN, 3 us, "T2 lift tidak lanjut naik");
        wait_rgb(C_WHITE, 3 us, "T2 lift tidak sampai lantai 4");
        expect_floor("1000", "T2 harus sampai di lantai 4");
        report "T2 OK";

        -- T3 ------------------------------------------------------------------
        report "T3: dari lantai 4, request lantai 1 dan 3";
        press(0);
        press(2);
        wait_rgb(C_BLUE, 3 us, "T3 lift tidak bergerak turun");
        wait_rgb(C_WHITE, 3 us, "T3 lift tidak berhenti");
        expect_floor("0100", "T3 harus berhenti di lantai 3 dulu");
        report "T3: berhenti di lantai 3 (benar)";
        wait_not_rgb(C_WHITE, 3 us);
        wait_rgb(C_WHITE, 5 us, "T3 lift tidak sampai lantai 1");
        expect_floor("0001", "T3 harus sampai di lantai 1");
        report "T3 OK";

        -- T4 ------------------------------------------------------------------
        report "T4: tombol ditekan saat pintu menutup";
        wait_rgb(C_YELLOW, 3 us, "T4 pintu tidak menutup");
        press(0);
        wait_rgb(C_WHITE, 500 ns, "T4 pintu tidak terbuka lagi");
        expect_floor("0001", "T4 lantai salah");
        wait_rgb(C_OFF, 3 us, "T4 lift tidak kembali idle");
        report "T4 OK";

        -- T5 ------------------------------------------------------------------
        report "T5: emergency stop saat lift naik";
        press(3);                                   -- minta lantai 4
        wait_rgb(C_GREEN, 500 ns, "T5 lift tidak bergerak naik");
        wait for 100 ns;                            -- masih di antara lantai 1 dan 2
        sw(0) <= '1';                               -- tekan emergency
        wait_rgb(C_RED, 200 ns, "T5 RGB tidak merah saat emergency");
        snapshot := led;
        must_stay <= true;
        wait for 2 us;                              -- jauh lebih lama dari 1 lantai
        assert led = snapshot
            report "GAGAL: T5 posisi berubah saat emergency" severity failure;
        assert rgb = C_RED
            report "GAGAL: T5 RGB tidak merah terus saat emergency" severity failure;
        report "T5: lift diam selama emergency (benar)";
        press(1);                                   -- request baru saat emergency tetap diterima
        must_stay <= false;
        sw(0) <= '0';                               -- lepas emergency
        -- Lift melanjutkan perjalanan dan berhenti di lantai 2 (request saat emergency)
        wait_rgb(C_WHITE, 5 us, "T5 lift tidak melanjutkan setelah emergency");
        expect_floor("0010", "T5 harus berhenti di lantai 2 dulu");
        report "T5: lift melanjutkan setelah emergency dan berhenti di lantai 2";
        -- Lalu lanjut ke lantai 4 (request awal)
        wait_not_rgb(C_WHITE, 3 us);
        wait_rgb(C_WHITE, 8 us, "T5 lift tidak sampai lantai 4");
        expect_floor("1000", "T5 harus sampai di lantai 4");
        -- Tunggu siklus pintu selesai dan lift benar-benar idle
        wait_rgb(C_YELLOW, 3 us, "T5 pintu tidak menutup");
        wait_rgb(C_OFF, 3 us, "T5 lift tidak kembali idle");
        report "T5 OK";

        -- T6 ------------------------------------------------------------------
        -- Setelah T5 lift idle di lantai 4
        report "T6: overload - lift dilarang berangkat";
        expect_floor("1000", "T6 lift harus idle di lantai 4");
        sw(1) <= '1';                               -- overload aktif
        wait for 4 * CLK_PERIOD;
        press(0);                                   -- minta lantai 1
        must_stay <= true;
        wait for 3 us;                              -- cukup lama untuk berangkat kalau boleh
        expect_floor("1000", "T6 lift berangkat padahal overload");
        wait_rgb(C_RED, 1 us, "T6 RGB tidak merah berkedip saat overload");
        report "T6: lift tertahan di lantai 4 selama overload (benar)";
        must_stay <= false;
        sw(1) <= '0';                               -- beban normal lagi
        wait_rgb(C_BLUE, 5 us, "T6 lift tidak berangkat setelah overload hilang");
        wait_rgb(C_WHITE, 8 us, "T6 lift tidak sampai lantai 1");
        expect_floor("0001", "T6 harus sampai di lantai 1");
        report "T6 OK";

        -- T7 ------------------------------------------------------------------
        -- Pintu sedang terbuka di lantai 1
        report "T7: tahan pintu";
        sw(2) <= '1';
        wait for 3 us;                              -- lebih lama dari waktu pintu normal
        assert rgb = C_WHITE
            report "GAGAL: T7 pintu menutup padahal ditahan" severity failure;
        sw(2) <= '0';
        wait_rgb(C_YELLOW, 1 us, "T7 pintu tidak menutup setelah dilepas");
        wait_rgb(C_OFF, 1 us, "T7 lift tidak kembali idle");
        report "T7 OK";

        report "===== SEMUA TES LULUS =====";
        done <= true;
        wait;
    end process;
end architecture sim;
