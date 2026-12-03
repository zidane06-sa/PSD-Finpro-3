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
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity tb_lift_top is
end entity tb_lift_top;

architecture sim of tb_lift_top is
    constant CLK_PERIOD : time := 8 ns;   -- 125 MHz

    constant C_OFF    : std_logic_vector(2 downto 0) := "000";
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

    stimulus : process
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

        procedure expect_floor(expected : std_logic_vector(3 downto 0); msg : string) is
        begin
            assert led = expected
                report "GAGAL: " & msg severity failure;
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
        report "T4 OK";

        report "===== SEMUA TES LULUS =====";
        done <= true;
        wait;
    end process;
end architecture sim;
