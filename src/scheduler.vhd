-- ============================================================================
-- scheduler.vhd
-- Logika kombinasional untuk penjadwalan (algoritma LOOK).
-- Melihat register permintaan dan posisi lift sekarang, lalu memberi tahu FSM:
--   req_here  : ada permintaan di lantai sekarang
--   req_above : ada permintaan di lantai mana pun di atas
--   req_below : ada permintaan di lantai mana pun di bawah
-- Keputusan arah (lanjut atau balik) diambil di lift_fsm.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.lift_pkg.all;

entity scheduler is
    port (
        req       : in  std_logic_vector(NUM_FLOORS-1 downto 0);
        cur_floor : in  floor_t;
        req_here  : out std_logic;
        req_above : out std_logic;
        req_below : out std_logic
    );
end entity scheduler;

architecture rtl of scheduler is
begin
    process (req, cur_floor)
        variable here, above, below : std_logic;
        variable cur                : natural range 0 to NUM_FLOORS-1;
    begin
        here  := '0';
        above := '0';
        below := '0';
        cur   := to_integer(cur_floor);

        for i in 0 to NUM_FLOORS-1 loop
            if req(i) = '1' then
                if i > cur then
                    above := '1';
                elsif i < cur then
                    below := '1';
                else
                    here := '1';
                end if;
            end if;
        end loop;

        req_here  <= here;
        req_above <= above;
        req_below <= below;
    end process;
end architecture rtl;
