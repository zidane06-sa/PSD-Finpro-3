-- ============================================================================
-- lift_top.vhd
-- Top-level: menghubungkan semua modul ke pin Zybo Z7-10.
--
--   btn[0..3] : panggil / pilih lantai 1..4
--   sw[3]     : reset (naik = reset, turunkan untuk menjalankan lift)
--   sw[0..2]  : belum dipakai (tahap 2: emergency, overload, tahan pintu)
--   led[0..3] : posisi lift
--   led6_rgb  : status / arah lift
--
-- Generic diberi nilai default untuk board asli (clock 125 MHz).
-- Testbench mengganti generic dengan nilai kecil supaya simulasi cepat.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use work.lift_pkg.all;

entity lift_top is
    generic (
        DEBOUNCE_CYCLES  : positive := 1_250_000;   -- 10 ms
        TICK_CYCLES      : positive := 12_500_000;  -- 100 ms
        MOVE_TICKS       : positive := 20;          -- 2 s per lantai
        DOOR_OPEN_TICKS  : positive := 30;          -- 3 s
        DOOR_CLOSE_TICKS : positive := 10;          -- 1 s
        BLINK_TICKS      : positive := 3;           -- 300 ms
        RGB_DUTY         : natural  := 32           -- kecerahan RGB (dari 256)
    );
    port (
        sysclk : in  std_logic;
        btn    : in  std_logic_vector(3 downto 0);
        sw     : in  std_logic_vector(3 downto 0);
        led    : out std_logic_vector(3 downto 0);
        led6_r : out std_logic;
        led6_g : out std_logic;
        led6_b : out std_logic
    );
end entity lift_top;

architecture structural of lift_top is
    signal rst_sync0, rst : std_logic := '1';
    signal tick           : std_logic;
    signal btn_pulse      : std_logic_vector(NUM_FLOORS-1 downto 0);
    signal req, clr_req   : std_logic_vector(NUM_FLOORS-1 downto 0);
    signal req_here, req_above, req_below : std_logic;
    signal cur_floor      : floor_t;
    signal dir_up         : std_logic;
    signal state          : lift_state_t;
begin
    -- Sinkronisasi switch reset ke clock
    process (sysclk)
    begin
        if rising_edge(sysclk) then
            rst_sync0 <= sw(3);
            rst       <= rst_sync0;
        end if;
    end process;

    -- Debouncer untuk tiap tombol lantai
    gen_debounce : for i in 0 to NUM_FLOORS-1 generate
        u_deb : entity work.debouncer
            generic map (STABLE_CYCLES => DEBOUNCE_CYCLES)
            port map (
                clk       => sysclk,
                rst       => rst,
                btn_in    => btn(i),
                btn_pulse => btn_pulse(i)
            );
    end generate;

    u_tick : entity work.tick_gen
        generic map (TICK_CYCLES => TICK_CYCLES)
        port map (clk => sysclk, rst => rst, tick => tick);

    u_req : entity work.request_reg
        port map (
            clk     => sysclk,
            rst     => rst,
            set_req => btn_pulse,
            clr_req => clr_req,
            req     => req
        );

    u_sched : entity work.scheduler
        port map (
            req       => req,
            cur_floor => cur_floor,
            req_here  => req_here,
            req_above => req_above,
            req_below => req_below
        );

    u_fsm : entity work.lift_fsm
        generic map (
            MOVE_TICKS       => MOVE_TICKS,
            DOOR_OPEN_TICKS  => DOOR_OPEN_TICKS,
            DOOR_CLOSE_TICKS => DOOR_CLOSE_TICKS
        )
        port map (
            clk       => sysclk,
            rst       => rst,
            tick      => tick,
            req_here  => req_here,
            req_above => req_above,
            req_below => req_below,
            clr_req   => clr_req,
            cur_floor => cur_floor,
            dir_up    => dir_up,
            state_out => state
        );

    u_disp : entity work.display_driver
        generic map (BLINK_TICKS => BLINK_TICKS, RGB_DUTY => RGB_DUTY)
        port map (
            clk       => sysclk,
            rst       => rst,
            tick      => tick,
            state     => state,
            cur_floor => cur_floor,
            led       => led,
            rgb_r     => led6_r,
            rgb_g     => led6_g,
            rgb_b     => led6_b
        );
end architecture structural;
