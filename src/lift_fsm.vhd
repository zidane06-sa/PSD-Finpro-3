-- ============================================================================
-- lift_fsm.vhd
-- FSM utama lift.
--
--   S_IDLE --(ada request di lantai ini)--------------> S_DOOR_OPEN
--   S_IDLE --(ada request searah / berlawanan)--------> S_MOVE_UP / S_MOVE_DOWN
--   S_MOVE_UP/DOWN --(MOVE_TICKS habis, pindah 1 lantai)--> S_IDLE
--   S_DOOR_OPEN --(DOOR_OPEN_TICKS habis)-------------> S_DOOR_CLOSE
--   S_DOOR_CLOSE --(DOOR_CLOSE_TICKS habis)-----------> S_IDLE
--   S_DOOR_CLOSE --(tombol lantai ini / tahan pintu)--> S_DOOR_OPEN
--
-- Algoritma LOOK: lift mempertahankan arah (dir_up) selama masih ada request
-- di arah itu. Arah baru dibalik kalau request di depan sudah habis.
-- Setelah tiba di sebuah lantai, FSM kembali ke S_IDLE sehingga keputusan
-- "berhenti atau lanjut" selalu dibuat ulang di setiap lantai.
--
-- Fitur keselamatan:
--   emergency : seluruh FSM dibekukan (state, timer, dan lantai tidak berubah).
--               Request baru tetap tersimpan. Saat dilepas, lift melanjutkan
--               persis dari titik berhenti.
--   overload  : lift tidak boleh berangkat. Pintu dibuka dan ditahan terbuka
--               selama overload aktif. Kalau sedang bergerak, lift menyelesaikan
--               perpindahan ke lantai berikutnya dulu (kelebihan beban hanya
--               terjadi saat pintu terbuka).
--   hold_door : pintu ditahan terbuka, timer pintu tidak berjalan. Kalau pintu
--               sedang menutup, pintu dibuka lagi.
--
-- Satu tick = 100 ms (lihat tick_gen), jadi default:
--   pindah 1 lantai = 2 s, pintu terbuka = 3 s, pintu menutup = 1 s.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.lift_pkg.all;

entity lift_fsm is
    generic (
        MOVE_TICKS       : positive := 20;
        DOOR_OPEN_TICKS  : positive := 30;
        DOOR_CLOSE_TICKS : positive := 10
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        tick      : in  std_logic;
        emergency : in  std_logic;
        overload  : in  std_logic;
        hold_door : in  std_logic;
        req_here  : in  std_logic;
        req_above : in  std_logic;
        req_below : in  std_logic;
        clr_req   : out std_logic_vector(NUM_FLOORS-1 downto 0);
        cur_floor : out floor_t;
        dir_up    : out std_logic;
        state_out : out lift_state_t
    );
end entity lift_fsm;

architecture rtl of lift_fsm is
    signal state     : lift_state_t := S_IDLE;
    signal floor     : floor_t      := (others => '0');
    signal dir_r     : std_logic    := '1';          -- '1' = naik, '0' = turun
    signal timer     : natural range 0 to 1023 := 0; -- menghitung tick
    signal door_hold : std_logic;                    -- pintu harus tetap terbuka
begin
    -- Pintu ditahan kalau tombol hold ditekan ATAU lift kelebihan beban
    door_hold <= hold_door or overload;

    process (clk)
    begin
        if rising_edge(clk) then
            clr_req <= (others => '0');

            if rst = '1' then
                state <= S_IDLE;
                floor <= (others => '0');   -- mulai dari lantai 1
                dir_r <= '1';
                timer <= 0;

            elsif emergency = '1' then
                null;                        -- beku: tidak ada yang berubah

            else
                case state is

                    when S_IDLE =>
                        timer <= 0;
                        if req_here = '1' then
                            -- Ada yang menunggu di lantai ini: buka pintu
                            clr_req(to_integer(floor)) <= '1';
                            state <= S_DOOR_OPEN;
                        elsif overload = '1' then
                            -- Kelebihan beban: dilarang berangkat. Buka pintu
                            -- supaya penumpang bisa keluar, tahan sampai beban normal.
                            if req_above = '1' or req_below = '1' then
                                state <= S_DOOR_OPEN;
                            end if;
                        elsif dir_r = '1' then
                            if req_above = '1' then
                                state <= S_MOVE_UP;          -- lanjut naik
                            elsif req_below = '1' then
                                dir_r <= '0';                -- balik arah
                                state <= S_MOVE_DOWN;
                            end if;
                        else
                            if req_below = '1' then
                                state <= S_MOVE_DOWN;        -- lanjut turun
                            elsif req_above = '1' then
                                dir_r <= '1';                -- balik arah
                                state <= S_MOVE_UP;
                            end if;
                        end if;

                    when S_MOVE_UP =>
                        if tick = '1' then
                            if timer = MOVE_TICKS - 1 then
                                timer <= 0;
                                floor <= floor + 1;
                                state <= S_IDLE;             -- cek: berhenti atau lanjut
                            else
                                timer <= timer + 1;
                            end if;
                        end if;

                    when S_MOVE_DOWN =>
                        if tick = '1' then
                            if timer = MOVE_TICKS - 1 then
                                timer <= 0;
                                floor <= floor - 1;
                                state <= S_IDLE;
                            else
                                timer <= timer + 1;
                            end if;
                        end if;

                    when S_DOOR_OPEN =>
                        if req_here = '1' then
                            -- Tombol lantai ini ditekan lagi: tahan pintu lebih lama
                            clr_req(to_integer(floor)) <= '1';
                            timer <= 0;
                        elsif door_hold = '1' then
                            timer <= 0;                      -- pintu ditahan terbuka
                        elsif tick = '1' then
                            if timer = DOOR_OPEN_TICKS - 1 then
                                timer <= 0;
                                state <= S_DOOR_CLOSE;
                            else
                                timer <= timer + 1;
                            end if;
                        end if;

                    when S_DOOR_CLOSE =>
                        if req_here = '1' or door_hold = '1' then
                            -- Tombol ditekan / pintu ditahan saat menutup: buka lagi
                            if req_here = '1' then
                                clr_req(to_integer(floor)) <= '1';
                            end if;
                            timer <= 0;
                            state <= S_DOOR_OPEN;
                        elsif tick = '1' then
                            if timer = DOOR_CLOSE_TICKS - 1 then
                                timer <= 0;
                                state <= S_IDLE;
                            else
                                timer <= timer + 1;
                            end if;
                        end if;

                end case;
            end if;
        end if;
    end process;

    cur_floor <= floor;
    dir_up    <= dir_r;
    state_out <= state;
end architecture rtl;
