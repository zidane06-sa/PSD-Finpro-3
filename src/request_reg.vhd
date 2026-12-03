-- ============================================================================
-- request_reg.vhd
-- "Antrean" permintaan lantai. Satu bit per lantai:
--   - bit di-set saat tombol lantai itu ditekan
--   - bit di-clear oleh FSM saat lift berhenti dan membuka pintu di lantai itu
-- Menekan tombol yang sama berkali-kali tidak menambah antrean (tetap 1 bit).
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use work.lift_pkg.all;

entity request_reg is
    port (
        clk     : in  std_logic;
        rst     : in  std_logic;
        set_req : in  std_logic_vector(NUM_FLOORS-1 downto 0);  -- dari debouncer
        clr_req : in  std_logic_vector(NUM_FLOORS-1 downto 0);  -- dari FSM
        req     : out std_logic_vector(NUM_FLOORS-1 downto 0)
    );
end entity request_reg;

architecture rtl of request_reg is
    signal req_r : std_logic_vector(NUM_FLOORS-1 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                req_r <= (others => '0');
            else
                req_r <= (req_r or set_req) and not clr_req;
            end if;
        end if;
    end process;

    req <= req_r;
end architecture rtl;
