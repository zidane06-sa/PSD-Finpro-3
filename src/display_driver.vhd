-- ============================================================================
-- display_driver.vhd
-- Mengatur indikator di board:
--
--   LD0..LD3 : posisi lift (LD0 = lantai 1, LD3 = lantai 4).
--              Saat bergerak, LED bergantian antara lantai asal dan tujuan
--              supaya terlihat lift sedang pindah lantai.
--
--   LED RGB (LD6):
--     mati    = idle
--     hijau   = bergerak naik
--     biru    = bergerak turun
--     putih   = pintu terbuka
--     kuning  = pintu menutup
--     (merah disiapkan untuk emergency / overload di tahap 2)
--
-- LED RGB Zybo sangat terang, jadi diredupkan dengan PWM sederhana.
-- RGB_DUTY dari 256: 32 = sekitar 12,5% kecerahan, 256 = nyala penuh.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.lift_pkg.all;

entity display_driver is
    generic (
        BLINK_TICKS : positive := 3;      -- ganti tampilan tiap 300 ms
        RGB_DUTY    : natural  := 32
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        tick      : in  std_logic;
        state     : in  lift_state_t;
        cur_floor : in  floor_t;
        led       : out std_logic_vector(NUM_FLOORS-1 downto 0);
        rgb_r     : out std_logic;
        rgb_g     : out std_logic;
        rgb_b     : out std_logic
    );
end entity display_driver;

architecture rtl of display_driver is
    signal blink      : std_logic := '0';
    signal blink_cnt  : natural range 0 to BLINK_TICKS - 1 := 0;
    signal pwm_cnt    : unsigned(7 downto 0) := (others => '0');
    signal pwm_on     : std_logic;
    signal next_floor : floor_t;
    signal moving     : std_logic;
    signal col_r, col_g, col_b : std_logic;
begin
    -- Pembangkit kedip
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                blink     <= '0';
                blink_cnt <= 0;
            elsif tick = '1' then
                if blink_cnt = BLINK_TICKS - 1 then
                    blink_cnt <= 0;
                    blink     <= not blink;
                else
                    blink_cnt <= blink_cnt + 1;
                end if;
            end if;
        end if;
    end process;

    -- PWM untuk meredupkan LED RGB
    process (clk)
    begin
        if rising_edge(clk) then
            pwm_cnt <= pwm_cnt + 1;
        end if;
    end process;
    pwm_on <= '1' when to_integer(pwm_cnt) < RGB_DUTY else '0';

    -- Lantai tujuan saat sedang bergerak
    moving <= '1' when state = S_MOVE_UP or state = S_MOVE_DOWN else '0';

    next_floor <= cur_floor + 1 when state = S_MOVE_UP   else
                  cur_floor - 1 when state = S_MOVE_DOWN else
                  cur_floor;

    led <= onehot(next_floor) when moving = '1' and blink = '1' else
           onehot(cur_floor);

    -- Warna RGB sesuai state
    process (state)
    begin
        col_r <= '0'; col_g <= '0'; col_b <= '0';
        case state is
            when S_IDLE       => null;
            when S_MOVE_UP    => col_g <= '1';
            when S_MOVE_DOWN  => col_b <= '1';
            when S_DOOR_OPEN  => col_r <= '1'; col_g <= '1'; col_b <= '1';
            when S_DOOR_CLOSE => col_r <= '1'; col_g <= '1';
        end case;
    end process;

    rgb_r <= col_r and pwm_on;
    rgb_g <= col_g and pwm_on;
    rgb_b <= col_b and pwm_on;
end architecture rtl;
